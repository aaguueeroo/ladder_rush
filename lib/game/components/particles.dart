import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../parkour_rush_game.dart';
import '../palette.dart';

class _Bit {
  _Bit(this.x, this.y, this.vx, this.vy, this.size, this.spin, this.index);
  double x;
  double y;
  double vx;
  double vy;
  final double size;
  final double spin;

  /// Odd bits are ink, every third one a triangle.
  final int index;
  double angle = 0;
}

/// Chunks that fly off when something gets smashed (shield, rocket): the
/// thing's colour and ink, squares and triangles.
class Debris extends Component with HasGameReference<ParkourRushGame> {
  Debris._(this._bits, Color color)
    : _fade = AlphaRamp.of(color),
      super(priority: 7);

  /// A burst at (x, y) in view coordinates.
  factory Debris.burst(
    double x,
    double y,
    Color color,
    math.Random rng, {
    int count = 14,
  }) {
    final bits = List.generate(count, (i) {
      final a = rng.nextDouble() * math.pi * 2;
      final s = 120 + rng.nextDouble() * 260;
      return _Bit(
        x,
        y,
        math.cos(a) * s,
        math.sin(a) * s - 120,
        4 + rng.nextDouble() * 7,
        (rng.nextDouble() - 0.5) * 16,
        i,
      );
    }, growable: false);
    return Debris._(bits, color);
  }

  final List<_Bit> _bits;
  final AlphaRamp _fade;
  static final _inkFade = AlphaRamp.of(Palette.uiInk);
  final _paint = Paint();
  final _inkPaint = Paint();
  double _life = 0;
  static const _maxLife = 0.9;

  /// A square and a triangle of side 1, scaled to each bit's size.
  static const _unit = Rect.fromLTWH(-0.5, -0.5, 1, 1);
  static final _triangle = Path()
    ..moveTo(0, -0.6)
    ..lineTo(0.55, 0.4)
    ..lineTo(-0.55, 0.4)
    ..close();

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
    final opacity = 1 - _life / _maxLife;
    _paint.color = _fade.at(opacity);
    _inkPaint.color = _inkFade.at(opacity);
    for (var i = 0; i < _bits.length; i++) {
      final b = _bits[i];
      final paint = b.index.isOdd ? _inkPaint : _paint;
      canvas
        ..save()
        ..translate(b.x, b.y)
        ..rotate(b.angle)
        ..scale(b.size);
      if (b.index % 3 == 0) {
        canvas.drawPath(_triangle, paint);
      } else {
        canvas.drawRect(_unit, paint);
      }
      canvas.restore();
    }
  }
}
