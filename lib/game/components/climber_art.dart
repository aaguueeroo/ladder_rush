import 'dart:math' as math;
import 'dart:ui';

import '../palette.dart';
import '../shop.dart';

/// What the climber is doing, for its hands and feet.
enum ClimberPose {
  /// Hand over hand up the window frames, alternating with the phase.
  climb,

  /// A sideways leap to the next column.
  leap,

  /// In the air, reaching for the next hold.
  jump,

  /// Pressed flat to the wall.
  duck,

  /// Knocked off the wall, arms and legs in a star.
  fall,

  /// On a rooftop, both hands up.
  cheer,

  /// Out of grip: one hand up on the hold, the other arm and both legs
  /// dangling.
  hang,

  /// Under the Glider's wing: both hands up on its bar, legs together
  /// trailing.
  glide,
}

/// Draws a climber in any [ClimberLook], seen from behind, flat against
/// the wall: the game's [Player] and the shop's preview use this same art.
/// The canvas origin is the climber's centre, in design units.
///
/// The poses move only the hands and feet: shoulders stay at (±11, −10)
/// and hips at (±7, 10), so headgear, stripes and the helmet stay put.
class ClimberArt {
  // Paints and paths are built once: the climber is drawn every frame.
  final _p = Paint();
  final _limb = Path();
  final _legPaint = _limbPaint(8);
  final _armPaint = _limbPaint(7);

  /// The ink outline is the shape drawn first in ink, this much wider.
  static const _outline = 2.5;

