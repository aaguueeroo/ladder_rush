import 'dart:math' as math;
import 'dart:ui';

import '../config.dart';
import '../palette.dart';
import '../spawner.dart';
import 'entity.dart';
import 'player.dart';

// Every paint and path is built once: these are drawn on every frame.
final _paint = Paint();

Paint _fill(Color c) => _paint..color = c;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round;

final _slatPaint = _stroke(Palette.shutterSlat, 3);
final _fanPaint = _stroke(Palette.acBody, 5);
final _grillPaint = _stroke(Palette.acGrill, 2);
final _balconyRailPaint = _stroke(Palette.balconyRail, 3);
final _gapRailPaint = _stroke(Palette.rail, 5);
final _gapRungPaint = _stroke(Palette.rung, 4);
final _gapStripePaint = _stroke(Palette.gapStripe, 4);
final _inkPaint2 = _stroke(Palette.uiInk, 2);
final _inkPaint3 = _stroke(Palette.uiInk, 3);

const _shutterLeft = Rect.fromLTWH(-62, -42, 56, 84);
const _shutterRight = Rect.fromLTWH(6, -42, 56, 84);

Path _lines(List<(Offset, Offset)> lines) {
  final path = Path();
  for (final (a, b) in lines) {
    path
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
  }
  return path;
}

final _slats = _lines([
  for (final r in [_shutterLeft, _shutterRight])
    for (var y = r.top + 8; y < r.bottom - 4; y += 9)
      (Offset(r.left + 5, y), Offset(r.right - 5, y)),
]);

/// Fan blades around the hub, at rest. Rotated as a whole when drawn.
final _fanBlades = _lines([
  for (var i = 0; i < 3; i++)
    (
      Offset.zero,
      Offset(
        math.cos(i * 2 * math.pi / 3) * 14,
        math.sin(i * 2 * math.pi / 3) * 14,
      ),
    ),
]);

final _acGrill = _lines([
  for (var y = -16.0; y < 18; y += 6) (Offset(16, y), Offset(26, y)),
]);

final _balconyPots = Path()
  ..addRect(const Rect.fromLTWH(-37, 2, 14, 16))
  ..addRect(const Rect.fromLTWH(-7, 2, 14, 16))
  ..addRect(const Rect.fromLTWH(23, 2, 14, 16));
final _balconyPlants = Path()
  ..addOval(Rect.fromCircle(center: const Offset(-30, -4), radius: 11))
  ..addOval(Rect.fromCircle(center: const Offset(0, -4), radius: 11))
  ..addOval(Rect.fromCircle(center: const Offset(30, -4), radius: 11));
final _balconyPlantsDark = Path()
  ..addOval(Rect.fromCircle(center: const Offset(-35, -10), radius: 6))
  ..addOval(Rect.fromCircle(center: const Offset(-5, -10), radius: 6))
  ..addOval(Rect.fromCircle(center: const Offset(25, -10), radius: 6));
final _balconyRail = _lines([
  (const Offset(-46, -14), const Offset(46, -14)),
  for (var x = -44.0; x <= 44; x += 11) (Offset(x, -14), Offset(x, 18)),
]);

const _gapHalf = kLadderWidth / 2;
const _gapLength = 72.0;
final _gapStubs = _lines([
  (
    const Offset(-_gapHalf, -_gapLength / 2),
    const Offset(-_gapHalf - 6, -_gapLength / 2 + 12),
  ),
  (
    const Offset(_gapHalf, -_gapLength / 2),
    const Offset(_gapHalf + 5, -_gapLength / 2 + 10),
  ),
  (
    const Offset(-_gapHalf, _gapLength / 2),
    const Offset(-_gapHalf - 4, _gapLength / 2 - 12),
  ),
  (
    const Offset(_gapHalf, _gapLength / 2),
    const Offset(_gapHalf + 7, _gapLength / 2 - 10),
  ),
]);
final _gapStripes = _lines([
  for (var i = 0; i < 4; i++)
    (
      Offset(-10, -_gapLength / 2 + 10 + i * 15.0),
      Offset(10, -_gapLength / 2 + 10 + i * 15.0 + 8),
    ),
]);

