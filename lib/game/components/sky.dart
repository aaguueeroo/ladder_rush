import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';

/// Sky behind the building. Its colour tells you how high you are:
/// day, sunset, night, then the edge of space.
class Sky extends Component with HasGameReference<LadderRushGame> {
  Sky() : super(priority: 0);

  static const _bands = <(double, List<Color>)>[
    (0, Palette.skyDay),
    (400, Palette.skyDay),
    (900, Palette.skySunset),
    (1600, Palette.skyNight),
    (2600, Palette.skySpace),
  ];

  /// 0 in daylight, 1 at night. Used by the building to dim and light up.
  static double nightness(double meters) =>
      ((meters - 700) / 900).clamp(0.0, 1.0);

  static List<Color> colorsAt(double meters) {
    for (var i = 1; i < _bands.length; i++) {
      final (m1, c1) = _bands[i];
      if (meters <= m1) {
        final (m0, c0) = _bands[i - 1];
        final t = m1 == m0 ? 0.0 : (meters - m0) / (m1 - m0);
        return [Color.lerp(c0[0], c1[0], t)!, Color.lerp(c0[1], c1[1], t)!];
      }
    }
    return _bands.last.$2;
  }

  final _stars = List.generate(70, (i) {
    final r = math.Random(i * 7919);
    return Offset(r.nextDouble(), r.nextDouble());
  });

  @override
  void render(Canvas canvas) {
    final meters = game.distance / kUnitsPerMeter;
    final colors = colorsAt(meters);
    final rect = Rect.fromLTWH(
      -20,
      -20,
      kDesignWidth + 40,
      game.viewHeight + 40,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.linear(rect.topCenter, rect.bottomCenter, colors),
    );

    final night = nightness(meters);
    if (night > 0) {
      final p = Paint();
      for (var i = 0; i < _stars.length; i++) {
        final s = _stars[i];
        // Stars drift slowly for parallax.
        final y =
            (s.dy * game.viewHeight + game.distance * 0.05) % game.viewHeight;
        final twinkle = 0.6 + 0.4 * math.sin(game.elapsed * 2 + i);
        p.color = Color.fromRGBO(255, 255, 255, night * twinkle);
        canvas.drawCircle(
          Offset(s.dx * kDesignWidth, y),
          i % 5 == 0 ? 1.6 : 1,
          p,
        );
      }
    }
  }
}
