import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../buildings.dart';
import '../config.dart';
import '../palette.dart';
import 'facade_art.dart';

/// How one building of a stage looks (buildings-and-stages spec, Design):
/// its facade, sky, street and rooftop, all drawn in code from [Palette].
///
/// The holds never change with the look; decoration is never cream inside
/// a column, outlined, or shaped like a hazard.
///
/// The street and rooftop are drawn while on screen: [paintStreet] with
/// street level at y 0 (down is positive), [paintRooftop], [paintSkyline]
/// and [paintFrieze] with the roof line at y 0 (up is negative), x across
/// the screen in design units. What stays still is drawn once into a
/// picture (`draw...`, kept for the app's life, a few per look) and
/// replayed; only what moves (`move...`) is drawn each frame, with nothing
/// allocated.
abstract class BuildingLook {
  const BuildingLook();

  /// [style]'s own look; in a [season], with that season's details of
  /// this building (the pumpkin, the snowman...). The season's wall,
  /// sky and the decoration every building shares are [SeasonalLook]'s.
  /// One instance each, kept for the app's life (its pictures are
  /// recorded once).
  static BuildingLook of(
    BuildingStyle style, [
    Season season = Season.summer,
  ]) => _instances[slot(style, season)] ??= switch (style) {
    BuildingStyle.cornerHouse => _CornerHouse(season),
    BuildingStyle.apartmentBlock => _ApartmentBlock(season),
    BuildingStyle.officeTower => _OfficeTower(season),
    BuildingStyle.grandHotel => _GrandHotel(season),
    BuildingStyle.skyPalace => _SkyPalace(season),
  };
  static final _instances = List<BuildingLook?>.filled(slots, null);

  /// The looks are kept in fixed tables by style and season, so a lookup
  /// builds no key.
  static final slots = BuildingStyle.values.length * Season.values.length;
  static int slot(BuildingStyle style, Season season) =>
      style.index * Season.values.length + season.index;

  /// The season this look is drawn in.
  Season get season;

  FacadeStyle get facade;

  /// The building's place in its stage.
  BuildingStyle get style;

  /// The sky for the whole climb: [top, bottom]; in a season, the
  /// season's (each building its own, the same on a rainy night).
  List<Color> get sky => switch (season) {
    Season.summer => summerSky,
    Season.autumn => Palette.skyAutumn[style.index],
    Season.winter => Palette.skyWinter[style.index],
    Season.rainyNight => Palette.skyRainNight,
  };
  List<Color> get summerSky;

  /// How much dusk dims the wall and lights the windows: 0 to 1. A rainy
  /// night is darker, the Sky Palace's darkest.
  double get night => season != Season.rainyNight
      ? summerNight
      : style == BuildingStyle.values.last
      ? _rainNightLast
      : _rainNight;
  double get summerNight => 0;
  static const _rainNight = 0.6;
  static const _rainNightLast = 0.8;

  /// Stars over the sky (the margins and above the roof); none on an
  /// overcast rainy night.
  bool get stars => season != Season.rainyNight && summerStars;
  bool get summerStars => false;

  /// Where the climber stands on the rooftop, above the roof line, per
  /// column.
  List<double> get standHeights;
  double standHeight(int lane) => standHeights[lane];

  /// The colour of the far skyline behind the rooftop: the sky's bottom
  /// 35% toward ink.
  Color get skylineColor => Color.lerp(sky[1], Palette.uiInk, 0.35)!;

  /// The sidewalk, the road and what stands on them. [t] is game time in
  /// seconds; with [still] (reduce motion) nothing moves.
  void paintStreet(Canvas c, double t, {required bool still}) {
    c.drawPicture(_pictures.street ??= _record(drawStreet));
    moveStreet(c, t, still: still);
  }

  /// The band from the top of the last whole floor (y 0) up to the roof
  /// line (y -[height]); only on a roof that isn't a whole number of
  /// floors.
  void paintFrieze(Canvas c, double height) {
    final p = _pictures;
    if (p.frieze == null || p.friezeHeight != height) {
      p.frieze?.dispose();
      p
        ..frieze = _record((c) => drawFrieze(c, height))
        ..friezeHeight = height;
    }
    c.drawPicture(p.frieze!);
  }

  /// The far skyline behind the rooftop, from the roof line up.
  void paintSkyline(Canvas c) =>
      c.drawPicture(_pictures.skyline ??= _record(drawSkyline));

  /// The rooftop, from the roof line up.
  void paintRooftop(Canvas c, double t, {required bool still}) {
    final p = _pictures;
    c.drawPicture(p.rooftopBehind ??= _record(drawRooftopBehind));
    moveRooftopBehind(c, t, still: still);
    c.drawPicture(p.rooftop ??= _record(drawRooftop));
    moveRooftop(c, t, still: still);
  }

  // What each look draws: the still parts once, what moves each frame
  // on top of them.

  void drawStreet(Canvas c);
  void moveStreet(Canvas c, double t, {required bool still}) {}
  void drawFrieze(Canvas c, double height) {}
  void drawSkyline(Canvas c);

  /// The rooftop's back: what moves behind the rooftop is drawn over it.
  void drawRooftopBehind(Canvas c) {}
  void moveRooftopBehind(Canvas c, double t, {required bool still}) {}
  void drawRooftop(Canvas c);
  void moveRooftop(Canvas c, double t, {required bool still}) {}

  // The building's own season details, drawn over the season's shared
  // decoration ([SeasonalLook]); nothing in Summer.

  void drawStreetDetails(Canvas c) {}
  void drawRooftopDetails(Canvas c) {}

  /// Over the ground floor, in floor space.
  void drawGroundDetails(Canvas c) {}

  /// The flower box in this season, if the building's own differs from
  /// the shared one.
  void Function(Canvas, Offset)? get seasonFlowerBox => null;

  bool get _wet => season == Season.rainyNight;

  /// False for a sloped roof: the season's rooftop snow, leaves and
  /// puddles are for flat ones (a gable gets its own snow).
  bool get flatRoof => true;

  /// The rainy night's puddles on the sidewalk, (centre x, width), clear
  /// of the street's props.
  List<(double, double)> get puddles => const [(90, 50), (300, 64)];

  _LookPictures get _pictures => _cache[this] ??= _LookPictures();
  static final _cache = Expando<_LookPictures>();

  static Picture _record(void Function(Canvas) draw) {
    final recorder = PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }
}

/// A look's still parts, recorded once.
class _LookPictures {
  Picture? street;
  Picture? skyline;
  Picture? rooftopBehind;
  Picture? rooftop;
  Picture? frieze;
  double friezeHeight = 0;
}

// ------------------------------------------------------------ shared

final _p = Paint();
final _stroke = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round;

/// The edges of the wall.
const _l = FacadeArt.left;
const _r = FacadeArt.right;

/// Feet on the sidewalk: where the climber's feet are on the menu.
const _sidewalkFeet = kPlayerHeight / 2;

void _fill(Canvas c, Rect r, Color color) {
  _p.color = color;
  c.drawRect(r, _p);
}

void _rrect(Canvas c, Rect r, double radius, Color color) {
  _p.color = color;
  c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), _p);
}

void _circle(Canvas c, double x, double y, double radius, Color color) {
  _p.color = color;
  c
    ..save()
    ..translate(x, y)
    ..drawCircle(Offset.zero, radius, _p)
    ..restore();
}

final _dashes = Path()
  ..addRect(const Rect.fromLTWH(10, 80, 34, 6))
  ..addRect(const Rect.fromLTWH(70, 80, 34, 6))
  ..addRect(const Rect.fromLTWH(130, 80, 34, 6))
  ..addRect(const Rect.fromLTWH(190, 80, 34, 6))
  ..addRect(const Rect.fromLTWH(250, 80, 34, 6))
  ..addRect(const Rect.fromLTWH(310, 80, 34, 6))
  ..addRect(const Rect.fromLTWH(370, 80, 34, 6));

/// Paving joints across the sidewalk, every 24.
final _joints = () {
  final path = Path();
  for (var x = -12.0; x < kDesignWidth + 20; x += 24) {
    path.addRect(Rect.fromLTWH(x, 0, 1.2, 36));
  }
  return path;
}();

/// The sidewalk and the road (wet on a rainy night), with the centre
/// dashes or a plaza's joints.
void _pavement(
  Canvas c, {
  required bool wet,
  bool dashes = true,
  bool joints = false,
}) {
  _fill(
    c,
    const Rect.fromLTRB(-20, 0, kDesignWidth + 20, 36),
    Palette.sidewalk,
  );
  _fill(
    c,
    const Rect.fromLTRB(-20, 36, kDesignWidth + 20, 2000),
    wet ? Palette.roadWet : Palette.road,
  );
  if (joints) {
    _p.color = Palette.brickLine;
    c.drawPath(_joints, _p);
  }
  if (dashes) {
    _p.color = Palette.warning;
    c.drawPath(_dashes, _p);
  }
}

