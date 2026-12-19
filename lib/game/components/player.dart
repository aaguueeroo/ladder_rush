import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';
import '../shop.dart';

/// The climber. Game logic lives in [tick] (only called while playing);
/// [update] only drives animation so the climber idles on the menu too.
class Player extends PositionComponent with HasGameReference<LadderRushGame> {
  Player() : super(priority: 5);

  int lane = 1;
  double laneVisual = 1;

  double jumpTime = 0;
  double duckTime = 0;
  double boostTime = 0;
  double magnetTime = 0;
  bool hasShield = false;

  /// The selected climber's colours.
  ClimberLook look = kClimbers.first.look;

  /// When the last moves happened ([LadderRushGame.elapsed]), and the
  /// ladder left by the last lane change: close calls are judged on them.
  int previousLane = 1;
  double lastLaneChangeAt = double.negativeInfinity;
  double lastJumpAt = double.negativeInfinity;
  double lastDuckAt = double.negativeInfinity;

  /// Seconds of the blink after a Second Wind.
  double reviveTime = 0;

  bool _dead = false;
  double _deadTime = 0;
  double _deadSpin = 0;
  double _climbPhase = 0;
  double _lean = 0;

  /// The lean after a lane change shrinks to 0.1% each second.
  static final _leanDecay = math.log(0.001);

  bool get isAirborne => jumpTime > 0 || boostTime > 0;
  bool get isDucking => duckTime > 0;

  double get centerX => laneX(laneVisual);

  // The hit box, as plain numbers: collisions read it every frame, so it
  // builds no Rect. Ducking keeps the feet in place and lowers the head.
  double get hitLeft => centerX - kPlayerWidth / 2;
  double get hitRight => centerX + kPlayerWidth / 2;
  double get hitBottom => game.playerScreenY + kPlayerHeight / 2;
  double get hitTop =>
      hitBottom - (isDucking ? kPlayerHeight * 0.55 : kPlayerHeight);

  void reset() {
    lane = previousLane = 1;
    laneVisual = 1;
    jumpTime = duckTime = boostTime = magnetTime = reviveTime = 0;
    lastLaneChangeAt = lastJumpAt = lastDuckAt = double.negativeInfinity;
    hasShield = false;
    _dead = false;
    _deadTime = 0;
    _deadSpin = 0;
    _lean = 0;
  }

  /// Moves one ladder over. False against the building edge.
  bool shiftLane(int dir) {
    final next = (lane + dir).clamp(0, kLaneCount - 1);
    if (next == lane) {
      game.addShake(0.08); // bump against the building edge
      return false;
    }
    previousLane = lane;
    lane = next;
    lastLaneChangeAt = game.elapsed;
    _lean = dir.toDouble();
    return true;
  }

  /// False while already in the air.
  bool jump() {
    if (jumpTime > 0) return false;
    duckTime = 0;
    jumpTime = kJumpTime;
    lastJumpAt = game.elapsed;
    return true;
  }

  void duck() {
    if (jumpTime > 0) jumpTime = 0;
    duckTime = kDuckTime;
    lastDuckAt = game.elapsed;
  }

  void die() {
    _dead = true;
    _deadTime = 0;
    _deadSpin = (game.random.nextBool() ? 1 : -1) * 5.0;
  }

  /// Back on the ladder after a Second Wind, blinking for [blinkTime].
  void revive(double blinkTime) {
    _dead = false;
    _deadTime = 0;
    jumpTime = duckTime = 0;
    laneVisual = lane.toDouble();
    reviveTime = blinkTime;
  }

