import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';
import 'entity.dart';
import 'facade_art.dart';
import 'obstacles.dart';
import 'sky.dart';

/// The endless facade: brick wall, floors, windows, and the three ladders.
/// Only the floors on screen are drawn, so it never ends and costs the same
/// at 10 m as at 10 km.
///
/// The parts that repeat are pre-rendered in [FacadeArt]; a frame draws one
/// image per floor, the lit windows and flower boxes, and three tiled fills
/// per stretch of ladder.
class Building extends Component with HasGameReference<LadderRushGame> {
  Building() : super(priority: 1);

  static const left = FacadeArt.left;
  static const right = FacadeArt.right;

  /// The art of the zones on screen, newest first. Floors of at most two
  /// zones are ever visible together, so two are kept.
  final _arts = <FacadeArt>[];
  static const _maxArts = 2;
  final _paint = Paint();

  /// Drawn over the last floor of the zone below, for the cross-fade.
  static const _blend = Color(0x80000000);
  static const _opaque = Color(0xFF000000);

  /// Per visible floor, a bit per ladder with a hazard on it: no flower
  /// box there, so decoration never hides a hazard.
  final _hazardLanes = Int32List(_maxFloors);
  static const _maxFloors = 24;
  final _glowPaint = Paint();
  static final _glow = AlphaRamp.of(Palette.glassLit);
  static final _dim = AlphaRamp.of(Palette.nightTint);
  final _signs = <int, _FloorSign>{}; // insertion-ordered: oldest first
  static const _maxSigns = 40;

  /// The wall's area on screen, for the night tint.
  Rect _wall = Rect.zero;
  double _wallViewHeight = -1;

  static final _glowRects = List.generate(
    kLaneCount,
    FacadeArt.glowRect,
    growable: false,
  );

  @override
  void render(Canvas canvas) {
    final scale = game.baseZoom * game.devicePixelRatio;
    final art = _artFor(scale, _zoneOf(game.distance / kFloorHeight));
    final top = game.topHeight + 40;
    final bottom = game.bottomHeight - 40;
    final night = Sky.nightness(game.distance / kUnitsPerMeter);

    final firstFloor = math.max(0, (bottom / kFloorHeight).floor());
    final lastFloor = (top / kFloorHeight).ceil();

    _findHazardLanes(firstFloor);
    for (var f = firstFloor; f <= lastFloor; f++) {
      _drawFloor(canvas, scale, f, night, firstFloor);
    }
    for (var f = firstFloor; f <= lastFloor; f++) {
      if (f > 0 && f % 10 == 0) _drawFloorSign(canvas, f);
    }

    if (bottom < 0) _drawStreet(canvas);

    if (night > 0) {
      // Dusk: dim the wall, then re-light the lit windows on top.
      _paint.color = _dim.at(0.45 * night);
      canvas.drawRect(_wallRect(), _paint);
      _glowPaint.color = _glow.at(0.18 * night);
      for (var f = math.max(1, firstFloor); f <= lastFloor; f++) {
        _relightFloor(canvas, art, f, night);
      }
    }

    _drawLadders(canvas, art, math.max(bottom, 8), top);
  }

  @override
  void onRemove() {
    for (final a in _arts) {
      a.dispose();
    }
    _arts.clear();
    for (final s in _signs.values) {
      s.dispose();
    }
    _signs.clear();
    super.onRemove();
  }

  /// The zone (an index in [kZones]) of the floor at [floor].
  static int _zoneOf(num floor) =>
      zoneIndexFor(floor * kFloorHeight / kUnitsPerMeter);

  /// The images for [zone]'s facade at [scale], drawn once and kept while
  /// the zone is on screen.
  FacadeArt _artFor(double scale, int zone) {
    final facade = Palette.zoneFacades[zone];
    for (var i = 0; i < _arts.length; i++) {
      final a = _arts[i];
      if (a.scale == scale && a.colors.facade == facade) return a;
    }
    final art = FacadeArt.render(scale, FacadeColors.forZone(zone));
    _arts.insert(0, art);
    if (_arts.length > _maxArts) _arts.removeLast().dispose();
    return art;
  }

  void _findHazardLanes(int firstFloor) {
    _hazardLanes.fillRange(0, _maxFloors, 0);
    final entities = game.world.children.query<Entity>();
    for (var i = 0; i < entities.length; i++) {
      final e = entities.elementAt(i);
      if (!e.hasHazardArt) continue;
      final f = (e.h / kFloorHeight).floor() - firstFloor;
      if (f >= 0 && f < _maxFloors) _hazardLanes[f] |= 1 << e.lane;
    }
  }