/// A car on the road from [x], [body] coloured; the taxi adds its own.
void _car(Canvas c, double x, Color body) {
  _rrect(c, Rect.fromLTWH(x + 25, 18, 70, 20), 8, Palette.glassDark);
  _rrect(c, Rect.fromLTWH(x, 36, 120, 28), 10, body);
  for (final dx in const [25.0, 95.0]) {
    _circle(c, x + dx, 64, 10, Palette.uiInk);
    _circle(c, x + dx, 64, 4, Palette.acGrill);
  }
}

/// A lamp post at [x] with its lit lamp.
void _lampPost(Canvas c, double x) {
  _fill(
    c,
    Rect.fromLTRB(x - 2, _sidewalkFeet - 110, x + 2, _sidewalkFeet),
    Palette.uiInk,
  );
  _circle(c, x, _sidewalkFeet - 110, 20, _glow);
  _circle(c, x, _sidewalkFeet - 110, 8, Palette.glassLit);
}

final _glow = Palette.glassLit.withAlpha(77);

/// A rosette: gold with a deeper ring.
void _rosette(Canvas c, double x, double y) {
  _circle(c, x, y, 5, Palette.trimGold);
  _stroke
    ..color = Palette.sandstoneDeep
    ..strokeWidth = 2;
  c
    ..save()
    ..translate(x, y)
    ..drawCircle(Offset.zero, 4, _stroke)
    ..restore();
}

/// A row of [rosettes] centred in a band, every 40.
void _rosettes(Canvas c, double y) {
  for (var x = _l + 20; x < _r; x += 40) {
    _rosette(c, x, y);
  }
}

/// A ground-floor opening framed like the climbing windows.
void _opening(Canvas c, Rect r, Color glass, {Color? accent}) {
  FacadeArt.drawFrame(c, r);
  _fill(c, r, glass);
  if (accent != null) {
    _p.color = accent;
    c.drawDRRect(
      RRect.fromRectXY(r, 0, 0),
      RRect.fromRectXY(r.deflate(2), 0, 0),
      _p,
    );
  }
}

/// A revolving door: [count] verticals across the door's middle.
void _revolvingDoor(Canvas c, Color glass, Color bars, int count) {
  final d = FacadeFrame.door;
  _opening(c, d, glass);
  final x = d.center.dx;
  final step = count == 2 ? 20.0 : 12.0;
  for (var i = 0; i < count; i++) {
    final bx = x - step * (count - 1) / 2 + step * i;
    _fill(c, Rect.fromLTRB(bx - 1, d.top, bx + 1, d.bottom), bars);
  }
}

// ------------------------------------------------- season details

/// A lit thing's reflection on a wet road or roof: a `glassLit` strip at
/// 20%, 8 wide, 24 long from [y], broken in three.
void _reflection(Canvas c, double x, double y) {
  for (var i = 0; i < 3; i++) {
    _fill(c, Rect.fromLTWH(x - 4, y + i * 9, 8, 6), _reflectionColour);
  }
}

final _reflectionColour = Palette.glassLit.withAlpha(51);

/// A 4-tall snow cap on a prop's top edge, from [left] to [right] at [y].
void _snowCap(Canvas c, double left, double right, double y) => _rrect(
  c,
  Rect.fromLTRB(left - 1, y - 4, right + 1, y + 1),
  2,
  Palette.snow,
);

/// Snow on the top third of a round shrub or canopy circle.
void _snowTop(Canvas c, double x, double y, double radius) {
  c
    ..save()
    ..clipRect(
      Rect.fromLTRB(x - radius, y - radius, x + radius, y - radius / 3),
    );
  _circle(c, x, y, radius, Palette.snow);
  c.restore();
}

/// Snow [depth] deep along [slopes], inside [roof].
void _snowOnSlopes(Canvas c, Path roof, Path slopes, double depth) {
  _stroke
    ..color = Palette.snow
    ..strokeWidth = depth * 2;
  c
    ..save()
    ..clipPath(roof)
    ..drawPath(slopes, _stroke)
    ..restore();
}

/// A string of bulbs (r 2, every 14, four colours in turn, no glow).
void _bulbString(Canvas c, double from, double to, double y) {
  var i = 0;
  for (var x = from; x <= to; x += 14, i++) {
    _circle(c, x, y, 2, _bulbColours[i % _bulbColours.length]);
  }
}

const _bulbColours = [
  Palette.curtainA,
  Palette.curtainB,
  Palette.glassLit,
  Palette.warning,
];

/// A far skyline [shape] in [colour]: in Winter a 3-tall snow line along
/// every top; on a rainy night [windows] (or, without them, windows laid
/// over [blocks]) lit at 40%, else [windows] in [windowPaint].
void _skyline(
  Canvas c,
  Season season,
  Path shape,
  Color colour, {
  Path? windows,
  Paint? windowPaint,
  Path? rainWindows,
}) {
  if (season == Season.winter) {
    _p.color = Palette.snow;
    c
      ..drawPath(shape, _p)
      ..save()
      ..clipRect(const Rect.fromLTRB(-40, -2000, kDesignWidth + 40, 0))
      ..translate(0, 3);
  }
  _p.color = colour;
  c.drawPath(shape, _p);
  if (season == Season.winter) c.restore();
  final lit = season == Season.rainyNight ? (rainWindows ?? windows) : windows;
  if (lit == null) return;
  c
    ..save()
    ..clipPath(shape)
    ..drawPath(
      lit,
      season == Season.rainyNight ? _rainWindowPaint : windowPaint!,
    )
    ..restore();
}

final _rainWindowPaint = Paint()..color = Palette.glassLit.withAlpha(102);

/// Text laid out once, for the rooftop signs.
TextPainter _sign(String text, double size, Color color, {double stroke = 0}) {
  final style = TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w900,
    letterSpacing: 1,
    color: stroke == 0 ? color : null,
    foreground: stroke == 0
        ? null
        : (Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeJoin = StrokeJoin.round
            ..color = color),
  );
  return TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
}

/// Deterministic shapes for the far skylines, built once.
List<Rect> _blocks(
  int seed,
  int count,
  double minW,
  double maxW,
  double minH,
  double maxH,
) {
  final r = math.Random(seed);
  final out = <Rect>[];
  var x = -20.0;
  for (var i = 0; i < count && x < kDesignWidth + 20; i++) {
    final w = minW + r.nextDouble() * (maxW - minW);
    final h = minH + r.nextDouble() * (maxH - minH);
    out.add(Rect.fromLTWH(x, -h, w, h));
    x += w + 4 + r.nextDouble() * 12;
  }
  return out;
}

/// Tiny windows on about [share] of the grid of each block.
Path _blockWindows(
  List<Rect> blocks,
  int seed,
  double share,
  double w,
  double h,
) {
  final r = math.Random(seed);
  final path = Path();
  for (final b in blocks) {
    for (var y = b.top + 6; y < -8; y += h + 5) {
      for (var x = b.left + 5; x < b.right - w - 3; x += w + 5) {
        if (r.nextDouble() < share) path.addRect(Rect.fromLTWH(x, y, w, h));
      }
    }
  }
  return path;
}

// ------------------------------------------------------- 1. Corner House

class _CornerHouse extends BuildingLook {
  const _CornerHouse(this.season);

  @override
  final Season season;

  static final _facade = FacadeStyle(
    colors: FacadeColors.of(Palette.facadePlaster),
    pattern: WallPattern.plain,
    quoins: true,
    cornice: Palette.trimWhite,
    lit: const [
      LitWindow(),
      LitWindow(curtain: Palette.curtainA),
      LitWindow(curtain: Palette.curtainB),
    ],
    accent: Palette.woodTrim,
    flowerBox: _box,
    flowerBoxEvery: 3,
    paintGround: _ground,
  );

  @override
  FacadeStyle get facade => _facade;

  @override
  BuildingStyle get style => BuildingStyle.cornerHouse;

  @override
  List<Color> get summerSky => Palette.skyMorning;

  @override
  List<double> get standHeights => const [44, 88, 44];

  @override
  bool get flatRoof => false;

  static void _box(Canvas c, Offset o) {
    _fill(c, FacadeArt.boxRect.shift(o), Palette.woodTrim);
    var i = 0;
    for (
      var x = -FacadeArt.boxWidth / 2 + 6;
      x < FacadeArt.boxWidth / 2;
      x += 12, i++
    ) {
      _circle(c, o.dx + x, o.dy, 6, Palette.plant);
      if (i.isOdd) _circle(c, o.dx + x, o.dy - 1, 2, Palette.curtainA);
    }
  }

