import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;

import '../config.dart';
import '../parkour_rush_game.dart';
import '../palette.dart';
import '../shop.dart';
import '../../services/feedback.dart';
import 'climber_art.dart';

/// The climber. Game logic lives in [tick] (only called while playing);
/// [update] only drives animation so the climber idles on the menu too.
class Player extends PositionComponent with HasGameReference<ParkourRushGame> {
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

  /// When the last moves happened ([ParkourRushGame.elapsed]), and the
  /// column left by the last lane change: close calls are judged on them.
  int previousLane = 1;
  double lastLaneChangeAt = double.negativeInfinity;
  double lastJumpAt = double.negativeInfinity;
  double lastDuckAt = double.negativeInfinity;

  /// Seconds of the blink after a Second Wind.
  double reviveTime = 0;

  /// Seconds of the blink after a glide (it doesn't hold the grip).
  double _glideBlink = 0;

  /// Seconds left of the Spare helmet's shine.
  double _shineLeft = 0;

  /// Seconds to leap one column over (Agility), set for each climb.
  double leapTime = kLaneSwitchTime;

  /// Over a long gap: the jump stays at the top of its arc.
  bool holdJump = false;

  /// Out of grip: hanging by one hand.
  bool _hanging = false;
  double _hangTime = 0;

  bool _dead = false;

  /// On the rooftop: the pull-up (jump pose), then the cheer.
  bool _arriving = false;
  bool _cheering = false;
  double _squashLeft = 0;
  double _deadTime = 0;
  double _deadSpin = 0;
  double _climbPhase = 0;
  double _lean = 0;

  /// Seconds to slide one column over: a swipe, or a gust's slower push.
  late double _slideTime = leapTime;

  /// The leap pose shows until [_leapUntil] ([ParkourRushGame.elapsed]),
  /// toward [_leapDir]: the slide, then [_leapHold] more on the new column.
  double _leapUntil = double.negativeInfinity;
  int _leapDir = 1;
  static const _leapHold = 0.08;

  /// Leaning into a gust: -1 toward the left, 1 toward the right, eased.
  double _wind = 0;
  double _windTarget = 0;
  static const _windIn = 0.1;
  static const _windOut = 0.15;

  /// The lean after a lane change shrinks to 0.1% each second.
  static final _leanDecay = math.log(0.001);

  bool get isAirborne => jumpTime > 0 || boostTime > 0;
  bool get isDucking => duckTime > 0;

