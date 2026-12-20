import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../../services/feedback.dart';
import '../config.dart';
import '../danger_sounds.dart';
import '../fall_cause.dart';
import '../palette.dart';
import '../spawner.dart';
import '../zone_hazards.dart';
import 'entity.dart';
import 'particles.dart';
import 'player.dart';
import 'window_art.dart';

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
final _tapeBarPaint = _stroke(Palette.uiInk, 2)..strokeCap = StrokeCap.butt;
final _crackPaint = _stroke(Palette.uiInk.withAlpha(140), 2);
final _inkPaint2 = _stroke(Palette.uiInk, 2);
final _inkPaint3 = _stroke(Palette.uiInk, 3);
final _signArrowPaint = _stroke(Palette.uiInk, 3);
final _ringPaint = _stroke(Palette.danger, 3);
final _warningInk = _stroke(Palette.uiInk, 2);

final _danger = AlphaRamp.of(Palette.danger);
final _warningFill = AlphaRamp.of(Palette.warning);
final _ink = AlphaRamp.of(Palette.uiInk);
final _vapour = AlphaRamp.of(Palette.uiCream);

/// The red target marks (the pot's column, the pigeon's band): fill and
/// edge opacity, and how long they take to fade in or out.
const _targetFillAlpha = 0.15;
const _targetEdgeAlpha = 0.5;
const _targetFadeTime = 0.15;

/// 0.9 to 1.15 and back at [kWarningPulseHz]: warnings pulse, never blink.
double _pulse(double t, double lo, double hi) =>
    lo + (hi - lo) * (0.5 + 0.5 * math.sin(t * kWarningPulseHz * 2 * math.pi));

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

