import 'dart:math' as math;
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
    this.style,
    this.floor,
    this.ground,
    this.lit,
    this.flowerBox,
    this.bareWall,
    this.brokenLedge,
    this.streaks,
    this.sideDecor,
    this.railing,
    this.holds,
  );

  /// Builds every image. [scale] is device pixels per design unit.
  factory FacadeArt.render(double scale, FacadeStyle style) {
    final floor = FacadeSprite.record(scale, _floorBounds, (c) {
      _drawFloorBase(c, style);
      for (var l = 0; l < kLaneCount; l++) {
        WindowArt.drawGlass(
          c,
          windowCentre(l),
          lit: false,
          dark: style.glassDark,
        );
        if (style.crownArch) _drawCrown(c, l);
      }
      _drawLedge(c, style);
    }, wholePixels: true);
    final ground = FacadeSprite.record(scale, _floorBounds, (c) {
      _drawFloorBase(c, style);
      final paint = style.paintGround;
      if (paint == null) {
        drawShopFront(c);
      } else {
        paint(c);
      }
      _drawLedge(c, style);
    }, wholePixels: true);
    final lit = [
      for (var l = 0; l < kLaneCount; l++)
        for (final v in style.lit)
          FacadeSprite.record(
            scale,
            windowRect(l),
            (c) => _drawLit(c, windowCentre(l), style, v),
          ),
    ];
    final flowerBox = [
      if (style.flowerBox != null)
        for (var l = 0; l < kLaneCount; l++)
          FacadeSprite.record(
            scale,
            _flowerBoxBounds(l),
            (c) => style.flowerBox!(c, windowCentre(l) + _boxOrigin),
          ),
    ];
    final bareWall = [
      for (var l = 0; l < kLaneCount; l++)
        FacadeSprite.record(
          scale,
          _bareWallRect(l),
          (c) => _drawBareWall(c, style, l),
        ),
    ];
    final brokenLedge = [
      for (var l = 0; l < kLaneCount; l++)
        FacadeSprite.record(
          scale,
          _brokenLedgeRect(l),
          (c) => _drawBrokenLedge(c, style, l),
        ),
    ];
    final streaks = [
      if (style.streaks)
        for (final span in _sideSpans)
          FacadeSprite.record(scale, span, (c) => _drawStreak(c, span)),
    ];
    final sideDecor = [
      if (style.sideDecor case final draw?)
        for (final span in style.sideDecorOnPillars ? _pillarSpans : _sideSpans)
          FacadeSprite.record(scale, span, (c) {
            c
              ..save()
              ..clipRect(span);
            draw(c, span);
            c.restore();
          }),
    ];
    final railing = style.railings
        ? FacadeSprite.record(scale, _railingBounds, _drawRailing)
        : null;
    return FacadeArt._(
      scale,
      style,
      floor,
      ground,
      lit,
      flowerBox,
      bareWall,
      brokenLedge,
      streaks,
      sideDecor,
      railing,
      HoldsTile(scale, accent: style.accent),
    );
  }

  /// Device pixels per design unit these images were drawn for.
  final double scale;

  /// The look these images were drawn with.
  final FacadeStyle style;

  /// A floor with its dark window panes, its ledge and the ledge's shadow.
  /// The holds around the panes are [holds], drawn after the night tint.
  final FacadeSprite floor;

  /// The ground floor: shop front, door, awning (or the building's own).
  final FacadeSprite ground;
  final List<FacadeSprite> lit;

  /// Per column, a flower box on its sill; empty when the look has none.
  final List<FacadeSprite> flowerBox;

  /// Per column, the plain wall where a window is left out (bare wall).
  final List<FacadeSprite> bareWall;

  /// Per column, the floor's ledge broken over a long gap: the wall goes on
  /// through it, between two jagged ends.
  final List<FacadeSprite> brokenLedge;

  /// Per side span, a reflection streak (glass walls); empty otherwise.
  final List<FacadeSprite> streaks;

  /// Per side span, the season's wall decoration; empty in Summer.
  final List<FacadeSprite> sideDecor;

  /// Fire-escape railings across the side spans, on every second floor.
  final FacadeSprite? railing;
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

  /// Index into [lit] for a lit window.
  int litIndex(int lane, int hash) =>
      lane * style.lit.length + hash % style.lit.length;

  /// The centre of a column's window, in floor space.
  static Offset windowCentre(int lane) =>
      Offset(laneX(lane.toDouble()), _top + kFloorHeight / 2);

  /// A window's glass, in floor space.
  static Rect windowRect(int lane) =>
      WindowArt.glass.shift(windowCentre(lane)).inflate(1);

  /// Where a lit window glows at night, in floor space.
  static Rect glowRect(int lane) => windowRect(lane).inflate(9);

  /// The wall beside the frames where decoration may go (design rule),
  /// pillars included.
  static const _sideSpans = [
    Rect.fromLTRB(22, _top, 50, _bottom),
    Rect.fromLTRB(126, _top, 162, _bottom),
    Rect.fromLTRB(238, _top, 274, _bottom),
    Rect.fromLTRB(350, _top, 378, _bottom),
  ];

  /// The side spans holding a pillar.
  static final _pillarSpans = [
    for (final span in _sideSpans)
      if (span.contains(Offset(laneX(0.5), span.center.dy)) ||
          span.contains(Offset(laneX(1.5), span.center.dy)))
        span,
  ];

  static final _p = Paint();

  static void _drawFloorBase(Canvas c, FacadeStyle s) {
    // Wall, from the top of floor space to the bottom of the floor.
    _p.color = s.colors.facade;
    c.drawRect(const Rect.fromLTRB(left, 0, right, _bottom), _p);
    _p.color = s.colors.shade;
    c.drawRect(const Rect.fromLTRB(left, 0, left + 8, _bottom), _p);
    c.drawRect(const Rect.fromLTRB(right - 8, 0, right, _bottom), _p);
    if (s.quoins) _drawQuoins(c, s);
    _drawPattern(c, s, const Rect.fromLTRB(left + 8, 0, right - 8, _bottom));
    // Pillars between the columns.
    for (final x in [laneX(0.5), laneX(1.5)]) {
      _p.color = s.colors.pillar;
      c.drawRect(Rect.fromLTRB(x - 9, 0, x + 9, _bottom), _p);
      if (s.drainpipes) {
        _p.color = Palette.drainpipe;
        c.drawRect(Rect.fromLTRB(x - 2.5, 0, x + 2.5, _bottom), _p);
      }
      if (s.pillarEdges case final edge?) {
        _p.color = edge;
        c
          ..drawRect(Rect.fromLTRB(x - 9, 0, x - 7, _bottom), _p)
          ..drawRect(Rect.fromLTRB(x + 7, 0, x + 9, _bottom), _p);
      }
      if (s.capitals) {
        _p.color = Palette.trimGold;
        c.drawRect(Rect.fromLTRB(x - 13, _top + 6, x + 13, _top + 14), _p);
      }
    }
  }

  /// The white corner trim: blocks alternating with the shade on the
  /// edge strips, white first.
  static void _drawQuoins(Canvas c, FacadeStyle s) {
    _p.color = Palette.trimWhite;
    for (var y = 0.0; y < _bottom; y += 30) {
      c
        ..drawRect(Rect.fromLTRB(left, y, left + 8, y + 15), _p)
        ..drawRect(Rect.fromLTRB(right - 8, y, right, y + 15), _p);
    }
  }

  /// The wall's own pattern over [area] (also on a bare wall).
  static void _drawPattern(Canvas c, FacadeStyle s, Rect area) {
    switch (s.pattern) {
      case WallPattern.plain:
        break;
      case WallPattern.brick:
        _p.color = Palette.brickLine;
        for (var y = _top + 15; y < _bottom; y += 15) {
          c.drawRect(Rect.fromLTRB(area.left, y, area.right, y + 1.2), _p);
        }
      case WallPattern.curtainWall:
        _p.color = Palette.steel;
        c.drawRect(
          Rect.fromLTRB(area.left, _top + 30, area.right, _top + 32),
          _p,
        );
      case WallPattern.ashlar:
        _p.color = Palette.brickLine;
        var row = 0;
        for (var y = _top; y < _bottom; y += 30, row++) {
          c.drawRect(Rect.fromLTRB(area.left, y, area.right, y + 1.2), _p);
          final offset = row.isOdd ? 20.0 : 0.0;
          for (var x = left + 8 + offset; x < right - 8; x += 40) {
            c.drawRect(
              Rect.fromLTRB(x, y, x + 1.2, math.min(y + 30, _bottom)),
              _p,
            );
          }
        }
      case WallPattern.tintedGlass:
        _p.color = Palette.glassReflect;
        for (final y in const [0.0, 50.0, 100.0]) {
          c.drawRect(
            Rect.fromLTRB(area.left, _top + y, area.right, _top + y + 1),
            _p,
          );
        }
    }
  }

  static Rect _bareWallRect(int lane) => Rect.fromCenter(
    center: windowCentre(lane),
    width: WindowArt.frameWidth + 4,
    height: WindowArt.halfHeight * 2,
  );

  /// The wall where [lane]'s window would be, its pattern running on, so
  /// the window is plainly not there.
  static void _drawBareWall(Canvas c, FacadeStyle s, int lane) {
    final r = _bareWallRect(lane);
    c
      ..save()
      ..clipRect(r);
    _p.color = s.colors.facade;
    c.drawRect(r, _p);
    _drawPattern(c, s, r);
    c.restore();
  }

  /// The missing piece of a floor's ledge over [lane], with its shadow.
  static Rect _brokenLedgeRect(int lane) => Rect.fromLTRB(
    laneX(lane.toDouble()) - _brokenLedgeWidth / 2 - 2,
    _bottom - 9,
    laneX(lane.toDouble()) + _brokenLedgeWidth / 2 + 2,
    _bottom + _shadowDepth,
  );

  static const _brokenLedgeWidth = 68.0;
  static final _jagged = Paint()
    ..color = Palette.uiInk.withAlpha(140)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeJoin = StrokeJoin.round;

  /// The wall where the ledge over [lane] would be, its pattern running on,
  /// and a zigzag of three teeth at each broken end.
  static void _drawBrokenLedge(Canvas c, FacadeStyle s, int lane) {
    final x = laneX(lane.toDouble());
    const half = _brokenLedgeWidth / 2;
    final gap = Rect.fromLTRB(
      x - half,
      _bottom - 9,
      x + half,
      _bottom + _shadowDepth,
    );
    c
      ..save()
      ..clipRect(gap);
    _p.color = s.colors.facade;
    c.drawRect(gap, _p);
    _drawPattern(c, s, gap);
    c.restore();
    for (final (end, dir) in [(x - half, 1.0), (x + half, -1.0)]) {
      final teeth = Path()..moveTo(end, gap.top);
      final step = gap.height / 6;
      for (var i = 1; i <= 6; i++) {
        teeth.lineTo(end + (i.isOdd ? 2.5 * dir : 0), gap.top + step * i);
      }
      c.drawPath(teeth, _jagged);
    }
  }

  static void _drawLedge(Canvas c, FacadeStyle s) {
    _p.color = s.cornice;
    c.drawRect(const Rect.fromLTRB(left, _bottom - 9, right, _bottom), _p);
    if (s.corniceGold) {
      _p.color = Palette.trimGold;
      c.drawRect(
        const Rect.fromLTRB(left, _bottom - 9, right, _bottom - 7),
        _p,
      );
    }
    _p.color = Palette.ledgeShadow;
    c.drawRect(
      const Rect.fromLTRB(left, _bottom, right, _bottom + _shadowDepth),
      _p,
    );
  }

  /// The fanlight arch in the crown band above a lintel, with its
  /// keystone.
  static void _drawCrown(Canvas c, int lane) {
    final x = laneX(lane.toDouble());
    _p.color = Palette.sandstoneDeep;
    c.drawArc(
      Rect.fromLTRB(x - 30, _top + 6, x + 30, _top + 28),
      math.pi,
      math.pi,
      true,
      _p,
    );
    _p.color = Palette.trimGold;
    c.drawRect(Rect.fromLTRB(x - 5, _top + 5, x + 5, _top + 17), _p);
  }

  /// One reflection streak, a parallelogram at 45°, in [span].
  static void _drawStreak(Canvas c, Rect span) {
    final x = span.center.dx;
    c
      ..save()
      ..clipRect(span);
    _p.color = Palette.glassReflect;
    c.drawPath(
      Path()
        ..moveTo(x - 15, _top + 110)
        ..lineTo(x + 15, _top + 80)
        ..lineTo(x + 15, _top + 100)
        ..lineTo(x - 15, _top + 130)
        ..close(),
      _p,
    );
    c.restore();
  }

  /// A lit window in a building's colours, with its decoration.
  static void _drawLit(Canvas c, Offset o, FacadeStyle s, LitWindow v) {
    WindowArt.drawGlass(
      c,
      o,
      lit: true,
      curtain: v.curtain,
      litColor: s.glassLit,
    );
    final g = WindowArt.glass.shift(o);
    switch (v.decor) {
      case LitDecor.none:
        break;
      case LitDecor.blinds:
        _p.color = Palette.steel;
        for (var y = -44.0; y < -14; y += 10) {
          c.drawRect(
            Rect.fromLTRB(g.left, o.dy + y, g.right, o.dy + y + 1.5),
            _p,
          );
        }
      case LitDecor.chandelier:
        final stroke = Paint()
          ..color = Palette.trimGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        final top = g.top + 6;
        c.drawArc(
          Rect.fromCenter(center: Offset(o.dx, top), width: 12, height: 8),
          0,
          math.pi,
          false,
          stroke,
        );
        _p.color = Palette.trimGold;
        for (final dx in const [-5.0, 0.0, 5.0]) {
          c.drawCircle(Offset(o.dx + dx, top + 7), 1.5, _p);
        }
      case LitDecor.tieBacks:
        _p.color = Palette.trimGold;
        c
          ..drawCircle(Offset(g.left + 6, o.dy), 2, _p)
          ..drawCircle(Offset(g.right - 6, o.dy), 2, _p);
    }
  }

  static const _railingBounds = Rect.fromLTRB(
    22,
    _bottom - 9 - 18,
    378,
    _bottom - 9,
  );

  /// Fire-escape railings standing on the cornice, in the side spans and
  /// never over a pillar.
  static void _drawRailing(Canvas c) {
    const base = _bottom - 9;
    const spans = [
      (22.0, 50.0),
      (126.0, 135.0),
      (153.0, 162.0),
      (238.0, 247.0),
      (265.0, 274.0),
      (350.0, 378.0),
    ];
    _p.color = Palette.iron;
    for (final (a, b) in spans) {
      c.drawRect(Rect.fromLTRB(a, base - 18, b, base - 16), _p);
      for (var x = a; x <= b - 2; x += 8) {
        c.drawRect(Rect.fromLTRB(x, base - 16, x + 2, base), _p);
      }
    }
  }

  /// The flower box stands on the sill: from 10 above it, with plants.
  static const boxWidth = 48.0;
  static const _boxTop = WindowArt.frameHeight / 2 - 10;
  static const _plantRadius = 6.0;
  static const _boxOrigin = Offset(0, _boxTop);

  static Rect _flowerBoxBounds(int lane) => Rect.fromLTRB(
    -boxWidth / 2,
    _boxTop - 16,
    boxWidth / 2,
    WindowArt.frameHeight / 2,
  ).shift(windowCentre(lane));

  /// The box's rect around its top centre: [boxWidth] × 10.
  static const boxRect = Rect.fromLTRB(-boxWidth / 2, 0, boxWidth / 2, 10);

  /// Today's flower box, around its top centre: plants on a pot.
  static void drawFlowerBox(Canvas c, Offset o) {
    _p.color = Palette.pot;
    c.drawRect(boxRect.shift(o), _p);
    _p.color = Palette.plant;
    for (var x = -boxWidth / 2 + 6; x < boxWidth / 2; x += 12) {
      c.drawCircle(o + Offset(x, 0), _plantRadius, _p);
    }
  }

  /// The ground floor of a look without its own: shop front and awning.
  static void drawShopFront(Canvas c) {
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
    final door = FacadeFrame.door;
    drawFrame(c, door);
    _p.color = Palette.door;
    c.drawRect(door, _p);
    _p.color = Palette.coin;
    c.drawCircle(Offset(laneX(1) + 16, _top + 110), 3, _p);
    for (final r in FacadeFrame.shopWindows) {
      drawFrame(c, r);
      _p.color = Palette.glassLit;
      c.drawRect(r, _p);
    }
  }

  /// A 6-wide frame around [r], over the holds' ink under-stroke.
  static void drawFrame(Canvas c, Rect r) {
    _p.color = WindowArt.underStroke;
    c.drawRect(r.inflate(7), _p);
    _p.color = Palette.windowFrame;
    c.drawRect(r.inflate(6), _p);
  }

  void dispose() {
    floor.dispose();
    ground.dispose();
    for (final s in [
      ...lit,
      ...flowerBox,
      ...bareWall,
      ...brokenLedge,
      ...streaks,
      ...sideDecor,
    ]) {
      s.dispose();
    }
    railing?.dispose();
    holds.dispose();
  }
}