  static void _ground(Canvas c) {
    const top = FacadeFrame.top;
    final door = FacadeFrame.door;
    FacadeArt.drawFrame(c, door);
    _fill(c, door, Palette.doorBlue);
    _circle(c, door.center.dx + 16, top + 110, 3, Palette.coin);
    // The porch roof over the door.
    final x = door.center.dx;
    _p.color = Palette.roofTile;
    c.drawPath(
      Path()
        ..moveTo(x - 38, top + 58)
        ..lineTo(x + 38, top + 58)
        ..lineTo(x, top + 40)
        ..close(),
      _p,
    );
    _fill(
      c,
      Rect.fromLTRB(x - 38, top + 56, x + 38, top + 58),
      Palette.trimWhite,
    );
    // A house's windows: dark glass, the reflection and the mullions.
    for (final r in FacadeFrame.shopWindows) {
      _opening(c, r, Palette.glassDark);
      _p.color = Palette.glassReflect;
      c.drawPath(
        Path()
          ..moveTo(r.left, r.top + 24)
          ..lineTo(r.left + 24, r.top)
          ..lineTo(r.left + 36, r.top)
          ..lineTo(r.left, r.top + 36)
          ..close(),
        _p,
      );
      _fill(
        c,
        Rect.fromCenter(center: r.center, width: 3, height: r.height),
        Palette.windowFrame,
      );
      _fill(
        c,
        Rect.fromCenter(center: r.center, width: r.width, height: 3),
        Palette.windowFrame,
      );
    }
  }

  /// The picket fence, its rails and pointed pickets, with the garden
  /// path's gap in the middle.
  static final _fence = () {
    final path = Path();
    for (final (a, b) in const [(-20.0, 160.0), (240.0, 420.0)]) {
      for (var x = a; x + 6 <= b; x += 12) {
        path
          ..addRect(Rect.fromLTRB(x, 17, x + 6, 36))
          ..addPolygon([
            Offset(x, 17),
            Offset(x + 3, 14),
            Offset(x + 6, 17),
          ], true);
      }
      path
        ..addRect(Rect.fromLTRB(a, 28, b, 30))
        ..addRect(Rect.fromLTRB(a, 18, b, 20));
    }
    return path;
  }();

  static final _catBody = Path()
    ..addOval(
      Rect.fromCenter(center: const Offset(330, 12), width: 14, height: 12),
    )
    ..addOval(Rect.fromCircle(center: const Offset(334, 3), radius: 5))
    ..addPolygon(const [Offset(330, 0), Offset(331, -4), Offset(333, -1)], true)
    ..addPolygon(const [
      Offset(335, -1),
      Offset(337, -4),
      Offset(338, 0),
    ], true);

  static final _catTail = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(10, 2, 9, -8);

  /// The tree's canopy: (x, y, radius), and its colours in the season.
  static const _canopy = [
    (-4.0, -70.0, 30.0),
    (18.0, -88.0, 22.0),
    (-14.0, -98.0, 18.0),
  ];

  List<Color> get _canopyColours => switch (season) {
    Season.autumn => const [
      Palette.leafOrange,
      Palette.leafRust,
      Palette.leafGold,
    ],
    Season.winter => const [
      Palette.plantDark,
      Palette.plantDark,
      Palette.plantDark,
    ],
    _ => const [Palette.plant, Palette.plantDark, Palette.plant],
  };

  /// On a rainy night the cat sits under the porch roof, on the step.
  double get _catShift => _wet ? 200.0 - 330 : 0;

  @override
  void drawStreet(Canvas c) {
    _pavement(c, wet: _wet, dashes: false);
    // The tree, mostly in the sky margin.
    _fill(c, const Rect.fromLTRB(2, -44, 12, 0), Palette.door);
    final colours = _canopyColours;
    for (var i = 0; i < _canopy.length; i++) {
      final (x, y, r) = _canopy[i];
      _circle(c, x, y, r, colours[i]);
    }
    _p.color = Palette.trimWhite;
    c.drawPath(_fence, _p);
    // The cat on the fence; every 4 s its tail flicks.
    _p.color = Palette.uiInk;
    c
      ..save()
      ..translate(_catShift, 0)
      ..drawPath(_catBody, _p)
      ..restore();
  }

  @override
  void moveStreet(Canvas c, double t, {required bool still}) {
    final k = t % 4;
    final flick = still || k > 0.3
        ? 0.0
        : math.sin(k / 0.3 * math.pi) * 20 * math.pi / 180;
    _stroke
      ..color = Palette.uiInk
      ..strokeWidth = 2;
    final dx = _catShift;
    c
      ..save()
      ..translate(337 + dx, 14)
      ..rotate(-flick)
      ..drawPath(_catTail, _stroke)
      ..restore();
    _circle(c, 332.5 + dx, 2.5, 1.2, Palette.glassLit);
    _circle(c, 335.5 + dx, 2.5, 1.2, Palette.glassLit);
  }

  /// Where the porch lamp hangs on a rainy night: the door's left.
  static double get _lampX => FacadeFrame.door.left - 10;

  @override
  void drawStreetDetails(Canvas c) {
    switch (season) {
      case Season.autumn:
        // A pumpkin beside the door.
        _p.color = Palette.leafOrange;
        c
          ..drawOval(const Rect.fromLTRB(132, 0, 146, 14), _p)
          ..drawOval(const Rect.fromLTRB(138, 0, 152, 14), _p);
        _fill(c, const Rect.fromLTRB(140.5, -4, 143.5, 0), Palette.plantDark);
      case Season.winter:
        for (final (a, b) in const [(-20.0, 160.0), (240.0, 420.0)]) {
          _snowCap(c, a, b, 18);
        }
        for (final (x, y, r) in _canopy) {
          _snowTop(c, x, y, r);
        }
      case Season.rainyNight:
        _reflection(c, _lampX, 40);
      case Season.summer:
        break;
    }
  }

  /// The porch roof over the door, in floor space.
  static final _porch = () {
    final x = FacadeFrame.door.center.dx;
    const top = FacadeFrame.top;
    return (
      roof: Path()
        ..moveTo(x - 38, top + 58)
        ..lineTo(x + 38, top + 58)
        ..lineTo(x, top + 40)
        ..close(),
      slopes: Path()
        ..moveTo(x - 38, top + 58)
        ..lineTo(x, top + 40)
        ..lineTo(x + 38, top + 58),
    );
  }();

  @override
  void drawGroundDetails(Canvas c) {
    const top = FacadeFrame.top;
    final x = FacadeFrame.door.center.dx;
    switch (season) {
      case Season.autumn:
        SeasonalLook._drift(c, x + 16, top + 54);
      case Season.winter:
        _snowOnSlopes(c, _porch.roof, _porch.slopes, 5);
      case Season.rainyNight:
        _circle(c, _lampX, top + 70, 14, _glow30);
        _circle(c, _lampX, top + 70, 4, Palette.glassLit);
      case Season.summer:
        break;
    }
  }

  static final _glow30 = Palette.glassLit.withAlpha(77);

  static final _gable = Path()
    ..moveTo(4, -8)
    ..lineTo(200, -88)
    ..lineTo(396, -8);

  @override
  void drawRooftopDetails(Canvas c) {
    if (season != Season.winter) return;
    _snowOnSlopes(c, _tiles, _gable, 10);
    _snowCap(c, 292, 332, -148);
    _bulbString(c, 10, 390, -4);
  }

  /// Windows for the far roofs on a rainy night, inside their shapes.
  static final _farWindows = _blockWindows(
    const [
      Rect.fromLTRB(-30, -46, 80, 0),
      Rect.fromLTRB(310, -50, 430, 0),
      Rect.fromLTRB(150, -30, 250, 0),
      Rect.fromLTRB(74, -36, 118, 0),
      Rect.fromLTRB(278, -28, 314, 0),
    ],
    2,
    0.4,
    4,
    5,
  );

  static final _tiles = Path()
    ..moveTo(4, -8)
    ..lineTo(396, -8)
    ..lineTo(200, -88)
    ..close();

  static final _scallops = () {
    final path = Path();
    for (var y = -15.0; y > -92; y -= 14) {
      for (var x = 4.0; x < 400; x += 14) {
        path.addArc(
          Rect.fromCircle(center: Offset(x, y), radius: 7),
          0,
          math.pi,
        );
      }
    }
    return path;
  }();

  static final _smoke = AlphaRamp.of(Palette.uiCream);

  static final _chimneyCourses = () {
    final path = Path();
    for (var y = -125.0; y < -30; y += 15) {
      path.addRect(Rect.fromLTRB(296, y, 328, y + 1.2));
    }
    return path;
  }();

