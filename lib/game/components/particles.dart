import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../ladder_rush_game.dart';
import '../palette.dart';

class _Bit {
  _Bit(this.x, this.y, this.vx, this.vy, this.size, this.spin);
  double x;
  double y;
  double vx;
  double vy;
  final double size;
  final double spin;
  double angle = 0;
}

/// Chunks that fly off when something gets smashed (shield, rocket).
class Debris extends Component with HasGameReference<LadderRushGame> {
  Debris._(this._bits, Color color)
    : _fade = AlphaRamp.of(color),
      super(priority: 7);

  factory Debris.burst(Vector2 at, Color color, math.Random rng) {
    final bits = List.generate(14, (_) {
      final a = rng.nextDouble() * math.pi * 2;
      final s = 120 + rng.nextDouble() * 260;
      return _Bit(
        at.x,
        at.y,
        math.cos(a) * s,
        math.sin(a) * s - 120,
        4 + rng.nextDouble() * 7,
        (rng.nextDouble() - 0.5) * 16,
      );
    }, growable: false);
    return Debris._(bits, color);
  }

  final List<_Bit> _bits;
  final AlphaRamp _fade;
  final _paint = Paint();
  double _life = 0;
  static const _maxLife = 0.9;

  /// A square of side 1, scaled to each bit's size.
  static const _unit = Rect.fromLTWH(-0.5, -0.5, 1, 1);

  @override
  void update(double dt) {
    _life += dt;
    if (_life > _maxLife) {
      removeFromParent();
      return;
    }
    // Bits also scroll down with the building, which stops when the run does.
    final scroll = game.isPlaying ? game.speed : 0.0;
    for (var i = 0; i < _bits.length; i++) {
      final b = _bits[i];
      b.vy += 900 * dt;
      b.x += b.vx * dt;
      b.y += (b.vy + scroll) * dt;
      b.angle += b.spin * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    _paint.color = _fade.at(1 - _life / _maxLife);
    for (var i = 0; i < _bits.length; i++) {
      final b = _bits[i];
      canvas
        ..save()
        ..translate(b.x, b.y)
        ..rotate(b.angle)
        ..scale(b.size)
        ..drawRect(_unit, _paint)
        ..restore();
    }
  }
}