  /// Game logic, called by the game while a run is in progress.
  void tick(double dt) {
    final step = dt / kLaneSwitchTime;
    if ((laneVisual - lane).abs() <= step) {
      laneVisual = lane.toDouble();
    } else {
      laneVisual += (lane > laneVisual ? 1 : -1) * step;
    }
    if (jumpTime > 0) jumpTime = math.max(0, jumpTime - dt);
    if (duckTime > 0) duckTime = math.max(0, duckTime - dt);
    if (boostTime > 0) boostTime = math.max(0, boostTime - dt);
    if (magnetTime > 0) magnetTime = math.max(0, magnetTime - dt);
    if (reviveTime > 0) reviveTime = math.max(0, reviveTime - dt);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final playing = game.status.value == GameStatus.playing;
    if (playing) {
      // Limbs cycle faster the faster we climb.
      _climbPhase += dt * game.speed / 26;
    } else if (!_dead) {
      _climbPhase += dt * 1.5; // idle sway
    }
    _lean *= math.exp(_leanDecay * dt);
    if (_dead) _deadTime += dt;
    position.setValues(centerX, game.playerScreenY);
  }

  /// Squash on take-off, stretch through the arc.
  static const _squashTime = 0.08;

  /// Motion lines beside the climber at the start of a duck.
  static const _duckLinesTime = 0.2;

  @override
  void render(Canvas canvas) {
    canvas.save();
    if (_dead) {
      // Fall off the ladder: drop and spin away.
      final t = _deadTime;
      canvas.translate(_deadSpin * 12 * t, 300 * t * t - 60 * t);
      canvas.rotate(_deadSpin * t);
    }
    // Drawn bigger than the hit box, so the climber reads at a glance.
    canvas.scale(kClimberDrawScale);

    // Jump arcs the climber away from the wall (bigger), duck hugs it.
    final jumpK = jumpTime > 0
        ? math.sin(math.pi * (1 - jumpTime / kJumpTime))
        : 0.0;
    final duckK = duckTime > 0 ? 1.0 : 0.0;
    final scale = 1 + 0.18 * jumpK;
    var sx = 1.0;
    var sy = 1.0;
    if (jumpTime > 0) {
      if (kJumpTime - jumpTime < _squashTime) {
        sx = 1.1;
        sy = 0.9;
      } else {
        sx = 1 - 0.08 * jumpK;
        sy = 1 + 0.1 * jumpK;
      }
    }
    canvas.translate(0, -18 * jumpK);
    canvas.rotate(_lean * 0.18);
    if (duckTime > kDuckTime - _duckLinesTime) _drawDuckLines(canvas);
    canvas.scale(scale * sx, scale * sy * (1 - 0.35 * duckK));

    if (boostTime > 0) _drawFlames(canvas);
    if (jumpK > 0) _drawShadow(canvas, jumpK);
    if (magnetTime > 0) _drawMagnetAura(canvas);
    // Blinks at 2.5 Hz after a Second Wind.
    final blink =
        reviveTime > 0 && math.sin(reviveTime * 2.5 * 2 * math.pi) < 0;
    if (blink) canvas.saveLayer(null, _blinkPaint);
    _drawClimber(canvas, duckK, ink: true);
    _drawClimber(canvas, duckK, ink: false);
    if (blink) canvas.restore();
    if (hasShield) _drawShield(canvas, Palette.shieldRing);
    if (reviveTime > 0) _drawShield(canvas, Palette.uiCream);
    if (_dead) _drawStars(canvas);
    canvas.restore();
  }

