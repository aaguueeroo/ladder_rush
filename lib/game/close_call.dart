import 'config.dart';

/// The move that gets past a hazard.
enum Dodge { lane, jump, duck }

/// Whether a dodge made [secondsBefore] seconds before the hazard reached
/// the climber was late enough to be a close call; Agility makes the
/// windows [factor] times wider.
bool isCloseCall(Dodge dodge, double secondsBefore, {double factor = 1}) {
  if (secondsBefore < 0) return false;
  return secondsBefore <=
      factor *
          switch (dodge) {
            Dodge.lane => kCloseCallLaneWindow,
            Dodge.jump => kCloseCallJumpWindow,
            Dodge.duck => kCloseCallDuckWindow,
          };
}

/// The close-call combo: each close call within [kComboWindow] s of the
/// previous one raises it, up to [kMaxCombo]; after that it is over.
class Combo {
  int _count = 0;
  double _last = double.negativeInfinity;

  /// Counts a close call at [now] (seconds); returns the new combo, 1 for
  /// the first of a chain.
  int register(double now) {
    _count = now - _last <= kComboWindow ? (_count + 1).clamp(1, kMaxCombo) : 1;
    _last = now;
    return _count;
  }

  /// The combo at [now]: 0 once the window has run out.
  int valueAt(double now) => now - _last <= kComboWindow ? _count : 0;

  /// Seconds left before the combo runs out at [now].
  double timeLeft(double now) =>
      (kComboWindow - (now - _last)).clamp(0.0, kComboWindow);

  void reset() {
    _count = 0;
    _last = double.negativeInfinity;
  }
}