/// Closed shutters lie flat over the window glass, a leaf on each half.
final _closedLeft = Rect.fromLTRB(
  WindowArt.glass.left,
  WindowArt.glass.top,
  0,
  WindowArt.glass.bottom,
);
final _closedRight = Rect.fromLTRB(
  0,
  WindowArt.glass.top,
  WindowArt.glass.right,
  WindowArt.glass.bottom,
);
final _closedSlats = _lines([
  for (final r in [_closedLeft, _closedRight])
    for (var y = r.top + 8; y < r.bottom - 4; y += 9)
      (Offset(r.left + 4, y), Offset(r.right - 4, y)),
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
const _balconySlab = Rect.fromLTWH(-46, 18, 92, 10);
final _balconySilhouette = Path()
  ..addRect(_balconySlab)
  ..addPath(_balconyPlants, Offset.zero)
  ..addPath(_balconyPots, Offset.zero);

/// Bare wall: the gap is this tall, centred on the window it replaces.
const _gapLength = 72.0;

/// The warning tape crossed in an X over the gap, corner to corner.
const _tapeReach = 34.0;
const _tapeWidth = 12.0;

/// One strip of tape from [a] to [b], as a filled shape.
Path _tapeStrip(Offset a, Offset b) {
  final d = b - a;
  final n = Offset(-d.dy, d.dx) / d.distance * (_tapeWidth / 2);
  return Path()
    ..moveTo(a.dx + n.dx, a.dy + n.dy)
    ..lineTo(b.dx + n.dx, b.dy + n.dy)
    ..lineTo(b.dx - n.dx, b.dy - n.dy)
    ..lineTo(a.dx - n.dx, a.dy - n.dy)
    ..close();
}

const _tapeEnds = [
  (Offset(-_tapeReach, -_tapeReach), Offset(_tapeReach, _tapeReach)),
  (Offset(_tapeReach, -_tapeReach), Offset(-_tapeReach, _tapeReach)),
];
final _tape = () {
  final path = Path();
  for (final (a, b) in _tapeEnds) {
    path.addPath(_tapeStrip(a, b), Offset.zero);
  }
  return path;
}();

/// Ink bars across each strip, two on each side of the crossing.
final _tapeBars = _lines([
  for (final (a, b) in _tapeEnds)
    for (final t in const [-24.0, -16.0, 16.0, 24.0])
      () {
        final d = (b - a) / (b - a).distance;
        final n = Offset(-d.dy, d.dx) * (_tapeWidth / 2);
        final c = d * t;
        return (c - n, c + n);
      }(),
]);

/// Cracks running out from the tape into the plain wall (decoration).
final _cracks = () {
  final path = Path();
  for (final crack in const [
    [Offset(-30, -50), Offset(-18, -40), Offset(-24, -30)],
    [Offset(30, 50), Offset(20, 41), Offset(26, 32)],
    [Offset(31, -48), Offset(22, -40)],
  ]) {
    path.moveTo(crack.first.dx, crack.first.dy);
    for (final p in crack.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
  }
  return path;
}();

/// The "jump" and "duck" signs: a square with an ink arrow, centred on
/// the origin; the arrow points up, flipped for "duck".
const _arrowSignHalf = 11.0;
final _arrowSign = RRect.fromRectAndRadius(
  Rect.fromCenter(
    center: Offset.zero,
    width: _arrowSignHalf * 2,
    height: _arrowSignHalf * 2,
  ),
  const Radius.circular(5),
);
final _upArrow = _lines([
  (const Offset(0, 6), const Offset(0, -6)),
  (const Offset(-5, -1), const Offset(0, -6)),
  (const Offset(5, -1), const Offset(0, -6)),
]);
final _arrowSignInk = _stroke(Palette.uiInk, 2);

/// The "jump" sign sits one floor below a gap, on the pillar to the left
/// of the column: half the column spacing.
final _jumpSignX = (laneX(0) - laneX(1)) / 2;

/// Draws an arrow sign centred at ([x], [y]), pointing down when [down].
void _drawArrowSign(
  Canvas canvas,
  double x,
  double y, {
  bool down = false,
  double scale = 1,
  double opacity = 1,
}) {
  final ink = _ink.at(opacity);
  _arrowSignInk.color = ink;
  _signArrowPaint.color = ink;
  canvas
    ..save()
    ..translate(x, y)
    ..scale(scale)
    ..drawRRect(_arrowSign, _fill(_warningFill.at(opacity)))
    ..drawRRect(_arrowSign, _arrowSignInk);
  if (down) canvas.scale(1, -1);
  canvas
    ..drawPath(_upArrow, _signArrowPaint)
    ..restore();
}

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

/// Draws [shape] as a hazard: its shadow, then its ink outline.
void _hazardBase(Canvas canvas, Path shape) {
  canvas
    ..save()
    ..translate(_shadowOffset.dx, _shadowOffset.dy)
    ..drawPath(shape, _shadowPaint)
    ..restore()
    ..drawPath(shape, _outlinePaint);
}

/// Shutters, AC units and balconies: something solid in the column's
/// window. The only way past is another column.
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
      // The column just got blocked: the shutters swing open.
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
    _hazardBase(canvas, WindowArt.silhouette);
    WindowArt.drawWhole(canvas);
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

/// Bare wall: the column's window is left out, nothing to hold. Jump over
/// it (swipe up) or take another column. The building leaves the window
/// out; this draws the tape and the cracks.
///
/// A long gap is [floors] floors of it in one column: Strength decides
/// whether a jump clears it; its sign says how long it is.
class Gap extends Entity with Hazard {
  /// [h] is the centre of its lowest floor's window.
  Gap(int lane, double h, {this.floors = 1})
    : baseH = h,
      super(lane: lane, h: h + (floors - 1) * kFloorHeight / 2, priority: 1);

  static const length = _gapLength;

  final int floors;

  /// The world height of its lowest floor's window centre.
  final double baseH;

  /// More than one floor: a long gap.
  bool get isLong => floors > 1;

  /// Jumped with too little Strength: the climber comes down on its bare
  /// wall once past its first floor.
  bool tooFar = false;

  /// The world height of the top of its hit box.
  double get topEdge => h + hitSize.height / 2;

  @override
  late final Size hitSize = Size(40, (floors - 1) * kFloorHeight + length - 24);

  /// Its sign, read once: skills don't change during a climb, so the state
  /// never flips on screen.
  late final _LongGapSign _sign = _LongGapSign.of(
    floors,
    tooFar: !game.skills.clears(floors),
  );

  @override
  Color get debrisColor => Palette.warning;

  @override
  bool hits(Player player) =>
      !player.isAirborne || (tooFar && game.distance >= baseH);

  @override
  Dodge get dodge => Dodge.jump;

  @override
  FallCause get cause => tooFar ? FallCause.tooFar : FallCause.gap;

  /// Its lowest floor, and its sign one floor below, from its centre.
  double get _lowest => (floors - 1) * kFloorHeight / 2;
  double get _signY => _lowest + kFloorHeight;

  /// `jump_now` played: once, the first moment its sign is on screen
  /// with the climber on its column; never for a long gap too far to jump
  /// (its grey sign: going round it is the way).
  bool _jumpSaid = false;

  @override
  void update(double dt) {
    super.update(dt);
    if (_jumpSaid ||
        reached ||
        isLong && _sign.tooFar ||
        !game.isPlaying ||
        game.player.lane != lane ||
        screenY +
                _signY +
                (isLong ? _LongGapSign.height / 2 : _arrowSignHalf) <=
            0) {
      return;
    }
    _jumpSaid = game.danger.say(this, Sfx.jumpNow, pan: dangerPan(x0));
  }

  @override
  void render(Canvas canvas) {
    // On each floor: cracks in the plain wall and the tape crossed over the
    // stretch to jump (exactly its height). One floor below, a sign so it
    // reads at speed: the jump sign, or a long gap's length.
    final lowest = _lowest;
    for (var f = 0; f < floors; f++) {
      canvas
        ..save()
        ..translate(0, lowest - f * kFloorHeight)
        ..drawPath(_cracks, _crackPaint);
      _hazardBase(canvas, _tape);
      canvas
        ..drawPath(_tape, _fill(Palette.warning))
        ..drawPath(_tapeBars, _tapeBarPaint)
        ..restore();
    }
    final signY = _signY;
    if (!isLong) {
      _drawArrowSign(canvas, _jumpSignX, signY);
      return;
    }
    _sign.paint(canvas, math.max(_jumpSignX, _longSignMinX - x0), signY);
  }
}

/// The long-gap sign's centre never comes closer than this to the wall's
/// left edge (design units from the screen's left).
const _longSignMinX = 14 + _LongGapSign.width / 2 + 2;

/// "↑ ×2" on a warning plate, one floor below a long gap; grey with a red
/// ✕ badge when the current Strength can't clear it. Laid out once per
/// length and state.
class _LongGapSign {
  _LongGapSign._(int floors, this.tooFar)
    : _text = TextPainter(
        text: TextSpan(
          text: '×$floors',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: tooFar ? _ink.at(0.6) : Palette.uiInk,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  static final _signs = <(int, bool), _LongGapSign>{};

  static _LongGapSign of(int floors, {required bool tooFar}) =>
      _signs[(floors, tooFar)] ??= _LongGapSign._(floors, tooFar);

  static const width = 44.0;
  static const height = 26.0;
  static final _plate = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: width, height: height),
    const Radius.circular(6),
  );
  static final _arrow = _lines([
    (const Offset(0, 6), const Offset(0, -6)),
    (const Offset(-4, -2), const Offset(0, -6)),
    (const Offset(4, -2), const Offset(0, -6)),
  ]);
  static final _arrowInk = _stroke(Palette.uiInk, 3);
  static final _arrowDim = _stroke(_ink.at(0.6), 3);
  static final _border = _stroke(Palette.uiInk, 2);
  static final _crossInk = _stroke(Palette.uiCream, 2);
  static final _cross = _lines([
    (const Offset(-3.5, -3.5), const Offset(3.5, 3.5)),
    (const Offset(3.5, -3.5), const Offset(-3.5, 3.5)),
  ]);

  final bool tooFar;
  final TextPainter _text;

  /// The arrow's and the count's width together, centred on the sign.
  late final double _contentWidth = 8 + 3 + _text.width;
  late final _textAt = Offset(-_contentWidth / 2 + 11, -_text.height / 2);

  void paint(Canvas canvas, double x, double y) {
    canvas
      ..save()
      ..translate(x, y)
      ..save()
      ..translate(_shadowOffset.dx, _shadowOffset.dy)
      ..drawRRect(_plate, _shadowPaint)
      ..restore()
      ..drawRRect(_plate, _fill(tooFar ? Palette.locked : Palette.warning))
      ..drawRRect(_plate, _border);
    // The arrow and the count side by side, centred.
    canvas
      ..save()
      ..translate(-_contentWidth / 2 + 4, 0)
      ..drawPath(_arrow, tooFar ? _arrowDim : _arrowInk)
      ..restore();
    _text.paint(canvas, _textAt);
    if (tooFar) {
      // The ✕ badge on the top-right corner: never colour alone.
      canvas
        ..translate(width / 2, -height / 2)
        ..drawCircle(Offset.zero, 8, _fill(Palette.danger))
        ..drawCircle(Offset.zero, 8, _border)
        ..drawPath(_cross, _crossInk);
    }
    canvas.restore();
  }
}

/// Seconds until a pot falling at [fall] (thrown now: [kPotStartFall]),
/// [gap] units above the climber, reaches them while they climb at
/// [climbSpeed]: it accelerates to [kPotMaxFall].
double potTimeToImpact(
  double gap,
  double climbSpeed, {
  double fall = kPotStartFall,
}) {
  if (gap <= 0) return 0;
  final accelTime = (kPotMaxFall - fall) / kPotFallAcceleration;
  final v0 = fall + climbSpeed;
  const a = kPotFallAcceleration / 2;
  final accelGap = v0 * accelTime + a * accelTime * accelTime;
  if (gap <= accelGap) {
    return (-v0 + math.sqrt(v0 * v0 + 4 * a * gap)) / (2 * a);
  }
  return accelTime + (gap - accelGap) / (kPotMaxFall + climbSpeed);
}

/// A neighbour leans out of their window, winds up and drops a flower pot
/// straight down the column. The throw is timed so the pot reaches the
/// climber [kPotTimeToImpact] s later, whatever the speed; during the
/// windup a red column marks the target.
class PotThrower extends Entity {
  PotThrower(int lane, double h, {this.followsClimber = false})
    : super(lane: lane, h: h, priority: 2);

  /// Tutorial: aims at the climber's column until the windup starts.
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

  /// `window_creak` played.
  bool _creaked = false;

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
      }
    } else {
      _windup = windup + dt;
    }
    // The shutter creaks as the neighbour leans out (until it throws).
    if (isWindingUp && !_creaked) {
      _creaked = game.danger.say(this, Sfx.windowCreak, pan: dangerPan(x0));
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
    // The column's own window, opened.
    _hazardBase(canvas, WindowArt.silhouette);
    WindowArt.drawWhole(canvas, room: Palette.potThrowerRoom);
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
  }

  /// The red column down the target and the landing ring at the
  /// climber's height.
  void _drawTarget(Canvas canvas, double windup) {
    final fadeIn = math.min(1.0, windup / _targetFadeTime);
    final toBottom = game.viewHeight - screenY;
    if (toBottom > 0) {
      canvas
        ..save()
        ..scale(1, toBottom)
        ..drawRect(_column, _fill(_danger.at(_targetFillAlpha * fadeIn)))
        ..restore();
    }
    final ring = _pulse(game.elapsed, 0.6, 1.0);
    _ringPaint.color = _danger.at(_targetEdgeAlpha * fadeIn);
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
/// [bolt], a lightning bolt. [opacity] fades it as a whole.
void _drawWarning(
  Canvas canvas,
  double x,
  double y,
  double t, {
  bool bolt = false,
  double opacity = 1,
}) {
  final alpha = _pulse(t, 0.7, 1.0) * opacity;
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

  /// Seconds until it reaches the climber's head.
  double get timeToImpact => potTimeToImpact(
    h - hitSize.height / 2 - (game.distance + kPlayerHeight / 2),
    game.speed,
    fall: _fall,
  );

  @override
  void update(double dt) {
    if (game.isPlaying) {
      _fall = math.min(_fall + kPotFallAcceleration * dt, kPotMaxFall);
      h -= _fall * dt;
      _spin += dt * 3;
      // Its whistle slides down until it reaches the climber.
      final left = timeToImpact;
      if (left > 0) {
        game.danger.offer(
          this,
          DangerWarning.potFall,
          left,
          pan: dangerPan(x0),
          pitch: fallingWhistlePitch(left, kPotTimeToImpact),
        );
      }
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) => _drawPot(canvas, 0, 0, _spin);
}

/// Where a pigeon from the left is (its centre, in screen x) [warn] s into
/// its warning: it glides in, hovers, then pulls back to launch.
double pigeonWarnX(double warn) {
  if (warn < kPigeonGlideTime) {
    final t = Curves.easeOutCubic.transform(
      math.max(0, warn) / kPigeonGlideTime,
    );
    return kPigeonStartX + (kPigeonHoverX - kPigeonStartX) * t;
  }
  const windupAt = kPigeonWarnTime - kPigeonWindupTime;
  if (warn < windupAt) return kPigeonHoverX;
  final t = math.min(1.0, (warn - windupAt) / kPigeonWindupTime);
  return kPigeonHoverX +
      (kPigeonLaunchX - kPigeonHoverX) * Curves.easeIn.transform(t);
}

/// Seconds until a pigeon from the left, [warn] s into its warning and at
/// [x] once launched, overlaps a climber centred at [climberX] (screen x);
/// 0 or less once it does.
double pigeonTimeToReach({
  required double warn,
  required double x,
  required double climberX,
}) {
  final reachX = climberX - (kPigeonWidth + kPlayerWidth) / 2;
  final warningLeft = math.max(0.0, kPigeonWarnTime - warn);
  final from = warningLeft > 0 ? kPigeonLaunchX : x;
  return warningLeft + (reachX - from) / kPigeonFlySpeed;
}

/// Flies across all three columns. Duck (swipe down) to let it pass.
///
/// Positions are kept as for a pigeon from the left and mirrored for one
/// from the right.
class Pigeon extends Entity with Hazard {
  Pigeon(double h, {required this.fromLeft})
    // Behind the climber while it hovers; over them once it flies.
    : super(lane: 1, h: h, priority: 4) {
    x0 = _toScreen(_x);
  }

  final bool fromLeft;

  /// The pigeon waits until its row reaches the screen, glides in at the
  /// edge and hovers there with a warning while a band marks its flight
  /// line, then flies straight across at head height. It crosses every
  /// column, so ducking is the only way out.
  bool _active = false;
  double _warn = 0;
  double _x = kPigeonStartX;

  /// The duck sign: seconds since it appeared, or null while hidden;
  /// seconds it has been fading out, or null while it isn't.
  double? _signAge;
  double? _signFade;

  PigeonBand? _band;

  /// `pigeon_warn` played; `duck_now` played for the duck sign showing.
  bool _cooed = false;
  bool _duckSaid = false;

  static const _signFadeTime = 0.1;
  static const _signPopTime = 0.12;

  /// The duck sign's distance from the climber's centre, away from the
  /// bird; the warning sign's place above the flight line.
  static const _duckSignOffset = 48.0;
  static const _warningSignX = 24.0;
  static const _warningSignY = -46.0;

  @override
  Size get hitSize => const Size(kPigeonWidth, kPigeonHeight);

  @override
  Color get debrisColor => Palette.pigeon;

  @override
  bool hits(Player player) => !player.isDucking && !dodged;

  /// Agility ducked it: it can't hit any more.
  bool dodged = false;

  @override
  Dodge get dodge => Dodge.duck;

  @override
  FallCause get cause => FallCause.pigeon;

  bool get isWarning => _active && _warn < kPigeonWarnTime;

  /// Whether the duck sign is on screen (popping in, shown or fading).
  bool get showsDuckSign => _signAge != null;

  double _toScreen(double x) => fromLeft ? x : kDesignWidth - x;

  double get _climberX => _toScreen(game.player.centerX);

  /// Seconds until it overlaps the climber on their current column.
  double get timeToReach =>
      pigeonTimeToReach(warn: _warn, x: _x, climberX: _climberX);

  /// Its hit box is past the climber's: the band can go.
  bool get hasPassedClimber =>
      _active &&
      !isWarning &&
      _x - kPigeonWidth / 2 > _climberX + kPlayerWidth / 2;

  /// The pigeon reaches the climber when it crosses their column.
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
        game.world.add(_band = PigeonBand(this));
      }
      // Its coo as it arrives, or as soon as it can be heard while it
      // hovers.
      if (_active && isWarning && !_cooed) {
        _cooed = game.danger.say(this, Sfx.pigeonWarn, pan: dangerPan(x0));
      }
      if (_active) {
        // Hold at the climber's head height on screen.
        h = game.distance + 14 + math.sin(game.elapsed * 6) * 4;
        if (_warn < kPigeonWarnTime) {
          _warn += dt;
          if (_warn >= kPigeonWarnTime) {
            _x = kPigeonLaunchX;
            priority = 6; // over the climber now
          } else {
            _x = pigeonWarnX(_warn);
          }
        } else {
          _x += kPigeonFlySpeed * dt;
          if (_x > kDesignWidth + 80) removeFromParent();
        }
        x0 = _toScreen(_x);
        // After the duck sign, so no flap lands on its first frame.
        _updateDuckSign(dt);
        if (_signAge != null && _signFade == null && !_duckSaid) {
          _duckSaid = game.danger.say(this, Sfx.duckNow, pan: dangerPan(x0));
        }
        if (isWarning && !dodged && !showsDuckSign) {
          // Wing flaps, faster as its launch nears, until "duck now".
          game.danger.offer(
            this,
            DangerWarning.wingFlap,
            kPigeonWarnTime - _warn,
            pan: dangerPan(x0),
          );
        }
      }
    }
    super.update(dt);
  }

  /// Whether ducking now is the climber's way out: the bird arrives
  /// within [kPigeonDuckSignTime] and their current duck, if any, ends
  /// before it has crossed them.
  bool get needsDuck {
    if (!_active || isRemoving) return false;
    final t = timeToReach;
    if (t <= 0 || t > kPigeonDuckSignTime) return false;
    return game.player.duckTime < t + kPigeonCrossTime + kPigeonDuckMargin;
  }

  void _updateDuckSign(double dt) {
    final wanted = needsDuck && _arrivesFirst(timeToReach);
    final age = _signAge;
    if (age == null) {
      if (wanted) {
        _signAge = 0;
        _duckSaid = false;
      }
      return;
    }
    _signAge = age + dt;
    final fade = _signFade;
    if (wanted) {
      _signFade = null;
    } else if (fade == null) {
      _signFade = 0;
    } else if (fade + dt >= _signFadeTime) {
      _signAge = _signFade = null;
    } else {
      _signFade = fade + dt;
    }
  }

  /// No other pigeon that still needs a duck reaches the climber before
  /// this one: only one duck sign shows at a time, the most urgent (on a
  /// tie, the one added first).
  bool _arrivesFirst(double t) {
    var before = true;
    for (final e in game.world.children.query<Entity>()) {
      if (e == this) {
        before = false;
      } else if (e is Pigeon && e.needsDuck) {
        final other = e.timeToReach;
        if (other < t || before && other == t) return false;
      }
    }
    return true;
  }

  @override
  void onRemove() {
    _band?.removeFromParent();
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    final reduceMotion = game.reduceMotion;
    canvas
      ..save()
      ..scale((fromLeft ? 1.0 : -1.0) * kPigeonArtScale, kPigeonArtScale);
    _drawPigeon(canvas, reduceMotion ? 1 : math.sin(game.elapsed * 22));
    canvas.restore();
    if (!_active) return;
    // The warning sign above it, fading out once it launches.
    final flown = (_x - kPigeonLaunchX) / kPigeonFlySpeed;
    final warning = isWarning ? 1.0 : 1 - flown / _signFadeTime;
    if (warning > 0) {
      _drawWarning(
        canvas,
        _toScreen(_warningSignX) - x0,
        _warningSignY,
        game.elapsed,
        opacity: warning,
      );
    }
    _renderDuckSign(canvas, reduceMotion);
  }

  void _renderDuckSign(Canvas canvas, bool reduceMotion) {
    final age = _signAge;
    if (age == null) return;
    final fade = _signFade;
    var opacity = fade == null ? 1.0 : 1 - fade / _signFadeTime;
    var scale = 1.0;
    if (reduceMotion) {
      opacity *= math.min(1.0, age / _signFadeTime);
    } else {
      scale +=
          -0.4 *
          (1 - Curves.easeOutBack.transform(math.min(1.0, age / _signPopTime)));
    }
    final away = fromLeft ? _duckSignOffset : -_duckSignOffset;
    _drawArrowSign(
      canvas,
      game.player.centerX + away - x0,
      0,
      down: true,
      scale: scale,
      opacity: opacity,
    );
  }
}

/// The red band along a pigeon's flight line, across the whole screen:
/// the pot's red column turned sideways. Its own entity so it stays behind
/// the climber when the bird flies over them.
class PigeonBand extends Entity {
  PigeonBand(this.pigeon) : super(lane: 1, h: pigeon.h, priority: 3) {
    x0 = 0;
  }

  final Pigeon pigeon;

  double _age = 0;

  /// Seconds since it started fading out, or null before.
  double? _fading;

  static const _height = 30.0;
  static const _edge = 2.0;
  static const _area = Rect.fromLTWH(0, -_height / 2, kDesignWidth, _height);
  static const _top = Rect.fromLTWH(0, -_height / 2, kDesignWidth, _edge);
  static const _bottom = Rect.fromLTWH(
    0,
    _height / 2 - _edge,
    kDesignWidth,
    _edge,
  );

  @override
  Size get hitSize => Size.zero;

  @override
  bool get isActive => false;

  @override
  Color get debrisColor => Palette.danger;

  /// 0 to 1: fading in, then out once the bird has passed the climber.
  double get opacity {
    final fading = _fading;
    final fadeIn = math.min(1.0, _age / _targetFadeTime);
    return fading == null ? fadeIn : fadeIn * (1 - fading / _targetFadeTime);
  }

  @override
  void update(double dt) {
    if (game.isPlaying) {
      _age += dt;
      final fading = _fading;
      if (fading != null) {
        _fading = fading + dt;
        if (_fading! >= _targetFadeTime) removeFromParent();
      } else if (pigeon.hasPassedClimber) {
        _fading = 0;
      }
    }
    h = pigeon.h;
    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final o = opacity;
    if (o <= 0) return;
    final edge = _paint..color = _danger.at(_targetEdgeAlpha * o);
    canvas
      ..drawRect(_bottom, edge)
      ..drawRect(_top, edge)
      ..drawRect(_area, _paint..color = _danger.at(_targetFillAlpha * o));
  }
}
