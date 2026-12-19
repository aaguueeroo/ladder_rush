import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

import '../parkour_rush_game.dart';
import '../palette.dart';

enum _Kind { puff, sparkle, ring }

/// One short-lived effect, kept in a pool and reused.
class _Fx {
  _Kind kind = _Kind.puff;
  double x = 0;

  /// World height, so the effect scrolls with the building.
  double h = 0;
  double dx = 0;
  double dy = 0;
  double age = 0;
  double life = 0;
  bool alive = false;
}

/// The small game-feel effects: chalk puffs on a lane change, coin
/// sparkles, the ring when a helmet breaks, and the rocket's speed lines.
/// Everything lives in fixed pools: nothing is allocated while playing.
class Effects extends Component with HasGameReference<ParkourRushGame> {
  Effects() : super(priority: 7);

  final _pool = List.generate(48, (_) => _Fx(), growable: false);

  final _paint = Paint();
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _speedLinePaint = Paint()
    ..color = const Color(0x80FFFFFF)
    ..strokeWidth = 2;
  static final _cream = AlphaRamp.of(Palette.uiCream);
  static final _shine = AlphaRamp.of(Palette.coinShine);
  static final _ring = AlphaRamp.of(Palette.shieldBreak);

  static const _puffTime = 0.2;
  static const _sparkleTime = 0.25;
  static const _ringTime = 0.3;

  /// Two cream chalk puffs where the hands let go of the column centred
  /// at [x], the climber's centre at height [h].
  void puff(double x, double h) {
    _spawn(_Kind.puff, x - _handX, h + _handH, -20, 0, _puffTime);
    _spawn(_Kind.puff, x + _handX, h + _handH, 20, 0, _puffTime);
  }

  /// The hands, from the climber's centre: across, and up.
  static const _handX = 14.0;
  static const _handH = 31.0;

  /// Four sparkles flying out of a coin.
  void sparkles(double x, double h) {
    for (var i = 0; i < 4; i++) {
      final a = math.pi / 4 + i * math.pi / 2;
      _spawn(
        _Kind.sparkle,
        x,
        h,
        math.cos(a) * 28,
        math.sin(a) * 28,
        _sparkleTime,
      );
    }
  }

  /// The blue ring around the climber when the helmet breaks.
  void shieldRing() =>
      _spawn(_Kind.ring, game.player.centerX, game.distance, 0, 0, _ringTime);

  void clear() {
    for (final fx in _pool) {
      fx.alive = false;
    }
    _speedLinesOn = false;
  }

  void _spawn(_Kind kind, double x, double h, double dx, double dy, double l) {
    for (final fx in _pool) {
      if (fx.alive) continue;
      fx
        ..kind = kind
        ..x = x
        ..h = h
        ..dx = dx
        ..dy = dy
        ..age = 0
        ..life = l
        ..alive = true;
      return;
    }
  }

  // ------------------------------------------------- rocket speed lines

  static const _lineCount = 8;
  final _lineX = Float64List(_lineCount);
  final _lineY = Float64List(_lineCount);
  final _lineLength = Float64List(_lineCount);
  bool _speedLinesOn = false;

  void _resetLine(int i, double y) {
    final rng = game.random;
    _lineX[i] = rng.nextDouble() * 400;
    _lineY[i] = y;
    _lineLength[i] = 60 + rng.nextDouble() * 80;
  }

  @override
  void update(double dt) {
    for (final fx in _pool) {
      if (!fx.alive) continue;
      fx.age += dt;
      if (fx.age >= fx.life) fx.alive = false;
    }
    final boosting = game.isPlaying && game.isBoosting;
    if (boosting && !_speedLinesOn) {
      for (var i = 0; i < _lineCount; i++) {
        _resetLine(i, game.random.nextDouble() * game.viewHeight);
      }
    }
    _speedLinesOn = boosting;
    if (boosting) {
      // Falling at three times the scroll speed.
      for (var i = 0; i < _lineCount; i++) {
        _lineY[i] += 3 * game.speed * dt;
        if (_lineY[i] - _lineLength[i] > game.viewHeight) {
          _resetLine(i, -_lineLength[i] * game.random.nextDouble());
        }
      }
    }
  }

  @override
  void render(Canvas canvas) {
    if (_speedLinesOn) {
      for (var i = 0; i < _lineCount; i++) {
        canvas
          ..save()
          ..translate(_lineX[i], _lineY[i])
          ..scale(1, _lineLength[i])
          ..drawLine(const Offset(0, -1), Offset.zero, _speedLinePaint)
          ..restore();
      }
    }
    for (final fx in _pool) {
      if (!fx.alive) continue;
      final t = fx.age / fx.life;
      final y = game.screenY(fx.h) - fx.dy * fx.age;
      final x = fx.x + fx.dx * fx.age;
      canvas
        ..save()
        ..translate(x, y);
      switch (fx.kind) {
        case _Kind.puff:
          _paint.color = _cream.at(0.6 * (1 - t));
          canvas.drawCircle(Offset.zero, 4 + 6 * t, _paint);
        case _Kind.sparkle:
          _stroke
            ..color = _shine.at(1 - t)
            ..strokeWidth = 2;
          canvas
            ..drawLine(const Offset(-3, 0), const Offset(3, 0), _stroke)
            ..drawLine(const Offset(0, -3), const Offset(0, 3), _stroke);
        case _Kind.ring:
          _stroke
            ..color = _ring.at(1 - t)
            ..strokeWidth = 4;
          canvas.drawCircle(Offset.zero, 30 + 60 * t, _stroke);
      }
      canvas.restore();
    }
  }
}

/// A full-screen white flash, over everything in the world.
class ScreenFlash extends Component with HasGameReference<ParkourRushGame> {
  ScreenFlash() : super(priority: 100);

  double _left = 0;
  double _length = 1;
  double _opacity = 0;
  final _paint = Paint();
  static final _white = AlphaRamp.of(const Color(0xFFFFFFFF));

  void flash(double opacity, double seconds) {
    _opacity = opacity;
    _length = seconds;
    _left = seconds;
  }

  /// Real seconds, so the flash fades the same in slow motion.
  void tick(double realDt) {
    if (_left > 0) _left = math.max(0, _left - realDt);
  }

  @override
  void render(Canvas canvas) {
    if (_left <= 0) return;
    // easeOut fade.
    final t = 1 - _left / _length;
    _paint.color = _white.at(_opacity * (1 - t) * (1 - t));
    canvas
      ..save()
      ..translate(-50, -50)
      ..scale(500, game.viewHeight + 100)
      ..drawRect(const Rect.fromLTWH(0, 0, 1, 1), _paint)
      ..restore();
  }
}
