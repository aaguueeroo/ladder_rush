import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../game/buildings.dart';
import '../game/config.dart';
import '../game/game_events.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../game/tutorial.dart';
import 'design.dart';
import 'run_banners.dart';
import 'slot_toasts.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

/// Height, coins and the rocket at a glance, around the edges. Each part
/// listens to its own notifier, so nothing rebuilds per frame.
class HudOverlay extends StatefulWidget {
  const HudOverlay({super.key, required this.game});

  final ParkourRushGame game;

  @override
  State<HudOverlay> createState() => _HudOverlayState();
}

class _HudOverlayState extends State<HudOverlay>
    with SingleTickerProviderStateMixin {
  /// Slides in from 40 above, starting 100 ms into the menu's exit.
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..forward();
  late final _enterCurve = CurvedAnimation(
    parent: _enter,
    curve: const Interval(1 / 3, 1, curve: Curves.easeOut),
  );

  ParkourRushGame get game => widget.game;

  final _coinChip = GlobalKey<CoinChipState>();

  /// The climb's coins the chip doesn't show yet: every reward but a coin
  /// picked up flies in. They all land at once when the climb stops.
  final _inAir = CoinLedger();

  /// Rewards waiting for their banner or toast before they fly.
  final _waiting = Map<GameEvent, CoinsInAir>.identity();
  late final StreamSubscription<GameEvent> _events;

  /// The rooftop's confetti, started at the landing.
  bool _confetti = false;

  @override
  void initState() {
    super.initState();
    _events = game.events.listen(_onEvent);
    game.status.addListener(_onStatus);
  }

  bool get _onRooftop => game.status.value == GameStatus.rooftop;

  @override
  void dispose() {
    _events.cancel();
    game.status.removeListener(_onStatus);
    _enter.dispose();
    super.dispose();
  }

  /// A reward earned while climbing waits in the air; one earned while the
  /// climb is stopped goes into the chip at once.
  void _onEvent(GameEvent e) {
    if (e is RoofReached && !reduceMotionOf(context)) {
      setState(() => _confetti = true);
    }
    if (e is GripLow) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Grip low',
        Directionality.of(context),
      );
    }
    final n = e.coinsEarned;
    // The roof bonus is earned on the rooftop, after the climb stopped.
    if (n <= 0 || !(game.isPlaying || _onRooftop)) return;
    final coins = _inAir.reserve(n);
    final popAt = switch (e) {
      CloseCallMade(:final at) || BigJumpMade(:final at) => at,
      _ => null,
    };
    if (popAt != null) {
      CoinFly.launch(
        context,
        coins,
        from: _fromGame(popAt),
        chip: _coinChip,
        path: CoinPath.swerve,
        tier: CoinTier.tiny,
        sound: false,
        tag: false,
      );
    } else if (reduceMotionOf(context)) {
      // No flight: the chip counts up from now.
      CoinFly.launch(context, coins, from: null, chip: _coinChip);
    } else {
      _waiting[e] = coins;
    }
  }

  /// A banner or toast is ready: its reward's coins fly from [from].
  void _onCoinsShown(GameEvent e, Rect? from) {
    final coins = _waiting.remove(e);
    if (coins == null || !mounted) return;
    CoinFly.launch(context, coins, from: from, chip: _coinChip);
  }

  /// Pause, the fatal hit, Second Wind, the 3-2-1 and the roof: every
  /// coin lands.
  void _onStatus() {
    if (game.isPlaying) return;
    // Rebuilt for the rooftop's tap-to-skip.
    if (mounted) setState(() {});
    _waiting.clear();
    _inAir.landAll();
  }

  /// A point in the game's coordinates, as a global rectangle.
  Rect? _fromGame(Offset at) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return Rect.fromCenter(center: box.localToGlobal(at), width: 1, height: 1);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final hud = MediaQuery.withClampedTextScaling(
      maxScaleFactor: kHudMaxTextScale,
      child: SafeArea(
        child: Stack(
          children: [
            if (_confetti) const Positioned.fill(child: Confetti.world()),
            AnimatedBuilder(
              animation: _enterCurve,
              builder: (_, child) => Opacity(
                opacity: _enterCurve.value,
                child: Transform.translate(
                  offset: Offset(0, reduce ? 0 : -40 * (1 - _enterCurve.value)),
                  child: child,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _left()),
                    IntrinsicWidth(child: _right()),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 116,
              child: Center(
                child: SlotToasts(events: game.events, onCoins: _onCoinsShown),
              ),
            ),
            // The grip bar is drawn by the game under the climber; the
            // screen reader reads it here (not a live region).
            Positioned(left: 0, right: 0, bottom: 0, child: _gripLabel()),
            BannerQueue(game: game, onCoins: _onCoinsShown),
            CountdownOverlay(game: game),
            if (_onRooftop)
              // After the landing a tap goes straight to the cleared
              // screen; every other input is ignored.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: game.skipRooftop,
                  excludeFromSemantics: true,
                ),
              ),
          ],
        ),
      ),
    );
    // The rooftop ending: the HUD fades out before the cleared screen.
    return ValueListenableBuilder(
      valueListenable: game.hudLeaving,
      builder: (_, leaving, child) => AnimatedOpacity(
        opacity: leaving ? 0 : 1,
        duration: _fadeOut,
        child: child,
      ),
      child: hud,
    );
  }

  Widget _gripLabel() => ValueListenableBuilder(
    valueListenable: game.gripPercent,
    builder: (_, n, _) => n == null
        ? const SizedBox.shrink()
        : Semantics(
            label: 'Grip, $n percent',
            child: const SizedBox(height: 1),
          ),
  );

  static final _fadeOut = Duration(milliseconds: (kHudFadeTime * 1000).round());

  Widget _left() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Each counter repaints on its own, not the whole HUD.
      RepaintBoundary(
        child: ValueListenableBuilder(
          valueListenable: game.meters,
          builder: (_, m, _) => Semantics(
            label: '$m meters',
            excludeSemantics: true,
            child: OutlinedText('${m}m', size: 44, align: TextAlign.left),
          ),
        ),
      ),
      const SizedBox(height: 4),
      if (game.building case final b?) ...[
        RepaintBoundary(
          child: _ProgressChip(game: game, building: b),
        ),
        const SizedBox(height: 8),
      ],
      if (game.best > 0)
        ValueListenableBuilder(
          valueListenable: game.passedBest,
          builder: (_, passed, _) {
            final b = game.building;
            final best = b == null
                ? (
                    label: 'Best, ${game.best} meters',
                    text: 'BEST ${game.best}m',
                  )
                : (
                    label: 'Best, ${b.percentOf(game.best)} percent',
                    text: 'BEST ${b.percentOf(game.best)}%',
                  );
            return Semantics(
              label: passed ? 'New best' : best.label,
              excludeSemantics: true,
              child: StatChip(
                color: passed ? Palette.uiGold : null,
                child: Text(passed ? 'NEW BEST' : best.text),
              ),
            );
          },
        ),
      if (game.weekly case final w?) ...[
        const SizedBox(height: 8),
        WeeklyHudChip(twist: w.twist),
      ],
      const SizedBox(height: 8),
      RepaintBoundary(child: _ComboChip(game: game)),
    ],
  );

  Widget _right() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: ValueListenableBuilder(
              valueListenable: game.coins,
              builder: (_, c, _) => CoinChip(
                key: _coinChip,
                coins: c,
                spinEvery: 10,
                ledger: _inAir,
              ),
            ),
          ),
          const SizedBox(width: 8),
          RoundIconButton(
            icon: Icons.pause_rounded,
            semanticLabel: 'Pause',
            onTap: game.pauseRun,
          ),
        ],
      ),
      const SizedBox(height: 8),
      // No boost meter while the Rocket is locked: the badges move up.
      if (game.tuning.rocket) ...[
        RepaintBoundary(child: _BoostMeter(game: game)),
        const SizedBox(height: 8),
      ],
      Align(
        alignment: Alignment.centerRight,
        child: RepaintBoundary(child: _PowerUps(game: game)),
      ),
    ],
  );
}