  static final _farRoofs = Path()
    ..addPolygon(const [Offset(-30, 0), Offset(25, -46), Offset(80, 0)], true)
    ..addPolygon(const [Offset(310, 0), Offset(370, -50), Offset(430, 0)], true)
    ..addPolygon(const [Offset(150, 0), Offset(200, -30), Offset(250, 0)], true)
    ..addOval(Rect.fromCircle(center: const Offset(96, -14), radius: 22))
    ..addOval(Rect.fromCircle(center: const Offset(296, -10), radius: 18));

  @override
  void drawSkyline(Canvas c) =>
      _skyline(c, season, _farRoofs, skylineColor, rainWindows: _farWindows);

  @override
  void drawRooftop(Canvas c) {
    // The chimney, behind the tiles.
    _fill(c, const Rect.fromLTRB(296, -140, 328, -30), Palette.facade);
    _p.color = Palette.brickLine;
    c.drawPath(_chimneyCourses, _p);
    _fill(c, const Rect.fromLTRB(292, -148, 332, -140), Palette.ledge);
    _p.color = Palette.roofTile;
    c.drawPath(_tiles, _p);
    c
      ..save()
      ..clipPath(_tiles);
    _stroke
      ..color = Palette.roofTileDark
      ..strokeWidth = 2;
    c
      ..drawPath(_scallops, _stroke)
      ..restore();
    _fill(c, const Rect.fromLTRB(4, -8, 396, 0), Palette.trimWhite);
    // The TV aerial, from the tiles up.
    _fill(c, const Rect.fromLTRB(118.5, -127, 121.5, -55), Palette.bracket);
    _fill(c, const Rect.fromLTRB(105, -127, 135, -125), Palette.bracket);
    _fill(c, const Rect.fromLTRB(109, -115, 131, -113), Palette.bracket);
  }

  /// The chimney's smoke, rising above the tiles.
  @override
  void moveRooftop(Canvas c, double t, {required bool still}) {
    if (still) return;
    for (var i = 0; i < 3; i++) {
      final k = (t / 2 + i / 3) % 1;
      _circle(
        c,
        312 + i * 3.0,
        -154 - 30 * k,
        6 + 2.0 * i,
        _smoke.at(0.4 * (1 - k)),
      );
    }
  }
}

// ---------------------------------------------------- 2. Apartment Block

class _ApartmentBlock extends BuildingLook {
  const _ApartmentBlock(this.season);

  @override
  final Season season;

  static const _facade = FacadeStyle(
    colors: FacadeColors.brick,
    railings: true,
  );

  @override
  FacadeStyle get facade => _facade;

  @override
  BuildingStyle get style => BuildingStyle.apartmentBlock;

  @override
  List<Color> get summerSky => Palette.skyDay;

  @override
  List<double> get standHeights => const [26, 26, 26];

  @override
  List<(double, double)> get puddles => const [(140, 50), (210, 40)];

  @override
  void drawStreet(Canvas c) {
    _pavement(c, wet: _wet);
    // The bus shelter.
    _fill(c, const Rect.fromLTRB(28, -36, 92, 8), Palette.glassReflect);
    // Lit on a rainy night.
    if (_wet) _fill(c, const Rect.fromLTRB(28, -36, 92, 8), _shelterLit);
    _fill(c, const Rect.fromLTRB(24, -42, 96, -36), Palette.bracket);
    _fill(c, const Rect.fromLTRB(24, -36, 27, _sidewalkFeet), Palette.bracket);
    _fill(c, const Rect.fromLTRB(93, -36, 96, _sidewalkFeet), Palette.bracket);
    _fill(c, const Rect.fromLTRB(40, 10, 80, 14), Palette.balconyFloor);
    _car(c, 250, Palette.awningA);
  }

  static final _shelterLit = Palette.glassLit.withAlpha(77);

  @override
  void drawStreetDetails(Canvas c) {
    switch (season) {
      case Season.autumn:
        SeasonalLook._drift(c, 60, -42);
      case Season.winter:
        _snowCap(c, 24, 96, -42);
        _snowCap(c, 275, 345, 18);
      case Season.rainyNight:
        _reflection(c, 60, 40);
      case Season.summer:
        break;
    }
  }

  static final _tankSlopes = Path()
    ..moveTo(262, -130)
    ..lineTo(300, -150)
    ..lineTo(338, -130);

  @override
  void drawRooftopDetails(Canvas c) {
    switch (season) {
      case Season.autumn:
        for (final (x, y, turn) in const [
          (284.0, -136.0, 0.4),
          (300.0, -144.0, -0.3),
          (318.0, -135.0, 0.7),
        ]) {
          SeasonalLook._leafAt(c, x, y, turn, Palette.leafRust);
        }
      case Season.winter:
        _snowOnSlopes(c, _tankTop, _tankSlopes, 5);
        // A snowman on the roof.
        _circle(c, 190, -36, 10, Palette.snow);
        _circle(c, 190, -53, 7, Palette.snow);
        _circle(c, 187.5, -55, 1, Palette.uiInk);
        _circle(c, 192.5, -55, 1, Palette.uiInk);
        _p.color = Palette.warning;
        c.drawPath(_nose, _p);
      case Season.rainyNight || Season.summer:
        break;
    }
  }

  static final _nose = Path()
    ..moveTo(190, -53.5)
    ..lineTo(194, -52)
    ..lineTo(190, -50.5)
    ..close();

  static final _courses = () {
    final path = Path();
    for (var y = -15.0; y < 0; y += 15) {
      path.addRect(Rect.fromLTRB(_l, y, _r, y + 1.2));
    }
    return path;
  }();

  static final _blocksShapes = _blocks(11, 12, 50, 90, 40, 120);
  static final _blocksPath = () {
    final path = Path();
    for (final b in _blocksShapes) {
      path.addRect(b);
    }
    return path;
  }();
  static final _windows = _blockWindows(_blocksShapes, 12, 0.33, 4, 5);
  static final _windowPaint = Paint()..color = Palette.glassLit.withAlpha(102);

  @override
  void drawSkyline(Canvas c) => _skyline(
    c,
    season,
    _blocksPath,
    skylineColor,
    windows: _windows,
    windowPaint: _windowPaint,
  );

  static const _pieces = [
    Palette.curtainA,
    Palette.curtainB,
    Palette.curtainC,
    Palette.uiCream,
  ];

  /// A shirt on the line, from its top centre.
  static final _shirt = Path()
    ..addRect(const Rect.fromLTRB(-5, 0, 5, 18))
    ..addRect(const Rect.fromLTRB(-7, 0, 7, 6));
  static final _towel = Path()..addRect(const Rect.fromLTRB(-7, 0, 7, 18));

  static final _line = Path()
    ..moveTo(41.5, -88)
    ..quadraticBezierTo(105, -72, 171.5, -88);

  @override
  void drawRooftop(Canvas c) {
    // The parapet: the brick wall, its coping.
    _fill(c, const Rect.fromLTRB(_l, -20, _r, 0), Palette.facade);
    _p.color = Palette.brickLine;
    c.drawPath(_courses, _p);
    _fill(c, const Rect.fromLTRB(_l, -26, _r, -20), Palette.ledge);
    // The water tank on its legs.
    for (final x in const [266.0, 284.0, 312.0, 330.0]) {
      _fill(c, Rect.fromLTRB(x, -66, x + 4, -26), Palette.iron);
    }
    _fill(c, const Rect.fromLTRB(265, -130, 335, -66), Palette.door);
    for (final y in const [-120.0, -98.0, -76.0]) {
      _fill(c, Rect.fromLTRB(265, y, 335, y + 2), Palette.iron);
    }
    _p.color = Palette.iron;
    c.drawPath(_tankTop, _p);
    // The laundry line and what hangs on it, swaying.
    _fill(c, const Rect.fromLTRB(40, -96, 43, -26), Palette.bracket);
    _fill(c, const Rect.fromLTRB(170, -96, 173, -26), Palette.bracket);
    _stroke
      ..color = Palette.uiInk.withAlpha(153)
      ..strokeWidth = 1.5;
    c.drawPath(_line, _stroke);
  }

  /// What hangs on the laundry line, swaying; taken in on a rainy night.
  @override
  void moveRooftop(Canvas c, double t, {required bool still}) {
    if (_wet) return;
    for (var i = 0; i < _pieces.length; i++) {
      final x = 66.0 + i * 27;
      final sag = 8 * (1 - math.pow((x - 106.5) / 65, 2).toDouble());
      final sway = still
          ? 0.0
          : math.sin(t * 0.8 * 2 * math.pi + i * math.pi / 2) *
                3 *
                math.pi /
                180;
      _p.color = _pieces[i];
      c
        ..save()
        ..translate(x, -88 + sag)
        ..rotate(sway)
        ..drawPath(i.isEven ? _shirt : _towel, _p)
        ..restore();
    }
  }