/// Where the ground floor's openings are, in floor space, for a
/// building's own ground floor.
abstract final class FacadeFrame {
  static const top = FacadeArt._top;
  static const bottom = FacadeArt._bottom;

  /// The door in the middle column, from 60 below the floor's top.
  static final door = Rect.fromLTRB(
    laneX(1) - 26,
    top + 60,
    laneX(1) + 26,
    bottom,
  );

  /// The two shop windows, in columns 0 and 2.
  static final shopWindows = [
    for (final l in [0, 2])
      Rect.fromLTRB(
        laneX(l.toDouble()) - 40,
        top + 62,
        laneX(l.toDouble()) + 40,
        bottom - 16,
      ),
  ];
}

/// The wall's pattern: brick courses, plain plaster, a glass curtain
/// wall, ashlar stone or tinted glass.
enum WallPattern { brick, plain, curtainWall, ashlar, tintedGlass }

/// What a lit window shows besides its curtains.
enum LitDecor { none, blinds, chandelier, tieBacks }

/// One kind of lit window: its curtains (null: none) and decoration.
class LitWindow {
  const LitWindow({this.curtain, this.decor = LitDecor.none});

  final Color? curtain;
  final LitDecor decor;
}

/// Everything that repeats on a facade, floor after floor: one of the
/// building looks, or a zone of the Weekly Climb's endless building. The
/// holds never change with it, only the wall, glass and decoration.
class FacadeStyle {
  const FacadeStyle({
    required this.colors,
    this.pattern = WallPattern.brick,
    this.quoins = false,
    this.drainpipes = true,
    this.pillarEdges,
    this.capitals = false,
    this.cornice = Palette.ledge,
    this.corniceGold = false,
    this.glassDark = Palette.glassDark,
    this.glassLit = Palette.glassLit,
    this.lit = _todaysLit,
    this.accent,
    this.crownArch = false,
    this.flowerBox = FacadeArt.drawFlowerBox,
    this.flowerBoxEvery = 7,
    this.railings = false,
    this.streaks = false,
    this.paintGround,
    this.sideDecor,
    this.sideDecorEvery = 1,
    this.sideDecorOnPillars = false,
  });

