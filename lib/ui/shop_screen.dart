import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../game/shop.dart';
import '../game/skills.dart';
import '../services/ads_config.dart';
import '../services/feedback.dart';
import '../services/purchase_service.dart';
import 'climber_preview.dart';
import 'design.dart';
import 'format.dart';
import 'skill_copy.dart';
import 'skills_row.dart';
import 'supporter_pack_dialog.dart';
import 'widgets.dart';

/// The shop: skills (this building), gear (for good) and climbers, bought
/// with coins. Opening it clears
/// the menu's SHOP dot.
/// [showcase] opens it on the Climbers tab without the pinned button, so
/// every card shows whole (store screenshots).
Future<void> showShop(
  BuildContext context,
  ParkourRushGame game, {
  bool showcase = false,
}) {
  game.progress.markUnlocksSeen();
  return Navigator.of(context).push(
    FullScreenRoute(
      builder: (_) => _ShopScreen(game: game, showcase: showcase),
      feedback: game.feedback,
    ),
  );
}

/// A tap on something too expensive: a soft boop, never a buzzer.
void _cantAfford(ParkourRushGame game) => game.feedback.play(Sfx.cantAfford);

enum _Tab { skills, gear, climbers }

class _ShopScreen extends StatefulWidget {
  const _ShopScreen({required this.game, required this.showcase});

  final ParkourRushGame game;
  final bool showcase;

  @override
  State<_ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<_ShopScreen> {
  final _chip = GlobalKey<CoinChipState>();
  late var _tab = widget.showcase ? _Tab.climbers : _Tab.skills;

  ParkourRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    game.pack?.celebrationDue.addListener(_celebrate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate());
  }

  @override
  void dispose() {
    game.pack?.celebrationDue.removeListener(_celebrate);
    super.dispose();
  }

