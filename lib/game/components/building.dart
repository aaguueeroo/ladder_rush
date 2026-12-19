import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../config.dart';
import '../parkour_rush_game.dart';
import '../palette.dart';
import 'entity.dart';
import 'facade_art.dart';
import 'obstacles.dart';
import 'sky.dart';
import 'window_art.dart';

/// The endless facade: brick wall, floors, and the three columns of
/// climbing windows. Only the floors on screen are drawn, so it never ends
/// and costs the same at 10 m as at 10 km.
///
/// The parts that repeat are pre-rendered in [FacadeArt]; a frame draws one
/// image per floor, the lit windows and flower boxes, and one tiled fill of
/// holds per stretch of column.
class Building extends Component with HasGameReference<ParkourRushGame> {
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

  /// Per visible floor, a bit per column with a hazard on it: no flower
  /// box there, so decoration never hides a hazard.
  final _hazardLanes = Int32List(_maxFloors);

  /// Per visible floor, a bit per column whose window is left out: a gap
  /// (bare wall) sits there.
  final _bareLanes = Int32List(_maxFloors);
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
    final night = Sky.nightness(game.skyMeters);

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
        _relightFloor(canvas, art, f, night, firstFloor);
      }
    }

    // The holds after the tint, so the route stays bright at night.
    _drawHolds(canvas, art, math.max(1, firstFloor), lastFloor, firstFloor);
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
    _bareLanes.fillRange(0, _maxFloors, 0);
    final entities = game.world.children.query<Entity>();
    for (var i = 0; i < entities.length; i++) {
      final e = entities.elementAt(i);
      if (!e.hasHazardArt) continue;
      final f = (e.h / kFloorHeight).floor() - firstFloor;
      if (f < 0 || f >= _maxFloors) continue;
      _hazardLanes[f] |= 1 << e.lane;
      if (e is Gap) _bareLanes[f] |= 1 << e.lane;
    }
  }

  /// Floor [f]'s bits in [lanes], or 0 when it is past the scratch space.
  int _bitsAt(Int32List lanes, int f, int firstFloor) =>
      f - firstFloor < _maxFloors ? lanes[f - firstFloor] : 0;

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
      final bare = _bitsAt(_bareLanes, f, firstFloor);
      for (var l = 0; l < kLaneCount; l++) {
        if (bare & (1 << l) != 0) {
          _drawSprite(canvas, art.bareWall[l]);
        } else if (night == 0 && _isLit(f, l, night)) {
          _drawSprite(canvas, art.lit[FacadeArt.litIndex(l, _hash(f, l))]);
        }
      }
    }
    canvas.restore();
  }

  void _relightFloor(
    Canvas canvas,
    FacadeArt art,
    int f,
    double night,
    int firstFloor,
  ) {
    _paint.color = _opaque;
    _enterFloor(canvas, art, f);
    final bare = _bitsAt(_bareLanes, f, firstFloor);
    for (var l = 0; l < kLaneCount; l++) {
      if (bare & (1 << l) != 0 || !_isLit(f, l, night)) continue;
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

  // --------------------------------------------------------------- holds

  /// The holds of floors [from] to [to] on every column, one tiled fill per
  /// stretch of windows (split only around bare wall), then the flower
  /// boxes on their sills.
  void _drawHolds(
    Canvas canvas,
    FacadeArt art,
    int from,
    int to,
    int firstFloor,
  ) {
    for (var l = 0; l < kLaneCount; l++) {
      final bit = 1 << l;
      int? start;
      for (var f = from; f <= to + 1; f++) {
        final open = f <= to && _bitsAt(_bareLanes, f, firstFloor) & bit == 0;
        if (open) {
          start ??= f;
        } else if (start != null) {
          _drawHoldsStretch(canvas, art, l, start, f - 1);
          start = null;
        }
      }
    }
    _paint.color = _opaque;
    for (var f = from; f <= to; f++) {
      final hazards = _bitsAt(_hazardLanes, f, firstFloor);
      var entered = false;
      for (var l = 0; l < kLaneCount; l++) {
        // Flower box on some windows, never with a hazard in its column.
        if (_hash(f, l) % 7 != 0 || hazards & (1 << l) != 0) continue;
        if (!entered) {
          _enterFloor(canvas, art, f);
          entered = true;
        }
        _drawSprite(canvas, art.flowerBox[l]);
      }
      if (entered) canvas.restore();
    }
  }

  /// The windows of column [lane] from floor [f0] up to [f1].
  void _drawHoldsStretch(
    Canvas canvas,
    FacadeArt art,
    int lane,
    int f0,
    int f1,
  ) {
    final s = art.scale;
    final left =
        ((laneX(lane.toDouble()) + HoldsTile.originX) * s).roundToDouble() / s;
    // On the same device pixel as the floor image under it.
    final floorTop = game.screenY((f0 + 1) * kFloorHeight) - FacadeArt.pad;
    final centre =
        (floorTop * s).roundToDouble() / s + FacadeArt.pad + kFloorHeight / 2;
    canvas
      ..save()
      ..translate(left, centre)
      ..drawRect(
        Rect.fromLTRB(
          0,
          -(f1 - f0) * kFloorHeight - WindowArt.reachUp,
          HoldsTile.width,
          WindowArt.reachDown,
        ),
        art.holds.paint,
      )
      ..restore();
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
