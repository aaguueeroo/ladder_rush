import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';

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
    lane = 1;
    laneVisual = 1;
    jumpTime = duckTime = boostTime = magnetTime = 0;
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
    lane = next;
    _lean = dir.toDouble();
    return true;
  }

  /// False while already in the air.
  bool jump() {
    if (jumpTime > 0) return false;
    duckTime = 0;
    jumpTime = kJumpTime;
    return true;
  }

  void duck() {
    if (jumpTime > 0) jumpTime = 0;
    duckTime = kDuckTime;
  }

  void die() {
    _dead = true;
    _deadTime = 0;
    _deadSpin = (game.random.nextBool() ? 1 : -1) * 5.0;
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

  @override
  void render(Canvas canvas) {
    canvas.save();
    if (_dead) {
      // Fall off the ladder: drop and spin away.
      final t = _deadTime;
      canvas.translate(_deadSpin * 12 * t, 300 * t * t - 60 * t);
      canvas.rotate(_deadSpin * t);
    }

    // Jump arcs the climber away from the wall (bigger), duck hugs it.
    final jumpK = jumpTime > 0
        ? math.sin(math.pi * (1 - jumpTime / kJumpTime))
        : 0.0;
    final duckK = duckTime > 0 ? 1.0 : 0.0;
    final scale = 1 + 0.18 * jumpK;
    canvas.translate(0, -18 * jumpK);
    canvas.rotate(_lean * 0.18);
    canvas.scale(scale, scale * (1 - 0.35 * duckK));

    if (boostTime > 0) _drawFlames(canvas);
    if (jumpK > 0) _drawShadow(canvas, jumpK);
    if (magnetTime > 0) _drawMagnetAura(canvas);
    _drawClimber(canvas, duckK);
    if (hasShield) _drawShield(canvas);
    canvas.restore();
  }

  // Paints and paths are built once: the climber is drawn every frame.
  final _p = Paint();
  final _limb = Path();
  static final _legPaint = _limbPaint(Palette.overallsDark, 8);
  static final _armPaint = _limbPaint(Palette.shirt, 7);
  static final _ringPaint = Paint()
    ..color = Palette.shieldRing
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final _auraPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _aura = AlphaRamp.of(Palette.magnetRed);
  static final _torso = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-12, -14, 24, 28),
    const Radius.circular(8),
  );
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
  static final _jetpack = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-15, -10, 30, 22),
    const Radius.circular(6),
  );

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

  static Paint _limbPaint(Color color, double width) => Paint()
    ..color = color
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

  void _drawClimber(Canvas canvas, double duckK) {
    final s = math.sin(_climbPhase * math.pi);
    final armA = s * 9;
    final armB = -s * 9;

    // Seen from behind, climbing: legs, body, arms reaching up, head.
    _drawLimb(canvas, -7, 10, -9, 26 + armB * 0.6, _legPaint);
    _drawLimb(canvas, 7, 10, 9, 26 + armA * 0.6, _legPaint);
    _p.color = Palette.boots;
    _dot(canvas, -9, 27 + armB * 0.6, 4.5);
    _dot(canvas, 9, 27 + armA * 0.6, 4.5);

    // Torso.
    _p.color = Palette.shirt;
    canvas.drawRRect(_torso, _p);
    _p.color = Palette.overalls;
    canvas.drawRRect(_bib, _p);
    canvas.drawRect(const Rect.fromLTWH(-9, -14, 4, 14), _p);
    canvas.drawRect(const Rect.fromLTWH(5, -14, 4, 14), _p);

    // Arms reaching for rungs.
    final reach = duckK > 0 ? 6.0 : 0.0;
    _drawLimb(canvas, -11, -10, -17, -26 + armA + reach, _armPaint);
    _drawLimb(canvas, 11, -10, 17, -26 + armB + reach, _armPaint);
    _p.color = Palette.skin;
    _dot(canvas, -17, -27 + armA + reach, 4);
    _dot(canvas, 17, -27 + armB + reach, 4);

    // Head (back of head + helmet when shielded).
    _p.color = Palette.skin;
    canvas.drawCircle(const Offset(0, -22), 9, _p);
    _p.color = hasShield ? Palette.helmet : Palette.hair;
    canvas.drawArc(hasShield ? _helmet : _hair, math.pi, math.pi, true, _p);
    if (hasShield) {
      canvas.drawRect(const Rect.fromLTWH(-13, -24, 26, 3), _p);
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

  void _drawShield(Canvas canvas) {
    final radius = 38 * (1 + 0.05 * math.sin(game.elapsed * 6));
    _p.color = Palette.shield;
    canvas.drawCircle(Offset.zero, radius, _p);
    canvas.drawCircle(Offset.zero, radius, _ringPaint);
  }

  void _drawMagnetAura(Canvas canvas) {
    final t = (game.elapsed * 1.5) % 1;
    _auraPaint.color = _aura.at(0.35 * (1 - t));
    canvas.drawCircle(Offset.zero, 20 + 50 * t, _auraPaint);
  }

  void _drawFlames(Canvas canvas) {
    final flick = 0.8 + 0.4 * game.random.nextDouble();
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
