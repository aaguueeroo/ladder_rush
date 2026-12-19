import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../ladder_rush_game.dart';

class _Bit {
  _Bit(this.pos, this.vel, this.size, this.spin);
  Vector2 pos;
  Vector2 vel;
  double size;
  double spin;
  double angle = 0;
}

/// Chunks that fly off when something gets smashed (shield, rocket).
class Debris extends Component with HasGameReference<LadderRushGame> {
  Debris._(this._bits, this._color) : super(priority: 7);

  factory Debris.burst(Vector2 at, Color color, math.Random rng) {
    final bits = List.generate(14, (_) {
      final a = rng.nextDouble() * math.pi * 2;
      final s = 120 + rng.nextDouble() * 260;
      return _Bit(
        at.clone(),
        Vector2(math.cos(a) * s, math.sin(a) * s - 120),
        4 + rng.nextDouble() * 7,
        (rng.nextDouble() - 0.5) * 16,
      );
    });
    return Debris._(bits, color);
  }

  final List<_Bit> _bits;
  final Color _color;
  double _life = 0;
  static const _maxLife = 0.9;

  @override
  void update(double dt) {
    _life += dt;
    if (_life > _maxLife) {
      removeFromParent();
      return;
    }
    for (final b in _bits) {
      b.vel.y += 900 * dt;
      // Bits also scroll down with the building.
      b.pos.add(b.vel * dt + Vector2(0, game.speed * dt));
      b.angle += b.spin * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint()
      ..color = _color.withValues(alpha: 1 - _life / _maxLife);
    for (final b in _bits) {
      canvas.save();
      canvas.translate(b.pos.x, b.pos.y);
      canvas.rotate(b.angle);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size),
        paint,
      );
      canvas.restore();
    }
  }
}