  static final _tankTop = Path()
    ..moveTo(262, -130)
    ..lineTo(338, -130)
    ..lineTo(300, -150)
    ..close();
}

// ------------------------------------------------------- 3. Office Tower

class _OfficeTower extends BuildingLook {
  const _OfficeTower(this.season);

  @override
  final Season season;

  static final _facade = FacadeStyle(
    colors: FacadeColors.of(Palette.facadeGlass, pillar: Palette.steel),
    pattern: WallPattern.curtainWall,
    drainpipes: false,
    cornice: Palette.steelLight,
    glassDark: Palette.glassOffice,
    glassLit: Palette.glassCold,
    lit: const [
      LitWindow(decor: LitDecor.blinds),
      LitWindow(),
      LitWindow(),
    ],
    flowerBox: null,
    streaks: true,
    paintGround: _lobby,
  );

  @override
  FacadeStyle get facade => _facade;

  @override
  BuildingStyle get style => BuildingStyle.officeTower;

  @override
  List<Color> get summerSky => Palette.skyAfternoon;

  @override
  List<double> get standHeights => const [20, 20, 20];

  @override
  List<(double, double)> get puddles => const [(180, 50), (240, 30)];

  static void _lobby(Canvas c) {
    const top = FacadeFrame.top;
    for (final r in FacadeFrame.shopWindows) {
      _opening(c, r, Palette.glassCold);
    }
    _revolvingDoor(c, Palette.glassCold, Palette.steel, 2);
    _fill(c, const Rect.fromLTRB(_l, top + 40, _r, top + 50), Palette.steel);
    _fill(
      c,
      const Rect.fromLTRB(_l, top + 40, _r, top + 42),
      Palette.steelLight,
    );
  }

  static final _checker = () {
    final path = Path();
    for (var x = 20.0; x < 140; x += 12) {
      path.addRect(Rect.fromLTWH(x, 47, 6, 6));
    }
    return path;
  }();

  @override
  void drawStreet(Canvas c) {
    _pavement(c, wet: _wet, joints: true);
    // The taxi.
    _car(c, 20, Palette.warning);
    _fill(c, const Rect.fromLTRB(20, 47, 140, 53), Palette.uiCream);
    _p.color = Palette.uiInk;
    c.drawPath(_checker, _p);
    _fill(c, const Rect.fromLTRB(72, 10, 88, 18), Palette.uiCream);
    // The planter bench.
    _fill(
      c,
      const Rect.fromLTRB(270, 8, 370, _sidewalkFeet),
      Palette.facadeConcrete,
    );
    for (var i = 0; i < _shrubs.length; i++) {
      _circle(c, _shrubs[i], 4, 10, switch (season) {
        Season.autumn => i.isEven ? Palette.leafRust : Palette.leafOrange,
        _ => Palette.plant,
      });
    }
  }

  static const _shrubs = [295.0, 320.0, 345.0];

  @override
  void drawStreetDetails(Canvas c) {
    switch (season) {
      case Season.autumn:
        SeasonalLook._leafAt(c, 282, 9, 0.5, Palette.leafGold);
        SeasonalLook._leafAt(c, 358, 10, -0.4, Palette.leafRust);
      case Season.winter:
        _snowCap(c, 270, 370, 8);
        for (final x in _shrubs) {
          _snowTop(c, x, 4, 10);
        }
        _snowCap(c, 45, 115, 18);
        _snowCap(c, 72, 88, 10);
      case Season.rainyNight:
        // The lobby's lit glass on the plaza.
        for (final r in [...FacadeFrame.shopWindows, FacadeFrame.door]) {
          _reflection(c, r.center.dx, 40);
        }
      case Season.summer:
        break;
    }
  }

  @override
  void drawGroundDetails(Canvas c) {
    if (season == Season.winter) _snowCap(c, _l, _r, FacadeFrame.top + 40);
  }

  @override
  void drawRooftopDetails(Canvas c) {
    switch (season) {
      case Season.winter:
        _snowCap(c, _l, _r, -20);
      case Season.rainyNight:
        _reflection(c, 300, -18);
      case Season.autumn || Season.summer:
        break;
    }
  }

  static final _towers = _blocks(21, 14, 30, 60, 120, 260);
  static final _towersPath = () {
    final path = Path();
    for (final b in _towers) {
      path.addRect(b);
    }
    return path;
  }();
  static final _windows = _blockWindows(_towers, 22, 0.6, 3, 4);
  static final _windowPaint = Paint()..color = Palette.glassCold.withAlpha(128);

  @override
  void drawSkyline(Canvas c) => _skyline(
    c,
    season,
    _towersPath,
    skylineColor,
    windows: _windows,
    windowPaint: _windowPaint,
  );

  /// The mast's legs and its X-bracing every 30.
  static final _mast = () {
    final path = Path()
      ..moveTo(288, -20)
      ..lineTo(297, -220)
      ..moveTo(312, -20)
      ..lineTo(303, -220);
    double leftAt(double y) => 288 + 9 * (-20 - y) / 200;
    double rightAt(double y) => 312 - 9 * (-20 - y) / 200;
    for (var y = -20.0; y > -215; y -= 30) {
      final y2 = math.max(y - 30, -220.0);
      path
        ..moveTo(leftAt(y), y)
        ..lineTo(rightAt(y2), y2)
        ..moveTo(rightAt(y), y)
        ..lineTo(leftAt(y2), y2);
    }
    return path;
  }();

  static final _word = _sign('TALLCO', 26, Palette.uiCream);
  static final _chevron = Path()
    ..moveTo(0, 6)
    ..lineTo(10, -4)
    ..lineTo(20, 6)
    ..lineTo(20, 12)
    ..lineTo(10, 2)
    ..lineTo(0, 12)
    ..close();
  static final _lightGlow = Palette.danger.withAlpha(77);

  @override
  void drawRooftop(Canvas c) {
    _fill(c, const Rect.fromLTRB(_l, -16, _r, 0), Palette.steel);
    _fill(c, const Rect.fromLTRB(_l, -20, _r, -16), Palette.steelLight);
    _stroke
      ..color = Palette.bracket
      ..strokeWidth = 3;
    c.drawPath(_mast, _stroke);
    // The company sign, on its legs.
    _fill(c, const Rect.fromLTRB(88, -50, 92, -20), Palette.bracket);
    _fill(c, const Rect.fromLTRB(188, -50, 192, -20), Palette.bracket);
    _rrect(c, const Rect.fromLTRB(65, -96, 215, -50), 6, Palette.uiInk);
    final width = 20 + 6 + _word.width;
    final x = 140 - width / 2;
    _p.color = Palette.uiGold;
    c
      ..save()
      ..translate(x, -78)
      ..drawPath(_chevron, _p)
      ..restore();
    _word.paint(c, Offset(x + 26, -73 - _word.height / 2));
  }

  /// The mast's light, blinking.
  @override
  void moveRooftop(Canvas c, double t, {required bool still}) {
    if (still || t % 1.2 < 0.6) {
      _circle(c, 300, -224, 12, _lightGlow);
      _circle(c, 300, -224, 5, Palette.danger);
    }
  }
}

// -------------------------------------------------------- 4. Grand Hotel

class _GrandHotel extends BuildingLook {
  const _GrandHotel(this.season);

  @override
  final Season season;

  static final _facade = FacadeStyle(
    colors: FacadeColors.of(Palette.facadeSandstone),
    pattern: WallPattern.ashlar,
    drainpipes: false,
    capitals: true,
    corniceGold: true,
    accent: Palette.trimGold,
    crownArch: true,
    lit: const [LitWindow(curtain: Palette.hotelRed, decor: LitDecor.tieBacks)],
    flowerBox: _planter,
    flowerBoxEvery: 5,
    paintGround: _ground,
  );

  @override
  FacadeStyle get facade => _facade;

  @override
  BuildingStyle get style => BuildingStyle.grandHotel;

  @override
  List<Color> get summerSky => Palette.skySunset;

  @override
  double get summerNight => 0.25;

  @override
  List<double> get standHeights => const [24, 24, 24];

  static void _planter(Canvas c, Offset o) =>
      _planterIn(c, o, Palette.plantDark);

  static void _planterIn(Canvas c, Offset o, Color topiary) {
    _fill(c, FacadeArt.boxRect.shift(o), Palette.sandstoneDeep);
    for (final x in const [-14.0, 0.0, 14.0]) {
      _circle(c, o.dx + x, o.dy - 4, 7, topiary);
    }
  }

  @override
  void Function(Canvas, Offset)? get seasonFlowerBox => switch (season) {
    Season.autumn => (c, o) => _planterIn(c, o, Palette.leafGold),
    Season.winter => (c, o) {
      _planter(c, o);
      _berries(c, o);
    },
    _ => null,
  };