  void _celebrate() {
    if (mounted) showDueCelebration(context, game);
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: SafeArea(
      bottom: false,
      child: ValueListenableBuilder(
        valueListenable: game.progress,
        builder: (context, p, _) => Column(
          children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      sound: PressSound.back,
                      semanticLabel: 'Back',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: OutlinedText('SHOP', size: 32),
                      ),
                    ),
                    CoinChip(key: _chip, coins: p.coins),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SegmentedTabs(
                background: Palette.uiCream,
                selected: _tab,
                onChanged: (t) => setState(() => _tab = t),
                tabs: const [
                  SegmentedTab(
                    value: _Tab.skills,
                    icon: Icons.fitness_center_rounded,
                    label: 'SKILLS',
                    spoken: 'Skills',
                  ),
                  SegmentedTab(
                    value: _Tab.gear,
                    icon: Icons.bolt_rounded,
                    label: 'GEAR',
                    spoken: 'Gear',
                  ),
                  SegmentedTab(
                    value: _Tab.climbers,
                    icon: Icons.person_rounded,
                    label: 'CLIMBERS',
                    spoken: 'Climbers',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.small,
                child: switch (_tab) {
                  _Tab.skills => _SkillsTab(
                    key: const ValueKey(_Tab.skills),
                    game: game,
                    progress: p,
                  ),
                  _Tab.gear => _UpgradesTab(
                    key: const ValueKey(_Tab.gear),
                    game: game,
                    progress: p,
                  ),
                  _Tab.climbers => _ClimbersTab(
                    key: const ValueKey(_Tab.climbers),
                    game: game,
                    progress: p,
                    chip: _chip,
                    showcase: widget.showcase,
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

EdgeInsets _listPadding(BuildContext context) =>
    EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.paddingOf(context).bottom + 24);

/// The line on top of a tab that tells skills and gear apart.
class _TabLine extends StatelessWidget {
  const _TabLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 2,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: Palette.uiCream.withValues(alpha: 0.8),
      ),
    ),
  );
}

// -------------------------------------------------------------- skills

class _SkillsTab extends StatelessWidget {
  const _SkillsTab({super.key, required this.game, required this.progress});

  final ParkourRushGame game;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final anyShort = Skill.values.any((s) {
      final price = progress.skillPriceOf(s);
      return price != null && price > progress.coins;
    });
    return ListView(
      padding: _listPadding(context),
      children: [
        _TabLine(
          'For the ${progress.building.name}. They start again on the next '
          'one.',
        ),
        for (final (i, s) in Skill.values.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          _SkillCard(
            game: game,
            skill: s,
            progress: progress,
            reserveCaption: anyShort,
          ),
        ],
      ],
    );
  }
}

/// A skill as a shop card: what the next level gives, its level bar and
/// the buy button.
class _SkillCard extends StatefulWidget {
  const _SkillCard({
    required this.game,
    required this.skill,
    required this.progress,
    required this.reserveCaption,
  });

  final ParkourRushGame game;
  final Skill skill;
  final Progress progress;
  final bool reserveCaption;

  @override
  State<_SkillCard> createState() => _SkillCardState();
}

class _SkillCardState extends State<_SkillCard> {
  bool _flashing = false;

  void _buy() {
    if (!buySkillLevel(context, widget.game, widget.skill)) return;
    setState(() => _flashing = true);
    Future.delayed(_UpgradeCardState._flash, () {
      if (mounted) setState(() => _flashing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.skill;
    final p = widget.progress;
    final info = SkillInfo.of(s);
    final level = p.skills[s];
    final price = p.skillPriceOf(s);
    final short = price == null ? 0 : price - p.coins;
    final affordable = price != null && short <= 0;
    final icon = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: info.tint,
        shape: BoxShape.circle,
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: Center(child: SkillIcon(s, size: 28)),
    );
    final details = Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            info.name,
            style: rowTextStyle.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            info.description,
            maxLines: 2,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          ProgressBar(
            value: level / kMaxSkillLevel,
            compact: true,
            height: 8,
            count: '$level/$kMaxSkillLevel',
          ),
          const SizedBox(height: 6),
          Text(skillStepLine(s, level), maxLines: 2, style: bodyTextStyle),
          if (widget.reserveCaption)
            Visibility.maintain(
              visible: price != null && !affordable,
              child: Text(
                needMore(short),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Palette.uiInk.withValues(alpha: 0.6),
                ),
              ),
            ),
        ],
      ),
    );
    final Widget action = price == null
        ? const _MaxChip()
        : ChunkyButton(
            label: '',
            coins: price,
            color: Palette.uiGold,
            textColor: Palette.uiInk,
            enabled: affordable,
            onPressed: _buy,
            onDisabledTap: () => _cantAfford(widget.game),
          );
    return Semantics(
      button: price != null,
      enabled: affordable,
      label: skillSemantics(s, level, price, p.coins),
      excludeSemantics: true,
      onTap: affordable ? _buy : null,
      child: AnimatedContainer(
        duration: Motion.small,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Palette.uiCream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _flashing ? Palette.uiGold : Palette.uiInk,
            width: 3,
          ),
        ),
        child: _large(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [icon, const SizedBox(width: 12), details]),
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerRight, child: action),
                ],
              )
            : Row(
                children: [
                  icon,
                  const SizedBox(width: 12),
                  details,
                  const SizedBox(width: 12),
                  SizedBox(width: _actionWidth, child: action),
                ],
              ),
      ),
    );
  }
}

// ------------------------------------------------------------ upgrades

/// What an upgrade track shows: its name, icon tile and values.
class _TrackInfo {
  const _TrackInfo(this.name, this.icon, this.tint);

  final String name;

  /// An ink icon, or null for the magnet, drawn as in the game.
  final IconData? icon;
  final Color tint;

