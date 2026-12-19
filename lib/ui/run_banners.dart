import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/game_events.dart';
import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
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

class _BannerQueueState extends State<BannerQueue> {
  static const _maxWaiting = 3;
  static const _inTime = Duration(milliseconds: 400);
  static const _outTime = Duration(milliseconds: 250);

  final _waiting = Queue<_Banner>();
  _Banner? _current;
  bool _visible = false;
  Timer? _timer;
  late final StreamSubscription<GameEvent> _events;

  @override
  void initState() {
    super.initState();
    _events = widget.game.events.listen(_onEvent);
  }

  @override
  void dispose() {
    _events.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void _onEvent(GameEvent e) {
    final banner = switch (e) {
      ZoneReached(:final zone, :final meters, :final coins) => _Banner(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedText(kZones[zone].name, size: 40),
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
        '${_sentenceCase(kZones[zone].name)}, $meters meters, $coins coins',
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

  static String _sentenceCase(String s) =>
      s.split(' ').map((w) => w[0] + w.substring(1).toLowerCase()).join(' ');

  void _next() {
    if (!mounted) return;
    if (_waiting.isEmpty) {
      setState(() => _current = null);
      return;
    }
    final b = _waiting.removeFirst();
    setState(() {
      _current = b;
      _visible = true;
    });
    SemanticsService.sendAnnouncement(
      View.of(context),
      b.announcement,
      Directionality.of(context),
    );
    _timer = Timer(b.duration - _outTime, () {
      if (!mounted) return;
      setState(() => _visible = false);
      _timer = Timer(_outTime, _next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _current;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -0.4), // 30% of the height
        child: b == null
            ? const SizedBox.shrink()
            : AnimatedOpacity(
                opacity: _visible ? 1 : 0,
                duration: reduce ? const Duration(milliseconds: 150) : _outTime,
                child: AnimatedScale(
                  scale: _visible || reduce ? 1 : 0.9,
                  duration: _inTime,
                  curve: Curves.elasticOut,
                  child: KeyedSubtree(key: ObjectKey(b), child: b.child),
                ),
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

class _MissionToastState extends State<MissionToast> {
  static const _hold = Duration(milliseconds: 2000);
  final _waiting = Queue<MissionCompleted>();
  MissionCompleted? _current;
  Timer? _timer;
  late final StreamSubscription<GameEvent> _events;

  @override
  void initState() {
    super.initState();
    _events = widget.game.events.listen((e) {
      if (e is! MissionCompleted) return;
      _waiting.add(e);
      if (_current == null) _next();
    });
  }

  @override
  void dispose() {
    _events.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void _next() {
    if (!mounted) return;
    setState(() => _current = _waiting.isEmpty ? null : _waiting.removeFirst());
    if (_current != null) _timer = Timer(_hold, _next);
  }

  @override
  Widget build(BuildContext context) {
    final m = _current;
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: m == null
            ? const SizedBox.shrink()
            : Semantics(
                key: ObjectKey(m),
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.uiInk.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Mission complete!\n${missionDescription(m.mission)}',
                    style: const TextStyle(
                      color: Palette.uiCream,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The 3-2-1 before the climb goes on.
class CountdownOverlay extends StatelessWidget {
  const CountdownOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder(
      valueListenable: game.countdown,
      builder: (_, n, _) => n == 0
          ? const SizedBox.shrink()
          : Center(
              child: OutlinedText('$n', key: ValueKey(n), size: 96, stroke: 12),
            ),
    ),
  );
}
