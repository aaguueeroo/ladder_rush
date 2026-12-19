import 'dart:math' as math;
import 'dart:ui';

import '../palette.dart';
import '../shop.dart';

/// Draws a climber in any [ClimberLook], seen from behind on a ladder:
/// the game's [Player] and the shop's preview use this same art. The
/// canvas origin is the climber's centre, in design units.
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

  /// The climber in [look], ink outline first. [phase] drives the
  /// climbing arms and legs; [helmet] draws the helmet power-up.
  void draw(
    Canvas canvas,
    ClimberLook look, {
    double phase = 0,
    bool ducking = false,
    bool helmet = false,
  }) {
    final duckK = ducking ? 1.0 : 0.0;
    for (final ink in const [true, false]) {
      _drawPass(
        canvas,
        look,
        phase: phase,
        duckK: duckK,
        hasShield: helmet,
        ink: ink,
      );
    }
  }

  /// The climber in its [look]; with [ink], the same shapes a little
  /// bigger in ink, as its outline.
  void _drawPass(
    Canvas canvas,
    ClimberLook l, {
    required double phase,
    required double duckK,
    required bool hasShield,
    required bool ink,
  }) {
    final s = math.sin(phase * math.pi);
    final armA = s * 9;
    final armB = -s * 9;
    final grow = ink ? _outline : 0.0;
    final dotGrow = ink ? 1.5 : 0.0;
    Color c(Color colour) => ink ? Palette.uiInk : colour;

    _legPaint
      ..color = c(l.overallsDark)
      ..strokeWidth = 8 + grow;
    _armPaint
      ..color = c(l.shirt)
      ..strokeWidth = 7 + grow;

    // Seen from behind, climbing: legs, body, arms reaching up, head.
    _drawLimb(canvas, -7, 10, -9, 26 + armB * 0.6, _legPaint);
    _drawLimb(canvas, 7, 10, 9, 26 + armA * 0.6, _legPaint);
    _p.color = c(l.boots);
    _dot(canvas, -9, 27 + armB * 0.6, 4.5 + dotGrow);
    _dot(canvas, 9, 27 + armA * 0.6, 4.5 + dotGrow);

    // Arms reaching for rungs.
    final reach = duckK > 0 ? 6.0 : 0.0;
    if (ink) {
      // Arms and head are outlined first, so the torso's fill sits on top.
      _drawLimb(canvas, -11, -10, -17, -26 + armA + reach, _armPaint);
      _drawLimb(canvas, 11, -10, 17, -26 + armB + reach, _armPaint);
      _dot(canvas, -17, -27 + armA + reach, 4 + dotGrow);
      _dot(canvas, 17, -27 + armB + reach, 4 + dotGrow);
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

    _drawLimb(canvas, -11, -10, -17, -26 + armA + reach, _armPaint);
    _drawLimb(canvas, 11, -10, 17, -26 + armB + reach, _armPaint);
    _p.color = l.skin;
    _dot(canvas, -17, -27 + armA + reach, 4);
    _dot(canvas, 17, -27 + armB + reach, 4);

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