  /// Between columns: a leap or a gust's push.
  bool get isSliding => laneVisual != lane;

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
    _glideBlink = _shineLeft = 0;
    lastLaneChangeAt = lastJumpAt = lastDuckAt = double.negativeInfinity;
    hasShield = false;
    _dead = false;
    _arriving = _cheering = false;
    _squashLeft = 0;
    _deadTime = 0;
    _deadSpin = 0;
    _lean = 0;
    _wind = _windTarget = 0;
    _slideTime = leapTime;
    _leapUntil = double.negativeInfinity;
    holdJump = _hanging = false;
  }

  /// Leaps one column over. False against the building edge.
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
    _slideTime = leapTime;
    _leap(dir);
    return true;
  }

  void _leap(int dir) {
    _leapDir = dir;
    _leapUntil = game.elapsed + _slideTime + _leapHold;
  }

  /// A gust moves the climber one column in [dir], over [kGustPushTime].
  /// Not a dodge: close calls never count it.
  void pushLane(int dir) {
    lane = (lane + dir).clamp(0, kLaneCount - 1);
    previousLane = lane;
    _slideTime = kGustPushTime;
    _leap(dir);
  }

  /// Leans toward [side] (-1 left, 1 right) until [stopLeaning].
  void leanInto(int side) => _windTarget = side.toDouble();

  void stopLeaning() => _windTarget = 0;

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

  /// Agility's dodge: ducks by itself at the last moment, without ending a
  /// jump and without counting as the player's duck.
  void dodgeDuck() => duckTime = kDuckTime;

  /// Out of grip: one hand on the hold, the rest dangling.
  void hang() {
    _hanging = true;
    _hangTime = 0;
    jumpTime = duckTime = 0;
    holdJump = false;
    laneVisual = lane.toDouble();
    _leapUntil = double.negativeInfinity;
  }

  /// The roof is reached: hands up on its edge, on the column it is on.
  void arrive() {
    _arriving = true;
    jumpTime = duckTime = boostTime = 0;
    laneVisual = lane.toDouble();
    _leapUntil = double.negativeInfinity;
    _windTarget = _wind = 0;
  }

  /// Landed on the rooftop: the cheer, after a short squash.
  void cheer({required bool squash}) {
    _cheering = true;
    _squashLeft = squash ? kRoofSquashTime : 0;
  }

  /// The Spare helmet went on: one shine across it.
  void shine() => _shineLeft = _shineTime;

  /// Back on the wall after a glide: a squash, then [blink] seconds of
  /// blinking.
  void landGlide({required double blink, required bool squash}) {
    jumpTime = duckTime = 0;
    _glideBlink = blink;
    _squashLeft = squash ? kRoofSquashTime : 0;
  }

  void die() {
    _hanging = holdJump = false;
    _dead = true;
    _deadTime = 0;
    _deadSpin = (game.random.nextBool() ? 1 : -1) * 5.0;
  }

  /// Back on the wall after a Second Wind, blinking for [blinkTime].
  void revive(double blinkTime) {
    _dead = _hanging = holdJump = false;
    _deadTime = 0;
    jumpTime = duckTime = 0;
    laneVisual = lane.toDouble();
    _leapUntil = double.negativeInfinity;
    reviveTime = blinkTime;
  }

  /// Game logic, called by the game while a run is in progress.
  void tick(double dt) {
    final step = dt / _slideTime;
    if ((laneVisual - lane).abs() <= step) {
      laneVisual = lane.toDouble();
      _slideTime = leapTime;
    } else {
      laneVisual += (lane > laneVisual ? 1 : -1) * step;
    }
    if (jumpTime > 0) {
      // Over a long gap the jump comes up to the top of its arc and holds
      // there.
      const top = kJumpTime / 2;
      jumpTime = !holdJump
          ? math.max(0, jumpTime - dt)
          : jumpTime < top
          // Met late in its arc: it eases back up over about 100 ms.
          ? math.min(top, jumpTime + dt * top / _riseTime)
          : math.max(top, jumpTime - dt);
    }
    if (duckTime > 0) duckTime = math.max(0, duckTime - dt);
    if (boostTime > 0) boostTime = math.max(0, boostTime - dt);
    if (magnetTime > 0) magnetTime = math.max(0, magnetTime - dt);
    if (reviveTime > 0) reviveTime = math.max(0, reviveTime - dt);
    if (_glideBlink > 0) _glideBlink = math.max(0, _glideBlink - dt);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final playing = game.status.value == GameStatus.playing;
    if (playing) {
      // Limbs cycle faster the faster we climb, a pat on the sill each
      // hand-over-hand cycle (2 of phase), so the speed is heard; none in
      // the air (a jump, the rocket).
      final cycle = (_climbPhase / 2).floor();
      _climbPhase += dt * game.speed / 26;
      if ((_climbPhase / 2).floor() != cycle && !isAirborne && !_dead) {
        game.feedback.play(Sfx.climbTap);
      }
    } else if (!_dead) {
      _climbPhase += dt * 1.5; // idle sway
    }
    _lean *= math.exp(_leanDecay * dt);
    if (_wind != _windTarget) {
      final rate = dt / (_windTarget == 0 ? _windOut : _windIn);
      _wind = _windTarget > _wind
          ? math.min(_windTarget, _wind + rate)
          : math.max(_windTarget, _wind - rate);
    }
    if (_dead) _deadTime += dt;
    if (_hanging) _hangTime += dt;
    if (_squashLeft > 0) _squashLeft = math.max(0, _squashLeft - dt);
    if (_shineLeft > 0) _shineLeft = math.max(0, _shineLeft - dt);
    position.setValues(centerX, game.playerScreenY);
  }

  /// The pose: a fall over everything, then a leap (short, and it tells
  /// where the climber is going), then a jump or a duck.
  ClimberPose get _pose {
    if (_dead) return ClimberPose.fall;
    if (_cheering) return ClimberPose.cheer;
    if (_arriving) return ClimberPose.jump;
    if (_hanging) return ClimberPose.hang;
    if (_wing > 0) return ClimberPose.glide;
    if (game.elapsed < _leapUntil) return ClimberPose.leap;
    if (jumpTime > 0) return ClimberPose.jump;
    if (duckTime > 0) return ClimberPose.duck;
    return ClimberPose.climb;
  }

  /// Squash on take-off, stretch through the arc.
  static const _squashTime = 0.08;

  static const _shineTime = 0.3;

  /// How open the Glider's wing is, 0 to 1: it unfolds after the
  /// hit-stop and folds at the end of the glide.
  double get _wing {
    final t = game.glideTime;
    if (t == null || t < kGlideHitStopTime) return 0;
    if (t >= kGlideTime) {
      return 1 - ((t - kGlideTime) / (kGlideFoldTime - kGlideTime)).clamp(0, 1);
    }
    final open = ((t - kGlideHitStopTime) / kGlideWingTime).clamp(0.0, 1.0);
    return Curves.easeOutBack.transform(open);
  }

  /// The glide's swing out from the wall and back, 0 to 1 to 0.
  double get _glideSwing {
    final t = game.glideTime;
    if (t == null || t < kGlideHitStopTime || t > kGlideTime) return 0;
    return math.sin(
      math.pi * (t - kGlideHitStopTime) / (kGlideTime - kGlideHitStopTime),
    );
  }

  /// Motion lines beside the climber at the start of a duck.
  static const _duckLinesTime = 0.2;

  @override
  void render(Canvas canvas) {
    canvas.save();
    if (_dead) {
      // Knocked off the wall: drop and spin away.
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
    if (_squashLeft > 0) {
      sx = 1.1;
      sy = 0.9;
    }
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
    // A long jump stretches at the top of its arc.
    if (holdJump) canvas.scale(0.92, 1.1);
    if (_hanging) {
      // One swing of ±6° over the slip.
      final t = (_hangTime / kGripSlipTime).clamp(0.0, 1.0);
      canvas.rotate(_hangSwing * math.sin(t * 2 * math.pi) * (1 - t));
    }
    if (_wind != 0) {
      // Leaning into a gust: 14° and a slight squash, motion lines on the
      // downwind side; with reduce motion a 6° tilt only.
      final reduce = game.reduceMotion;
      canvas.rotate(_wind * (reduce ? _windTiltReduced : _windTilt));
      if (!reduce) {
        final k = _wind.abs();
        sx *= 1 + 0.05 * k;
        sy *= 1 - 0.05 * k;
        canvas
          ..save()
          ..scale(_wind > 0 ? -1 : 1, 1)
          ..drawPath(_windLines, _windLinePaint)
          ..restore();
      }
    }
    final swing = game.reduceMotion ? 0.0 : _glideSwing;
    if (swing > 0) {
      // Off the wall toward the camera and back, swaying.
      canvas
        ..rotate(_glideSway * math.sin(swing * 2 * math.pi))
        ..scale(1 + 0.1 * swing);
    }
    if (duckTime > kDuckTime - _duckLinesTime) _drawDuckLines(canvas);
    canvas.scale(scale * sx, scale * sy * (1 - 0.35 * duckK));
    final wing = _wing;
    if (wing > 0) _drawWing(canvas, wing);

    if (boostTime > 0) _drawFlames(canvas);
    if (jumpK > 0) _drawShadow(canvas, jumpK);
    if (magnetTime > 0) _drawMagnetAura(canvas);
    // Blinks at 2.5 Hz after a Second Wind or a glide.
    final blinkTime = math.max(reviveTime, _glideBlink);
    final blink = blinkTime > 0 && math.sin(blinkTime * 2.5 * 2 * math.pi) < 0;
    if (blink) canvas.saveLayer(null, _blinkPaint);
    _art.draw(
      canvas,
      look,
      pose: _pose,
      phase: _climbPhase,
      leapDir: _leapDir,
      helmet: hasShield,
      handShake: _handShake,
    );
    if (blink) canvas.restore();
    if (_shineLeft > 0) _drawShine(canvas);
    if (hasShield) _drawShield(canvas, Palette.shieldRing);
    if (blinkTime > 0) _drawShield(canvas, Palette.uiCream);
    if (_dead) _drawStars(canvas);
    canvas.restore();
  }

  // Paints and paths are built once: the climber is drawn every frame.
  final _p = Paint();
  final _art = ClimberArt();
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

  static const _hangSwing = 6 * math.pi / 180;
  static const _glideSway = 6 * math.pi / 180;

  /// The Glider's wing over the climber's hands: a flat triangle 72 wide
  /// and 20 tall with two stripes, unfolding sideways.
  static final _wingPath = Path()
    ..moveTo(-36, -40)
    ..lineTo(0, -60)
    ..lineTo(36, -40)
    ..close();
  static final _wingStripes = Path()
    ..moveTo(-4, -58)
    ..lineTo(-14, -40)
    ..moveTo(4, -58)
    ..lineTo(14, -40);
  static final _wingFill = Paint()..color = Palette.uiAccent;
  static final _wingInk = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeJoin = StrokeJoin.round;
  static final _wingStripe = Paint()
    ..color = Palette.uiCream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  void _drawWing(Canvas canvas, double open) {
    canvas
      ..save()
      ..scale(open, 1)
      ..drawPath(_wingPath, _wingInk)
      ..drawPath(_wingPath, _wingFill)
      ..drawPath(_wingStripes, _wingStripe)
      ..restore();
  }

  /// The Spare helmet's shine: a cream arc sweeping across the helmet.
  static final _shinePaint = Paint()
    ..color = Palette.uiCream.withAlpha(115)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  static final _shineRect = Rect.fromCircle(
    center: const Offset(0, -23),
    radius: 8,
  );

  void _drawShine(Canvas canvas) {
    final t = 1 - _shineLeft / _shineTime;
    canvas.drawArc(
      _shineRect,
      math.pi + t * math.pi * 0.7,
      0.9,
      false,
      _shinePaint,
    );
  }

  /// A long jump met late in its arc rises back to the top in this time.
  static const _riseTime = 0.1;

  /// Low grip: the hands shake ±1.5 at 12 Hz; not with reduce motion.
  double get _handShake => game.gripLow && !_dead && !game.reduceMotion
      ? 1.5 * math.sin(game.elapsed * 12 * 2 * math.pi)
      : 0;

  static const _windTilt = 14 * math.pi / 180;
  static const _windTiltReduced = 6 * math.pi / 180;
  static final _windLinePaint = Paint()
    ..color = Palette.uiInk.withAlpha(102)
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;

  /// Three short lines on the right (downwind of a lean to the left).
  static final _windLines = () {
    final path = Path();
    for (final y in [-12.0, 0.0, 12.0]) {
      path
        ..moveTo(24, y)
        ..lineTo(34, y);
    }
    return path;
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

  /// The rocket's flame, for other flames in the world (space junk).
  static Path get flamePath => _flame;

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
