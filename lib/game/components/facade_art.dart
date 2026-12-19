import 'dart:typed_data';
import 'dart:ui';

import '../config.dart';
import '../palette.dart';
import 'window_art.dart';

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
    this.bareWall,
    this.holds,
  );

  /// Builds every image. [scale] is device pixels per design unit.
  factory FacadeArt.render(double scale, FacadeColors colors) {
    final floor = FacadeSprite.record(scale, _floorBounds, (c) {
      _drawFloorBase(c, colors);
      for (var l = 0; l < kLaneCount; l++) {
        WindowArt.drawGlass(c, windowCentre(l), lit: false);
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
            (c) => WindowArt.drawGlass(
              c,
              windowCentre(l),
              lit: true,
              curtain: curtain,
            ),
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
    final bareWall = [
      for (var l = 0; l < kLaneCount; l++)
        FacadeSprite.record(
          scale,
          _bareWallRect(l),
          (c) => _drawBareWall(c, colors, l),
        ),
    ];
    return FacadeArt._(
      scale,
      colors,
      floor,
      ground,
      lit,
      flowerBox,
      bareWall,
      HoldsTile(scale),
    );
  }

  /// Device pixels per design unit these images were drawn for.
  final double scale;

  /// The wall colours these images were drawn with.
  final FacadeColors colors;

  /// A floor with its dark window panes, its ledge and the ledge's shadow.
  /// The holds around the panes are [holds], drawn after the night tint.
  final FacadeSprite floor;

  /// The ground floor: shop front, door, awning.
  final FacadeSprite ground;
  final List<FacadeSprite> lit;
  final List<FacadeSprite> flowerBox;

  /// Per column, the plain wall where a window is left out (bare wall).
  final List<FacadeSprite> bareWall;
  final HoldsTile holds;

  /// Floor space starts this far above the top of the floor, so a floor
  /// image overlaps the one above instead of leaving a hairline gap.
  static const pad = 2.0;

  /// The ledge shadow of a floor falls this far onto the floor below.
  static const _shadowDepth = 5.0;

  static const left = 14.0;
  static const right = kDesignWidth - 14.0;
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

  /// The centre of a column's window, in floor space.
  static Offset windowCentre(int lane) =>
      Offset(laneX(lane.toDouble()), _top + kFloorHeight / 2);

  /// A window's glass, in floor space.
  static Rect windowRect(int lane) =>
      WindowArt.glass.shift(windowCentre(lane)).inflate(1);

  /// Where a lit window glows at night, in floor space.
  static Rect glowRect(int lane) => windowRect(lane).inflate(9);

  static final _p = Paint();

  static void _drawFloorBase(Canvas c, FacadeColors colors) {
    // Wall, from the top of floor space to the bottom of the floor.
    _p.color = colors.facade;
    c.drawRect(const Rect.fromLTRB(left, 0, right, _bottom), _p);
    _p.color = colors.shade;
    c.drawRect(const Rect.fromLTRB(left, 0, left + 8, _bottom), _p);
    c.drawRect(const Rect.fromLTRB(right - 8, 0, right, _bottom), _p);
    _drawCourses(c);
    // Pillars between the columns, with a drainpipe.
    for (final x in [laneX(0.5), laneX(1.5)]) {
      _p.color = colors.pillar;
      c.drawRect(Rect.fromLTRB(x - 9, 0, x + 9, _bottom), _p);
      _p.color = Palette.drainpipe;
      c.drawRect(Rect.fromLTRB(x - 2.5, 0, x + 2.5, _bottom), _p);
    }
  }

  /// Brick courses across the wall.
  static void _drawCourses(Canvas c) {
    _p.color = Palette.brickLine;
    for (var y = _top + 15; y < _bottom; y += 15) {
      c.drawRect(Rect.fromLTRB(left + 8, y, right - 8, y + 1.2), _p);
    }
  }

  static Rect _bareWallRect(int lane) => Rect.fromCenter(
    center: windowCentre(lane),
    width: WindowArt.frameWidth + 4,
    height: WindowArt.halfHeight * 2,
  );

  /// The wall where [lane]'s window would be, its brick courses running
  /// on, so the window is plainly not there.
  static void _drawBareWall(Canvas c, FacadeColors colors, int lane) {
    c
      ..save()
      ..clipRect(_bareWallRect(lane));
    _p.color = colors.facade;
    c.drawRect(_bareWallRect(lane), _p);
    _drawCourses(c);
    c.restore();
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

  /// The flower box stands on the sill: from 10 above it, with plants.
  static const _boxWidth = 48.0;
  static const _boxTop = WindowArt.frameHeight / 2 - 10;
  static const _plantRadius = 6.0;

  static Rect _flowerBoxBounds(int lane) => Rect.fromLTRB(
    -_boxWidth / 2,
    _boxTop - _plantRadius,
    _boxWidth / 2,
    WindowArt.frameHeight / 2,
  ).shift(windowCentre(lane));

  static void _drawFlowerBox(Canvas c, int lane) {
    final o = windowCentre(lane);
    _p.color = Palette.pot;
    c.drawRect(
      Rect.fromLTRB(
        -_boxWidth / 2,
        _boxTop,
        _boxWidth / 2,
        WindowArt.frameHeight / 2,
      ).shift(o),
      _p,
    );
    _p.color = Palette.plant;
    for (var x = -_boxWidth / 2 + 6; x < _boxWidth / 2; x += 12) {
      c.drawCircle(o + Offset(x, _boxTop), _plantRadius, _p);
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
    // Door and shop windows, framed like the climbing windows so the three
    // columns visibly start at the pavement.
    final door = Rect.fromLTRB(
      laneX(1) - 26,
      _top + 60,
      laneX(1) + 26,
      _bottom,
    );
    _drawShopFrame(c, door);
    _p.color = Palette.door;
    c.drawRect(door, _p);
    _p.color = Palette.coin;
    c.drawCircle(Offset(laneX(1) + 16, _top + 110), 3, _p);
    for (final l in [0, 2]) {
      final r = Rect.fromLTRB(
        laneX(l.toDouble()) - 40,
        _top + 62,
        laneX(l.toDouble()) + 40,
        _bottom - 16,
      );
      _drawShopFrame(c, r);
      _p.color = Palette.glassLit;
      c.drawRect(r, _p);
    }
  }

  /// A 6-wide frame around [r], over the holds' ink under-stroke.
  static void _drawShopFrame(Canvas c, Rect r) {
    _p.color = WindowArt.underStroke;
    c.drawRect(r.inflate(7), _p);
    _p.color = Palette.windowFrame;
    c.drawRect(r.inflate(6), _p);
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
    for (final s in bareWall) {
      s.dispose();
    }
    holds.dispose();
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

/// The holds of one window (lintel, frame, sill and the sill's shadow),
/// as a shader that tiles up a column once a floor.
///
/// Tile space: x from [originX] relative to the column's centre, in design
/// units; y in design units with a window centred on y = 0 and repeating
/// every floor.
class HoldsTile {
  factory HoldsTile(double scale) {
    final w = (width * scale).ceil();
    final h = (kFloorHeight * scale).round();
    // Stretch the tile so its height is exactly a floor: whole pixels
    // can't hold 150 units at every pixel density.
    final sy = h / kFloorHeight;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale, sy)
      ..translate(-originX, 0);
    // The window at y = 0 and again at y = a floor, so both halves of the
    // one that straddles the tile edge are in the tile.
    for (final y in const [0.0, kFloorHeight]) {
      canvas
        ..save()
        ..translate(0, y);
      WindowArt.drawHolds(canvas);
      canvas.restore();
    }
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
    return HoldsTile._(paint, image);
  }

  HoldsTile._(this.paint, this._image);

  /// Tile space starts this far left of the column's centre.
  static const originX = -WindowArt.reachSide;
  static const width = WindowArt.reachSide * 2 + 1;

  /// Paints this tile when filling a rect in tile space.
  final Paint paint;
  final Image _image;

  void dispose() => _image.dispose();
}