/// "42% climbed" over a compact bar that follows the height, in a
/// building climb. Never changes width; bumps at each milestone.
class _ProgressChip extends StatefulWidget {
  const _ProgressChip({required this.game, required this.building});

  final ParkourRushGame game;
  final BuildingDef building;

  @override
  State<_ProgressChip> createState() => _ProgressChipState();
}

class _ProgressChipState extends State<_ProgressChip>
    with SingleTickerProviderStateMixin {
  late final _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final StreamSubscription<GameEvent> _events;

  /// 1 → 1.12 → 1.
  late final _scale = _bump.drive(
    TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.12), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.12, end: 1.0), weight: 1),
    ]),
  );

  @override
  void initState() {
    super.initState();
    _events = widget.game.events.listen((e) {
      if (e is MilestoneReached && mounted && !reduceMotionOf(context)) {
        _bump.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _events.cancel();
    _bump.dispose();
    super.dispose();
  }

  /// The widest text, so the chip keeps its width.
  static const _widest = '99% climbed';
  static const _style = TextStyle(fontSize: 13, fontWeight: FontWeight.w900);

  @override
  Widget build(BuildContext context) {
    final b = widget.building;
    return ScaleTransition(
      scale: _scale,
      alignment: Alignment.centerLeft,
      child: ValueListenableBuilder(
        valueListenable: widget.game.meters,
        builder: (_, m, _) {
          final p = b.percentOf(m);
          return Semantics(
            label:
                '$p percent climbed, ${b.metersToRoof(m)} meters to the roof',
            excludeSemantics: true,
            child: StatChip(
              child: IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        const Visibility.maintain(
                          visible: false,
                          child: Text(_widest, style: _style),
                        ),
                        Text('$p% climbed', style: _style),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ProgressBar(
                      value: m / b.roofMeters,
                      compact: true,
                      animate: false,
                      completeFill: Palette.uiGold,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Fills as you collect coins; when full, the rocket kicks in. Above 80%
/// it pulses and the rocket wiggles; during the tutorial's coin step a
/// gold ring glows around it.
class _BoostMeter extends StatefulWidget {
  const _BoostMeter({required this.game});
  final ParkourRushGame game;

  @override
  State<_BoostMeter> createState() => _BoostMeterState();
}

class _BoostMeterState extends State<_BoostMeter>
    with SingleTickerProviderStateMixin {
  static const _pulseFrom = 0.8;

  late final AnimationController _pulse;

  ParkourRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: Motion.pulse);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  bool _pulsing = false;

  /// Starts or stops the pulse after this frame, only when it changes.
  void _syncPulse(bool on) {
    final run = on && !reduceMotionOf(context);
    if (run == _pulsing) return;
    _pulsing = run;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pulsing) {
        _pulse.repeat();
      } else {
        _pulse
          ..stop()
          ..value = 0;
      }
    });
  }

  // The pulse only repaints: fades and turns, never a rebuild.
  late final _wave = _pulse.drive(CurveTween(curve: _Sine()));
  late final _fillAlpha = _wave.drive(Tween(begin: 0.7, end: 1.0));
  late final _wiggle = _pulse.drive(_Wiggle());
  static const _still = AlwaysStoppedAnimation(1.0);
  static const _noTurn = AlwaysStoppedAnimation(0.0);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: game.tutorialPrompt,
    builder: (_, prompt, _) {
      final glow = prompt?.step == TutorialStep.coins;
      return ValueListenableBuilder(
        valueListenable: game.boostLeft,
        builder: (_, boost, _) => ValueListenableBuilder(
          valueListenable: game.boostCharge,
          builder: (_, charge, _) {
            final boosting = boost > 0;
            final fill = (boosting ? boost / game.tuning.boostTime : charge)
                .clamp(0.0, 1.0);
            final hot = !boosting && charge >= _pulseFrom;
            _syncPulse(hot || glow);
            return Semantics(
              label: boosting
                  ? 'Rocket on'
                  : 'Rocket, ${(charge * 100).round()} percent charged',
              excludeSemantics: true,
              child: Row(
                children: [
                  RotationTransition(
                    turns: hot ? _wiggle : _noTurn,
                    child: Icon(
                      Icons.rocket_launch_rounded,
                      size: 18,
                      color: boosting ? Palette.flame : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (glow)
                          // 4 outside the track on every side.
                          Positioned(
                            left: -4,
                            top: -4,
                            right: -4,
                            bottom: -4,
                            child: FadeTransition(
                              opacity: _wave,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color: Palette.uiGold,
                                    width: 3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Container(
                          height: 18,
                          decoration: BoxDecoration(
                            color: Palette.uiInk.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: Palette.uiInk, width: 2),
                          ),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: fill,
                                  child: FadeTransition(
                                    opacity: hot ? _fillAlpha : _still,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: boosting
                                            ? Palette.flame
                                            : Palette.uiGold,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'ROCKET',
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1,
                                      fontWeight: FontWeight.w900,
                                      color: Palette.uiCream.withValues(
                                        alpha: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

/// 0 → 1 → 0 over one loop, smoothly.
class _Sine extends Curve {
  @override
  double transformInternal(double t) => (1 - math.cos(t * 2 * math.pi)) / 2;
}

/// ±6° over one loop, in turns.
class _Wiggle extends Animatable<double> {
  @override
  double transform(double t) => math.sin(t * 2 * math.pi) * 6 / 360;
}

/// "×3" while the combo is 2 or more, with a bar draining over the combo
/// window. It pops when the combo rises and fades when it resets.
class _ComboChip extends StatefulWidget {
  const _ComboChip({required this.game});

  final ParkourRushGame game;

  @override
  State<_ComboChip> createState() => _ComboChipState();
}

class _ComboChipState extends State<_ComboChip> with TickerProviderStateMixin {
  /// The combo window left, read from the game's clock each frame, so a
  /// pause or a 3-2-1 freezes it.
  late final AnimationController _drain;
  late final Ticker _clock;
  late final AnimationController _pop;
  int _shown = 0;

  ParkourRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    _drain = AnimationController(vsync: this);
    _clock = createTicker(
      (_) => _drain.value =
          game.comboTimeLeft.clamp(0.0, kComboWindow) / kComboWindow,
    );
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    game.combo.addListener(_onCombo);
  }

  @override
  void dispose() {
    game.combo.removeListener(_onCombo);
    _clock.dispose();
    _drain.dispose();
    _pop.dispose();
    super.dispose();
  }

  void _onCombo() {
    final c = game.combo.value;
    if (c >= 2) {
      if (!_clock.isActive) _clock.start();
      if (c > _shown && !reduceMotionOf(context)) _pop.forward(from: 0);
      setState(() => _shown = c);
    } else if (_shown >= 2) {
      _clock.stop();
      setState(() => _shown = 0);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _shown >= 2 ? 1 : 0,
    duration: const Duration(milliseconds: 200),
    child: _shown < 2
        ? const SizedBox.shrink()
        : Semantics(
            label: 'Combo, times $_shown',
            excludeSemantics: true,
            child: AnimatedBuilder(
              animation: _pop,
              builder: (_, child) => Transform.scale(
                scale: 1.3 - 0.3 * Curves.easeOut.transform(_pop.value),
                child: child,
              ),
              child: StatChip(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedText('×$_shown', size: 26, color: Palette.uiGold),
                    const SizedBox(height: 4),
                    ProgressBar.driven(
                      value: _drain,
                      width: 56,
                      fill: Palette.uiAccent,
                    ),
                  ],
                ),
              ),
            ),
          ),
  );
}

class _PowerUps extends StatefulWidget {
  const _PowerUps({required this.game});
  final ParkourRushGame game;

  @override
  State<_PowerUps> createState() => _PowerUpsState();
}

class _PowerUpsState extends State<_PowerUps> {
  ParkourRushGame get game => widget.game;

  /// The Spare helmet's badge pops in once, at the climb's start.
  late bool _helmetPop = game.tuning.spareHelmet;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder(
          valueListenable: game.hasShield,
          builder: (context, on, _) {
            if (!on) return const SizedBox.shrink();
            const badge = _Badge(
              icon: Icon(Icons.shield_rounded, size: 18, color: Palette.helmet),
              color: Palette.helmet,
              label: 'Helmet on',
            );
            if (!_helmetPop) return badge;
            _helmetPop = false;
            final reduce = reduceMotionOf(context);
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 300),
              curve: reduce ? Curves.linear : Curves.elasticOut,
              builder: (_, k, child) => reduce
                  ? Opacity(opacity: k.clamp(0.0, 1.0), child: child)
                  : Transform.scale(scale: k, child: child),
              child: badge,
            );
          },
        ),
        ValueListenableBuilder(
          valueListenable: game.magnetLeft,
          builder: (_, t, _) => t > 0
              ? _Badge(
                  icon: const MagnetIcon(size: 18),
                  color: Palette.magnetRed,
                  label: 'Magnet on',
                  progress: t / game.tuning.magnetTime,
                )
              : const SizedBox.shrink(),
        ),
        if (game.tuning.glides > 0)
          ValueListenableBuilder(
            valueListenable: game.glidesLeft,
            builder: (_, left, _) => AnimatedScale(
              scale: left > 0 ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: _Badge(
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.paragliding_rounded,
                      size: 18,
                      color: Palette.uiAccent,
                    ),
                    if (left > 1)
                      Positioned(
                        right: -10,
                        bottom: -10,
                        child: Container(
                          width: 16,
                          height: 16,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Palette.uiInk,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$left',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Palette.uiCream,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                color: Palette.uiAccent,
                label: 'Glider ready, $left left',
              ),
            ),
          ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.color,
    required this.label,
    this.progress,
  });
  final Widget icon;
  final Color color;
  final String label;
  final double? progress;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.only(left: 6),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (progress != null)
              CircularProgressIndicator(
                value: progress,
                strokeWidth: 4,
                color: color,
                backgroundColor: Palette.uiInk.withValues(alpha: 0.4),
              ),
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: Palette.uiCream,
                shape: BoxShape.circle,
              ),
              child: Center(child: icon),
            ),
          ],
        ),
      ),
    ),
  );
}