  /// This style in a season: its wall [colors] and the season's
  /// [sideDecor]; everything else (holds, glass, cornice) as it is.
  FacadeStyle inSeason({
    required FacadeColors colors,
    required void Function(Canvas, Rect span) sideDecor,
    required int sideDecorEvery,
    bool sideDecorOnPillars = false,
    void Function(Canvas, Offset)? flowerBox,
    void Function(Canvas)? groundDetails,
  }) => FacadeStyle(
    colors: colors,
    pattern: pattern,
    quoins: quoins,
    drainpipes: drainpipes,
    pillarEdges: pillarEdges,
    capitals: capitals,
    cornice: cornice,
    corniceGold: corniceGold,
    glassDark: glassDark,
    glassLit: glassLit,
    lit: lit,
    accent: accent,
    crownArch: crownArch,
    flowerBox: flowerBox ?? this.flowerBox,
    flowerBoxEvery: flowerBoxEvery,
    railings: railings,
    streaks: streaks,
    paintGround: groundDetails == null
        ? paintGround
        : (c) {
            final own = paintGround;
            own == null ? FacadeArt.drawShopFront(c) : own(c);
            groundDetails(c);
          },
    sideDecor: sideDecor,
    sideDecorEvery: sideDecorEvery,
    sideDecorOnPillars: sideDecorOnPillars,
  );