  // Paints and paths are built once: the climber is drawn every frame.
  final _p = Paint();
  final _limb = Path();
  final _legPaint = _limbPaint(8);
  final _armPaint = _limbPaint(7);
  static final _blinkPaint = Paint()..color = const Color(0x80000000);
  static final _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final _auraPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _starInk = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeJoin = StrokeJoin.round;
  static final _duckLinePaint = Paint()
    ..color = Palette.uiInk.withAlpha(102)
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;
  static final _aura = AlphaRamp.of(Palette.magnetRed);
  static final _shieldFill = AlphaRamp.of(Palette.shield);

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
  static final _jetpack = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-15, -10, 30, 22),
    const Radius.circular(6),
  );

  /// A five-point star of radius 6, for the daze after a fall.
  static final _star = () {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 6.0 : 2.6;
      final a = -math.pi / 2 + i * math.pi / 5;
      final x = math.cos(a) * r;
      final y = math.sin(a) * r;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path..close();
  }();

  static final _duckLines = () {
    final path = Path();
    for (final side in [-1.0, 1.0]) {
      for (final y in [-6.0, 2.0, 10.0]) {
        path
          ..moveTo(side * 22, y)
          ..lineTo(side * 32, y);
      }
    }
    return path;
  }();

  /// Flame triangles at full length; scaled by the flicker when drawn.
  static final _flame = Path()
    ..moveTo(-6, 0)
    ..lineTo(6, 0)
    ..lineTo(0, 34)
    ..close();
  static final _flameCore = Path()
    ..moveTo(-3, 0)
    ..lineTo(3, 0)
    ..lineTo(0, 18)
    ..close();

  static Paint _limbPaint(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  void _drawShadow(Canvas canvas, double k) {
    _p.color = Palette.shadow;
    canvas
      ..save()
      ..translate(0, 28 + 18 * k)
      ..drawOval(const Rect.fromLTWH(-20, -5, 40, 10), _p)
      ..restore();
  }

  void _drawDuckLines(Canvas canvas) =>
      canvas.drawPath(_duckLines, _duckLinePaint);

  /// The climber in its [look]; with [ink], the same shapes a little
  /// bigger in ink, as its outline.
  void _drawClimber(Canvas canvas, double duckK, {required bool ink}) {
    final s = math.sin(_climbPhase * math.pi);
    final armA = s * 9;
    final armB = -s * 9;
    final l = look;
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

  void _drawShield(Canvas canvas, Color ring) {
    final radius = 38 * (1 + 0.05 * math.sin(game.elapsed * 6));
    _p.color = _shieldFill.at(0.4);
    canvas.drawCircle(Offset.zero, radius, _p);
    _ringPaint.color = ring;
    canvas.drawCircle(Offset.zero, radius, _ringPaint);
  }

  void _drawMagnetAura(Canvas canvas) {
    final t = (game.elapsed * 1.5) % 1;
    _auraPaint.color = _aura.at(0.35 * (1 - t));
    canvas.drawCircle(Offset.zero, 20 + 50 * t, _auraPaint);
  }

  /// Three stars orbiting the head after a fall, two turns a second.
  void _drawStars(Canvas canvas) {
    for (var i = 0; i < 3; i++) {
      final a = _deadTime * 2 * 2 * math.pi + i * 2 * math.pi / 3;
      canvas
        ..save()
        ..translate(math.cos(a) * 16, -22 + math.sin(a) * 16 * 0.5)
        ..drawPath(_star, _p..color = Palette.warning)
        ..drawPath(_star, _starInk)
        ..restore();
    }
  }

  /// In the last 0.6 s the flame's length swings at 6 Hz: the rocket is
  /// about to run out.
  static const _flameWarnTime = 0.6;

  void _drawFlames(Canvas canvas) {
    final flick = boostTime < _flameWarnTime
        ? 0.75 + 0.25 * math.sin(game.elapsed * 6 * 2 * math.pi)
        : 0.8 + 0.4 * game.random.nextDouble();
    // Jetpack.
    _p.color = Palette.rocket;
    canvas.drawRRect(_jetpack, _p);
    _drawFlame(canvas, -9, flick);
    _drawFlame(canvas, 9, flick);
  }

  void _drawFlame(Canvas canvas, double dx, double flick) {
    canvas
      ..save()
      ..translate(dx, 12)
      ..scale(1, flick)
      ..drawPath(_flame, _p..color = Palette.flame)
      ..drawPath(_flameCore, _p..color = Palette.flameCore)
      ..restore();
  }
}