  Rect _wallRect() {
    if (_wallViewHeight != game.viewHeight) {
      _wallViewHeight = game.viewHeight;
      // The wall runs from 40 above the screen to 40 below it.
      _wall = Rect.fromLTRB(left, -40, right, game.viewHeight + 40);
    }
    return _wall;
  }

  // Deterministic per-window randomness, so a floor looks the same every
  // time it scrolls past.
  int _hash(int f, int l) => ((f * 73856093) ^ (l * 19349663)) & 0x7fffffff;

  bool _isLit(int f, int l, double night) =>
      _hash(f, l) % 100 < 25 + 45 * night;

  /// Moves the canvas to floor [f]'s floor space, on a whole device pixel.
  void _enterFloor(Canvas canvas, FacadeArt art, int f) {
    final y = game.screenY((f + 1) * kFloorHeight) - FacadeArt.pad;
    canvas
      ..save()
      ..translate(0, (y * art.scale).roundToDouble() / art.scale);
  }

  void _drawSprite(Canvas canvas, FacadeSprite s) =>
      canvas.drawImageRect(s.image, s.src, s.dst, _paint);

  void _drawFloor(
    Canvas canvas,
    double scale,
    int f,
    double night,
    int firstFloor,
  ) {
    final zone = _zoneOf(f);
    final art = _artFor(scale, zone);
    _paint.color = _opaque;
    _enterFloor(canvas, art, f);
    if (f == 0) {
      _drawSprite(canvas, art.ground);
    } else {
      final below = f > 1 ? _zoneOf(f - 1) : zone;
      if (Palette.zoneFacades[below] != Palette.zoneFacades[zone]) {
        // The first floor of a new facade cross-fades from the one below.
        _drawSprite(canvas, _artFor(scale, below).floor);
        _paint.color = _blend;
        _drawSprite(canvas, art.floor);
        _paint.color = _opaque;
      } else {
        _drawSprite(canvas, art.floor);
      }
      final hazards = f - firstFloor < _maxFloors
          ? _hazardLanes[f - firstFloor]
          : 0;
      for (var l = 0; l < kLaneCount; l++) {
        final h = _hash(f, l);
        if (night == 0 && _isLit(f, l, night)) {
          _drawSprite(canvas, art.lit[FacadeArt.litIndex(l, h)]);
        }
        // Flower box on some windows, never next to a hazard.
        if (h % 7 == 0 && hazards & (1 << l) == 0) {
          _drawSprite(canvas, art.flowerBox[l]);
        }
      }
    }
    canvas.restore();
  }

  void _relightFloor(Canvas canvas, FacadeArt art, int f, double night) {
    _paint.color = _opaque;
    _enterFloor(canvas, art, f);
    for (var l = 0; l < kLaneCount; l++) {
      if (!_isLit(f, l, night)) continue;
      canvas.drawRect(_glowRects[l], _glowPaint);
      _drawSprite(canvas, art.lit[FacadeArt.litIndex(l, _hash(f, l))]);
    }
    canvas.restore();
  }

  static final _street = Path()
    ..addRect(const Rect.fromLTWH(10, 80, 34, 6))
    ..addRect(const Rect.fromLTWH(70, 80, 34, 6))
    ..addRect(const Rect.fromLTWH(130, 80, 34, 6))
    ..addRect(const Rect.fromLTWH(190, 80, 34, 6))
    ..addRect(const Rect.fromLTWH(250, 80, 34, 6))
    ..addRect(const Rect.fromLTWH(310, 80, 34, 6))
    ..addRect(const Rect.fromLTWH(370, 80, 34, 6));

  void _drawStreet(Canvas canvas) {
    canvas
      ..save()
      ..translate(0, game.screenY(0))
      ..drawRect(
        const Rect.fromLTRB(-20, 0, kDesignWidth + 20, 36),
        _paint..color = Palette.sidewalk,
      )
      ..drawRect(
        const Rect.fromLTRB(-20, 36, kDesignWidth + 20, 2000),
        _paint..color = Palette.road,
      )
      ..drawPath(_street, _paint..color = Palette.warning)
      ..restore();
  }