  static final _torso = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-12, -14, 24, 28),
    const Radius.circular(8),
  );
  static final _torsoInk = _torso.inflate(_outline / 2);
  static final _bib = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-11, -2, 22, 16),
    const Radius.circular(5),
  );
  static final _hair = Rect.fromCircle(
    center: const Offset(0, -23),
    radius: 9.5,
  );
  static final _helmet = Rect.fromCircle(
    center: const Offset(0, -23),
    radius: 11,
  );
  static final _helmetInk = _helmet.inflate(1.5);
  static Paint _limbPaint(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  // Where the hands (centres) and feet (ends of the legs) are, set by
  // [_pose] for both passes.
  double _lhx = 0, _lhy = 0, _rhx = 0, _rhy = 0;
  double _lfx = 0, _lfy = 0, _rfx = 0, _rfy = 0;

  /// The climber in [look], ink outline first, in [pose]. [phase] drives
  /// the climbing arms and legs; [leapDir] is the side a leap goes to
  /// (-1 left, 1 right); [helmet] draws the helmet power-up; [handShake]
  /// moves both hands sideways (a tired grip).
  void draw(
    Canvas canvas,
    ClimberLook look, {
    ClimberPose pose = ClimberPose.climb,
    double phase = 0,
    int leapDir = 1,
    bool helmet = false,
    double handShake = 0,
  }) {
    _pose(pose, phase, leapDir.toDouble());
    _lhx += handShake;
    _rhx += handShake;
    for (final ink in const [true, false]) {
      _drawPass(canvas, look, hasShield: helmet, ink: ink);
    }
  }

  void _set(
    double lhx,
    double lhy,
    double rhx,
    double rhy,
    double lfx,
    double lfy,
    double rfx,
    double rfy,
  ) {
    _lhx = lhx;
    _lhy = lhy;
    _rhx = rhx;
    _rhy = rhy;
    _lfx = lfx;
    _lfy = lfy;
    _rfx = rfx;
    _rfy = rfy;
  }

  /// Places the hands and feet for [pose]; [d] is the leap's side.
  void _pose(ClimberPose pose, double phase, double d) {
    switch (pose) {
      case ClimberPose.climb:
        // Hands wide on the frame, knees out against the wall.
        final s = math.sin(phase * math.pi) * 9;
        _set(-19, -27 + s, 19, -27 - s, -11, 26 - s * 0.6, 11, 26 + s * 0.6);
      case ClimberPose.leap:
        // The leading hand and foot on the side it moves to.
        final lead = d < 0;
        _set(
          lead ? -27 : -15,
          lead ? -20 : -24,
          lead ? 15 : 27,
          lead ? -24 : -20,
          lead ? -13 : -6,
          lead ? 22 : 29,
          lead ? 6 : 13,
          lead ? 29 : 22,
        );
      case ClimberPose.jump:
        _set(-12, -38, 12, -38, -8, 20, 8, 20);
      case ClimberPose.duck:
        _set(-22, -16, 22, -16, -12, 24, 12, 24);
      case ClimberPose.fall:
        _set(-24, -30, 24, -26, -15, 28, 15, 24);
      case ClimberPose.cheer:
        _set(-18, -40, 18, -40, -9, 28, 9, 28);
      case ClimberPose.hang:
        _set(-10, -40, 14, 4, -6, 30, 6, 30);
      case ClimberPose.glide:
        _set(-12, -38, 12, -38, -4, 30, 4, 30);
    }
  }

  /// The climber in its [look]; with [ink], the same shapes a little
  /// bigger in ink, as its outline.
  void _drawPass(
    Canvas canvas,
    ClimberLook l, {
    required bool hasShield,
    required bool ink,
  }) {
    final grow = ink ? _outline : 0.0;
    final dotGrow = ink ? 1.5 : 0.0;
    Color c(Color colour) => ink ? Palette.uiInk : colour;

    _legPaint
      ..color = c(l.overallsDark)
      ..strokeWidth = 8 + grow;
    _armPaint
      ..color = c(l.shirt)
      ..strokeWidth = 7 + grow;

    // Seen from behind: legs, body, arms, head.
    _drawLimb(canvas, -7, 10, _lfx, _lfy, _legPaint);
    _drawLimb(canvas, 7, 10, _rfx, _rfy, _legPaint);
    _p.color = c(l.boots);
    _dot(canvas, _lfx, _lfy + 1, 4.5 + dotGrow);
    _dot(canvas, _rfx, _rfy + 1, 4.5 + dotGrow);

    if (ink) {
      // Arms and head are outlined first, so the torso's fill sits on top.
      _drawArms(canvas);
      _dot(canvas, _lhx, _lhy, 4 + dotGrow);
      _dot(canvas, _rhx, _rhy, 4 + dotGrow);
      canvas.drawRRect(_torsoInk, _p);
      if (hasShield || l.headgear != null) {
        canvas.drawArc(_helmetInk, math.pi, math.pi, true, _p);
      }
      canvas.drawCircle(const Offset(0, -22), 9 + dotGrow, _p);
      return;
    }

    // Torso.
    _p.color = l.shirt;
    canvas.drawRRect(_torso, _p);
    final stripe = l.stripe;
    if (stripe != null) {
      _p.color = stripe;
      canvas.drawRect(const Rect.fromLTWH(-12, -9, 24, 3), _p);
    }
    _p.color = l.overalls;
    canvas.drawRRect(_bib, _p);
    canvas.drawRect(const Rect.fromLTWH(-9, -14, 4, 14), _p);
    canvas.drawRect(const Rect.fromLTWH(5, -14, 4, 14), _p);
    if (stripe != null) {
      _p.color = stripe;
      canvas.drawRect(const Rect.fromLTWH(-11, 6, 22, 3), _p);
    }

    _drawArms(canvas);
    _p.color = l.skin;
    _dot(canvas, _lhx, _lhy, 4);
    _dot(canvas, _rhx, _rhy, 4);

    // Head: back of the head, then the helmet power-up, or the climber's
    // own headgear, or hair with a highlight.
    canvas.drawCircle(const Offset(0, -22), 9, _p);
    final headgear = l.headgear;
    if (hasShield) {
      _p.color = Palette.helmet;
      canvas.drawArc(_helmet, math.pi, math.pi, true, _p);
      canvas.drawRect(const Rect.fromLTWH(-13, -24, 26, 3), _p);
    } else if (headgear != null) {
      _p.color = headgear;
      canvas.drawArc(_helmet, math.pi, math.pi, true, _p);
      final visor = l.visor;
      if (visor != null) {
        _p.color = visor;
        canvas.drawRect(const Rect.fromLTWH(-9, -26, 18, 3), _p);
      }
      _p.color = Palette.uiCream;
      _dot(canvas, -3, -29, 2);
    } else {
      _p.color = l.hair;
      canvas.drawArc(_hair, math.pi, math.pi, true, _p);
      _p.color = Palette.uiCream;
      _dot(canvas, -3, -27, 2);
    }
  }

  /// Both arms, from the shoulders to just past the hands' centres.
  void _drawArms(Canvas canvas) {
    _drawLimb(canvas, -11, -10, _lhx, _lhy + 1, _armPaint);
    _drawLimb(canvas, 11, -10, _rhx, _rhy + 1, _armPaint);
  }

  void _drawLimb(
    Canvas c,
    double ax,
    double ay,
    double bx,
    double by,
    Paint p,
  ) {
    _limb
      ..reset()
      ..moveTo(ax, ay)
      ..lineTo(bx, by);
    c.drawPath(_limb, p);
  }

  /// A filled circle of [_p] at (x, y).
  void _dot(Canvas c, double x, double y, double radius) {
    c
      ..save()
      ..translate(x, y)
      ..drawCircle(Offset.zero, radius, _p)
      ..restore();
  }
}
