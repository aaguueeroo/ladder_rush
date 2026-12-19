import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/config.dart';
import '../game/game_events.dart';
import '../game/parkour_rush_game.dart';
import '../game/palette.dart';
import 'design.dart';
import 'hazard_copy.dart';
import 'mission_copy.dart';
import 'run_banners.dart';
import 'trophies_screen.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

/// One pill of the slot.
class _SlotItem {
  const _SlotItem(this.pill, this.spoken, {this.isPast, this.coins});

  final ToastPill pill;
  final String spoken;

  /// A reward's toast: its event and the key of the coin after its amount.
  final (GameEvent, GlobalKey)? coins;

  /// Hint pills: shown until this is true (at most [kHintMaxHold] s), and
  /// always before the waiting toasts.
  final bool Function()? isPast;

  bool get isHint => isPast != null;
}

/// The slot under the HUD's top row: hint pills, then toasts ("Mission
/// complete!", trophies, weekly goals), one at a time, so they never wait
/// behind a banner. A hint is time-critical: it goes first, and a toast on
/// screen when one comes is cut short.
class SlotToasts extends StatefulWidget {
  const SlotToasts({super.key, required this.events, this.onCoins});

  /// The climb's events ([ParkourRushGame.events]).
  final Stream<GameEvent> events;

  /// A trophy's or weekly goal's coins, once its toast is fully in.
  final CoinsShown? onCoins;

  @override
  State<SlotToasts> createState() => _SlotToastsState();
}

class _SlotToastsState extends State<SlotToasts>
    with SingleTickerProviderStateMixin {
  static const _fade = Duration(milliseconds: 200);
  static const _hold = Duration(milliseconds: 1600);
  static const _hintCheck = Duration(milliseconds: 100);

  final _waiting = Queue<_SlotItem>();
  _SlotItem? _current;
  Completer<void>? _holding;
  Timer? _holdTimer;

  /// A hint came while the toast on screen was still sliding in: it
  /// leaves as soon as it is in.
  bool _cutShort = false;

  /// ROOFTOP! is up: the toasts wait under it, so none covers it.
  Timer? _roofHold;
  late final AnimationController _show;
  late final CurvedAnimation _curve;
  late final StreamSubscription<GameEvent> _events;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(vsync: this, duration: _fade);
    _curve = CurvedAnimation(parent: _show, curve: Curves.easeOut);
    _events = widget.events.listen(_onEvent);
  }

  @override
  void dispose() {
    _events.cancel();
    _holdTimer?.cancel();
    _roofHold?.cancel();
    _show.dispose();
    super.dispose();
  }

  void _onEvent(GameEvent e) {
    if (e is RoofReached) {
      // The toast on screen makes way, and the others wait for the
      // banner to go.
      if (_current?.isHint == false) {
        _cutShort = true;
        _endHold();
      }
      _roofHold?.cancel();
      _roofHold = Timer(rooftopBannerTime, () {
        _roofHold = null;
        if (mounted && _current == null) _next();
      });
      return;
    }
    final item = _itemFor(e);
    if (item == null) return;
    if (item.isHint) {
      _waiting.addFirst(item);
      // A toast on screen makes way, even one still sliding in.
      if (_current?.isHint == false) {
        _cutShort = true;
        _endHold();
      }
    } else {
      _waiting.add(item);
    }
    if (_current == null && _roofHold == null) _next();
  }

  static _SlotItem? _itemFor(GameEvent e) => switch (e) {
    HazardHintShown(:final hazard, :final isPast) => () {
      final h = hazardHint(hazard);
      return _SlotItem(
        ToastPill(leading: _GlyphTile(h.glyph), title: h.name, line: h.hint),
        h.spoken,
        isPast: isPast,
      );
    }(),
    MissionCompleted(:final mission, :final building) => _SlotItem(
      ToastPill(
        leading: const _CheckTile(),
        title: 'Mission complete!',
        line: missionDescription(mission, building: building),
        lineAlpha: 0.8,
      ),
      'Mission complete! ${missionSpoken(mission, building: building)}',
    ),
    WeeklyGoalReached(:final goal, :final week) => () {
      final key = GlobalKey();
      final (pill, spoken) = weeklyGoalToast(goal, week, coinKey: key);
      return _SlotItem(pill, spoken, coins: goal.isBadge ? null : (e, key));
    }(),
    TrophyUnlocked(:final trophy) => () {
      final key = GlobalKey();
      return _SlotItem(
        trophyPill(trophy, coinKey: key),
        trophySpoken(trophy),
        coins: (e, key),
      );
    }(),
    SpareHelmetOn(firstTime: true) => const _SlotItem(
      ToastPill(leading: _HelmetTile(), title: _spareHelmetLine),
      _spareHelmetLine,
    ),
    _ => null,
  };

  static const _spareHelmetLine = 'You start with a helmet now';

  void _endHold() {
    final h = _holding;
    if (h != null && !h.isCompleted) h.complete();
  }

  /// Holds [item] for its time; a hint until its hazard has passed.
  Future<void> _holdFor(_SlotItem item) {
    final done = _holding = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    final isPast = item.isPast;
    if (isPast == null) {
      if (_cutShort) {
        finish();
      } else {
        _holdTimer = Timer(_hold, finish);
      }
    } else {
      final maxChecks = (kHintMaxHold * 1000) ~/ _hintCheck.inMilliseconds;
      // Kept in [_holdTimer], so leaving the screen stops it too.
      _holdTimer = Timer.periodic(_hintCheck, (t) {
        if (!mounted || isPast() || t.tick >= maxChecks || done.isCompleted) {
          t.cancel();
          finish();
        }
      });
    }
    return done.future;
  }

  /// One pill after the other: in, hold, out.
  Future<void> _next() async {
    while (_waiting.isNotEmpty && _roofHold == null) {
      if (!mounted) return;
      final item = _waiting.removeFirst();
      _cutShort = false;
      setState(() => _current = item);
      SemanticsService.sendAnnouncement(
        View.of(context),
        item.spoken,
        Directionality.of(context),
      );
      await _show.forward(from: 0);
      if (!mounted) return;
      if (item.coins case (final e, final key)) {
        widget.onCoins?.call(e, rectOf(key));
      }
      await _holdFor(item);
      if (!mounted) return;
      await _show.reverse();
    }
    if (mounted) setState(() => _current = null);
  }

  @override
  Widget build(BuildContext context) {
    final item = _current;
    if (item == null) return const SizedBox.shrink();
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
          child: KeyedSubtree(key: ObjectKey(item), child: item.pill),
        ),
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile();

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: Palette.success,
      borderRadius: BorderRadius.circular(6),
    ),
    child: const Icon(Icons.check_rounded, size: 18, color: Palette.uiInk),
  );
}

/// The Spare helmet toast's 24 helmet tile with the shield icon.
class _HelmetTile extends StatelessWidget {
  const _HelmetTile();

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: Palette.helmet,
      borderRadius: BorderRadius.circular(6),
    ),
    child: const Icon(Icons.shield_rounded, size: 16, color: Palette.uiInk),
  );
}

/// The hint pill's 28 warning circle with the hazard's glyph in ink.
class _GlyphTile extends StatelessWidget {
  const _GlyphTile(this.glyph);

  final IconData glyph;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      color: Palette.warning,
      shape: BoxShape.circle,
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: Icon(glyph, size: 16, color: Palette.uiInk),
  );
}
