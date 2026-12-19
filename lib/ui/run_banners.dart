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
import 'weekly_ui.dart';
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
      WeeklyStarted(:final twist) => _Banner(
        weeklyBanner(twist),
        const Duration(milliseconds: 1800),
        weeklyBannerSpoken(twist),
      ),
      CloseCallMade() ||
      MissionCompleted() ||
      HazardHintShown() ||
      TrophyUnlocked() ||
      WeeklyGoalReached() => null,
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
