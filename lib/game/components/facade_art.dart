import 'dart:typed_data';
import 'dart:ui';

import '../config.dart';
import '../palette.dart';

/// The facade's repeating pieces, drawn once into images at the device's
/// pixel density so a frame costs a handful of image draws instead of
/// hundreds of rects and lines.
///
/// Every piece is drawn in *floor space*: design units, x across the
/// screen, y down from [pad] above the top of a floor. A floor image is
/// drawn with its origin on a device pixel, and every window sprite sits on
/// the same pixel grid, so sprites line up exactly with the floor below.
class FacadeArt {
  FacadeArt._(
    this.scale,
    this.colors,
    this.floor,
    this.ground,
    this.lit,
    this.flowerBox,
    this.rails,
    this.rungs,
    this.brackets,
  );

  /// Builds every image. [scale] is device pixels per design unit.
  factory FacadeArt.render(double scale, FacadeColors colors) {
    final floor = FacadeSprite.record(scale, _floorBounds, (c) {
      _drawFloorBase(c, colors);
      for (var l = 0; l < kLaneCount; l++) {
        final r = windowRect(l);
        _p.color = Palette.windowFrame;
        c.drawRect(r.inflate(4), _p);
        _drawGlass(c, r, lit: false, curtain: null);
        // Sill.
        _p.color = Palette.ledge;
        c.drawRect(
          Rect.fromLTRB(r.left - 7, r.bottom + 2, r.right + 7, r.bottom + 9),
          _p,
        );
      }
      _drawLedge(c);
    }, wholePixels: true);
    final ground = FacadeSprite.record(scale, _floorBounds, (c) {
      _drawFloorBase(c, colors);
      _drawShopFront(c);
      _drawLedge(c);
    }, wholePixels: true);
    final lit = [
      for (var l = 0; l < kLaneCount; l++)
        for (final curtain in _curtainVariants)
          FacadeSprite.record(
            scale,
            windowRect(l),
            (c) => _drawGlass(c, windowRect(l), lit: true, curtain: curtain),
          ),
    ];
    final flowerBox = [
      for (var l = 0; l < kLaneCount; l++)
        FacadeSprite.record(
          scale,
          _flowerBoxBounds(l),
          (c) => _drawFlowerBox(c, l),
        ),
    ];
    return FacadeArt._(
      scale,
      colors,
      floor,
      ground,
      lit,
      flowerBox,
      LadderTile.rails(scale),
      LadderTile.rungs(scale),
      LadderTile.brackets(scale),
    );
  }

  /// Device pixels per design unit these images were drawn for.
  final double scale;

  /// The wall colours these images were drawn with.
  final FacadeColors colors;

  /// A floor with dark windows, its ledge and the ledge's shadow.
  final FacadeSprite floor;

  /// The ground floor: shop front, door, awning.
  final FacadeSprite ground;
  final List<FacadeSprite> lit;
  final List<FacadeSprite> flowerBox;
  final LadderTile rails;
  final LadderTile rungs;
  final LadderTile brackets;

  /// Floor space starts this far above the top of the floor, so a floor
  /// image overlaps the one above instead of leaving a hairline gap.
  static const pad = 2.0;

  /// The ledge shadow of a floor falls this far onto the floor below.
  static const _shadowDepth = 5.0;

  static const left = 14.0;
  static const right = kDesignWidth - 14.0;
  static const windowW = 68.0;
  static const windowH = 88.0;
  static const _top = pad;
  static const _bottom = pad + kFloorHeight;
  static const _floorBounds = Rect.fromLTRB(
    0,
    0,
    kDesignWidth,
    _bottom + _shadowDepth,
  );

  /// Curtains of a lit window, by `hash % 3` (0: none).
  static const _curtainVariants = [null, Palette.curtainB, Palette.curtainC];

  /// Index into [lit] for a lit window.
  static int litIndex(int lane, int hash) =>
      lane * _curtainVariants.length + hash % _curtainVariants.length;

  /// A window's glass, in floor space.
  static Rect windowRect(int lane) => Rect.fromCenter(
    center: Offset(laneX(lane.toDouble()), _top + kFloorHeight / 2),
    width: windowW,
    height: windowH,
  );

  /// Where a lit window glows at night, in floor space.
  static Rect glowRect(int lane) => windowRect(lane).inflate(10);

  static final _p = Paint();

  static void _drawFloorBase(Canvas c, FacadeColors colors) {
    // Wall, from the top of floor space to the bottom of the floor.
    _p.color = colors.facade;
    c.drawRect(const Rect.fromLTRB(left, 0, right, _bottom), _p);
    _p.color = colors.shade;
    c.drawRect(const Rect.fromLTRB(left, 0, left + 8, _bottom), _p);
    c.drawRect(const Rect.fromLTRB(right - 8, 0, right, _bottom), _p);
    // Brick courses.
    _p.color = Palette.brickLine;
    for (var y = _top + 15; y < _bottom; y += 15) {
      c.drawRect(Rect.fromLTRB(left + 8, y, right - 8, y + 1.2), _p);
    }
    // Pillars between ladders with a drainpipe.
    for (final x in [laneX(0.5), laneX(1.5)]) {
      _p.color = colors.pillar;
      c.drawRect(Rect.fromLTRB(x - 9, 0, x + 9, _bottom), _p);
      _p.color = Palette.drainpipe;
      c.drawRect(Rect.fromLTRB(x - 2.5, 0, x + 2.5, _bottom), _p);
    }
  }