  /// The brick facade of a zone of the endless building, as it always
  /// was; the shade is the facade 12% toward black, the pillars a little
  /// less dark.
  factory FacadeStyle.zone(Color facade) =>
      FacadeStyle(colors: FacadeColors.of(facade));

  static const _todaysLit = [
    LitWindow(),
    LitWindow(curtain: Palette.curtainB),
    LitWindow(curtain: Palette.curtainC),
  ];

  final FacadeColors colors;
  final WallPattern pattern;

  /// White corner trim on the shaded edges.
  final bool quoins;
  final bool drainpipes;

  /// Lines down both edges of each pillar, or null.
  final Color? pillarEdges;

  /// A gold capital at the top of each pillar.
  final bool capitals;
  final Color cornice;

  /// A gold line along the cornice's top.
  final bool corniceGold;
  final Color glassDark;
  final Color glassLit;

  /// The kinds of lit window, picked by each window's hash.
  final List<LitWindow> lit;

  /// A ring just inside every climbing frame (drawn with the holds).
  final Color? accent;

  /// A fanlight arch above every window.
  final bool crownArch;

  /// Draws a flower box around its top centre; null: none.
  final void Function(Canvas, Offset)? flowerBox;

  /// A window gets a flower box when its hash % this is 0.
  final int flowerBoxEvery;