  @override
  void drawStreetDetails(Canvas c) {
    switch (season) {
      case Season.autumn:
        for (final (x, y, turn) in const [
          (176.0, 8.0, 0.5),
          (175.0, 26.0, -0.6),
          (224.0, 14.0, -0.4),
          (225.0, 30.0, 0.8),
        ]) {
          SeasonalLook._leafAt(c, x, y, turn, Palette.leafGold);
        }
      case Season.rainyNight:
        for (final x in [
          40.0,
          360.0,
          for (final r in [...FacadeFrame.shopWindows, FacadeFrame.door])
            r.center.dx,
        ]) {
          _reflection(c, x, 40);
        }
      case Season.winter || Season.summer:
        break;
    }
  }

  @override
  void drawGroundDetails(Canvas c) {
    if (season != Season.winter) return;
    const top = FacadeFrame.top;
    _snowCap(c, 140, 260, top + 28);
    _bulbString(c, 136, 264, top + 56.5);
  }

  @override
  void drawRooftopDetails(Canvas c) {
    switch (season) {
      case Season.winter:
        _snowCap(c, _l, _r, -24);
        _snowCap(c, _board.left, _board.right, _board.top);
      case Season.rainyNight:
        for (final x in const [140.0, 200.0, 260.0]) {
          _reflection(c, x, -20);
        }
      case Season.autumn || Season.summer:
        break;
    }
  }

  static void _ground(Canvas c) {
    const top = FacadeFrame.top;
    for (final r in FacadeFrame.shopWindows) {
      _opening(c, r, Palette.glassLit);
    }
    _revolvingDoor(c, Palette.glassLit, Palette.trimGold, 3);
    // The doorman canopy on its two poles.
    _fill(
      c,
      const Rect.fromLTRB(138.5, top + 58, 141.5, FacadeFrame.bottom),
      Palette.trimGold,
    );
    _fill(
      c,
      const Rect.fromLTRB(258.5, top + 58, 261.5, FacadeFrame.bottom),
      Palette.trimGold,
    );
    _p.color = Palette.hotelRed;
    c.drawPath(
      Path()
        ..moveTo(140, top + 28)
        ..lineTo(260, top + 28)
        ..lineTo(266, top + 58)
        ..lineTo(134, top + 58)
        ..close(),
      _p,
    );
    _fill(
      c,
      const Rect.fromLTRB(134, top + 55, 266, top + 58),
      Palette.trimGold,
    );
  }

  @override
  void drawFrieze(Canvas c, double height) {
    _fill(c, Rect.fromLTRB(_l, -height, _r, 0), Palette.facadeSandstone);
    _rosettes(c, -height / 2);
  }

  @override
  void drawStreet(Canvas c) {
    _pavement(c, wet: _wet);
    _fill(c, const Rect.fromLTRB(172, 0, 228, 36), Palette.hotelRed);
    _fill(c, const Rect.fromLTRB(172, 0, 174, 36), Palette.trimGold);
    _fill(c, const Rect.fromLTRB(226, 0, 228, 36), Palette.trimGold);
    _lampPost(c, 40);
    _lampPost(c, 360);
  }

  static final _towers = _blocks(31, 12, 40, 80, 40, 140);
  static final _towersPath = () {
    final path = Path();
    for (final b in _towers) {
      path.addRect(b);
    }
    return path;
  }();

  static final _rainWindows = _blockWindows(_towers, 32, 0.4, 4, 5);

  @override
  void drawSkyline(Canvas c) =>
      _skyline(c, season, _towersPath, skylineColor, rainWindows: _rainWindows);

  static final _balusters = () {
    final path = Path();
    for (var x = _l + 6; x + 8 <= _r; x += 14) {
      path.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x, -20, x + 8, -4),
          const Radius.circular(4),
        ),
      );
    }
    return path;
  }();

  static final _lattice = () {
    final path = Path();
    for (final x in const [116.0, 278.0]) {
      path
        ..moveTo(x, -24)
        ..lineTo(x, -84)
        ..moveTo(x + 6, -24)
        ..lineTo(x + 6, -84);
      for (var y = -24.0; y > -84; y -= 12) {
        path
          ..moveTo(x, y)
          ..lineTo(x + 6, y - 12);
      }
    }
    return path;
  }();

  static const _board = Rect.fromLTRB(90, -148, 310, -84);
  static final _word = _sign('GRAND', 44, Palette.glassLit);
  static final _wordGlow = _sign(
    'GRAND',
    44,
    Palette.glassLit.withAlpha(89),
    stroke: 4,
  );

  /// The bulbs around the board, every 12.
  static final _bulbs = () {
    final out = <Offset>[];
    final r = _board.deflate(7);
    for (var x = r.left; x <= r.right; x += 12) {
      out.add(Offset(x, r.top));
    }
    for (var y = r.top + 12; y <= r.bottom; y += 12) {
      out.add(Offset(r.right, y));
    }
    for (var x = r.right - 12; x >= r.left; x -= 12) {
      out.add(Offset(x, r.bottom));
    }
    for (var y = r.bottom - 12; y > r.top; y -= 12) {
      out.add(Offset(r.left, y));
    }
    return out;
  }();
  static final _dimBulb = Palette.glassLit.withAlpha(89);
  static final _flag = Path();

  @override
  void drawRooftop(Canvas c) {
    // The balustrade.
    _fill(c, const Rect.fromLTRB(_l, -4, _r, 0), Palette.ledge);
    _fill(c, const Rect.fromLTRB(_l, -24, _r, -20), Palette.ledge);
    _p.color = Palette.ledge;
    c.drawPath(_balusters, _p);
    // The GRAND sign, lit, its bulbs chasing.
    _stroke
      ..color = Palette.bracket
      ..strokeWidth = 2;
    c.drawPath(_lattice, _stroke);
    _rrect(c, _board, 6, Palette.uiInk);
    final at = Offset(
      _board.center.dx - _word.width / 2,
      _board.center.dy - _word.height / 2,
    );
    _wordGlow.paint(c, at);
    _word.paint(c, at);
    // The flag's pole.
    _fill(c, const Rect.fromLTRB(348.5, -144, 351.5, -24), Palette.bracket);
  }

  /// The sign's bulbs chasing round the board, and the flag waving.
  @override
  void moveRooftop(Canvas c, double t, {required bool still}) {
    final step = still ? -1 : (t / 0.15).floor() % 3;
    for (var i = 0; i < _bulbs.length; i++) {
      final b = _bulbs[i];
      _circle(c, b.dx, b.dy, 2.5, i % 3 == step ? _dimBulb : Palette.glassLit);
    }
    // On a rainy night the flag hangs.
    final wave = still || _wet ? 0.0 : t * 1.2 * 2 * math.pi;
    _flag
      ..reset()
      ..moveTo(351.5, -144);
    for (var x = 0.0; x <= 44; x += 4) {
      _flag.lineTo(351.5 + x, -144 + math.sin(wave + x / 10) * 3 * x / 44);
    }
    for (var x = 44.0; x >= 0; x -= 4) {
      _flag.lineTo(351.5 + x, -116 + math.sin(wave + x / 10) * 3 * x / 44);
    }
    _flag.close();
    _p.color = Palette.uiAccent;
    c.drawPath(_flag, _p);
  }
}

// --------------------------------------------------------- 5. Sky Palace

class _SkyPalace extends BuildingLook {
  const _SkyPalace(this.season);

  @override
  final Season season;

  static final _facade = FacadeStyle(
    colors: FacadeColors.of(Palette.facadePalace, pillar: Palette.marble),
    pattern: WallPattern.tintedGlass,
    drainpipes: false,
    pillarEdges: Palette.trimGold,
    capitals: true,
    cornice: Palette.marble,
    corniceGold: true,
    accent: Palette.trimGold,
    glassDark: Palette.glassTinted,
    lit: const [
      LitWindow(decor: LitDecor.chandelier),
      LitWindow(),
      LitWindow(),
    ],
    flowerBox: _planter,
    flowerBoxEvery: 4,
    streaks: true,
    paintGround: _ground,
  );

  @override
  FacadeStyle get facade => _facade;

  @override
  BuildingStyle get style => BuildingStyle.skyPalace;

  @override
  List<Color> get summerSky => Palette.skyDusk;

  @override
  double get summerNight => 0.7;

  @override
  bool get summerStars => true;

  @override
  List<double> get standHeights => const [18, 18, 18];

  static void _planter(Canvas c, Offset o) =>
      _planterIn(c, o, Palette.plantDark);

  static void _planterIn(Canvas c, Offset o, Color cone) {
    _fill(c, FacadeArt.boxRect.shift(o), Palette.marble);
    _p.color = cone;
    for (final x in const [-10.0, 10.0]) {
      c.drawPath(
        Path()
          ..moveTo(o.dx + x - 5, o.dy)
          ..lineTo(o.dx + x + 5, o.dy)
          ..lineTo(o.dx + x, o.dy - 16)
          ..close(),
        _p,
      );
    }
  }