  static void _drawLedge(Canvas c) {
    _p.color = Palette.ledge;
    c.drawRect(const Rect.fromLTRB(left, _bottom - 9, right, _bottom), _p);
    _p.color = Palette.ledgeShadow;
    c.drawRect(
      const Rect.fromLTRB(left, _bottom, right, _bottom + _shadowDepth),
      _p,
    );
  }

  static void _drawGlass(
    Canvas c,
    Rect r, {
    required bool lit,
    required Color? curtain,
  }) {
    _p.color = lit ? Palette.glassLit : Palette.glassDark;
    c.drawRect(r, _p);
    if (lit && curtain != null) {
      _p.color = curtain;
      c.drawRect(Rect.fromLTWH(r.left, r.top, 14, r.height), _p);
      c.drawRect(Rect.fromLTWH(r.right - 14, r.top, 14, r.height), _p);
    }
    if (!lit) {
      _p.color = Palette.glassReflect;
      c.drawPath(
        Path()
          ..moveTo(r.left, r.top + 30)
          ..lineTo(r.left + 30, r.top)
          ..lineTo(r.left + 44, r.top)
          ..lineTo(r.left, r.top + 44)
          ..close(),
        _p,
      );
    }
    // Mullions.
    _p.color = Palette.windowFrame;
    c.drawRect(
      Rect.fromCenter(center: r.center, width: 3, height: r.height),
      _p,
    );
    c.drawRect(
      Rect.fromCenter(center: r.center, width: r.width, height: 3),
      _p,
    );
  }

  static Rect _flowerBoxBounds(int lane) {
    final r = windowRect(lane);
    return Rect.fromLTRB(r.left + 4, r.bottom - 16, r.right - 4, r.bottom + 2);
  }

  static void _drawFlowerBox(Canvas c, int lane) {
    final r = windowRect(lane);
    _p.color = Palette.pot;
    c.drawRect(
      Rect.fromLTRB(r.left + 4, r.bottom - 8, r.right - 4, r.bottom + 2),
      _p,
    );
    _p.color = Palette.plant;
    for (var x = r.left + 10; x < r.right - 6; x += 12) {
      c.drawCircle(Offset(x, r.bottom - 10), 6, _p);
    }
  }

  static void _drawShopFront(Canvas c) {
    // Awning.
    const stripes = 12;
    const w = (right - left) / stripes;
    for (var i = 0; i < stripes; i++) {
      _p.color = i.isEven ? Palette.awningA : Palette.awningB;
      final x = left + i * w;
      c.drawPath(
        Path()
          ..moveTo(x, _top + 18)
          ..lineTo(x + w, _top + 18)
          ..lineTo(x + w, _top + 44)
          ..arcToPoint(
            Offset(x, _top + 44),
            radius: const Radius.circular(w / 2),
          )
          ..close(),
        _p,
      );
    }
    // Door and shop windows.
    _p.color = Palette.door;
    c.drawRect(
      Rect.fromLTRB(laneX(1) - 26, _top + 60, laneX(1) + 26, _bottom),
      _p,
    );
    _p.color = Palette.coin;
    c.drawCircle(Offset(laneX(1) + 16, _top + 110), 3, _p);
    for (final l in [0, 2]) {
      final r = Rect.fromLTRB(
        laneX(l.toDouble()) - 40,
        _top + 62,
        laneX(l.toDouble()) + 40,
        _bottom - 16,
      );
      _p.color = Palette.windowFrame;
      c.drawRect(r.inflate(4), _p);
      _p.color = Palette.glassLit;
      c.drawRect(r, _p);
    }
  }

  void dispose() {
    floor.dispose();
    ground.dispose();
    for (final s in lit) {
      s.dispose();
    }
    for (final s in flowerBox) {
      s.dispose();
    }
    rails.dispose();
    rungs.dispose();
    brackets.dispose();
  }
}

/// The wall colours of one altitude zone.
class FacadeColors {
  const FacadeColors(this.facade, this.shade, this.pillar);

  /// The brick of the lower zones, as it always was.
  static const brick = FacadeColors(
    Palette.facade,
    Palette.facadeShade,
    Palette.pillar,
  );

  /// The facade of zone [zone] (an index in `kZones`); the shade is the
  /// facade 12% toward black, the pillars a little less dark.
  factory FacadeColors.forZone(int zone) {
    final facade = Palette.zoneFacades[zone];
    if (facade == Palette.facade) return brick;
    const black = Color(0xFF000000);
    return FacadeColors(
      facade,
      Color.lerp(facade, black, 0.12)!,
      Color.lerp(facade, black, 0.06)!,
    );
  }

  final Color facade;
  final Color shade;
  final Color pillar;
}

