import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../services/feedback.dart';
import '../config.dart';
import '../fall_cause.dart';
import '../palette.dart';
import '../spawner.dart';
import '../zone_hazards.dart';
import 'entity.dart';
import 'particles.dart';
import 'player.dart';

part 'zone_hazard_entities.dart';

// Every paint and path is built once: these are drawn on every frame.
final _paint = Paint();

Paint _fill(Color c) => _paint..color = c;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// World art rules: hazards get an ink outline (each shape drawn first in
/// ink, 2.5 wider) and a hard drop shadow; decoration gets neither.
const _outline = 2.5;
const _shadowOffset = Offset(3, 5);
final _shadowPaint = Paint()..color = Palette.hazardShadow;
final _outlinePaint = _stroke(Palette.uiInk, _outline * 2);

final _slatPaint = _stroke(Palette.shutterSlat, 3);
final _fanPaint = _stroke(Palette.acBody, 5);
final _grillPaint = _stroke(Palette.acGrill, 2);
final _balconyRailPaint = _stroke(Palette.balconyRail, 3);
final _balconyRailInk = _stroke(Palette.uiInk, 3 + _outline);
final _gapRailPaint = _stroke(Palette.rail, 5);
final _gapRungPaint = _stroke(Palette.rung, 4);
final _gapStripePaint = _stroke(Palette.gapStripe, 5);
final _gapStripeInk = _stroke(Palette.uiInk, 5 + _outline);
final _inkPaint2 = _stroke(Palette.uiInk, 2);
final _inkPaint3 = _stroke(Palette.uiInk, 3);
final _signArrowPaint = _stroke(Palette.uiInk, 3);
final _ringPaint = _stroke(Palette.danger, 3);
final _warningInk = _stroke(Palette.uiInk, 2);

final _danger = AlphaRamp.of(Palette.danger);
final _warningFill = AlphaRamp.of(Palette.warning);
final _ink = AlphaRamp.of(Palette.uiInk);
final _vapour = AlphaRamp.of(Palette.uiCream);

/// 0.9 to 1.15 and back at [kWarningPulseHz]: warnings pulse, never blink.
double _pulse(double t, double lo, double hi) =>
    lo + (hi - lo) * (0.5 + 0.5 * math.sin(t * kWarningPulseHz * 2 * math.pi));

const _shutterLeft = Rect.fromLTWH(-62, -42, 56, 84);
const _shutterRight = Rect.fromLTWH(6, -42, 56, 84);
const _windowFrame = Rect.fromLTWH(-34, -44, 68, 88);
const _windowGlass = Rect.fromLTWH(-28, -38, 56, 76);
const _ledge = Rect.fromLTWH(-36, 42, 72, 8);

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

/// Closed shutters lie flat over the window glass.
const _closedLeft = Rect.fromLTWH(-28, -38, 27, 76);
const _closedRight = Rect.fromLTWH(1, -38, 27, 76);
final _closedSlats = _lines([
  for (final r in [_closedLeft, _closedRight])
    for (var y = r.top + 8; y < r.bottom - 4; y += 9)
      (Offset(r.left + 4, y), Offset(r.right - 4, y)),
]);

/// The window and its ledge: the part of a shuttered window that is always
/// there, outlined because the shutters are a hazard.
final _windowSilhouette = Path()
  ..addRect(_windowFrame)
  ..addRect(_ledge);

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
const _balconySlab = Rect.fromLTWH(-46, 18, 92, 10);
final _balconySilhouette = Path()
  ..addRect(_balconySlab)
  ..addPath(_balconyPlants, Offset.zero)
  ..addPath(_balconyPots, Offset.zero);

const _gapHalf = kLadderWidth / 2;
const _gapLength = 72.0;
const _gapHole = Rect.fromLTRB(
  -_gapHalf,
  -_gapLength / 2,
  _gapHalf,
  _gapLength / 2,
);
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

