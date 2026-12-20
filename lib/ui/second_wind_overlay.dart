import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import '../services/ad_service.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'reward_button.dart';
import 'widgets.dart';

/// "SECOND WIND?": continue the climb for coins, within 5 seconds.
///
/// The ring times out here, not in the game, so it can stop when a screen
/// reader is on: timing must be adjustable for those players.
class SecondWindOverlay extends StatefulWidget {
  const SecondWindOverlay({super.key, required this.game});

  final ParkourRushGame game;

  @override
  State<SecondWindOverlay> createState() => _SecondWindOverlayState();
}

class _SecondWindOverlayState extends State<SecondWindOverlay>
    with TickerProviderStateMixin {
  /// Taps are ignored at first, so a swipe in progress can't hit a button.
  static const _tapGuard = Duration(milliseconds: 300);

  /// The coin chip counts the cost down before the dialog fades.
  static const _payTime = Duration(milliseconds: 300);

  late final SecondWindOffer? offer = widget.game.secondWindOffer;
  late final _ring = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (kSecondWindSeconds * 1000).round()),
  )..addStatusListener(_onRing);
  late final _shown = AnimationController(
    vsync: this,
    duration: Motion.dialogIn,
    reverseDuration: Motion.dialogOut,
  )..forward();
  late final AnimationController _punch;

  /// False for the first [_tapGuard].
  bool _armed = false;
  Timer? _arming;
  late int _balance = offer?.balance ?? 0;
  int _secondsLeft = kSecondWindSeconds.ceil();
  bool _done = false;

  /// From the tap on the Video button until the video is over (or from a
  /// tap on CONTINUE FREE), and on until an earned continue plays out:
  /// the ring is frozen and every other tap is ignored.
  bool _videoOpen = false;

  ParkourRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    _punch = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      value: 1,
    );
    _ring.addListener(_onTick);
    game.inForeground.addListener(_syncRing);
    _arming = Timer(_tapGuard, () => _armed = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final o = offer;
      if (!mounted || o == null) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        _announcement(o),
        Directionality.of(context),
      );
    });
  }

  static String _announcement(SecondWindOffer o) {
    if (o.free) return 'Second wind. Continue for free, or choose No thanks.';
    if (!o.video) {
      return 'Second wind. Continue for ${o.cost} coins, or choose No thanks.';
    }
    if (o.canAfford) {
      return 'Second wind. Continue for ${o.cost} coins, continue with a '
          'video, or choose No thanks.';
    }
    return 'Second wind. You have ${formatCount(o.balance)} coins. Continue '
        'with a video, or choose No thanks.';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRing();
  }

  /// The ring runs only in the foreground, and never for a screen reader.
  void _syncRing() {
    final run =
        game.inForeground.value &&
        !_videoOpen &&
        !MediaQuery.accessibleNavigationOf(context);
    if (!run) {
      _ring.stop();
    } else if (!_ring.isAnimating && !_done) {
      _ring.forward();
    }
  }

  @override
  void dispose() {
    game.inForeground.removeListener(_syncRing);
    _arming?.cancel();
    _ring.dispose();
    _shown.dispose();
    _punch.dispose();
    super.dispose();
  }

  void _onRing(AnimationStatus s) {
    if (s == AnimationStatus.completed) _finish(accept: false);
  }

  /// Each second the number punches, with a tick.
  void _onTick() {
    final left = (kSecondWindSeconds * (1 - _ring.value)).ceil();
    if (left == _secondsLeft || left <= 0) return;
    setState(() => _secondsLeft = left);
    if (!reduceMotionOf(context)) _punch.forward(from: 0);
    game.feedback
      ..play(Sfx.secondWindTick)
      ..haptic(HapticLevel.light);
  }

  void _tap({required bool accept}) {
    if (!_armed || _videoOpen) return;
    _finish(accept: accept);
  }

  /// The ring freezes while the video is up; without a reward it goes on
  /// with the seconds it had.
  Future<VideoResult> _watch() async {
    setState(() => _videoOpen = true);
    _ring.stop();
    final result = await game.watchSecondWindVideo();
    if (!mounted) return result;
    // Earned: the ring and No thanks stay blocked until the continue the
    // button plays out, so the reward can't be thrown away.
    if (result == VideoResult.earned) return result;
    setState(() => _videoOpen = false);
    _syncRing();
    return result;
  }

  /// A supporter's continue counts at the tap: the ring and No thanks
  /// are blocked from here, so they can't throw it away during the check.
  Future<VideoResult> _takeFree() async {
    setState(() => _videoOpen = true);
    _ring.stop();
    return VideoResult.earned;
  }

  /// [free]: after the video or for a supporter, no coins are counted down.
  Future<void> _finish({required bool accept, bool free = false}) async {
    final o = offer;
    if (_done || o == null) return;
    _done = true;
    _ring.stop();
    if (accept && !free && o.canAfford) {
      setState(() => _balance -= o.cost);
      await Future<void>.delayed(_payTime);
    }
    if (!mounted) return;
    await _shown.reverse();
    if (!accept || !game.acceptSecondWind()) game.declineSecondWind();
  }

  @override
  Widget build(BuildContext context) {
    final o = offer;
    if (o == null) return const SizedBox.shrink();
    // On a building the roof is the goal; in a weekly climb, the best.
    final toRoof = o.toRoof;
    final distance = toRoof != null
        ? '${toRoof}m to the roof'
        : o.toBest == null
        ? null
        : '${o.toBest}m to your best';
    final paused = MediaQuery.accessibleNavigationOf(context);
    final reduce = reduceMotionOf(context);
    final curve = CurvedAnimation(
      parent: _shown,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.linear,
    );
    return FadeTransition(
      opacity: _shown,
      child: Container(
        color: Palette.scrim,
        child: AnimatedBuilder(
          animation: curve,
          builder: (_, child) => Transform.scale(
            scale: reduce || _shown.status == AnimationStatus.reverse
                ? 1
                : 0.85 + 0.15 * curve.value,
            child: child,
          ),
          child: AppDialog(
            children: [
              const Text(
                'SECOND WIND?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              ),
              const SizedBox(height: 8),
              Center(child: CoinChip(coins: _balance)),
              const SizedBox(height: 16),
              Center(child: _ringView(paused)),
              const SizedBox(height: 16),
              OutlinedText('${o.meters}m', size: 32, color: Palette.uiAccent),
              if (distance != null) ...[
                const SizedBox(height: 4),
                Text(
                  distance,
                  textAlign: TextAlign.center,
                  style: bodyTextStyle,
                ),
              ],
              const SizedBox(height: 24),
              if (o.free)
                RewardButton(
                  label: 'CONTINUE FREE',
                  spoken: 'Continue for free',
                  free: true,
                  big: true,
                  sound: PressSound.primary,
                  allowed: () => _armed && !_done,
                  watch: _takeFree,
                  onEarned: () => _finish(accept: true, free: true),
                )
              else
                ChunkyButton(
                  label: 'CONTINUE',
                  coins: o.cost,
                  semanticLabel: o.canAfford
                      ? 'Continue for ${o.cost} coins'
                      : 'Continue for ${o.cost} coins, you have '
                            '${formatCount(o.balance)}',
                  big: true,
                  sound: PressSound.primary,
                  enabled: o.canAfford,
                  color: Palette.uiGold,
                  textColor: Palette.uiInk,
                  onPressed: () => _tap(accept: true),
                ),
              if (!o.free && !o.canAfford) ...[
                const SizedBox(height: 4),
                Text(
                  'You have ${formatCount(o.balance)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Palette.uiInk,
                  ),
                ),
              ],
              if (o.video)
                RewardButton(
                  label: 'CONTINUE',
                  spoken: 'Continue with a video',
                  gap: 12,
                  allowed: () => _armed && !_done,
                  watch: _watch,
                  onEarned: () => _finish(accept: true, free: true),
                ),
              const SizedBox(height: 12),
              QuietButton(
                label: 'No thanks',
                sound: PressSound.back,
                onPressed: () => _tap(accept: false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ringView(bool paused) => SizedBox.square(
    dimension: 120,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox.expand(
          child: AnimatedBuilder(
            animation: _ring,
            builder: (_, _) => CircularProgressIndicator(
              value: 1 - _ring.value,
              strokeWidth: 10,
              color: Palette.uiAccent,
              backgroundColor: Palette.creamDeep,
            ),
          ),
        ),
        Semantics(
          label: paused ? 'Timer paused' : '$_secondsLeft seconds left',
          excludeSemantics: true,
          child: paused
              ? const Icon(Icons.pause_rounded, size: 48, color: Palette.uiInk)
              : AnimatedBuilder(
                  animation: _punch,
                  builder: (_, child) => Transform.scale(
                    scale: 1.2 - 0.2 * Curves.easeOut.transform(_punch.value),
                    child: child,
                  ),
                  child: OutlinedText('$_secondsLeft', size: 56, stroke: 8),
                ),
        ),
      ],
    ),
  );
}