/// An image of part of floor space, and where it goes in floor space.
class FacadeSprite {
  FacadeSprite(this.image, this.dst)
    : src = Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );

  /// Draws [bounds] of floor space with [draw]. The image covers whole
  /// device pixels of floor space plus one pixel of margin for antialiasing;
  /// with [wholePixels] it starts at the floor-space origin instead.
  factory FacadeSprite.record(
    double scale,
    Rect bounds,
    void Function(Canvas) draw, {
    bool wholePixels = false,
  }) {
    final x0 = wholePixels ? 0 : (bounds.left * scale).floor() - 1;
    final y0 = wholePixels ? 0 : (bounds.top * scale).floor() - 1;
    final x1 = (bounds.right * scale).ceil() + (wholePixels ? 0 : 1);
    final y1 = (bounds.bottom * scale).ceil() + (wholePixels ? 0 : 1);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..translate(-x0.toDouble(), -y0.toDouble())
      ..scale(scale);
    draw(canvas);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(x1 - x0, y1 - y0);
    picture.dispose();
    return FacadeSprite(
      image,
      Rect.fromLTRB(x0 / scale, y0 / scale, x1 / scale, y1 / scale),
    );
  }

  final Image image;
  final Rect src;

  /// Where the image goes, in floor space.
  final Rect dst;

  void dispose() => image.dispose();
}

/// One repeating piece of a ladder (rails, rungs or wall brackets), as a
/// shader that tiles vertically.
///
/// Tile space: x from [originX] relative to the left rail's centre, in
/// design units; y in design units with the piece centred on y = 0 and
/// repeating every [period].
class LadderTile {
  LadderTile._(this.paint, this.width, this._image)
    : unitRect = Rect.fromLTWH(0, 0, width, 1);

  /// The rails and their shadows, the same at every height.
  factory LadderTile.rails(double scale) => LadderTile._build(
    scale,
    period: 1,
    width: _railsWidth,
    draw: (c, y) {
      for (final x in [0.0, kLadderWidth]) {
        _p.color = Palette.railShadow;
        c.drawRect(Rect.fromLTRB(x + 0.5, y - 1, x + 5.5, y + 2), _p);
        // Ink under-stroke, so the rails read over lit windows.
        _p.color = _underStroke;
        c.drawRect(Rect.fromLTRB(x - 3.5, y - 1, x + 3.5, y + 2), _p);
        _p.color = Palette.rail;
        c.drawRect(Rect.fromLTRB(x - 2.5, y - 1, x + 2.5, y + 2), _p);
      }
    },
  );

  /// One rung and its shadow every [rungStep].
  factory LadderTile.rungs(double scale) => LadderTile._build(
    scale,
    period: rungStep,
    width: _railsWidth,
    draw: (c, y) {
      _p.color = Palette.railShadow;
      c.drawRect(Rect.fromLTRB(0, y + 0.5, kLadderWidth, y + 5.5), _p);
      _p.color = _underStroke;
      c.drawRect(Rect.fromLTRB(0, y - 3, kLadderWidth, y + 3), _p);
      _p.color = Palette.rung;
      c.drawRect(Rect.fromLTRB(0, y - 2, kLadderWidth, y + 2), _p);
    },
  );

  /// The wall brackets, once a floor.
  factory LadderTile.brackets(double scale) => LadderTile._build(
    scale,
    period: kFloorHeight,
    width: _railsWidth,
    draw: (c, y) {
      _p.color = Palette.bracket;
      c.drawRect(Rect.fromLTWH(-6, y - 3, 12, 6), _p);
      c.drawRect(Rect.fromLTWH(kLadderWidth - 6, y - 3, 12, 6), _p);
    },
  );

  factory LadderTile._build(
    double scale, {
    required double period,
    required double width,
    required void Function(Canvas c, double y) draw,
  }) {
    final w = (width * scale).ceil();
    final h = (period * scale).round();
    // Stretch the tile so its height is exactly [period] units: whole
    // pixels can't hold 26 or 150 units at every pixel density.
    final sy = h / period;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale, sy)
      ..translate(-originX, 0);
    // The piece at y = 0 and again at y = period, so both halves of a piece
    // that straddles the tile edge are in the tile.
    draw(canvas, 0);
    draw(canvas, period);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    final matrix = Float64List(16)
      ..[0] = 1 / scale
      ..[5] = 1 / sy
      ..[10] = 1
      ..[15] = 1;
    final paint = Paint()
      ..shader = ImageShader(
        image,
        TileMode.decal,
        TileMode.repeated,
        matrix,
        filterQuality: FilterQuality.low,
      );
    return LadderTile._(paint, width, image);
  }

  static const rungStep = 26.0;

  /// Ink at 50%, 2 units wider than the rail or rung it sits under.
  static final _underStroke = Palette.uiInk.withAlpha(128);

  /// Tile space starts this far left of the left rail's centre.
  static const originX = -7.0;
  static const _railsWidth = kLadderWidth + 14;

  /// Paints this tile when filling a rect in tile space.
  final Paint paint;

  /// Width of the tile, in design units.
  final double width;

  /// The tile's width, one unit high.
  final Rect unitRect;
  final Image _image;

  static final _p = Paint();

  void dispose() => _image.dispose();
}