  static _TrackInfo of(UpgradeTrack t) => switch (t) {
    UpgradeTrack.magnet => _TrackInfo(
      'Magnet time',
      null,
      Palette.magnetRed.withValues(alpha: 0.25),
    ),
    UpgradeTrack.rocketTime => _TrackInfo(
      'Rocket time',
      Icons.rocket_launch_rounded,
      Palette.flame.withValues(alpha: 0.25),
    ),
    UpgradeTrack.rocketFuel => _TrackInfo(
      'Rocket fuel',
      Icons.local_gas_station_rounded,
      Palette.uiGold.withValues(alpha: 0.35),
    ),
    UpgradeTrack.lucky => _TrackInfo(
      'Lucky finds',
      Icons.auto_awesome_rounded,
      Palette.success.withValues(alpha: 0.25),
    ),
  };

  /// The value at [level], on screen and for the screen reader.
  static ({String text, String spoken}) value(UpgradeTrack t, int level) {
    String secs(double s) =>
        s == s.roundToDouble() ? '${s.round()}' : s.toStringAsFixed(1);
    return switch (t) {
      UpgradeTrack.magnet => (
        text: '${secs(kMagnetTimes[level])} s',
        spoken: '${secs(kMagnetTimes[level])} seconds',
      ),
      UpgradeTrack.rocketTime => (
        text: '${secs(kBoostTimes[level])} s',
        spoken: '${secs(kBoostTimes[level])} seconds',
      ),
      UpgradeTrack.rocketFuel => (
        text: '${kCoinsForBoost[level]} coins',
        spoken: '${kCoinsForBoost[level]} coins to charge',
      ),
      UpgradeTrack.lucky => (
        text: '${(kPowerUpChances[level] * 100).round()}%',
        spoken:
            '${(kPowerUpChances[level] * 100).round()} percent chance of '
            'power-ups',
      ),
    };
  }

  /// "10 s → 12 s", "25 → 23 coins", "25% → 28%".
  static String step(UpgradeTrack t, int level) {
    final now = value(t, level).text;
    final next = value(t, level + 1).text;
    return switch (t) {
      UpgradeTrack.rocketFuel =>
        '${kCoinsForBoost[level]} → ${kCoinsForBoost[level + 1]} coins',
      _ => '$now → $next',
    };
  }
}

class _UpgradesTab extends StatelessWidget {
  const _UpgradesTab({super.key, required this.game, required this.progress});

  final ParkourRushGame game;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    // The "Need N more" line is kept on every card only while one of them
    // shows it, so the cards stay equal without an empty line on each.
    final anyShort = UpgradeTrack.values.any((t) {
      final price = upgradeCost(progress.upgradeLevel(t));
      return price != null && price > progress.coins;
    });
    return ListView(
      padding: _listPadding(context),
      children: [
        const _TabLine('Yours for good, on every building.'),
        for (final (i, t) in UpgradeTrack.values.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          _UpgradeCard(
            game: game,
            track: t,
            progress: progress,
            reserveCaption: anyShort,
          ),
        ],
      ],
    );
  }
}

class _UpgradeCard extends StatefulWidget {
  const _UpgradeCard({
    required this.game,
    required this.track,
    required this.progress,
    required this.reserveCaption,
  });

  final ParkourRushGame game;
  final UpgradeTrack track;
  final Progress progress;

  /// Keeps the "Need N more" line's room even when this card hides it.
  final bool reserveCaption;

  @override
  State<_UpgradeCard> createState() => _UpgradeCardState();
}

class _UpgradeCardState extends State<_UpgradeCard> {
  static const _flash = Duration(milliseconds: 300);

  bool _flashing = false;

