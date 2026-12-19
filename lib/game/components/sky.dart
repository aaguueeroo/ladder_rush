import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../config.dart';
import '../parkour_rush_game.dart';
import '../palette.dart';
import 'building.dart';

/// Sky behind the building. On the endless building its colour tells you
/// how high you are: day, sunset, night, then the edge of space. On a
/// building with a roof it is that building's sky for the whole climb, and
/// above the roof line it fills the whole width.
///
/// The building covers everything but two thin margins, so only those (and
/// what is above a roof) are painted. The gradient is rebuilt only when its
/// colours actually change.
class Sky extends Component with HasGameReference<ParkourRushGame> {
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

  /// The sky's area, a little larger than the view so a camera shake never
  /// shows its edge.
  static const _overscan = 20.0;

  static final _stars = List.generate(70, (i) {
    final r = math.Random(i * 7919);
    return Offset(r.nextDouble(), r.nextDouble());
  }, growable: false);

  static double _starRadius(int i) => i % 5 == 0 ? 1.6 : 1;

  static final _allStars = List.generate(_stars.length, (i) => i);

  /// Per star, whether it is in a margin, not behind the building.
  static final _inMargin = [
    for (var i = 0; i < _stars.length; i++)
      _stars[i].dx * kDesignWidth - _starRadius(i) < Building.left ||
          _stars[i].dx * kDesignWidth + _starRadius(i) > Building.right,
  ];

  /// Stars that are not hidden behind the building.
  static final _visibleStars = [
    for (var i = 0; i < _stars.length; i++)
      if (_inMargin[i]) i,
  ];

  final _paint = Paint();
  final _starPaint = Paint();
  static final _starColor = AlphaRamp.of(const Color(0xFFFFFFFF));

  double _viewHeight = -1;
  int _top = 0;
  int _bottom = 0;
  Rect _leftMargin = Rect.zero;
  Rect _rightMargin = Rect.zero;

  /// The whole view, for the sky above a roof.
  Rect _full = Rect.zero;

  @override
  void render(Canvas canvas) {
    final look = game.look;
    final meters = game.skyMeters;
    _updateShader(meters, look?.sky);
    canvas.drawRect(_leftMargin, _paint);
    canvas.drawRect(_rightMargin, _paint);
    final roof = game.course.roofHeight;
    final roofY = roof == null ? -_overscan : game.screenY(roof);
    // Above a roof the whole width is sky; the building covers the rest.
    if (roofY > -_overscan) canvas.drawRect(_full, _paint);

    final night = look == null
        ? nightness(meters)
        : (look.stars ? look.night : 0.0);
    if (night <= 0) return;
    final height = game.viewHeight;
    final stars = look == null ? _visibleStars : _allStars;
    for (var v = 0; v < stars.length; v++) {
      final i = stars[v];
      final s = _stars[i];
      // Stars drift slowly for parallax.
      final y = (s.dy * height + game.distance * 0.05) % height;
      // Above a roof the whole width is sky; below it only the margins.
      if (look != null && y > roofY && !_inMargin[i]) continue;
      final twinkle = 0.6 + 0.4 * math.sin(game.elapsed * 2 + i);
      _starPaint.color = _starColor.at(night * twinkle);
      canvas
        ..save()
        ..translate(s.dx * kDesignWidth, y)
        ..drawCircle(Offset.zero, _starRadius(i), _starPaint)
        ..restore();
    }
  }

  /// The gradient of [sky] ([top, bottom]), or of the altitude bands at
  /// [meters].
  void _updateShader(double meters, List<Color>? sky) {
    final top = sky?[0].toARGB32() ?? _colorAt(meters, 0);
    final bottom = sky?[1].toARGB32() ?? _colorAt(meters, 1);
    final height = game.viewHeight;
    if (top == _top && bottom == _bottom && height == _viewHeight) return;
    _top = top;
    _bottom = bottom;
    _viewHeight = height;
    const t = -_overscan;
    final b = height + _overscan;
    _leftMargin = Rect.fromLTRB(-_overscan, t, Building.left, b);
    _rightMargin = Rect.fromLTRB(
      Building.right,
      t,
      kDesignWidth + _overscan,
      b,
    );
    _full = Rect.fromLTRB(-_overscan, t, kDesignWidth + _overscan, b);
    _paint.shader = Gradient.linear(
      const Offset(kDesignWidth / 2, t),
      Offset(kDesignWidth / 2, b),
      [Color(top), Color(bottom)],
    );
  }

  /// The sky colour (ARGB) at a height: [end] 0 is the top, 1 the bottom.
  static int _colorAt(double meters, int end) {
    for (var i = 1; i < _bands.length; i++) {
      final band = _bands[i];
      if (meters <= band.$1) {
        final previous = _bands[i - 1];
        final span = band.$1 - previous.$1;
        final t = span == 0 ? 0.0 : (meters - previous.$1) / span;
        return _lerp(previous.$2[end], band.$2[end], t);
      }
    }
    return _bands.last.$2[end].toARGB32();
  }

  /// Channel by channel, rounded to 8 bits, so colours that look the same
  /// compare equal and the gradient is not rebuilt.
  static int _lerp(Color a, Color b, double t) {
    final x = a.toARGB32();
    final y = b.toARGB32();
    var out = 0;
    for (var shift = 0; shift < 32; shift += 8) {
      final from = (x >> shift) & 0xFF;
      final to = (y >> shift) & 0xFF;
      out |= (from + (to - from) * t).round().clamp(0, 255) << shift;
    }
    return out;
  }
}