  /// Fire-escape railings on every second floor.
  final bool railings;

  /// A reflection streak on each floor, in a side span.
  final bool streaks;

  /// The ground floor's front, in floor space, over the wall; null:
  /// today's shop front.
  final void Function(Canvas)? paintGround;

  /// A season's decoration in one side span of a floor (clipped to it),
  /// on one floor in [sideDecorEvery]; null: none.
  final void Function(Canvas, Rect span)? sideDecor;
  final int sideDecorEvery;

  /// [sideDecor] only in the spans holding a pillar (ivy up the pillars).
  final bool sideDecorOnPillars;
}

/// The wall colours of a facade.
class FacadeColors {
  const FacadeColors(this.facade, this.shade, this.pillar);

  /// The brick, as it always was.
  static const brick = FacadeColors(
    Palette.facade,
    Palette.facadeShade,
    Palette.pillar,
  );

  /// The facade [facade]: the shade is it 12% toward black, the pillars
  /// 6%.
  factory FacadeColors.of(Color facade, {Color? pillar}) {
    if (facade == Palette.facade && pillar == null) return brick;
    const black = Color(0xFF000000);
    return FacadeColors(
      facade,
      Color.lerp(facade, black, 0.12)!,
      pillar ?? Color.lerp(facade, black, 0.06)!,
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
  factory HoldsTile(double scale, {Color? accent}) {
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
      WindowArt.drawHolds(canvas, accent: accent);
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