  void _buy() {
    final g = widget.game;
    if (!g.progress.buyUpgrade(widget.track)) return;
    g.feedback
      ..play(Sfx.buy)
      ..haptic(HapticLevel.medium);
    final level = g.progress.value.upgradeLevel(widget.track);
    SemanticsService.sendAnnouncement(
      View.of(context),
      '${_TrackInfo.of(widget.track).name}, level $level',
      Directionality.of(context),
    );
    setState(() => _flashing = true);
    Future.delayed(_flash, () {
      if (mounted) setState(() => _flashing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.track;
    final info = _TrackInfo.of(t);
    final level = widget.progress.upgradeLevel(t);
    final price = upgradeCost(level);
    final short = price == null ? 0 : price - widget.progress.coins;
    final affordable = price != null && short <= 0;
    final String spoken;
    final String line;
    if (price == null) {
      final v = _TrackInfo.value(t, level);
      line = v.text;
      spoken =
          '${info.name}, level $level of $kMaxUpgradeLevel, ${v.spoken}, '
          'maxed out';
    } else {
      line = _TrackInfo.step(t, level);
      spoken =
          '${info.name}, level $level of $kMaxUpgradeLevel, next '
          '${_TrackInfo.value(t, level + 1).spoken}, buy for '
          '${formatCount(price)} coins'
          '${affordable ? '' : ', dimmed, need ${formatCount(short)} more'}';
    }
    final icon = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Color.alphaBlend(info.tint, Palette.uiCream),
        shape: BoxShape.circle,
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: info.icon == null
          ? const Center(child: MagnetIcon(size: 28))
          : Icon(info.icon, size: 28, color: Palette.uiInk),
    );
    final details = Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            info.name,
            style: rowTextStyle.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          _LevelDots(level: level),
          const SizedBox(height: 6),
          Text(
            line,
            style: bodyTextStyle.copyWith(
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
          if (widget.reserveCaption)
            Visibility.maintain(
              visible: price != null && !affordable,
              child: Text(
                'Need ${formatCount(short)} more',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Palette.uiInk.withValues(alpha: 0.6),
                ),
              ),
            ),
        ],
      ),
    );
    final Widget action = price == null
        ? const _MaxChip()
        : ChunkyButton(
            label: '',
            coins: price,
            color: Palette.uiGold,
            textColor: Palette.uiInk,
            enabled: affordable,
            onPressed: _buy,
            onDisabledTap: () => _cantAfford(widget.game),
          );
    return Semantics(
      button: price != null,
      enabled: affordable,
      label: spoken,
      excludeSemantics: true,
      onTap: affordable ? _buy : null,
      child: AnimatedContainer(
        duration: Motion.small,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Palette.uiCream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _flashing ? Palette.uiGold : Palette.uiInk,
            width: 3,
          ),
        ),
        child: _large(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [icon, const SizedBox(width: 12), details]),
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerRight, child: action),
                ],
              )
            : Row(
                children: [
                  icon,
                  const SizedBox(width: 12),
                  details,
                  const SizedBox(width: 12),
                  // One width for every price and MAX, so cards line up.
                  SizedBox(width: _actionWidth, child: action),
                ],
              ),
      ),
    );
  }
}

/// The buy button's width beside an upgrade's text; a longer price scales
/// down inside it (ChunkyButton fits its label).
const _actionWidth = 120.0;