final _brows = _lines([
  (const Offset(-7, -19), const Offset(-2, -17)),
  (const Offset(7, -19), const Offset(2, -17)),
]);

final _potBody = Path()
  ..moveTo(-11, -6)
  ..lineTo(11, -6)
  ..lineTo(8, 12)
  ..lineTo(-8, 12)
  ..close();

final _warningSign = Path()
  ..moveTo(0, -14)
  ..lineTo(14, 11)
  ..lineTo(-14, 11)
  ..close();

final _pigeonBeak = Path()
  ..moveTo(20, -8)
  ..lineTo(27, -6)
  ..lineTo(20, -4)
  ..close();

/// The wing fully raised; drawn scaled vertically by the flap.
final _pigeonWing = Path()
  ..moveTo(-8, 0)
  ..lineTo(6, 0)
  ..lineTo(-4, -18)
  ..close();

/// Shutters, AC units and balconies: something solid over the ladder.
/// The only way past is another ladder.
class Blocker extends Entity with Hazard {
  Blocker(this.kind, int lane, double h) : super(lane: lane, h: h);

  final SpawnKind kind;

  @override
  Size get hitSize => switch (kind) {
    SpawnKind.balcony => const Size(70, 50),
    SpawnKind.acUnit => const Size(56, 44),
    _ => const Size(70, 70),
  };

  @override
  Color get debrisColor => switch (kind) {
    SpawnKind.acUnit => Palette.acBody,
    SpawnKind.balcony => Palette.balconyFloor,
    _ => Palette.shutter,
  };

  @override
  bool hits(Player player) => true;

  @override
  String get deathMessage => switch (kind) {
    SpawnKind.acUnit => 'Head-first into an air conditioner',
    SpawnKind.balcony => 'Crashed into a balcony',
    _ => 'Smacked by open shutters',
  };

  @override
  void render(Canvas canvas) {
    switch (kind) {
      case SpawnKind.acUnit:
        _drawAc(canvas);
      case SpawnKind.balcony:
        _drawBalcony(canvas);
      default:
        _drawShutters(canvas);
    }
  }

  static final _shutterLeftShape = RRect.fromRectAndRadius(
    _shutterLeft,
    const Radius.circular(3),
  );
  static final _shutterRightShape = RRect.fromRectAndRadius(
    _shutterRight,
    const Radius.circular(3),
  );
  static final _acBodyShape = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-32, -26, 64, 50),
    const Radius.circular(5),
  );

  void _drawShutters(Canvas canvas) {
    // Lit window behind with both shutters swung wide over the ladder.
    canvas.drawRect(
      const Rect.fromLTWH(-34, -44, 68, 88),
      _fill(Palette.windowFrame),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-28, -38, 56, 76),
      _fill(Palette.glassLit),
    );
    _fill(Palette.shutter);
    canvas.drawRRect(_shutterLeftShape, _paint);
    canvas.drawRRect(_shutterRightShape, _paint);
    canvas.drawPath(_slats, _slatPaint);
    canvas.drawRect(const Rect.fromLTWH(-36, 42, 72, 8), _fill(Palette.ledge));
  }

  void _drawAc(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(-30, 20, 60, 6),
      _fill(Palette.ledgeShadow),
    );
    canvas.drawRRect(_acBodyShape, _fill(Palette.acBody));
    canvas.drawCircle(const Offset(-6, -1), 17, _fill(Palette.acGrill));
    // Spinning fan.
    canvas
      ..save()
      ..translate(-6, -1)
      ..rotate(game.elapsed * 12)
      ..drawPath(_fanBlades, _fanPaint)
      ..restore();
    canvas.drawPath(_acGrill, _grillPaint);
    // Drip.
    final drip = (game.elapsed * 1.3) % 1;
    canvas
      ..save()
      ..translate(20, 26 + drip * 30)
      ..drawCircle(Offset.zero, 2.5, _fill(Palette.acDrip))
      ..restore();
  }

  void _drawBalcony(Canvas canvas) {
    // Floor slab, railing, plants.
    canvas.drawRect(
      const Rect.fromLTWH(-46, 18, 92, 10),
      _fill(Palette.balconyFloor),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-46, 28, 92, 4),
      _fill(Palette.ledgeShadow),
    );
    canvas.drawPath(_balconyPots, _fill(Palette.pot));
    canvas.drawPath(_balconyPlants, _fill(Palette.plant));
    canvas.drawPath(_balconyPlantsDark, _fill(Palette.plantDark));
    canvas.drawPath(_balconyRail, _balconyRailPaint);
  }
}