/// The "jump" sign one floor below a gap, 44 left of the ladder.
final _jumpSign = RRect.fromRectAndRadius(
  Rect.fromCenter(
    center: const Offset(-44, kFloorHeight),
    width: 22,
    height: 22,
  ),
  const Radius.circular(5),
);
final _jumpArrow = _lines([
  (const Offset(-44, kFloorHeight + 6), const Offset(-44, kFloorHeight - 6)),
  (const Offset(-49, kFloorHeight - 1), const Offset(-44, kFloorHeight - 6)),
  (const Offset(-39, kFloorHeight - 1), const Offset(-44, kFloorHeight - 6)),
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
const _potRim = Rect.fromLTWH(-13, -8, 26, 5);
final _potSilhouette = Path()
  ..addPath(_potBody, Offset.zero)
  ..addRect(_potRim)
  ..addOval(Rect.fromCircle(center: const Offset(0, -12), radius: 10))
  ..addOval(Rect.fromCircle(center: const Offset(-6, -16), radius: 6));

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
const _pigeonBody = Rect.fromLTWH(-16, -8, 30, 17);
final _pigeonSilhouette = Path()
  ..addOval(_pigeonBody)
  ..addOval(Rect.fromCircle(center: const Offset(14, -6), radius: 7))
  ..addPath(_pigeonBeak, Offset.zero);

/// The pigeon's flight line: dots at head height across the whole screen,
/// in screen x.
final _flightLine = () {
  final path = Path();
  for (var x = 7.0; x < kDesignWidth; x += 14) {
    path.addOval(Rect.fromCircle(center: Offset(x, 0), radius: 3));
  }
  return path;
}();
final _flightLinePaint = Paint()..color = Palette.warning.withAlpha(115);

/// Draws [shape] as a hazard: its shadow, then its ink outline.
void _hazardBase(Canvas canvas, Path shape) {
  canvas
    ..save()
    ..translate(_shadowOffset.dx, _shadowOffset.dy)
    ..drawPath(shape, _shadowPaint)
    ..restore()
    ..drawPath(shape, _outlinePaint);
}

/// Shutters, AC units and balconies: something solid over the ladder.
/// The only way past is another ladder.
class Blocker extends Entity with Hazard {
  Blocker(this.kind, int lane, double h) : super(lane: lane, h: h);

  final SpawnKind kind;

  /// Shutters only: seconds since they started to swing open, or null
  /// while still closed.
  double? _openFor;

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
  Dodge get dodge => Dodge.lane;

  @override
  FallCause get cause => switch (kind) {
    SpawnKind.acUnit => FallCause.acUnit,
    SpawnKind.balcony => FallCause.balcony,
    _ => FallCause.shutters,
  };

  @override
  void update(double dt) {
    super.update(dt);
    if (kind != SpawnKind.shutters) return;
    final open = _openFor;
    if (open != null) {
      _openFor = open + dt;
    } else if (screenY >=
        game.playerScreenY - kShutterOpenScreenFraction * game.viewHeight) {
      // The ladder just got blocked: the shutters swing open.
      _openFor = 0;
    }
  }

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
  static final _acSilhouette = Path()..addRRect(_acBodyShape);

  void _drawShutters(Canvas canvas) {
    _hazardBase(canvas, _windowSilhouette);
    canvas
      ..drawRect(_windowFrame, _fill(Palette.windowFrame))
      ..drawRect(_windowGlass, _fill(Palette.glassLit))
      ..drawRect(_ledge, _fill(Palette.ledge));
    final open = _openFor;
    if (open == null) {
      // Closed, flat over the window.
      _fill(Palette.shutter);
      canvas
        ..drawRect(_closedLeft, _paint)
        ..drawRect(_closedRight, _paint)
        ..drawPath(_closedSlats, _slatPaint);
      return;
    }
    final t = math.min(1.0, open / kShutterSwingTime);
    final swing = 0.2 + 0.8 * _easeOutBack(t);
    _drawShutter(canvas, _shutterLeftShape, -6, swing);
    _drawShutter(canvas, _shutterRightShape, 6, swing);
  }

  /// One shutter swung out from its hinge at [hingeX] by [swing] (0.2 to 1).
  void _drawShutter(Canvas canvas, RRect shape, double hingeX, double swing) {
    canvas
      ..save()
      ..translate(hingeX, 0)
      ..scale(swing, 1)
      ..translate(-hingeX, 0)
      ..save()
      ..translate(_shadowOffset.dx / swing, _shadowOffset.dy)
      ..drawRRect(shape, _shadowPaint)
      ..restore()
      ..drawRRect(shape, _outlinePaint)
      ..drawRRect(shape, _fill(Palette.shutter))
      ..clipRRect(shape)
      ..drawPath(_slats, _slatPaint)
      ..restore();
  }

  static double _easeOutBack(double t) {
    const c1 = 1.70158;
    const c3 = c1 + 1;
    final u = t - 1;
    return 1 + c3 * u * u * u + c1 * u * u;
  }

  void _drawAc(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(-30, 20, 60, 6),
      _fill(Palette.ledgeShadow),
    );
    _hazardBase(canvas, _acSilhouette);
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
    // Vapour puffs at the vent, staggered.
    for (var i = 0; i < 3; i++) {
      final t = (game.elapsed / 0.8 + i / 3) % 1;
      canvas
        ..save()
        ..translate(34 + 10 * t, -12 + i * 8 - 14 * t)
        ..drawCircle(Offset.zero, 3 + 3 * t, _fill(_vapour.at(0.6 * (1 - t))))
        ..restore();
    }
    // Drip.
    final drip = (game.elapsed * 1.3) % 1;
    canvas
      ..save()
      ..translate(20, 26 + drip * 30)
      ..drawCircle(Offset.zero, 2.5, _fill(Palette.acDrip))
      ..restore();
  }

  void _drawBalcony(Canvas canvas) {
    _hazardBase(canvas, _balconySilhouette);
    canvas.drawPath(_balconyRail, _balconyRailInk);
    // Floor slab, railing, plants.
    canvas.drawRect(_balconySlab, _fill(Palette.balconySlab));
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
  Dodge get dodge => Dodge.jump;

  @override
  FallCause get cause => FallCause.gap;

  @override
  void render(Canvas canvas) {
    // A dark hole between the rails, broken rail stubs bent outward at
    // both ends, one dangling rung, hazard stripes, and a jump sign one
    // floor below so it reads at speed.
    canvas.drawRect(_gapHole, _fill(Palette.gapHole));
    canvas.drawPath(_gapStubs, _gapRailPaint);
    canvas.drawLine(
      const Offset(_gapHalf, _gapLength / 2 - 2),
      const Offset(_gapHalf - 18, _gapLength / 2 - 24),
      _gapRungPaint,
    );
    canvas
      ..drawPath(_gapStripes, _gapStripeInk)
      ..drawPath(_gapStripes, _gapStripePaint)
      ..drawRRect(_jumpSign, _fill(Palette.warning))
      ..drawRRect(_jumpSign, _inkPaint2)
      ..drawPath(_jumpArrow, _signArrowPaint);
  }
}

/// Seconds until a pot thrown now, [gap] units above the climber, reaches
/// them while they climb at [climbSpeed]: the pot falls at
/// [kPotStartFall], accelerating to [kPotMaxFall].
double potTimeToImpact(double gap, double climbSpeed) {
  if (gap <= 0) return 0;
  const accelTime = (kPotMaxFall - kPotStartFall) / kPotFallAcceleration;
  final v0 = kPotStartFall + climbSpeed;
  const a = kPotFallAcceleration / 2;
  final accelGap = v0 * accelTime + a * accelTime * accelTime;
  if (gap <= accelGap) {
    return (-v0 + math.sqrt(v0 * v0 + 4 * a * gap)) / (2 * a);
  }
  return accelTime + (gap - accelGap) / (kPotMaxFall + climbSpeed);
}

/// A neighbour leans out of their window, winds up and drops a flower pot
/// straight down the ladder. The throw is timed so the pot reaches the
/// climber [kPotTimeToImpact] s later, whatever the speed; during the
/// windup a red column marks the ladder.
class PotThrower extends Entity {
  PotThrower(int lane, double h, {this.followsClimber = false})
    : super(lane: lane, h: h, priority: 2);

  /// Tutorial: aims at the climber's ladder until the windup starts.
  final bool followsClimber;

  /// Seconds since the windup started, or null before it.
  double? _windup;

  /// Height the pot is dropped from, relative to the thrower.
  static const _dropOffset = 30.0;
  static const _potHalfHeight = 15.0;

  @override
  Size get hitSize => Size.zero;

  @override
  bool get isActive => false;

  @override
  bool get hasHazardArt => true;

  @override
  Color get debrisColor => Palette.windowFrame;

  bool get isWindingUp => _windup != null && pot == null;

  /// The pot once thrown.
  Pot? pot;

  /// Seconds until a pot thrown now would reach the climber.
  double get timeToImpact => potTimeToImpact(
    h - _dropOffset - _potHalfHeight - (game.distance + kPlayerHeight / 2),
    game.speed,
  );

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.isPlaying || pot != null) return;
    if (followsClimber && _windup == null && lane != game.player.lane) {
      lane = game.player.lane;
      x0 = laneX(lane.toDouble());
    }
    final windup = _windup;
    final impact = timeToImpact;
    if (windup == null) {
      if (impact <= kPotTimeToImpact + kPotWindupTime) {
        _windup = 0;
        game.feedback.play(Sfx.potWarn);
      }
    } else {
      _windup = windup + dt;
    }
    if (_windup != null && impact <= kPotTimeToImpact) {
      game.world.add(pot = Pot(lane, h - _dropOffset));
    }
  }

  static const _column = Rect.fromLTWH(-20, 0, 40, 1);
  static const _landingRing = Rect.fromLTWH(-15, -5, 30, 10);

  @override
  void render(Canvas canvas) {
    final windup = _windup;
    if (isWindingUp) _drawTarget(canvas, windup!);
    _hazardBase(canvas, _windowSilhouette);
    // Open window.
    canvas.drawRect(_windowFrame, _fill(Palette.windowFrame));
    canvas.drawRect(_windowGlass, _fill(Palette.potThrowerRoom));
    final lean = windup == null
        ? 0.0
        : (windup / kPotWindupTime).clamp(0.0, 1.0);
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
    if (pot == null) _drawPot(canvas, 0, -34 - lean * 2);
    canvas.restore();
    if (isWindingUp) _drawWarning(canvas, 0, -70, game.elapsed);
    canvas.drawRect(_ledge, _fill(Palette.ledge));
  }

  /// The red column down the target ladder and the landing ring at the
  /// climber's height.
  void _drawTarget(Canvas canvas, double windup) {
    final fadeIn = math.min(1.0, windup / 0.15);
    final toBottom = game.viewHeight - screenY;
    if (toBottom > 0) {
      canvas
        ..save()
        ..scale(1, toBottom)
        ..drawRect(_column, _fill(_danger.at(0.15 * fadeIn)))
        ..restore();
    }
    final ring = _pulse(game.elapsed, 0.6, 1.0);
    _ringPaint.color = _danger.at(0.5 * fadeIn);
    canvas
      ..save()
      ..translate(0, game.playerScreenY - screenY)
      ..scale(ring)
      ..drawOval(_landingRing, _ringPaint)
      ..restore();
  }

  static final _hairArc = Rect.fromCircle(
    center: const Offset(0, -18),
    radius: 12,
  );
}