/// Past this text size a card puts its button under the text.
bool _large(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

class _LevelDots extends StatelessWidget {
  const _LevelDots({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    return Row(
      children: [
        for (var i = 0; i < kMaxUpgradeLevel; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          // The newest owned dot pops when it is bought.
          TweenAnimationBuilder<double>(
            key: ValueKey((i, i < level)),
            tween: Tween(begin: i < level && !reduce ? 1.4 : 1, end: 1),
            duration: const Duration(milliseconds: 400),
            curve: Curves.elasticOut,
            builder: (_, s, child) => Transform.scale(scale: s, child: child),
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: i < level ? Palette.uiGold : Palette.creamDeep,
                shape: BoxShape.circle,
                border: Border.all(color: Palette.uiInk, width: 2),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MaxChip extends StatelessWidget {
  const _MaxChip();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: Palette.success,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: const Text(
      'MAX',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w900,
        color: Palette.uiInk,
      ),
    ),
  );
}

// ------------------------------------------------------------ climbers

class _ClimbersTab extends StatefulWidget {
  const _ClimbersTab({
    super.key,
    required this.game,
    required this.progress,
    required this.chip,
    this.showcase = false,
  });

  final ParkourRushGame game;
  final Progress progress;
  final GlobalKey<CoinChipState> chip;

  /// Store screenshots: no pinned button, so every card shows whole.
  final bool showcase;

  @override
  State<_ClimbersTab> createState() => _ClimbersTabState();
}

class _ClimbersTabState extends State<_ClimbersTab> {
  /// The climber in use is focused when the shop opens.
  late String _focused = widget.progress.selectedClimber;
  final _cards = {for (final c in kClimbers) c.id: GlobalKey()};

  /// Showcase only: the height of everything else on screen (header, tabs,
  /// name, both rows of cards), so the preview takes what is left and the
  /// climber scales down to stay whole.
  static const _showcaseRest = 780.0;

  /// Showcase only: scrolled to the end, so the last row shows on short
  /// screens too.
  late final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (!widget.showcase) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// The pinned button's area above the bottom inset, kept free at the end
  /// of the list.
  static const _pinnedArea = 16.0 + 80;

  /// Bumped to make the preview climber jump.
  final _jumps = ValueNotifier(0);
  String? _burst;

  @override
  void dispose() {
    _scroll.dispose();
    _jumps.dispose();
    super.dispose();
  }

  Progress get p => widget.progress;
  Climber get focused => climberById(_focused);

  void _announceInUse(Climber c) => SemanticsService.sendAnnouncement(
    View.of(context),
    '${c.name} in use',
    Directionality.of(context),
  );

  void _buy() {
    final c = focused;
    final to = rectOf(_cards[c.id]!);
    if (!widget.game.progress.buyClimber(c.id)) return;
    CoinFly.fromChip(context, chip: widget.chip, to: to, amount: c.price);
    widget.game.feedback
      ..play(Sfx.buy)
      ..haptic(HapticLevel.medium);
    setState(() => _burst = c.id);
    _jumps.value++;
    _announceInUse(c);
  }

  /// The pack's dialog; once bought, the Gold Climber is focused and in
  /// use.
  Future<void> _getPack() async {
    if (!await showSupporterPack(context, widget.game) || !mounted) return;
    setState(() => _focused = kGoldClimberId);
    _jumps.value++;
  }

  void _select() {
    final c = focused;
    if (!widget.game.progress.selectClimber(c.id)) return;
    _jumps.value++;
    _announceInUse(c);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final c = focused;
    // The showcase keeps the preview small, so the cards fit below it.
    final previewHeight = widget.showcase
        ? (size.height - _showcaseRest).clamp(80.0, 260.0)
        : (size.height * 0.26).clamp(150.0, 260.0);
    final freeAtZone = c.freeAtZone;
    final pack = widget.game.pack;
    final showPack = pack != null && !p.supporter;
    final note = !p.owns(c.id) && c.supporterOnly
        ? 'Only in the Supporter Pack'
        : freeAtZone != null && !p.owns(c.id)
        ? 'Or reach ${kZones[freeAtZone].name} in a Weekly Climb'
        : null;
    return Stack(
      children: [
        ListView(
          controller: _scroll,
          // Room for the pinned button.
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            bottom + (widget.showcase ? 16 : _pinnedArea),
          ),
          children: [
            if (showPack) ...[
              ValueListenableBuilder(
                valueListenable: pack.listing,
                builder: (_, l, _) =>
                    _SupporterCard(listing: l, onTap: _getPack),
              ),
              const SizedBox(height: 16),
            ],
            SizedBox(
              height: previewHeight,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: ClimberPreview(
                  key: ValueKey(c.id),
                  look: c.look,
                  jumps: _jumps,
                  sparkles: c.supporterOnly && !p.owns(c.id),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: OutlinedText(c.name, size: 26, color: Palette.uiCream),
            ),
            const SizedBox(height: 4),
            Text(
              c.flavour,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Palette.uiCream,
                shadows: [Shadow(color: Palette.uiInk, blurRadius: 3)],
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.uiInk.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Palette.uiCream,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.8,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              clipBehavior: Clip.none,
              children: [
                for (final climber in kClimbers)
                  _ClimberCard(
                    key: _cards[climber.id],
                    climber: climber,
                    progress: p,
                    focused: climber.id == _focused,
                    burst: climber.id == _burst,
                    onTap: () => setState(() => _focused = climber.id),
                  ),
              ],
            ),
          ],
        ),
        if (!widget.showcase)
          Positioned(
            left: 24,
            right: 24,
            bottom: bottom + 16,
            child: _action(c),
          ),
      ],
    );
  }

  Widget _action(Climber c) {
    if (c.supporterOnly && !p.owns(c.id)) {
      return ChunkyButton(
        label: 'GET THE PACK',
        semanticLabel: 'Get the Supporter Pack',
        icon: Icons.star_rounded,
        color: Palette.uiGold,
        textColor: Palette.uiInk,
        onPressed: _getPack,
      );
    }
    if (p.owns(c.id)) {
      final inUse = p.selectedClimber == c.id;
      return ChunkyButton(
        label: inUse ? 'IN USE' : 'SELECT',
        semanticLabel: inUse ? 'In use' : 'Select ${c.name}',
        enabled: !inUse,
        onPressed: _select,
      );
    }
    final short = c.price - p.coins;
    if (short > 0) {
      return ChunkyButton(
        label: 'NEED ${formatCount(short)} MORE',
        semanticLabel: 'Need ${formatCount(short)} more coins',
        enabled: false,
        onPressed: null,
        onDisabledTap: () => _cantAfford(widget.game),
      );
    }
    return ChunkyButton(
      label: 'BUY',
      coins: c.price,
      semanticLabel: 'Buy ${c.name} for ${formatCount(c.price)} coins',
      color: Palette.uiGold,
      textColor: Palette.uiInk,
      onPressed: _buy,
    );
  }
}

const _nameStyle = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w900,
  color: Palette.uiInk,
);

/// One size for every climber's name: the one at which the longest fits,
/// so no name looks smaller than the others.
double _nameScale(BuildContext context, BoxConstraints box) {
  var widest = 0.0;
  for (final c in kClimbers) {
    final painter = TextPainter(
      text: TextSpan(text: c.name, style: _nameStyle),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    widest = math.max(widest, painter.width);
    painter.dispose();
  }
  // A hair of room, so rounding never pushes the longest over.
  final room = box.maxWidth - 1;
  return widest <= room ? 1 : room / widest;
}

class _ClimberCard extends StatelessWidget {
  const _ClimberCard({
    super.key,
    required this.climber,
    required this.progress,
    required this.focused,
    required this.burst,
    required this.onTap,
  });

  final Climber climber;
  final Progress progress;
  final bool focused;
  final bool burst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = climber;
    final owned = progress.owns(c.id);
    final inUse = progress.selectedClimber == c.id;
    final affordable = c.price <= progress.coins;
    final String spoken;
    if (inUse) {
      spoken = '${c.name}, in use';
    } else if (owned) {
      spoken = '${c.name}, owned';
    } else if (c.supporterOnly) {
      spoken = '${c.name}, in the Supporter Pack';
    } else if (c.freeAtZone != null) {
      spoken =
          '${c.name}, ${formatCount(c.price)} coins or reach '
          '${sentenceCase(kZones[c.freeAtZone!].name)} in a Weekly Climb, '
          'locked';
    } else {
      spoken = '${c.name}, ${formatCount(c.price)} coins, locked';
    }
    final status = c.supporterOnly && !owned
        ? const _SupporterPill()
        : owned
        ? Text(
            inUse ? 'In use' : 'Owned',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.6),
            ),
          )
        : _PriceChip(price: c.price, affordable: affordable);
    // The Gold Climber is a showcase, never a silhouette.
    final thumb = ClimberThumb(
      look: c.look,
      silhouette: !owned && !affordable && !c.supporterOnly,
    );
    final card = AnimatedContainer(
      duration: Motion.small,
      transform: Matrix4.translationValues(0, focused ? -4 : 0, 0),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Palette.uiCream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: inUse ? Palette.uiGold : Palette.uiInk,
          width: inUse ? 4 : 3,
        ),
        boxShadow: focused
            ? const [BoxShadow(color: Palette.uiInk, offset: Offset(0, 4))]
            : const [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: FittedBox(child: thumb)),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, box) => Text(
              c.name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: _nameStyle.copyWith(
                fontSize: _nameStyle.fontSize! * _nameScale(context, box),
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: status),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: focused,
      label: spoken,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: burst ? _UnlockBurst(child: card) : card),
            Positioned(
              top: -6,
              right: -6,
              child: AnimatedOpacity(
                opacity: inUse ? 1 : 0,
                duration: Motion.small,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Palette.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: Palette.uiInk, width: 2),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: Palette.uiInk,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Gold Climber's card status: "(star) Supporter" in gold.
class _SupporterPill extends StatelessWidget {
  const _SupporterPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: Palette.uiGold,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: 12, color: Palette.uiInk),
        SizedBox(width: 2),
        Text(
          'Supporter',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk,
          ),
        ),
      ],
    ),
  );
}

