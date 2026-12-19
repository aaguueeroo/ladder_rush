import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../game/shop.dart';
import '../services/ad_service.dart';
import 'daily_reward_popup.dart';
import 'design.dart';
import 'format.dart';
import 'leaderboard_sheet.dart';
import 'missions_panel.dart';
import 'settings_sheet.dart';
import 'shop_screen.dart';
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

  ParkourRushGame get game => widget.game;

  /// 1 when shown; the start and return transitions run it.
  late final _shown = AnimationController(vsync: this, duration: _transition);
  final _coinChip = GlobalKey<CoinChipState>();

  /// Read once each time the menu opens, not on every rebuild.
  late final Future<int> _best = game.scores.bestScore();
  Timer? _dailyTimer;

  @override
  void initState() {
    super.initState();
    game.status.addListener(_onStatus);
    game.pack?.celebrationDue.addListener(_celebrate);
    game.trophiesOpen.addListener(_onTrophies);
    _shown.forward().whenComplete(_settled);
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

  /// The square buttons' gap: four 72 tiles fit an iPhone SE's 327.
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

  @override
  void dispose() {
    game.status.removeListener(_onStatus);
    game.pack?.celebrationDue.removeListener(_celebrate);
    game.trophiesOpen.removeListener(_onTrophies);
    _dailyTimer?.cancel();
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
    // Once after the update, before the daily reward: what past progress
    // already earned.
    if (!p.trophiesBackfilled) {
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
    _dailyTimer = Timer(_dailyDelay, () {
      final route = ModalRoute.of(context);
      if (!mounted ||
          game.status.value != GameStatus.menu ||
          !(route?.isCurrent ?? true) ||
          !game.progress.value.tutorialDone ||
          game.progress.dailyOffer == null) {
        return;
      }
      showDailyReward(context, game: game, chip: _coinChip);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final curve = CurvedAnimation(parent: _shown, curve: Curves.easeIn);
    Widget slide(double dy, Widget child) => AnimatedBuilder(
      animation: curve,
      child: child,
      builder: (_, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: Offset(0, reduce ? 0 : dy * (1 - curve.value)),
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
                  child: Column(
                    children: [
                      slide(0, _topBar(p, ready)),
                      const SizedBox(height: _titleGap),
                      slide(
                        -80,
                        _fitAboveClimber(_title(p, ready ? best.data! : null)),
                      ),
                      const Spacer(),
                      slide(120, _bottom(p)),
                      const SizedBox(height: 24),
                    ],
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

  /// Keeps the title, chips and next-zone pill above the climber's head:
  /// at large text sizes they scale down instead of covering it.
  Widget _fitAboveClimber(Widget title) {
    final headY = (game.playerScreenY - kPlayerHeight) * game.baseZoom;
    final room =
        headY -
        // The screen's own inset: the State's context is above the
        // SafeArea, which removes it below.
        MediaQuery.paddingOf(context).top -
        _topBarHeight -
        _titleGap -
        12;
    return LayoutBuilder(
      builder: (_, c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.max(room, 0)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(width: c.maxWidth, child: title),
        ),
      ),
    );
  }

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

  Widget _title(Progress p, int? best) {
    final next = best == null ? null : _nextZone(best);
    return Column(
      children: [
        Semantics(
          header: true,
          label: 'Parkour Rush',
          excludeSemantics: true,
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedText('PARKOUR\nRUSH', size: 64, stroke: 10),
          ),
        ),
        const SizedBox(height: 12),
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
        if (next != null) ...[
          const SizedBox(height: 8),
          Semantics(
            label: next.spoken,
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Palette.uiInk.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                next.text,
                textAlign: TextAlign.center,
                style: bodyTextStyle.copyWith(color: Palette.uiCream),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// The next zone above [best], or null when every zone is reached.
  static ({String text, String spoken})? _nextZone(int best) {
    final i = zoneIndexFor(best.toDouble()) + 1;
    if (i >= kZones.length) return null;
    final z = kZones[i];
    if (best == 0) {
      return (
        text: 'Next zone: ${z.name} at ${z.startMeters}m',
        spoken:
            'Next zone, ${sentenceCase(z.name)}, at ${z.startMeters} meters',
      );
    }
    final gap = z.startMeters - best;
    return (
      text: 'Next zone: ${z.name}, ${gap}m above your best',
      spoken: 'Next zone, ${sentenceCase(z.name)}, $gap meters above your best',
    );
  }

  Widget _bottom(Progress p) {
    final done = p.missions.where((m) => m.isDone).length;
    final rankUp = p.rankUpReady;
    final shopDot = p.shopHasNews;
    final trophyDot = p.newTrophies.isNotEmpty;
    return Column(
      children: [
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
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            WeeklyTile(
              game: game,
              onTap: _openWeekly,
              sizedLike: _missionsLabel,
            ),
            const SizedBox(width: _tileGap),
            SquareIconButton(
              icon: Icons.storefront_rounded,
              label: 'SHOP',
              sizedLike: _missionsLabel,
              semanticLabel: shopDot ? 'Shop, something new to buy' : 'Shop',
              dot: shopDot,
              onTap: _openShop,
            ),
            const SizedBox(width: _tileGap),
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
            const SizedBox(width: _tileGap),
            SquareIconButton(
              icon: Icons.emoji_events_rounded,
              label: 'SCORES',
              sizedLike: _missionsLabel,
              semanticLabel: trophyDot ? 'Scores, new trophy' : 'Scores',
              dot: trophyDot,
              onTap: () => showLeaderboard(context, game),
            ),
          ],
        ),
      ],
    );
  }
}