  @override
  void Function(Canvas, Offset)? get seasonFlowerBox => switch (season) {
    Season.autumn => (c, o) => _planterIn(c, o, Palette.leafRust),
    Season.winter => (c, o) {
      _planter(c, o);
      _berries(c, o);
    },
    _ => null,
  };

  static void _ground(Canvas c) {
    const top = FacadeFrame.top;
    for (final r in [...FacadeFrame.shopWindows, FacadeFrame.door]) {
      _opening(c, r, Palette.glassLit, accent: Palette.trimGold);
    }
    _fill(c, const Rect.fromLTRB(_l, top + 40, _r, top + 52), Palette.marble);
    _fill(c, const Rect.fromLTRB(_l, top + 50, _r, top + 52), Palette.trimGold);
  }

  @override
  void drawFrieze(Canvas c, double height) {
    _fill(c, Rect.fromLTRB(_l, -height, _r, 0), Palette.marble);
    _fill(
      c,
      Rect.fromLTRB(_l, -height + 8, _r, -height + 11),
      Palette.trimGold,
    );
    _rosettes(c, -height / 2 + 4);
  }

  static final _bollardGlow = Palette.glassLit.withAlpha(77);

  @override
  void drawStreet(Canvas c) {
    _pavement(c, wet: _wet, joints: true);
    _lampPost(c, 40);
    _lampPost(c, 360);
    for (var x = 0.0; x <= kDesignWidth; x += 40) {
      _circle(c, x, 34, 8, _bollardGlow);
      _circle(c, x, 34, 3, Palette.glassLit);
    }
  }

  /// The city lights far below: dots on a low dark band, twinkling.
  static final _twinkle = AlphaRamp.of(Palette.glassLit);
  static final _lights = List.generate(40, (i) {
    final r = math.Random(i * 31 + 5);
    return Offset(-10 + r.nextDouble() * 420, -4 - r.nextDouble() * 22);
  }, growable: false);

  static final _band = Path()
    ..addRect(const Rect.fromLTRB(-20, -30, kDesignWidth + 20, 0));

  @override
  void drawSkyline(Canvas c) {
    _fill(
      c,
      const Rect.fromLTRB(-20, -50, kDesignWidth + 20, -30),
      sky[1].withAlpha(153),
    );
    _skyline(c, season, _band, skylineColor);
  }

  @override
  void drawStreetDetails(Canvas c) {
    if (!_wet) return;
    for (final x in const [40.0, 360.0]) {
      _reflection(c, x, 40);
    }
    for (var x = 0.0; x <= kDesignWidth; x += 40) {
      _reflection(c, x, 44);
    }
  }

  @override
  void drawRooftopDetails(Canvas c) {
    switch (season) {
      case Season.winter:
        _snowCap(c, 40, 200, -88);
      case Season.rainyNight:
        _reflection(c, 120, -16);
      case Season.autumn || Season.summer:
        break;
    }
  }

  /// Rain rings on the pool: a unit ring, scaled as it grows.
  static const _ring = Rect.fromLTRB(-0.5, -1.5, 0.5, 1.5);
  static final _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = Palette.rainSheen;
  static const _ringTime = 0.8;
  static const _ringWidth = 20.0;

  /// Two rings at a time, each growing 0 → 20 wide over 0.8 s, at a new
  /// place on the pool each time.
  void _rainRings(Canvas c, double t) {
    for (var i = 0; i < 2; i++) {
      final phase = t / _ringTime + i / 2;
      final n = phase.floor();
      final k = phase - n;
      final x = 244 + (n * 37 + i * 53) % 128;
      c
        ..save()
        ..translate(x.toDouble(), -48)
        ..scale(math.max(k * _ringWidth, 0.01), 1)
        ..drawOval(_ring, _ringPaint)
        ..restore();
    }
  }

  static final _moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 18)),
    Path()..addOval(Rect.fromCircle(center: const Offset(7, -4), radius: 16)),
  );

  static final _h = Path()
    ..addRect(const Rect.fromLTRB(110, -70, 114, -52))
    ..addRect(const Rect.fromLTRB(126, -70, 130, -52))
    ..addRect(const Rect.fromLTRB(110, -63, 130, -59));
  static final _surface = Path();
  static final _poolGlass = Palette.pool.withAlpha(179);

  /// The moon, top right.
  @override
  void drawRooftopBehind(Canvas c) {
    _p.color = Palette.uiCream;
    c
      ..save()
      ..translate(330, -420)
      ..drawPath(_moon, _p)
      ..restore();
  }

  /// The city lights far below, twinkling behind the deck.
  @override
  void moveRooftopBehind(Canvas c, double t, {required bool still}) {
    for (var i = 0; i < _lights.length; i++) {
      final twinkle = still ? 1.0 : 0.6 + 0.4 * math.sin(t * 2 + i);
      final o = _lights[i];
      _circle(c, o.dx, o.dy, 1.2, _twinkle.at(twinkle));
    }
  }

  @override
  void drawRooftop(Canvas c) {
    // The deck.
    _fill(c, const Rect.fromLTRB(_l, -18, _r, 0), Palette.marble);
    _fill(c, const Rect.fromLTRB(_l, -18, _r, -16), Palette.trimGold);
    // The helipad on its struts, its lights swapping.
    for (final x in const [48.0, 88.0, 188.0]) {
      _fill(c, Rect.fromLTRB(x, -78, x + 4, -18), Palette.bracket);
    }
    _fill(c, const Rect.fromLTRB(40, -88, 200, -78), Palette.facadeConcrete);
    _rrect(c, const Rect.fromLTRB(100, -76, 140, -46), 4, Palette.uiInk);
    _p.color = Palette.uiCream;
    c.drawPath(_h, _p);
    // The infinity pool; frozen in Winter (no overflow).
    final frozen = season == Season.winter;
    _fill(c, const Rect.fromLTRB(230, -54, _r, -18), Palette.glassTinted);
    _fill(
      c,
      const Rect.fromLTRB(230, -54, _r, -18),
      frozen ? _ice : _poolGlass,
    );
    if (!frozen) {
      _fill(c, const Rect.fromLTRB(_r - 3, -18, _r, 2), Palette.pool);
    }
  }

  static final _ice = Palette.ice.withAlpha(179);

  /// The helipad's lights swapping, and the pool's surface rippling.
  @override
  void moveRooftop(Canvas c, double t, {required bool still}) {
    final swap = still ? -1 : (t / 0.5).floor() % 2;
    var i = 0;
    for (var x = 48.0; x <= 192; x += 16, i++) {
      if (still || i % 2 == swap) _circle(c, x, -78, 2.5, Palette.warning);
    }
    if (season == Season.winter) return;
    if (_wet && !still) _rainRings(c, t);
    final scroll = still ? 0.0 : t * 20;
    _surface
      ..reset()
      ..moveTo(230, -54);
    for (var x = 230.0; x <= _r; x += 4) {
      _surface.lineTo(x, -54 + math.sin((x + scroll) / 8) * 1.5);
    }
    _stroke
      ..color = Palette.uiCream
      ..strokeWidth = 2;
    c.drawPath(_surface, _stroke);
  }
}

// ------------------------------------------------------------ seasons

/// Two red berries on a winter flower box, centred on [o].
void _berries(Canvas c, Offset o) {
  _circle(c, o.dx - 6, o.dy - 2, 1.5, Palette.hotelRed);
  _circle(c, o.dx + 8, o.dy - 1, 1.5, Palette.hotelRed);
}

/// A [Season] laid over a building's look (buildings-and-stages spec,
/// Seasons): the shapes, ground floor, rooftop and props stay; the wall's
/// colour, the sky, the night and the season's decoration change. The
/// holds, the cornice and the hazards are never touched. Summer is the
/// look itself.
class SeasonalLook extends BuildingLook {
  SeasonalLook._(this.base, this.season) : facade = _seasonFacade(base, season);

  /// [style]'s look in [season]: one instance each, kept for the app's
  /// life (its pictures are recorded once).
  static BuildingLook of(BuildingStyle style, Season season) {
    if (season == Season.summer) return BuildingLook.of(style);
    return _looks[BuildingLook.slot(style, season)] ??= SeasonalLook._(
      BuildingLook.of(style, season),
      season,
    );
  }

  static final _looks = List<SeasonalLook?>.filled(BuildingLook.slots, null);

  final BuildingLook base;
  @override
  final Season season;

  @override
  final FacadeStyle facade;

  @override
  BuildingStyle get style => base.style;

  @override
  List<Color> get summerSky => base.summerSky;

  @override
  double get summerNight => base.summerNight;