/// The pack card's first perk: "No videos" means nothing while videos are
/// off, so it says what supporters get instead.
const _packLead = AdsConfig.enabled ? 'No videos' : 'Free bonuses';

/// The Supporter Pack in one line at the top of the Climbers tab: the
/// whole card opens the pack's dialog.
class _SupporterCard extends StatelessWidget {
  const _SupporterCard({required this.listing, required this.onTap});

  final PackListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unavailable = listing.status == PackStatus.unavailable;
    final spoken = listing.pending
        ? 'Supporter Pack, purchase pending.'
        : unavailable
        ? 'Supporter Pack, store not available right now.'
        : 'Supporter Pack${listing.price == null ? '' : ', ${listing.price}'}. '
              '$_packLead, 2,000 coins and the Gold Climber. Opens details.';
    return Semantics(
      button: true,
      label: spoken,
      excludeSemantics: true,
      child: ChunkySurface(
        color: Palette.uiGold,
        onTap: onTap,
        child: Row(
          children: [
            ClimberThumb(
              look: goldLook,
              size: 56,
              background: Palette.uiCream,
              border: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'SUPPORTER PACK',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Palette.uiInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$_packLead · 2,000 coins · Gold Climber',
                    maxLines: 3,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Palette.uiInk.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (unavailable && !listing.pending)
                    Text(
                      'Store not available right now',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Palette.uiInk.withValues(alpha: 0.75),
                      ),
                    )
                  else
                    PackPriceChip(listing: listing),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Palette.uiInk,
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceChip extends StatelessWidget {
  const _PriceChip({required this.price, required this.affordable});

  final int price;
  final bool affordable;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: affordable ? Palette.uiGold : Palette.locked,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!affordable) ...[
          const Icon(Icons.lock_rounded, size: 12, color: Palette.uiInk),
          const SizedBox(width: 2),
        ],
        const CoinIcon(size: 14),
        const SizedBox(width: 4),
        Text(
          formatCount(price),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk,
          ),
        ),
      ],
    ),
  );
}

/// The unlock burst: 16 gold and cream pieces fly out while the card
/// bounces (1 → 1.12 → 1).
class _UnlockBurst extends StatelessWidget {
  const _UnlockBurst({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotionOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (_, t, child) => CustomPaint(
        foregroundPainter: _BurstPainter(t),
        child: Transform.scale(
          scale: 1 + 0.12 * math.sin(Curves.elasticOut.transform(t) * math.pi),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);

  final double t;
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 16; i++) {
      final a = i * 2 * math.pi / 16;
      final d = 20 + 60 * t;
      _paint.color = (i.isEven ? Palette.uiGold : Palette.uiCream).withValues(
        alpha: 1 - t,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: c + Offset(math.cos(a), math.sin(a)) * d,
          width: 6,
          height: 6,
        ),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
