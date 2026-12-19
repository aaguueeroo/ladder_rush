import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/components/climber_art.dart';
import '../game/config.dart';
import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../game/shop.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'widgets.dart';

/// The shop: upgrades and climbers bought with coins. Opening it clears
/// the menu's SHOP dot.
Future<void> showShop(BuildContext context, LadderRushGame game) {
  game.progress.markUnlocksSeen();
  return Navigator.of(context).push(_ShopRoute(game));
}

class _ShopRoute extends PageRoute<void> {
  _ShopRoute(this.game);

  final LadderRushGame game;

  @override
  bool get opaque => false;

  @override
  Color get barrierColor => Palette.scrim;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Motion.dialogIn;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildPage(context, animation, secondaryAnimation) =>
      _ShopScreen(game: game);

  @override
  Widget buildTransitions(context, animation, secondaryAnimation, child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    final fade = FadeTransition(opacity: curved, child: child);
    if (reduceMotionOf(context) ||
        animation.status == AnimationStatus.reverse) {
      return fade;
    }
    return AnimatedBuilder(
      animation: curved,
      child: fade,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 24 * (1 - curved.value)),
        child: child,
      ),
    );
  }
}

enum _Tab { upgrades, climbers }

class _ShopScreen extends StatefulWidget {
  const _ShopScreen({required this.game});

  final LadderRushGame game;

  @override
  State<_ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<_ShopScreen> {
  final _chip = GlobalKey<CoinChipState>();
  var _tab = _Tab.upgrades;

  LadderRushGame get game => widget.game;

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
                    value: _Tab.upgrades,
                    icon: Icons.bolt_rounded,
                    label: 'UPGRADES',
                    spoken: 'Upgrades',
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
                child: _tab == _Tab.upgrades
                    ? _UpgradesTab(
                        key: const ValueKey(_Tab.upgrades),
                        game: game,
                        progress: p,
                      )
                    : _ClimbersTab(
                        key: const ValueKey(_Tab.climbers),
                        game: game,
                        progress: p,
                        chip: _chip,
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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

  final LadderRushGame game;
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
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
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

  final LadderRushGame game;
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
  });

  final LadderRushGame game;
  final Progress progress;
  final GlobalKey<CoinChipState> chip;

  @override
  State<_ClimbersTab> createState() => _ClimbersTabState();
}

class _ClimbersTabState extends State<_ClimbersTab> {
  /// The climber in use is focused when the shop opens.
  late String _focused = widget.progress.selectedClimber;
  final _cards = {for (final c in kClimbers) c.id: GlobalKey()};

  /// Bumped to make the preview climber jump.
  final _jumps = ValueNotifier(0);
  String? _burst;