  @override
  bool get summerStars => base.summerStars;

  @override
  List<double> get standHeights => base.standHeights;

  /// The wall's colour lerped toward the season's tint; a pillar colour
  /// of the look's own (steel, marble) is kept.
  static FacadeColors _wall(FacadeColors c, Season s) {
    final (tint, share) = switch (s) {
      Season.summer => (Palette.uiInk, 0.0),
      Season.autumn => (Palette.autumnTint, 0.12),
      Season.winter => (Palette.winterTint, 0.15),
      Season.rainyNight => (Palette.rainTint, 0.25),
    };
    final facade = Color.lerp(c.facade, tint, share)!;
    final derived = FacadeColors.of(c.facade);
    final ownPillar = c.pillar != derived.pillar ? c.pillar : null;
    return FacadeColors.of(facade, pillar: ownPillar);
  }

  static FacadeStyle _seasonFacade(BuildingLook base, Season s) {
    final f = base.facade;
    final glass = base is _OfficeTower || base is _SkyPalace;
    final box = f.flowerBox;
    return f.inSeason(
      colors: _wall(f.colors, s),
      sideDecor: switch (s) {
        Season.autumn => glass ? _caughtLeaf : _ivy,
        Season.winter => _icicles,
        _ => _sheen,
      },
      sideDecorEvery: switch (s) {
        Season.autumn => glass ? 4 : 3,
        _ => 2,
      },
      sideDecorOnPillars: s == Season.autumn && !glass,
      groundDetails: base.drawGroundDetails,
      flowerBox: box == null
          ? null
          : base.seasonFlowerBox ??
                switch (s) {
                  Season.autumn => (c, o) {
                    box(c, o);
                    _plants(c, o, _leafColours);
                  },
                  Season.winter => (c, o) {
                    box(c, o);
                    _plants(c, o, const [Palette.plantDark]);
                    _circle(c, o.dx - 6, o.dy - 2, 1.5, Palette.hotelRed);
                    _circle(c, o.dx + 8, o.dy - 1, 1.5, Palette.hotelRed);
                  },
                  _ => box,
                },
    );
  }

  static const _leafColours = [
    Palette.leafOrange,
    Palette.leafRust,
    Palette.leafGold,
  ];

  /// The season's plants over a flower box's, in the same circles.
  static void _plants(Canvas c, Offset o, List<Color> colours) {
    var i = 0;
    for (
      var x = -FacadeArt.boxWidth / 2 + 6;
      x < FacadeArt.boxWidth / 2;
      x += 12, i++
    ) {
      _circle(c, o.dx + x, o.dy, 6.5, colours[i % colours.length]);
    }
  }

  /// The leaf: an almond 7 × 4, centred on the origin.
  static final leaf = Path()
    ..moveTo(-3.5, 0)
    ..quadraticBezierTo(0, -4, 3.5, 0)
    ..quadraticBezierTo(0, 4, -3.5, 0)
    ..close();

  static void _leafAt(Canvas c, double x, double y, double turn, Color colour) {
    _p.color = colour;
    c
      ..save()
      ..translate(x, y)
      ..rotate(turn)
      ..drawPath(leaf, _p)
      ..restore();
  }

  /// Autumn: ivy up the pillar (the span's middle), six leaves on a stem
  /// inside its 18 width.
  static void _ivy(Canvas c, Rect span) {
    final x = span.center.dx;
    _fill(
      c,
      Rect.fromLTRB(x - 0.75, span.top + 20, x + 0.75, span.bottom),
      Palette.woodTrim,
    );
    for (var i = 0; i < 6; i++) {
      final y = span.bottom - 8 - i * 14;
      final side = i.isEven ? -1.0 : 1.0;
      _leafAt(
        c,
        x + side * 4,
        y,
        side * 0.6,
        i.isEven ? Palette.leafRust : Palette.leafOrange,
      );
    }
  }

  /// Autumn on glass walls: a leaf caught on the wall's edge.
  static void _caughtLeaf(Canvas c, Rect span) =>
      _leafAt(c, span.center.dx, span.top + 60, 0.5, Palette.leafOrange);

  /// Winter: three icicles under the cornice, centred in the span.
  static void _icicles(Canvas c, Rect span) {
    _p.color = Palette.ice.withAlpha(204);
    final x = span.center.dx;
    final top = span.top + 4;
    for (final (dx, length) in const [(-5.0, 6.0), (0.0, 12.0), (5.0, 8.0)]) {
      c.drawPath(
        Path()
          ..moveTo(x + dx - 1.5, top)
          ..lineTo(x + dx + 1.5, top)
          ..lineTo(x + dx, top + length)
          ..close(),
        _p,
      );
    }
  }

  /// Rainy night: two wet streaks and three drops under the cornice.
  static void _sheen(Canvas c, Rect span) {
    final x = span.center.dx;
    _fill(c, Rect.fromLTWH(x - 6, span.top + 20, 1.5, 40), Palette.rainSheen);
    _fill(c, Rect.fromLTWH(x + 4, span.top + 12, 1, 64), Palette.rainSheen);
    final drop = Palette.rainStreak.withAlpha(153);
    for (final dx in const [-6.0, 0.0, 6.0]) {
      _circle(c, x + dx, span.top + 6, 1.5, drop);
    }
  }

  @override
  void drawStreet(Canvas c) {
    base.drawStreet(c);
    switch (season) {
      case Season.autumn:
        for (final x in const [30.0, 150.0, 262.0, 368.0]) {
          _drift(c, x, 34);
        }
        for (final (x, y) in const [
          (60.0, 52.0),
          (210.0, 96.0),
          (330.0, 70.0),
        ]) {
          _leafAt(c, x, y, 0.4, Palette.leafRust);
        }
      case Season.winter:
        _snowBand(c, -20, kDesignWidth + 20, 0);
      case Season.rainyNight:
        for (final (i, (x, width)) in base.puddles.indexed) {
          _puddle(c, x, 22 + 4.0 * i, width);
        }
      case Season.summer:
        break;
    }
    base.drawStreetDetails(c);
  }

  @override
  void moveStreet(Canvas c, double t, {required bool still}) =>
      base.moveStreet(c, t, still: still);

  @override
  void drawFrieze(Canvas c, double height) => base.drawFrieze(c, height);

  @override
  void drawSkyline(Canvas c) => base.drawSkyline(c);

  @override
  void drawRooftopBehind(Canvas c) => base.drawRooftopBehind(c);

  @override
  void moveRooftopBehind(Canvas c, double t, {required bool still}) =>
      base.moveRooftopBehind(c, t, still: still);

  @override
  void drawRooftop(Canvas c) {
    base.drawRooftop(c);
    // On every column's standing surface, if it is flat.
    for (var l = 0; l < (base.flatRoof ? kLaneCount : 0); l++) {
      final x = laneX(l.toDouble());
      final y = -standHeight(l);
      switch (season) {
        case Season.autumn:
          _drift(c, x - 20, y);
          _leafAt(c, x + 22, y - 2, -0.5, Palette.leafGold);
        case Season.winter:
          _snowBand(c, x - 56, x + 56, y - 6);
        case Season.rainyNight:
          _puddle(c, x + 10, y - 3, 44);
        case Season.summer:
          break;
      }
    }
    base.drawRooftopDetails(c);
  }

  @override
  void moveRooftop(Canvas c, double t, {required bool still}) =>
      base.moveRooftop(c, t, still: still);

  /// Five leaves in a low heap, 24 wide, 6 tall, standing on [y].
  static void _drift(Canvas c, double x, double y) {
    for (var i = 0; i < 5; i++) {
      _leafAt(
        c,
        x - 10 + i * 5,
        y - 2 - (i == 2 ? 2 : 0),
        (i - 2) * 0.4,
        _leafColours[i % 3],
      );
    }
  }

  /// A band of snow about 6 tall from [y], its back edge a soft
  /// scallop, with its shade line under it.
  static void _snowBand(Canvas c, double from, double to, double y) {
    _fill(c, Rect.fromLTRB(from, y + 3, to, y + 6), Palette.snow);
    for (var x = from + 4; x < to; x += 8) {
      _circle(c, x, y + 3, 3, Palette.snow);
    }
    _fill(c, Rect.fromLTRB(from, y + 6, to, y + 8), Palette.snowShade);
  }

  /// A flat puddle [width] wide centred on ([x], [y]), with a sheen across
  /// its back third.
  static void _puddle(Canvas c, double x, double y, double width) {
    final r = Rect.fromCenter(center: Offset(x, y), width: width, height: 6);
    _p.color = Palette.puddle;
    c.drawOval(r, _p);
    _fill(
      c,
      Rect.fromLTWH(r.left + width * 0.25, r.top + 1, width * 0.5, 1),
      Palette.rainSheen,
    );
  }
}