/// The pigeon facing right, its wing raised by [flap] (-1 to 1).
void _drawPigeon(Canvas canvas, double flap) {
  _hazardBase(canvas, _pigeonSilhouette);
  canvas.drawOval(_pigeonBody, _fill(Palette.pigeon));
  canvas.drawCircle(const Offset(14, -6), 7, _fill(Palette.pigeonNeck));
  canvas.drawCircle(const Offset(15, -8), 6, _fill(Palette.pigeon));
  canvas.drawCircle(const Offset(17, -9), 2.5, _fill(Palette.uiCream));
  canvas.drawCircle(const Offset(17, -9), 1.6, _fill(Palette.uiInk));
  canvas.drawPath(_pigeonBeak, _fill(Palette.warning));
  if (flap != 0) {
    canvas
      ..save()
      ..translate(0, -4)
      ..scale(1, flap)
      ..drawPath(_pigeonWing, _fill(Palette.pigeonWing))
      ..restore();
  }
}

/// The game's pigeon (wing up) or flower pot, still, centred in a box of
/// [size]: the weekly twists' icons.
void paintHazardGlyph(Canvas canvas, Size size, {required bool pigeon}) {
  // The drawings' bounds in their own units.
  final bounds = pigeon
      ? const Rect.fromLTRB(-17, -23, 28, 10)
      : const Rect.fromLTRB(-14, -23, 14, 13);
  final scale = math.min(size.width, size.height) / bounds.longestSide;
  canvas
    ..save()
    ..translate(size.width / 2, size.height / 2)
    ..scale(scale)
    ..translate(-bounds.center.dx, -bounds.center.dy);
  if (pigeon) {
    _drawPigeon(canvas, 1);
  } else {
    _drawPot(canvas, 0, 0);
  }
  canvas.restore();
}