  @override
  void dispose() {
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
    CoinFly.fromChip(context, chip: widget.chip, to: to);
    widget.game.feedback
      ..play(Sfx.buy)
      ..haptic(HapticLevel.medium);
    setState(() => _burst = c.id);
    _jumps.value++;
    _announceInUse(c);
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
    final previewHeight = (size.height * 0.26).clamp(150.0, 260.0);
    final freeAtZone = c.freeAtZone;
    return Stack(
      children: [
        ListView(
          // Room for the pinned button (and Part 2's "Get coins" under it).
          padding: EdgeInsets.fromLTRB(24, 0, 24, bottom + 16 + 140),
          children: [
            SizedBox(
              height: previewHeight,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _Preview(
                  key: ValueKey(c.id),
                  look: c.look,
                  jumps: _jumps,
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
            if (freeAtZone != null && !p.owns(c.id)) ...[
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
                    'Or reach ${kZones[freeAtZone].name} to get it free',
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
        Positioned(left: 24, right: 24, bottom: bottom + 16, child: _action(c)),
      ],
    );
  }

  Widget _action(Climber c) {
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
    } else if (c.freeAtZone != null) {
      spoken =
          '${c.name}, ${formatCount(c.price)} coins or reach '
          '${sentenceCase(kZones[c.freeAtZone!].name)}, locked';
    } else {
      spoken = '${c.name}, ${formatCount(c.price)} coins, locked';
    }
    final status = owned
        ? Text(
            inUse ? 'In use' : 'Owned',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.6),
            ),
          )
        : _PriceChip(price: c.price, affordable: affordable);
    final thumb = _ClimberThumb(
      look: c.look,
      silhouette: !owned && !affordable,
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
      child: GestureDetector(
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

/// The climber's top half at 1.2× in a `creamDeep` circle of 72.
class _ClimberThumb extends StatelessWidget {
  const _ClimberThumb({required this.look, required this.silhouette});

  final ClimberLook look;

  /// Locked and out of reach: the climber shows as an ink shape only.
  final bool silhouette;

  @override
  Widget build(BuildContext context) {
    Widget climber = CustomPaint(
      painter: _ClimberPainter(look, scale: 1.2, dy: 0.25),
    );
    if (silhouette) {
      climber = ColorFiltered(
        colorFilter: ColorFilter.mode(
          Palette.uiInk.withValues(alpha: 0.35),
          BlendMode.srcIn,
        ),
        child: climber,
      );
    }
    return Container(
      width: 72,
      height: 72,
      decoration: const BoxDecoration(
        color: Palette.creamDeep,
        shape: BoxShape.circle,
      ),
      child: ClipOval(child: climber),
    );
  }
}

/// Paints one climber with the game's own art, centred, at [scale];
/// [dy] moves it down by that fraction of the box height.
class _ClimberPainter extends CustomPainter {
  _ClimberPainter(this.look, {required this.scale, this.dy = 0, this.motion})
    : super(repaint: motion);

  final ClimberLook look;
  final double scale;
  final double dy;

  /// Drives the idle sway and the jump: x is the climbing phase, y the
  /// jump (0 to 1).
  final ValueListenable<Offset>? motion;

  static final _art = ClimberArt();

  @override
  void paint(Canvas canvas, Size size) {
    final m = motion?.value ?? Offset.zero;
    final jumpK = math.sin(math.pi * m.dy.clamp(0, 1));
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2 + size.height * dy)
      ..scale(scale * kClimberDrawScale)
      ..translate(0, -18 * jumpK)
      ..scale(1 - 0.08 * jumpK, 1 + 0.1 * jumpK);
    _art.draw(canvas, look, phase: m.dx);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClimberPainter old) =>
      old.look != look || old.scale != scale;
}

/// The preview wall: brick, a short ladder and the focused climber idling.
class _Preview extends StatefulWidget {
  const _Preview({super.key, required this.look, required this.jumps});

  final ClimberLook look;

  /// Each change is one jump.
  final ValueListenable<int> jumps;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> with TickerProviderStateMixin {
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  late final _jump = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (kJumpTime * 1000).round()),
  );
  final _motion = ValueNotifier(Offset.zero);

  @override
  void initState() {
    super.initState();
    void sync() => _motion.value = Offset(
      0.15 * math.sin(_idle.value * 2 * math.pi),
      _jump.value,
    );
    _idle.addListener(sync);
    _jump.addListener(sync);
    widget.jumps.addListener(_onJump);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotionOf(context)) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  /// The run's squash and stretch, once.
  void _onJump() {
    if (!reduceMotionOf(context)) _jump.forward(from: 0);
  }

  @override
  void dispose() {
    widget.jumps.removeListener(_onJump);
    _idle.dispose();
    _jump.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      decoration: BoxDecoration(
        color: Palette.facade,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Palette.uiInk, width: 3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: CustomPaint(
          painter: _LadderPainter(),
          foregroundPainter: _ClimberPainter(
            widget.look,
            scale: 2.2,
            motion: _motion,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

/// Two rails and four rungs down the middle of the preview wall.
class _LadderPainter extends CustomPainter {
  static final _rail = Paint()
    ..color = Palette.rail
    ..strokeWidth = 6;
  static final _rung = Paint()
    ..color = Palette.rung
    ..strokeWidth = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final half = kLadderWidth * 2.2 / 2;
    for (final x in [cx - half, cx + half]) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _rail);
    }
    for (var i = 1; i <= 4; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(Offset(cx - half, y), Offset(cx + half, y), _rung);
    }
  }

  @override
  bool shouldRepaint(_LadderPainter old) => false;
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
