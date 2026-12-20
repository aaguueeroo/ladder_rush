import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../buildings.dart';
import '../config.dart';
import '../palette.dart';
import '../parkour_rush_game.dart';
import 'building_looks.dart';

/// A season's light weather (buildings-and-stages spec, Seasons): falling
/// leaves in Autumn, snow in Winter, rain on a Rainy night; nothing in
/// Summer. Positions come from the time alone and the still flakes and
/// streaks are recorded once into tiles, so a frame allocates nothing.
///
/// Drawn in a box [width] × [height] from the origin; [far] draws only the
/// far layer (and five leaves), for the city map's card.
class WeatherArt {
  WeatherArt(this.season, {this.far = false});

  final Season season;
  final bool far;

  // Leaves: base x (0 to 1), phase, size, colour, fall speed, sway period.
  static final _leaves = List.generate(10, (i) {
    final r = math.Random(i * 4049 + 17);
    return (
      x: r.nextDouble(),
      phase: r.nextDouble(),
      size: 0.8 + 0.4 * r.nextDouble(),
      colour: _leafColours[i % _leafColours.length],
      speed: 30 + 15 * r.nextDouble(),
      period: 2.6 + 1.4 * r.nextDouble(),
    );
  }, growable: false);
  static const _leafColours = [
    Palette.leafOrange,
    Palette.leafRust,
    Palette.leafGold,
  ];
  static const _mapLeaves = 5;
  static const _leafSway = 18.0;
  static const _leafTurn = 40 * math.pi / 180;

  /// A tile's height; its width is the box's.
  static const _tile = 600.0;
  static const _snowSway = 8.0;
  static const _snowSwayPeriod = 5.0;
  static const _rainSlant = 12 * math.pi / 180;

  static final _paint = Paint();
  static final _leafPaints = {
    for (final c in _leafColours) c: Paint()..color = c.withAlpha(217),
  };

  /// The tiles, recorded for one width; again only when it changes.
  Picture? _farTile;
  Picture? _nearTile;
  double _tileWidth = -1;

  void paint(Canvas c, double width, double height, double t) {
    switch (season) {
      case Season.summer:
        return;
      case Season.autumn:
        _paintLeaves(c, width, height, t);
      case Season.winter || Season.rainyNight:
        _ensureTiles(width);
        final snow = season == Season.winter;
        final sway = snow
            ? _snowSway * math.sin(2 * math.pi * t / _snowSwayPeriod)
            : 0.0;
        _paintTile(c, _farTile!, height, t * (snow ? 20 : 380), sway);
        if (!far) {
          _paintTile(c, _nearTile!, height, t * (snow ? 40 : 560), sway);
        }
    }
  }

  void _paintLeaves(Canvas c, double width, double height, double t) {
    final count = far ? _mapLeaves : _leaves.length;
    final span = height + 20;
    for (var i = 0; i < count; i++) {
      final l = _leaves[i];
      final y = (l.phase * span + l.speed * t) % span - 10;
      final swing = math.sin(2 * math.pi * (t / l.period + l.phase));
      c
        ..save()
        ..translate(l.x * width + _leafSway * swing, y)
        ..rotate(_leafTurn * swing)
        ..scale(l.size)
        ..drawPath(SeasonalLook.leaf, _leafPaints[l.colour]!)
        ..restore();
    }
  }

  /// [tile] repeated down the box, moved down by [fallen] and across by
  /// [sway].
  void _paintTile(
    Canvas c,
    Picture tile,
    double height,
    double fallen,
    double sway,
  ) {
    final offset = fallen % _tile;
    for (var y = offset - _tile; y < height; y += _tile) {
      c
        ..save()
        ..translate(sway, y)
        ..drawPicture(tile)
        ..restore();
    }
  }

  void _ensureTiles(double width) {
    if (_tileWidth == width) return;
    _farTile?.dispose();
    _nearTile?.dispose();
    _tileWidth = width;
    final snow = season == Season.winter;
    _farTile = _record(width, 1, snow);
    _nearTile = _record(width, 2, snow);
  }

  static Picture _record(double width, int layer, bool snow) {
    final recorder = PictureRecorder();
    final c = Canvas(recorder);
    final r = math.Random(layer * 31 + (snow ? 0 : 7));
    final near = layer == 2;
    if (snow) {
      _paint
        ..style = PaintingStyle.fill
        ..color = Palette.snow.withAlpha(near ? 191 : 128);
      for (var i = 0; i < (near ? 24 : 40); i++) {
        final radius = near ? 2 + r.nextDouble() : 1 + 0.5 * r.nextDouble();
        c.drawCircle(
          Offset(r.nextDouble() * width, r.nextDouble() * _tile),
          radius,
          _paint,
        );
      }
    } else {
      final length = near ? 18.0 : 12.0;
      final dx = -length * math.sin(_rainSlant);
      final dy = length * math.cos(_rainSlant);
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Palette.rainStreak.withAlpha(near ? 102 : 64);
      for (var i = 0; i < 30; i++) {
        final x = r.nextDouble() * width;
        final y = r.nextDouble() * _tile;
        c.drawLine(Offset(x, y), Offset(x + dx, y + dy), _paint);
      }
      _paint.style = PaintingStyle.fill;
    }
    return recorder.endRecording();
  }

  void dispose() {
    _farTile?.dispose();
    _nearTile?.dispose();
    _farTile = _nearTile = null;
    _tileWidth = -1;
  }
}

/// The weather over the world, under every hazard, pickup, pop and the
/// climber: added right after the [Building], at its priority. Off in the
/// Weekly Climb (no season), with reduce motion, and in Summer.
class Weather extends Component with HasGameReference<ParkourRushGame> {
  Weather() : super(priority: 1);

  /// One per season, by its index: made once, when first needed.
  final _arts = List<WeatherArt?>.filled(Season.values.length, null);

  /// The box it fills: the whole screen, margins included.
  static const _overscan = 20.0;

  @override
  void render(Canvas canvas) {
    final season = game.building?.season;
    if (season == null || season == Season.summer || game.reduceMotion) {
      return;
    }
    final art = _arts[season.index] ??= WeatherArt(season);
    canvas
      ..save()
      ..translate(-_overscan, -_overscan);
    art.paint(
      canvas,
      kDesignWidth + 2 * _overscan,
      game.viewHeight + 2 * _overscan,
      game.elapsed,
    );
    canvas.restore();
  }

  @override
  void onRemove() {
    for (var i = 0; i < _arts.length; i++) {
      _arts[i]?.dispose();
      _arts[i] = null;
    }
    super.onRemove();
  }
}