/// Missing rungs. Jump over (swipe up) or take another ladder.
class Gap extends Entity with Hazard {
  Gap(int lane, double h) : super(lane: lane, h: h, priority: 1);

  static const length = _gapLength;

  @override
  Size get hitSize => const Size(40, length - 24);

  @override
  Color get debrisColor => Palette.rail;

  @override
  bool hits(Player player) => !player.isAirborne;

  @override
  String get deathMessage => 'Missed the rungs and slipped';

  @override
  void render(Canvas canvas) {
    // Broken rail stubs bent outward at both ends, one dangling rung, and
    // hazard stripes on the wall so it reads at speed.
    canvas.drawPath(_gapStubs, _gapRailPaint);
    canvas.drawLine(
      const Offset(_gapHalf, _gapLength / 2 - 2),
      const Offset(_gapHalf - 18, _gapLength / 2 - 24),
      _gapRungPaint,
    );
    canvas.drawPath(_gapStripes, _gapStripePaint);
  }
}

/// A neighbour leans out of their window, winds up and drops a flower pot
/// straight down the ladder.
class PotThrower extends Entity {
  PotThrower(int lane, double h) : super(lane: lane, h: h, priority: 2);

  double _timer = 0;
  bool _thrown = false;

  static const windup = 0.55;

  @override
  Size get hitSize => Size.zero;

  @override
  bool get isActive => false;

  @override
  Color get debrisColor => Palette.windowFrame;

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.isPlaying) return;
    // Wake up once on screen, near the top.
    if (screenY > game.viewHeight * 0.06) _timer += dt;
    if (!_thrown && _timer >= windup) {
      _thrown = true;
      game.world.add(Pot(lane, h - 30));
    }
  }

  @override
  void render(Canvas canvas) {
    // Open window.
    canvas.drawRect(
      const Rect.fromLTWH(-34, -44, 68, 88),
      _fill(Palette.windowFrame),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-28, -38, 56, 76),
      _fill(Palette.potThrowerRoom),
    );
    final lean = (_timer / windup).clamp(0.0, 1.0);
    // Person leaning out: the body leans 6, the head 8, the pot 10.
    canvas
      ..save()
      ..translate(0, -lean * 6)
      ..drawRect(const Rect.fromLTWH(-16, -6, 32, 40), _fill(Palette.curtainC))
      ..translate(0, -lean * 2)
      ..drawCircle(const Offset(0, -16), 11, _fill(Palette.skin))
      ..drawArc(_hairArc, math.pi, math.pi, true, _fill(Palette.potThrowerHair))
      // Angry eyebrows.
      ..drawPath(_brows, _inkPaint2);
    // Pot held overhead.
    if (!_thrown) _drawPot(canvas, 0, -34 - lean * 2);
    canvas.restore();
    // Warning sign, flashing.
    if (!_thrown && (game.elapsed * 8).floor().isEven) {
      _drawWarning(canvas, 0, -70);
    }
    canvas.drawRect(const Rect.fromLTWH(-36, 42, 72, 8), _fill(Palette.ledge));
  }

  static final _hairArc = Rect.fromCircle(
    center: const Offset(0, -18),
    radius: 12,
  );
}

