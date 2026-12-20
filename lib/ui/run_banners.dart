import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/game_events.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import 'design.dart';
import 'format.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

/// One banner of the queue.
class _Banner {
  const _Banner(
    this.child,
    this.duration,
    this.announcement, {
    this.event,
    this.coinsKey,
    this.coinsAfter = Duration.zero,
  });

  final Widget child;
  final Duration duration;
  final String announcement;

  /// A banner with coins: they fly from [coinsKey], [coinsAfter] it starts.
  final GameEvent? event;
  final GlobalKey? coinsKey;
  final Duration coinsAfter;
}

/// Where a reward's coins fly from, once its banner or toast is ready
/// (null: it never showed, the coins land at once).
typedef CoinsShown = void Function(GameEvent reward, Rect? from);

/// How long ROOFTOP! stays up; the toasts wait for it.
const rooftopBannerTime = Duration(milliseconds: 2000);

/// Banners in the middle of the climb (zones, milestones, ROOFTOP!,
/// NEW BEST!, ROCKET!, the end of the tutorial): one at a time, first in first out, at most 3 waiting,
/// centred at 30% of the screen height. Never takes a touch.
class BannerQueue extends StatefulWidget {
  const BannerQueue({super.key, required this.game, this.onCoins});

  final ParkourRushGame game;

  /// Zone coins: 500 ms into their banner, once its pop has settled; the
  /// tutorial's: 1,350 ms in, as it fades.
  final CoinsShown? onCoins;

  @override
  State<BannerQueue> createState() => _BannerQueueState();
}

class _BannerQueueState extends State<BannerQueue>
    with TickerProviderStateMixin {
  static const _maxWaiting = 3;
  static const _inTime = Duration(milliseconds: 400);
  static const _outTime = Duration(milliseconds: 250);
  static const _zoneCoinsAfter = Duration(milliseconds: 500);
  static const _tutorialCoinsAfter = Duration(milliseconds: 1350);

  final _waiting = Queue<_Banner>();
  _Banner? _current;
  late final AnimationController _in;
  late final AnimationController _out;
  Timer? _timer;
  Timer? _coinsTimer;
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
    _coinsTimer?.cancel();
    _in.dispose();
    _out.dispose();
    super.dispose();
  }

  void _onEvent(GameEvent e) {
    final coinsKey = e.coinsEarned > 0 ? GlobalKey() : null;
    final banner = switch (e) {
      ZoneReached(:final zone, :final meters, :final coins) => _Banner(
        event: e,
        coinsKey: coinsKey,
        coinsAfter: _zoneCoinsAfter,
        _coinBanner(kZones[zone].name, '${meters}m · +$coins', coinsKey),
        const Duration(milliseconds: 1600),
        '${sentenceCase(kZones[zone].name)}, $meters meters, $coins coins',
      ),
      MilestoneReached(:final milestone, :final toGo, :final coins) => _Banner(
        event: e,
        coinsKey: coinsKey,
        coinsAfter: _zoneCoinsAfter,
        _coinBanner(
          _milestoneTitle(milestone),
          '${toGo}m to go · +$coins',
          coinsKey,
        ),
        const Duration(milliseconds: 1600),
        '${_milestoneSpoken(milestone)}, $toGo meters to go, $coins coins',
      ),
      RoofReached(:final coins) => _Banner(
        event: e,
        coinsKey: coinsKey,
        coinsAfter: _zoneCoinsAfter,
        _coinBanner(
          'ROOFTOP!',
          'Roof bonus · +$coins',
          coinsKey,
          size: 48,
          color: Palette.uiGold,
        ),
        rooftopBannerTime,
        'Rooftop! Roof bonus, $coins coins',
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
        event: e,
        coinsKey: coinsKey,
        coinsAfter: _tutorialCoinsAfter,
        OutlinedText(
          "You're ready!",
          key: coinsKey,
          size: 48,
          color: Palette.uiGold,
        ),
        const Duration(milliseconds: 1600),
        "You're ready! $coins coins.",
      ),
      WeeklyStarted(:final twist) => _Banner(
        weeklyBanner(twist),
        const Duration(milliseconds: 1800),
        weeklyBannerSpoken(twist),
      ),
      CloseCallMade() ||
      BigJumpMade() ||
      GripLow() ||
      SpareHelmetOn() ||
      Glided() ||
      MissionCompleted() ||
      HazardHintShown() ||
      TrophyUnlocked() ||
      WeeklyGoalReached() => null,
    };
    if (banner == null) return;
    if (e is RoofReached) {
      // The roof is the celebration: it goes up now, nothing waits.
      while (_waiting.isNotEmpty) {
        _coinsOf(_waiting.removeFirst(), null);
      }
      if (_current != null) {
        _timer?.cancel();
        _coinsTimer?.cancel();
        _waiting.add(banner);
        _next();
        return;
      }
    }
    if (_waiting.length >= _maxWaiting) _coinsOf(_waiting.removeFirst(), null);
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
    if (b.coinsKey case final key?) {
      _coinsTimer = Timer(b.coinsAfter, () {
        if (mounted) _coinsOf(b, rectOf(key));
      });
    }
    _timer = Timer(b.duration - _outTime, () async {
      if (!mounted) return;
      await _out.forward(from: 0);
      _next();
    });
  }

  /// "25%", "HALFWAY" at half the height, "75%".
  static String _milestoneTitle(int i) =>
      _isHalfway(i) ? 'HALFWAY' : '${_milestonePercent(i)}%';
  static String _milestoneSpoken(int i) =>
      _isHalfway(i) ? 'Halfway' : '${_milestonePercent(i)} percent';
  static int _milestonePercent(int i) => (kBuildingMilestones[i] * 100).round();
  static bool _isHalfway(int i) => _milestonePercent(i) == 50;

  /// A title over "{line}" and the coin the coins fly from.
  static Widget _coinBanner(
    String title,
    String line,
    GlobalKey? coinsKey, {
    double size = 40,
    Color color = Palette.uiCream,
  }) => FittedBox(
    // Never wider than the screen, whatever the text size.
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedText(title, size: size, color: color),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedText(line, size: 20, stroke: 4, color: Palette.uiGold),
            const SizedBox(width: 6),
            CoinIcon(key: coinsKey, size: 20),
          ],
        ),
      ],
    ),
  );

  void _coinsOf(_Banner b, Rect? from) {
    final e = b.event;
    if (e != null) widget.onCoins?.call(e, from);
  }

  @override
  Widget build(BuildContext context) {
    final b = _current;
    final reduce = reduceMotionOf(context);
    // Announced as it shows; its texts (with their "·") are never read.
    return IgnorePointer(
      child: ExcludeSemantics(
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
      ),
    );
  }
}

/// The 3-2-1 before the climb goes on: each 0.5 s beat the digit scales
/// in from 1.4 while it fades in, then fades out.
class CountdownOverlay extends StatefulWidget {
  const CountdownOverlay({super.key, required this.game});

  final ParkourRushGame game;

  @override
  State<CountdownOverlay> createState() => _CountdownOverlayState();
}

class _CountdownOverlayState extends State<CountdownOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat;

  ParkourRushGame get game => widget.game;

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