  void _drawFloorSign(Canvas canvas, int f) {
    var sign = _signs[f];
    if (sign == null) {
      sign = _signs[f] = _FloorSign(
        '${(f * kFloorHeight / kUnitsPerMeter).round()}m',
      );
      if (_signs.length > _maxSigns) {
        _signs.remove(_signs.keys.first)?.dispose();
      }
    }
    canvas
      ..save()
      ..translate(laneX(0.5), game.screenY(f * kFloorHeight) - 26);
    sign.paint(canvas, _paint..color = Palette.uiInk);
    canvas.restore();
  }

  // ------------------------------------------------------------- ladders

  /// Scratch space for the gaps of one ladder: start and end heights.
  final _gapStarts = Float64List(32);
  final _gapEnds = Float64List(32);

  void _drawLadders(Canvas canvas, FacadeArt art, double fromH, double toH) {
    final gaps = game.world.children.query<Gap>();
    for (var l = 0; l < kLaneCount; l++) {
      // This ladder's gaps, sorted by height.
      var count = 0;
      for (var i = 0; i < gaps.length && count < _gapStarts.length; i++) {
        final g = gaps.elementAt(i);
        if (g.lane != l) continue;
        var j = count++;
        final start = g.h - Gap.length / 2;
        while (j > 0 && _gapStarts[j - 1] > start) {
          _gapStarts[j] = _gapStarts[j - 1];
          _gapEnds[j] = _gapEnds[j - 1];
          j--;
        }
        _gapStarts[j] = start;
        _gapEnds[j] = g.h + Gap.length / 2;
      }
      // The visible span, split around the gaps.
      final x = laneX(l.toDouble()) - kLadderWidth / 2;
      var from = fromH;
      for (var i = 0; i < count && from < toH; i++) {
        final g0 = _gapStarts[i];
        final g1 = _gapEnds[i];
        if (g1 <= from) continue;
        if (g0 >= toH) break;
        if (g0 > from) _drawLadder(canvas, art, x, from, g0);
        from = g1;
      }
      if (from < toH) _drawLadder(canvas, art, x, from, toH);
    }
  }

  /// One unbroken stretch of ladder from height [a] up to [b], its left rail
  /// at [x].
  void _drawLadder(Canvas canvas, FacadeArt art, double x, double a, double b) {
    final s = art.scale;
    final left = ((x + LadderTile.originX) * s).roundToDouble() / s;
    final ya = game.screenY(a);
    final yb = game.screenY(b);

    // Rails: exactly from a to b. They look the same at every height, so
    // a unit-high rect is stretched over the stretch.
    canvas
      ..save()
      ..translate(left, yb)
      ..scale(1, ya - yb)
      ..drawRect(art.rails.unitRect, art.rails.paint)
      ..restore();

    // Rungs whose centre is within the stretch, each with its shadow.
    const step = LadderTile.rungStep;
    final first = (a / step).ceil();
    final last = (b / step).floor();
    if (first <= last) {
      canvas
        ..save()
        ..translate(left, game.screenY(first * step))
        ..drawRect(
          Rect.fromLTRB(0, -(last - first) * step - 2, art.rungs.width, 5.5),
          art.rungs.paint,
        )
        ..restore();
    }

    // Wall brackets, once a floor.
    final b0 = (a / kFloorHeight).ceil();
    final b1 = (b / kFloorHeight).floor();
    if (b0 <= b1) {
      canvas
        ..save()
        ..translate(left, game.screenY(b0 * kFloorHeight + 20))
        ..drawRect(
          Rect.fromLTRB(
            0,
            -(b1 - b0) * kFloorHeight - 3,
            art.brackets.width,
            3,
          ),
          art.brackets.paint,
        )
        ..restore();
    }
  }
}

/// A "120m" plate on the wall every ten floors, laid out once.
class _FloorSign {
  _FloorSign(String text)
    : _text = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            color: Palette.signText,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout() {
    final plate = Rect.fromCenter(
      center: Offset.zero,
      width: _text.width + 12,
      height: 20,
    );
    _plate = RRect.fromRectAndRadius(plate, const Radius.circular(4));
    _textOffset = Offset(-_text.width / 2, plate.top + 2);
  }

  final TextPainter _text;
  late final RRect _plate;
  late final Offset _textOffset;

  /// Paints the sign centred on the origin.
  void paint(Canvas canvas, Paint plate) {
    canvas.drawRRect(_plate, plate);
    _text.paint(canvas, _textOffset);
  }

  void dispose() => _text.dispose();
}
