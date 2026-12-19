import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/game_events.dart';
import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import 'design.dart';
import 'format.dart';
import 'mission_copy.dart';
import 'widgets.dart';

/// One banner of the queue.
class _Banner {
  const _Banner(this.child, this.duration, this.announcement);

  final Widget child;
  final Duration duration;
  final String announcement;
}

/// Banners in the middle of the climb (zones, NEW BEST!, ROCKET!, the end
/// of the tutorial): one at a time, first in first out, at most 3 waiting,
/// centred at 30% of the screen height. Never takes a touch.
class BannerQueue extends StatefulWidget {
  const BannerQueue({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<BannerQueue> createState() => _BannerQueueState();
}

class _BannerQueueState extends State<BannerQueue>
    with TickerProviderStateMixin {
  static const _maxWaiting = 3;
  static const _inTime = Duration(milliseconds: 400);
  static const _outTime = Duration(milliseconds: 250);

  final _waiting = Queue<_Banner>();
  _Banner? _current;
  late final AnimationController _in;
  late final AnimationController _out;
  Timer? _timer;
  late final StreamSubscription<GameEvent> _events;

  @override
  void initState() {
    super.initState();
    _in = AnimationController(vsync: this, duration: _inTime);
    _out = AnimationController(vsync: this, duration: _outTime);
    _events = widget.game.events.listen(_onEvent);
  }

  @override
  void dispose() {
    _events.cancel();
    _timer?.cancel();
    _in.dispose();
    _out.dispose();
    super.dispose();
  }

  void _onEvent(GameEvent e) {
    final banner = switch (e) {
      ZoneReached(:final zone, :final meters, :final coins) => _Banner(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedText(kZones[zone].name, size: 40, color: Palette.uiCream),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedText(
                  '${meters}m · +$coins',
                  size: 20,
                  stroke: 4,
                  color: Palette.uiGold,
                ),
                const SizedBox(width: 6),
                const CoinIcon(size: 20),
              ],
            ),
          ],
        ),
        const Duration(milliseconds: 1600),
        '${sentenceCase(kZones[zone].name)}, $meters meters, $coins coins',
      ),
      NewBestReached() => const _Banner(
        OutlinedText('NEW BEST!', size: 48, color: Palette.uiGold),
        Duration(milliseconds: 1600),
        'New best!',
      ),
      RocketFired() => const _Banner(
        OutlinedText('ROCKET!', size: 40, color: Palette.flame),
        Duration(milliseconds: 1000),
        'Rocket!',
      ),
      TutorialFinished(:final coins) => _Banner(
        const OutlinedText("You're ready!", size: 48, color: Palette.uiGold),
        const Duration(milliseconds: 1600),
        "You're ready! $coins coins.",
      ),
      CloseCallMade() || MissionCompleted() => null,
    };
    if (banner == null) return;
    if (_waiting.length >= _maxWaiting) _waiting.removeFirst();
    _waiting.add(banner);
    if (_current == null) _next();
  }

  void _next() {
    if (!mounted) return;
    if (_waiting.isEmpty) {
      setState(() => _current = null);
      return;
    }
    final b = _waiting.removeFirst();
    final reduce = reduceMotionOf(context);
    setState(() => _current = b);
    _out.value = 0;
    _in.duration = reduce ? Motion.small : _inTime;
    _in.forward(from: 0);
    SemanticsService.sendAnnouncement(
      View.of(context),
      b.announcement,
      Directionality.of(context),
    );
    _timer = Timer(b.duration - _outTime, () async {
      if (!mounted) return;
      await _out.forward(from: 0);
      _next();
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _current;
    final reduce = reduceMotionOf(context);
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -0.4), // 30% of the height
        child: b == null
            ? const SizedBox.shrink()
            : AnimatedBuilder(
                animation: Listenable.merge([_in, _out]),
                child: KeyedSubtree(key: ObjectKey(b), child: b.child),
                builder: (_, child) {
                  final enter = reduce
                      ? _in.value
                      : Curves.elasticOut.transform(_in.value);
                  return Opacity(
                    opacity:
                        (1 - _out.value) *
                        (reduce ? _in.value : _in.value.clamp(0, 1)),
                    child: Transform.translate(
                      offset: Offset(0, reduce ? 0 : -40 * _out.value),
                      child: Transform.scale(
                        scale: reduce ? 1 : enter,
                        child: child,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// "Mission complete!" in its own slot under the HUD, one at a time, so it
/// never waits behind a banner.
class MissionToast extends StatefulWidget {
  const MissionToast({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<MissionToast> createState() => _MissionToastState();
}

class _MissionToastState extends State<MissionToast>
    with SingleTickerProviderStateMixin {
  static const _fade = Duration(milliseconds: 200);
  static const _hold = Duration(milliseconds: 1600);

  final _waiting = Queue<MissionCompleted>();
  MissionCompleted? _current;
  late final AnimationController _show;
  late final CurvedAnimation _curve;
  late final StreamSubscription<GameEvent> _events;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(vsync: this, duration: _fade);
    _curve = CurvedAnimation(parent: _show, curve: Curves.easeOut);
    _events = widget.game.events.listen((e) {
      if (e is! MissionCompleted) return;
      _waiting.add(e);
      if (_current == null) _next();
    });
  }

  @override
  void dispose() {
    _events.cancel();
    _show.dispose();
    super.dispose();
  }

  /// One toast after the other: in, hold, out.
  Future<void> _next() async {
    while (_waiting.isNotEmpty) {
      if (!mounted) return;
      final m = _waiting.removeFirst();
      setState(() => _current = m);
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Mission complete! ${missionDescription(m.mission)}',
        Directionality.of(context),
      );
      await _show.forward(from: 0);
      await Future<void>.delayed(_hold);
      if (!mounted) return;
      await _show.reverse();
    }
    if (mounted) setState(() => _current = null);
  }

  @override
  Widget build(BuildContext context) {
    final m = _current;
    if (m == null) return const SizedBox.shrink();
    final reduce = reduceMotionOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _curve,
          builder: (_, child) => Opacity(
            opacity: _curve.value,
            child: Transform.translate(
              offset: Offset(0, reduce ? 0 : -16 * (1 - _curve.value)),
              child: child,
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            decoration: BoxDecoration(
              color: Palette.uiInk.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Palette.success,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: Palette.uiInk,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mission complete!',
                        style: TextStyle(
                          color: Palette.uiCream,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        missionDescription(m.mission),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Palette.uiCream.withValues(alpha: 0.8),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The 3-2-1 before the climb goes on: each 0.5 s beat the digit scales
/// in from 1.4 while it fades in, then fades out.
class CountdownOverlay extends StatefulWidget {
  const CountdownOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<CountdownOverlay> createState() => _CountdownOverlayState();
}

class _CountdownOverlayState extends State<CountdownOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat;

  LadderRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    _beat = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (kCountdownBeatTime * 1000).round()),
    );
    game.countdown.addListener(_onBeat);
  }

  @override
  void dispose() {
    game.countdown.removeListener(_onBeat);
    _beat.dispose();
    super.dispose();
  }

  void _onBeat() {
    final n = game.countdown.value;
    if (n == 0) return;
    if (n == kCountdownBeats) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Get ready',
        Directionality.of(context),
      );
    }
    _beat.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final ms = _beat.duration!.inMilliseconds;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ValueListenableBuilder(
          valueListenable: game.countdown,
          builder: (_, n, _) => n == 0
              ? const SizedBox.shrink()
              : Center(
                  child: AnimatedBuilder(
                    animation: _beat,
                    child: OutlinedText('$n', size: 96, stroke: 12),
                    builder: (_, child) {
                      final t = _beat.value * ms;
                      final fadeIn = (t / 100).clamp(0.0, 1.0);
                      final fadeOut = ((ms - t) / 100).clamp(0.0, 1.0);
                      final grow = Curves.easeOutBack.transform(
                        (t / 200).clamp(0.0, 1.0),
                      );
                      return Opacity(
                        opacity: fadeIn * fadeOut,
                        child: Transform.scale(
                          scale: reduce ? 1 : 1.4 - 0.4 * grow,
                          child: child,
                        ),
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }
}