void _drawPot(Canvas canvas, double x, double y, [double angle = 0]) {
  canvas
    ..save()
    ..translate(x, y)
    ..rotate(angle)
    ..drawCircle(const Offset(0, -12), 10, _fill(Palette.plant))
    ..drawCircle(const Offset(-6, -16), 6, _fill(Palette.plantDark))
    ..drawPath(_potBody, _fill(Palette.pot))
    ..drawRect(const Rect.fromLTWH(-13, -8, 26, 5), _fill(Palette.potRim))
    ..restore();
}

void _drawWarning(Canvas canvas, double x, double y) {
  canvas
    ..save()
    ..translate(x, y)
    ..drawPath(_warningSign, _fill(Palette.warning))
    ..drawPath(_warningSign, _inkPaint2)
    ..drawLine(const Offset(0, -5), const Offset(0, 3), _inkPaint3)
    ..drawCircle(const Offset(0, 7), 1.8, _fill(Palette.uiInk))
    ..restore();
}

/// A falling flower pot. Falls faster than you climb.
class Pot extends Entity with Hazard {
  Pot(int lane, double h) : super(lane: lane, h: h, priority: 6);

  double _fall = 120;
  double _spin = 0;

  @override
  Size get hitSize => const Size(26, 30);

  @override
  Color get debrisColor => Palette.pot;

  @override
  bool hits(Player player) => true;

  @override
  String get deathMessage => 'Bonked by a flower pot';

  @override
  void update(double dt) {
    if (game.isPlaying) {
      _fall = math.min(_fall + 900 * dt, 420);
      h -= _fall * dt;
      _spin += dt * 3;
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) => _drawPot(canvas, 0, 0, _spin);
}

/// Flies across all three ladders. Duck (swipe down) to let it pass.
class Pigeon extends Entity with Hazard {
  Pigeon(double h, {required this.fromLeft})
    : super(lane: 1, h: h, priority: 6) {
    x0 = fromLeft ? -40 : kDesignWidth + 40;
  }

  final bool fromLeft;

  static const warnTime = 0.9;
  static const flySpeed = 300.0;

  /// The pigeon waits until its row reaches the screen, flashes a warning
  /// at the edge, then flies straight across at head height. It crosses
  /// every ladder, so ducking is the only way out.
  bool _active = false;
  double _warn = 0;

  @override
  Size get hitSize => const Size(36, 22);

  @override
  Color get debrisColor => Palette.pigeon;

  @override
  bool hits(Player player) => !player.isDucking;

  @override
  String get deathMessage => 'Ambushed by a pigeon';

  bool get _warning => _active && _warn < warnTime;

  @override
  void update(double dt) {
    if (game.isPlaying) {
      if (!_active && screenY > 0) _active = true;
      if (_active) {
        // Hold at the climber's head height on screen.
        h = game.distance + 14 + math.sin(game.elapsed * 6) * 4;
        if (_warn < warnTime) {
          _warn += dt;
        } else {
          x0 += (fromLeft ? 1 : -1) * flySpeed * dt;
          if (x0 < -80 || x0 > kDesignWidth + 80) removeFromParent();
        }
      }
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final dir = fromLeft ? 1.0 : -1.0;
    final flap = math.sin(game.elapsed * 22);
    canvas.save();
    canvas.scale(dir, 1);
    canvas.drawOval(
      const Rect.fromLTWH(-16, -8, 30, 17),
      _fill(Palette.pigeon),
    );
    canvas.drawCircle(const Offset(14, -6), 7, _fill(Palette.pigeonNeck));
    canvas.drawCircle(const Offset(15, -8), 6, _fill(Palette.pigeon));
    canvas.drawCircle(const Offset(17, -9), 1.6, _fill(Palette.uiInk));
    canvas.drawPath(_pigeonBeak, _fill(Palette.warning));
    if (flap != 0) {
      canvas
        ..translate(0, -4)
        ..scale(1, flap)
        ..drawPath(_pigeonWing, _fill(Palette.pigeonWing));
    }
    canvas.restore();
    // Edge warning before it swoops in.
    if (_warning && (game.elapsed * 8).floor().isEven) {
      _drawWarning(canvas, fromLeft ? 62 : -62, 0);
    }
  }
}