void _drawPot(Canvas canvas, double x, double y, [double angle = 0]) {
  canvas
    ..save()
    ..translate(x, y)
    ..rotate(angle);
  _hazardBase(canvas, _potSilhouette);
  canvas
    ..drawCircle(const Offset(0, -12), 10, _fill(Palette.plant))
    ..drawCircle(const Offset(-6, -16), 6, _fill(Palette.plantDark))
    ..drawPath(_potBody, _fill(Palette.pot))
    ..drawRect(_potRim, _fill(Palette.potRim))
    ..restore();
}

/// A warning sign at (x, y), pulsing in size and opacity: "!" or, with
/// [bolt], a lightning bolt.
void _drawWarning(
  Canvas canvas,
  double x,
  double y,
  double t, {
  bool bolt = false,
}) {
  final alpha = _pulse(t, 0.7, 1.0);
  _warningInk.color = _ink.at(alpha);
  _inkPaint3.color = _ink.at(alpha);
  canvas
    ..save()
    ..translate(x, y)
    ..scale(_pulse(t, 0.9, 1.15))
    ..drawPath(_warningSign, _fill(_warningFill.at(alpha)))
    ..drawPath(_warningSign, _warningInk);
  if (bolt) {
    canvas.drawPath(_bolt, _fill(_ink.at(alpha)));
  } else {
    canvas
      ..drawLine(const Offset(0, -5), const Offset(0, 3), _inkPaint3)
      ..drawCircle(const Offset(0, 7), 1.8, _fill(_ink.at(alpha)));
  }
  canvas.restore();
}

