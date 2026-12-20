import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../game/shop.dart';
import '../game/skills.dart';
import '../services/ad_service.dart';
import 'city_map.dart';
import 'daily_reward_popup.dart';
import 'design.dart';
import 'gear_copy.dart';
import 'leaderboard_sheet.dart';
import 'missions_panel.dart';
import 'season_copy.dart';
import 'settings_sheet.dart';
import 'shop_screen.dart';
import 'skill_copy.dart';
import 'skills_row.dart';
import 'supporter_pack_dialog.dart';
import 'trophies_screen.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

/// The home screen over the idle building: start a climb in one tap. The
/// climber stands in the free middle, never covered.
class MenuOverlay extends StatefulWidget {
  const MenuOverlay({super.key, required this.game});

  final ParkourRushGame game;

  @override
  State<MenuOverlay> createState() => _MenuOverlayState();
}

class _MenuOverlayState extends State<MenuOverlay>
    with SingleTickerProviderStateMixin {
  static const _transition = Duration(milliseconds: 250);
  static const _dailyDelay = Duration(milliseconds: 400);

  /// How long today's popup waits at most for a video that is still
  /// loading, so
  /// its ×2 row is there from the start: buttons never appear under the
  /// thumb once a screen is open.
  static const _videoWait = Duration(seconds: 3);

  /// Free unlocks already announced in this session.
  static final _toasted = <String>{};

  /// A save from before stages loaded with Stage 1 cleared.
  static final _stageClearedOnLoad =
      'Stage 1 cleared! ${gearLook(Gear.rocket).name} unlocked';

  ParkourRushGame get game => widget.game;

  /// 1 when shown; the start and return transitions run it.
  late final _shown = AnimationController(vsync: this, duration: _transition);
  final _coinChip = GlobalKey<CoinChipState>();
  final _skills = GlobalKey<SkillsRowState>();

  /// The levels the building just cleared had: the row rolls them down
  /// once the menu is in view.
  late final _rollFrom = game.takeSkillsReset();

  /// Read once each time the menu opens, not on every rebuild.
  late final Future<int> _best = game.scores.bestScore();
  Timer? _dailyTimer;

  /// The coach mark over the skills row (first-run-tutorial spec): once,
  /// after the tutorial, when no skill was bought and the game over never
  /// showed it. It waits for every dialog, then [_coachDelay].
  static const _coachDelay = Duration(milliseconds: 600);
  Timer? _coachTimer;
  var _coach = _MenuCoach.none;
  final _content = GlobalKey();
  final _row = GlobalKey();

  /// The row's top in [_content], measured as the bubble comes in.
  double _rowTop = 0;

  bool get _coachDue {
    final p = game.progress.value;
    return game.progress.isLoaded &&
        p.tutorialDone &&
        !p.coachMarkSeen &&
        p.skills == SkillLevels.zero;
  }

  /// Shows the bubble once nothing covers the menu; tries again later
  /// while something does.
  void _queueCoach() {
    _coachTimer?.cancel();
    if (!_coachDue || _coach != _MenuCoach.none) return;
    _coachTimer = Timer(_coachDelay, () {
      if (!mounted || !_coachDue) return;
      final route = ModalRoute.of(context);
      final content = _content.currentContext?.findRenderObject();
      final row = _row.currentContext?.findRenderObject();
      if (game.status.value != GameStatus.menu ||
          !(route?.isCurrent ?? true) ||
          game.trophiesOpen.value ||
          _shown.value < 1 ||
          content is! RenderBox ||
          row is! RenderBox) {
        _queueCoach();
        return;
      }
      setState(() {
        _rowTop = row.localToGlobal(Offset.zero, ancestor: content).dy;
        _coach = _MenuCoach.shown;
      });
      game.progress.markCoachMarkSeen();
      SemanticsService.sendAnnouncement(
        View.of(context),
        coachMarkSpoken,
        Directionality.of(context),
      );
    });
  }

  /// Any tap goes: the bubble fades out.
  void _dismissCoach() {
    if (_coach != _MenuCoach.shown) return;
    setState(() => _coach = _MenuCoach.fading);
    _coachTimer = Timer(Motion.small, () {
      if (mounted) setState(() => _coach = _MenuCoach.gone);
    });
  }

  @override
  void initState() {
    super.initState();
    game.status.addListener(_onStatus);
    game.pack?.celebrationDue.addListener(_celebrate);
    game.trophiesOpen.addListener(_onTrophies);
    _shown.addStatusListener((s) {
      if (s == AnimationStatus.completed) _skills.currentState?.roll();
    });
    _shown.forward().whenComplete(_settled);
    // NEXT BUILDING on the building-cleared screen: straight to the map.
    if (game.mapOnMenu) {
      game.mapOnMenu = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openMap();
      });
    }
  }

  /// TROPHIES covers the whole screen, like the shop.
  void _onTrophies() {
    if (game.trophiesOpen.value) {
      _shown.reverse();
    } else if (game.status.value == GameStatus.menu) {
      _shown.forward();
    }
  }

  /// A purchase that went through later is thanked on the menu.
  void _celebrate() {
    if (mounted && game.status.value == GameStatus.menu) {
      showDueCelebration(context, game);
    }
  }

  /// The gap between the rails' tiles, and around the skills row.
  static const _tileGap = 12.0;

  /// The tiles' widest label: all four labels are sized as this one.
  static const _missionsLabel = 'MISSIONS';

  /// The weekly dialog, then maybe a weekly climb. The menu steps aside
  /// under it: the dialog stands where CLIMB! is.
  Future<void> _openWeekly() async {
    _shown.reverse();
    final climb = await showWeeklyDialog(context, game);
    if (!mounted) return;
    if (climb) {
      game.startRun(weekly: true);
    } else if (game.status.value == GameStatus.menu &&
        !game.trophiesOpen.value) {
      _shown.forward();
    }
  }

  /// The shop covers the whole screen: the menu steps aside under it,
  /// leaving the world, and comes back when it closes.
  Future<void> _openShop() async {
    _shown.reverse();
    await showShop(context, game);
    if (mounted && game.status.value == GameStatus.menu) _shown.forward();
  }

  /// The city map covers the whole screen, like the shop; CLIMB! there
  /// starts the climb with the menu's start transition.
  Future<void> _openMap() async {
    _shown.reverse();
    final climb = await showCityMap(context, game);
    if (!mounted || game.status.value != GameStatus.menu) return;
    if (climb) {
      game.startRun();
    } else {
      _shown.forward();
    }
  }

  @override
  void dispose() {
    game.status.removeListener(_onStatus);
    game.pack?.celebrationDue.removeListener(_celebrate);
    game.trophiesOpen.removeListener(_onTrophies);
    _dailyTimer?.cancel();
    _coachTimer?.cancel();
    _shown.dispose();
    super.dispose();
  }

  /// The run started: play the exit, then take the menu away.
  void _onStatus() {
    setState(() {}); // touches are off while the menu leaves
    if (game.status.value == GameStatus.menu) {
      _shown.forward();
      return;
    }
    _dailyTimer?.cancel();
    _shown.reverse().whenComplete(() {
      if (game.status.value != GameStatus.menu) {
        game.overlays.remove(ParkourRushGame.overlayMenu);
      }
    });
  }

  /// Once the menu settles: announce a free unlock, then offer the daily
  /// reward (only after the tutorial, never over another dialog).
  Future<void> _settled() async {
    if (!mounted || game.status.value != GameStatus.menu) return;
    await game.progress.ready;
    // Google's consent form comes first: no popup opens over it.
    await game.ads.consentSettled;
    if (!mounted) return;
    _celebrate();
    final p = game.progress.value;
    for (final id in p.newUnlocks) {
      if (_toasted.add(id)) {
        Toast.show(context, '${climberById(id).name} unlocked!');
      }
    }
    if (p.stageClearUntold) {
      Toast.show(context, _stageClearedOnLoad);
      game.progress.markStageClearTold();
    }
    // Once after the update, before the daily reward: what past progress
    // already earned.
    if (p.needsBackfill) {
      final best = await _best;
      if (!mounted) return;
      // The coins are banked now and fly in on COLLECT; the chip keeps
      // its old number until they land.
      final earned = game.progress.backfillTrophies(best: best);
      if (earned.isNotEmpty) {
        final coins = _coinChip.currentState?.ledger.reserve(
          earned.fold(0, (n, t) => n + t.coins),
        );
        await showBackfillPopup(
          context,
          game: game,
          trophies: earned,
          chip: _coinChip,
          coins: coins,
        );
        if (!mounted || game.status.value != GameStatus.menu) return;
      }
    }
    if (game.progress.dailyOffer != null && !p.supporter) {
      await game.ads.settledWithin(_videoWait);
      if (!mounted) return;
    }
    _dailyTimer = Timer(_dailyDelay, () async {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (game.status.value == GameStatus.menu &&
          (route?.isCurrent ?? true) &&
          game.progress.value.tutorialDone &&
          game.progress.dailyOffer != null) {
        await showDailyReward(context, game: game, chip: _coinChip);
      }
      // The coach mark waits its turn after every popup.
      if (mounted) _queueCoach();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final curve = CurvedAnimation(parent: _shown, curve: Curves.easeIn);
    Widget slide(double dy, Widget child, {double dx = 0}) => AnimatedBuilder(
      animation: curve,
      child: child,
      builder: (_, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: reduce ? Offset.zero : Offset(dx, dy) * (1 - curve.value),
          child: child,
        ),
      ),
    );

    return IgnorePointer(
      ignoring: game.status.value != GameStatus.menu,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x99102040),
              Color(0x00102040),
              Color(0x00102040),
              Color(0xAA102040),
            ],
            stops: [0, 0.4, 0.6, 1],
          ),
        ),
        child: SafeArea(
          child: ValueListenableBuilder(
            valueListenable: game.progress,
            builder: (context, p, _) => FutureBuilder(
              future: _best,
              builder: (context, best) {
                // Nothing that counts shows before the saved numbers are in.
                final ready = game.progress.isLoaded && best.hasData;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _withCoach(
                    Column(
                      children: [
                        slide(0, _topBar(p, ready)),
                        const SizedBox(height: _titleGap),
                        // The title group's room ends 12 above the rails: at
                        // large text sizes it scales down instead.
                        Expanded(
                          child: slide(
                            -80,
                            _fitted(_title(p, ready ? best.data! : null)),
                          ),
                        ),
                        const SizedBox(height: _tileGap),
                        _rails(p, slide),
                        const SizedBox(height: _tileGap),
                        slide(120, _bottom()),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static const _topBarHeight = 56.0;
  static const _titleGap = 24.0;

  /// [title] at the top of its room, scaled down when it doesn't fit.
  Widget _fitted(Widget title) => LayoutBuilder(
    builder: (_, c) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topCenter,
      child: SizedBox(width: c.maxWidth, child: title),
    ),
  );

  Widget _topBar(Progress p, bool ready) => SizedBox(
    height: _topBarHeight,
    child: Row(
      children: [
        AnimatedOpacity(
          opacity: ready ? 1 : 0,
          duration: Motion.small,
          child: CoinChip(key: _coinChip, coins: p.coins),
        ),
        const Spacer(),
        RoundIconButton(
          icon: Icons.settings_rounded,
          semanticLabel: 'Settings',
          onTap: () => showSettingsSheet(context, game),
        ),
      ],
    ),
  );

  /// Under 700 pt tall at more than 1.3× text, the wordmark gives its room
  /// to the chips and the building button.
  bool get _showsWordmark =>
      MediaQuery.sizeOf(context).height >= 700 ||
      MediaQuery.textScalerOf(context).scale(1) <= 1.3;

  Widget _title(Progress p, int? best) {
    return Column(
      children: [
        if (_showsWordmark) ...[
          Semantics(
            header: true,
            label: 'Parkour Rush',
            excludeSemantics: true,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: OutlinedText('PARKOUR RUSH', size: 48, stroke: 8),
            ),
          ),
          const SizedBox(height: 12),
        ],
        AnimatedOpacity(
          opacity: best == null ? 0 : 1,
          duration: Motion.small,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if ((best ?? 0) > 0)
                Semantics(
                  label: 'Best, $best meters',
                  excludeSemantics: true,
                  child: StatChip(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.flag_rounded,
                          color: Palette.uiGold,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text('BEST ${best}m'),
                      ],
                    ),
                  ),
                ),
              Semantics(
                label:
                    'Rank ${p.rank} Climber${p.supporter ? ', Supporter' : ''}',
                excludeSemantics: true,
                child: StatChip(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RankBadge(rank: p.rank),
                      const SizedBox(width: 6),
                      Flexible(child: Text('Rank ${p.rank} Climber')),
                      if (p.supporter) ...[
                        const SizedBox(width: 6),
                        const SupporterStar(),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (best != null) ...[
          const SizedBox(height: 8),
          _BuildingButton(progress: p, onTap: _openMap),
        ],
      ],
    );
  }

  /// The square tiles on two rails beside the climber: WEEKLY over SHOP
  /// on the left, MISSIONS over SCORES on the right. They leave sideways.
  Widget _rails(
    Progress p,
    Widget Function(double dy, Widget child, {double dx}) slide,
  ) {
    final done = p.missions.where((m) => m.isDone).length;
    final rankUp = p.rankUpReady;
    final shopDot = p.shopHasNews;
    final trophyDot = p.newTrophies.isNotEmpty;
    Widget rail(Widget top, Widget bottom) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        top,
        const SizedBox(height: _tileGap),
        bottom,
      ],
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        slide(
          0,
          dx: -80,
          rail(
            WeeklyTile(
              game: game,
              onTap: _openWeekly,
              sizedLike: _missionsLabel,
            ),
            SquareIconButton(
              icon: Icons.storefront_rounded,
              label: 'SHOP',
              sizedLike: _missionsLabel,
              semanticLabel: shopDot ? 'Shop, something new to buy' : 'Shop',
              dot: shopDot,
              onTap: _openShop,
            ),
          ),
        ),
        const Spacer(),
        slide(
          0,
          dx: 80,
          rail(
            SquareIconButton(
              icon: Icons.checklist_rounded,
              label: _missionsLabel,
              sizedLike: _missionsLabel,
              color: Palette.uiGold,
              semanticLabel: rankUp
                  ? 'Missions, rank up ready'
                  : 'Missions, $done of 3 done',
              dot: rankUp,
              footer: GoalPips(done: [for (final m in p.missions) m.isDone]),
              onTap: () => showMissionsPanel(
                context,
                progress: game.progress,
                chip: _coinChip,
              ),
            ),
            SquareIconButton(
              icon: Icons.emoji_events_rounded,
              label: 'SCORES',
              sizedLike: _missionsLabel,
              semanticLabel: trophyDot ? 'Scores, new trophy' : 'Scores',
              dot: trophyDot,
              onTap: () => showLeaderboard(context, game),
            ),
          ),
        ),
      ],
    );
  }

  /// The skills row, then CLIMB!: the loop's two taps, in the thumb's
  /// reach.
  Widget _bottom() => Column(
    children: [
      KeyedSubtree(
        key: _row,
        child: SkillsRow(
          key: _skills,
          game: game,
          chip: _coinChip,
          rollFrom: _rollFrom,
          enabled: game.progress.isLoaded,
          breathing: _coach == _MenuCoach.shown ? Skill.stamina : null,
        ),
      ),
      const SizedBox(height: _tileGap),
      SizedBox(
        width: double.infinity,
        child: ChunkyButton(
          label: 'CLIMB!',
          semanticLabel: 'Climb, start climbing',
          icon: Icons.play_arrow_rounded,
          big: true,
          sound: PressSound.primary,
          enabled: game.progress.isLoaded,
          onPressed: () => game.startRun(),
        ),
      ),
    ],
  );

  /// The menu's content, with the coach mark's bubble over the street
  /// above Stamina: its tail's tip 2 into the tile's top border, its left
  /// edge at the margin. Any tap anywhere sends it away.
  Widget _withCoach(Widget content) {
    final active = _coach == _MenuCoach.shown || _coach == _MenuCoach.fading;
    final reduce = reduceMotionOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _dismissCoach(),
      child: LayoutBuilder(
        builder: (context, c) {
          final tile = (c.maxWidth - 3 * SkillsRow.gap) / 4;
          return Stack(
            key: _content,
            clipBehavior: Clip.none,
            children: [
              content,
              if (active)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: c.maxHeight - _rowTop - 2,
                  child: AnimatedOpacity(
                    opacity: _coach == _MenuCoach.shown ? 1 : 0,
                    duration: Motion.small,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: reduce
                          ? Motion.small
                          : const Duration(milliseconds: 400),
                      curve: reduce ? Curves.linear : Curves.elasticOut,
                      builder: (_, k, child) => reduce
                          ? Opacity(opacity: k, child: child)
                          : Transform.scale(
                              scale: 0.6 + 0.4 * k,
                              // From the tail's tip, over Stamina.
                              alignment: Alignment(tile / c.maxWidth - 1, 1),
                              child: Opacity(
                                opacity: k.clamp(0.0, 1.0),
                                child: child,
                              ),
                            ),
                      child: CoachBubble(
                        text: coachMarkText,
                        pointAt: tile / 2,
                        tailUp: false,
                        onTap: _dismissCoach,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The coach mark on the menu: not due, on screen, fading, gone.
enum _MenuCoach { none, shown, fading, gone }

/// The current building and its progress, with the MAP tag: the city
/// map's entry. Presses like a [ChunkyButton].
class _BuildingButton extends StatelessWidget {
  const _BuildingButton({required this.progress, required this.onTap});

  final Progress progress;
  final VoidCallback onTap;

  /// "Apartment Block · best 62%" (under "Stage 2"), and how the screen
  /// reader says the whole line.
  static ({String text, String spoken}) lineOf(Progress p) {
    final b = p.building;
    final best = p.bestOn(p.buildingIndex);
    final stage = 'Stage ${p.stage}';
    if (best > 0) {
      return (
        text: '${b.name} · best ${b.percentOf(best)}%',
        spoken: '$stage, ${b.name}, best ${b.percentOf(best)} percent',
      );
    }
    return (
      text: '${b.name} · roof at ${b.roofMeters}m',
      spoken: '$stage, ${b.name}, roof at ${b.roofMeters} meters',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final line = lineOf(p);
    final dot = p.mapClearPending || p.mapWelcomePending;
    final map =
        'City map, ${stageSpoken(p.stage)}, ${p.buildingsCleared} of '
        '${p.stageDef.length} buildings cleared';
    final cream = bodyTextStyle.copyWith(color: Palette.uiCream);
    return Semantics(
      button: true,
      label: '${line.spoken}. $map${dot ? ', something new' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        builder: (_, down) => AnimatedContainer(
          duration: Motion.press,
          transform: Matrix4.translationValues(0, down ? 2 : 0, 0),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Palette.uiInk.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Stage ${p.stage}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: cream.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Palette.uiCream.withValues(alpha: 0.7),
                      ),
                    ),
                    Text(
                      line.text,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: cream,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _MapTag(dot: dot),
            ],
          ),
        ),
      ),
    );
  }
}

/// The small chunky "MAP" tag at the building button's right end, with
/// a dot while a clear waits to be shown.
class _MapTag extends StatelessWidget {
  const _MapTag({required this.dot});

  final bool dot;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Palette.uiCream,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Palette.uiInk, width: 2),
          boxShadow: const [
            BoxShadow(color: Palette.uiInk, offset: Offset(0, 2)),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_rounded, size: 16, color: Palette.uiInk),
            SizedBox(width: 4),
            Text(
              'MAP',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: Palette.uiInk,
              ),
            ),
          ],
        ),
      ),
      if (dot) const Positioned(top: -6, right: -6, child: NotificationDot()),
    ],
  );
}
