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

  bool get isAirborne => jumpTime > 0 || boostTime > 0;
  bool get isDucking => duckTime > 0;

  double get centerX => laneX(laneVisual);

  Rect get hitRect {
    final hgt = isDucking ? kPlayerHeight * 0.55 : kPlayerHeight;
    return Rect.fromCenter(
      center: Offset(centerX, game.playerScreenY + (kPlayerHeight - hgt) / 2),
      width: kPlayerWidth,
      height: hgt,
    );
  }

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

  void shiftLane(int dir) {
    final next = (lane + dir).clamp(0, kLaneCount - 1);
    if (next == lane) {
      game.addShake(0.08); // bump against the building edge
      return;
    }
    lane = next;
    _lean = dir.toDouble();
  }

  void jump() {
    if (jumpTime > 0) return;
    duckTime = 0;
    jumpTime = kJumpTime;
  }

  void duck() {
    if (jumpTime > 0) jumpTime = 0;
    duckTime = kDuckTime;
  }

  void die() {
    _dead = true;
    _deadTime = 0;
    _deadSpin = (math.Random().nextBool() ? 1 : -1) * 5.0;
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
    _lean *= math.pow(0.001, dt).toDouble();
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

  final _p = Paint();

  void _drawShadow(Canvas canvas, double k) {
    _p.color = const Color(0x33000000);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, 28 + 18 * k), width: 40, height: 10),
      _p,
    );
  }

  void _drawClimber(Canvas canvas, double duckK) {
    final s = math.sin(_climbPhase * math.pi);
    final armA = s * 9;
    final armB = -s * 9;

    // Seen from behind, climbing: legs, body, arms reaching up, head.
    _limb(
      canvas,
      const Offset(-7, 10),
      Offset(-9, 26 + armB * 0.6),
      Palette.overallsDark,
      8,
    );
    _limb(
      canvas,
      const Offset(7, 10),
      Offset(9, 26 + armA * 0.6),
      Palette.overallsDark,
      8,
    );
    _p.color = Palette.boots;
    canvas.drawCircle(Offset(-9, 27 + armB * 0.6), 4.5, _p);
    canvas.drawCircle(Offset(9, 27 + armA * 0.6), 4.5, _p);

    // Torso.
    _p.color = Palette.shirt;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-12, -14, 24, 28),
        const Radius.circular(8),
      ),
      _p,
    );
    _p.color = Palette.overalls;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-11, -2, 22, 16),
        const Radius.circular(5),
      ),
      _p,
    );
    canvas.drawRect(const Rect.fromLTWH(-9, -14, 4, 14), _p);
    canvas.drawRect(const Rect.fromLTWH(5, -14, 4, 14), _p);

    // Arms reaching for rungs.
    final reach = duckK > 0 ? 6.0 : 0.0;
    _limb(
      canvas,
      const Offset(-11, -10),
      Offset(-17, -26 + armA + reach),
      Palette.shirt,
      7,
    );
    _limb(
      canvas,
      const Offset(11, -10),
      Offset(17, -26 + armB + reach),
      Palette.shirt,
      7,
    );
    _p.color = Palette.skin;
    canvas.drawCircle(Offset(-17, -27 + armA + reach), 4, _p);
    canvas.drawCircle(Offset(17, -27 + armB + reach), 4, _p);

    // Head (back of head + helmet when shielded).
    _p.color = Palette.skin;
    canvas.drawCircle(const Offset(0, -22), 9, _p);
    _p.color = hasShield ? Palette.helmet : Palette.hair;
    canvas.drawArc(
      Rect.fromCircle(
        center: const Offset(0, -23),
        radius: hasShield ? 11 : 9.5,
      ),
      math.pi,
      math.pi,
      true,
      _p,
    );
    if (hasShield) {
      canvas.drawRect(const Rect.fromLTWH(-13, -24, 26, 3), _p);
    }
  }

  void _limb(Canvas c, Offset a, Offset b, Color color, double w) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    c.drawLine(a, b, paint);
  }

  void _drawShield(Canvas canvas) {
    final pulse = 1 + 0.05 * math.sin(game.elapsed * 6);
    _p.color = Palette.shield;
    canvas.drawCircle(Offset.zero, 38 * pulse, _p);
    final ring = Paint()
      ..color = const Color(0xAA9BE7FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(Offset.zero, 38 * pulse, ring);
  }

  void _drawMagnetAura(Canvas canvas) {
    final t = (game.elapsed * 1.5) % 1;
    final ring = Paint()
      ..color = Palette.magnetRed.withValues(alpha: 0.35 * (1 - t))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(Offset.zero, 20 + 50 * t, ring);
  }

  void _drawFlames(Canvas canvas) {
    final flick = 0.8 + 0.4 * math.Random().nextDouble();
    // Jetpack.
    _p.color = Palette.rocket;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-15, -10, 30, 22),
        const Radius.circular(6),
      ),
      _p,
    );
    for (final dx in [-9.0, 9.0]) {
      _p.color = Palette.flame;
      final path = Path()
        ..moveTo(dx - 6, 12)
        ..lineTo(dx + 6, 12)
        ..lineTo(dx, 12 + 34 * flick)
        ..close();
      canvas.drawPath(path, _p);
      _p.color = Palette.flameCore;
      final core = Path()
        ..moveTo(dx - 3, 12)
        ..lineTo(dx + 3, 12)
        ..lineTo(dx, 12 + 18 * flick)
        ..close();
      canvas.drawPath(core, _p);
    }
  }
}