/// A falling flower pot. Falls faster than you climb.
class Pot extends Entity with Hazard {
  Pot(int lane, double h) : super(lane: lane, h: h, priority: 6);

  double _fall = kPotStartFall;
  double _spin = 0;

  @override
  Size get hitSize => const Size(26, 30);

  @override
  Color get debrisColor => Palette.pot;

  @override
  bool hits(Player player) => true;

  @override
  Dodge get dodge => Dodge.lane;

  @override
  FallCause get cause => FallCause.pot;

  @override
  void update(double dt) {
    if (game.isPlaying) {
      _fall = math.min(_fall + kPotFallAcceleration * dt, kPotMaxFall);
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
    // Behind the climber while it waits, so its flight line is too.
    : super(lane: 1, h: h, priority: 4) {
    x0 = fromLeft ? -40 : kDesignWidth + 40;
  }

  final bool fromLeft;

  static const warnTime = 0.9;
  static const flySpeed = 300.0;

  /// The pigeon waits until its row reaches the screen, shows a warning
  /// at the edge and its flight line, then flies straight across at head
  /// height. It crosses every ladder, so ducking is the only way out.
  bool _active = false;
  double _warn = 0;

  @override
  Size get hitSize => const Size(36, 22);

  @override
  Color get debrisColor => Palette.pigeon;

  @override
  bool hits(Player player) => !player.isDucking;

  @override
  Dodge get dodge => Dodge.duck;

  @override
  FallCause get cause => FallCause.pigeon;

  bool get isWarning => _active && _warn < warnTime;

  /// The pigeon reaches the climber when it crosses their ladder.
  @override
  bool reaches(Player player) =>
      _active &&
      !isWarning &&
      (x0 - player.centerX).abs() < (hitSize.width + kPlayerWidth) / 2;

  @override
  void update(double dt) {
    if (game.isPlaying) {
      if (!_active && screenY > 0) {
        _active = true;
        game.feedback.play(Sfx.pigeonWarn);
      }
      if (_active) {
        // Hold at the climber's head height on screen.
        h = game.distance + 14 + math.sin(game.elapsed * 6) * 4;
        if (_warn < warnTime) {
          _warn += dt;
          if (_warn >= warnTime) priority = 6; // over the climber now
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
    if (isWarning) {
      canvas
        ..save()
        ..translate(-x0, 0)
        ..drawPath(_flightLine, _flightLinePaint)
        ..restore();
    }
    canvas.save();
    canvas.scale(fromLeft ? 1.0 : -1.0, 1);
    _drawPigeon(canvas, math.sin(game.elapsed * 22));
    canvas.restore();
    // Edge warning before it swoops in.
    if (isWarning) _drawWarning(canvas, fromLeft ? 62 : -62, 0, game.elapsed);
  }
}
