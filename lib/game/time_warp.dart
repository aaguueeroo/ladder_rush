import 'dart:math' as math;

import 'config.dart';

/// How fast game time runs against real time: hit-stops, the slow motion
/// after a fall and the tutorial's slow motion. Pure, stepped with real
/// seconds; the game scales its gameplay `dt` by [step]'s result, never
/// the Flutter UI.
class TimeWarp {
  double _stop = 0;

  /// Death slow motion: seconds left at [kDeathSlowMo], then recovering.
  double _slowLeft = 0;
  double _recoverLeft = 0;

  /// The tutorial's factor, eased toward its target.
  double _tutorial = 1;

  /// Eases to [kTutorialSlowMo] over [kTutorialSlowInTime] when true, back
  /// to 1 over [kTutorialSlowOutTime] when false.
  bool tutorialSlow = false;

  /// Freezes the world for [seconds] (real time).
  void hitStop(double seconds) => _stop = math.max(_stop, seconds);

  /// 0.35x for 450 ms, then back to 1x over 200 ms.
  void deathSlowMo() {
    _slowLeft = kDeathSlowMoTime;
    _recoverLeft = kDeathSlowMoRecoverTime;
  }

  void reset() {
    _stop = _slowLeft = _recoverLeft = 0;
    _tutorial = 1;
    tutorialSlow = false;
  }

  /// Advances by [realDt] real seconds; returns the scale for this frame.
  double step(double realDt) {
    if (tutorialSlow) {
      _tutorial = math.max(
        kTutorialSlowMo,
        _tutorial - realDt * (1 - kTutorialSlowMo) / kTutorialSlowInTime,
      );
    } else {
      _tutorial = math.min(
        1,
        _tutorial + realDt * (1 - kTutorialSlowMo) / kTutorialSlowOutTime,
      );
    }
    if (_stop > 0) {
      _stop = math.max(0, _stop - realDt);
      return 0;
    }
    var death = 1.0;
    if (_slowLeft > 0) {
      _slowLeft = math.max(0, _slowLeft - realDt);
      death = kDeathSlowMo;
    } else if (_recoverLeft > 0) {
      _recoverLeft = math.max(0, _recoverLeft - realDt);
      final t = 1 - _recoverLeft / kDeathSlowMoRecoverTime;
      death = kDeathSlowMo + (1 - kDeathSlowMo) * t;
    }
    return death * _tutorial;
  }
}
