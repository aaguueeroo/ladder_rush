import 'dart:ui';

import '../config.dart';
import '../palette.dart';

/// The climbing window: one per column on every floor, centred on the
/// column at the floor's middle. Its lintel, frame and sill are the holds
/// the climber grabs. Every measure is in design units around the window's
/// centre, shared by the facade, the hazards that sit in a window and the
/// shop's preview, so they all line up.
abstract final class WindowArt {
  /// The frame is exactly a column wide, as the ladders were.
  static const frameWidth = kColumnWidth;
  static const frameHeight = 100.0;
  static const _bar = 6.0;
  static const _holdWidth = 68.0;
  static const _holdHeight = 7.0;

  static const frame = Rect.fromLTRB(
    -frameWidth / 2,
    -frameHeight / 2,
    frameWidth / 2,
    frameHeight / 2,
  );

  /// The pane inside the frame: 52 × 88.
  static final glass = frame.deflate(_bar);
  static const lintel = Rect.fromLTRB(
    -_holdWidth / 2,
    -frameHeight / 2 - _holdHeight,
    _holdWidth / 2,
    -frameHeight / 2,
  );
  static const sill = Rect.fromLTRB(
    -_holdWidth / 2,
    frameHeight / 2,
    _holdWidth / 2,
    frameHeight / 2 + _holdHeight,
  );
  static const _sillShadow = Rect.fromLTRB(
    -_holdWidth / 2 + 1,
    frameHeight / 2 + _holdHeight,
    _holdWidth / 2 + 1,
    frameHeight / 2 + _holdHeight + 4,
  );

  /// From the window's centre to the top of the lintel and the bottom of
  /// the sill: the whole window, the part a bare wall leaves out.
  static const halfHeight = frameHeight / 2 + _holdHeight;

  /// How far the holds reach above and below the centre, with the
  /// under-stroke and the sill's shadow.
  static const reachUp = halfHeight + 1;
  static const reachDown = halfHeight + 4;

  /// How far the holds reach left and right of the centre, likewise.
  static const reachSide = _holdWidth / 2 + 1;

  /// The window's outline, for a hazard that sits in it.
  static final silhouette = Path()
    ..addRect(lintel)
    ..addRect(frame)
    ..addRect(sill);

  /// Curtains of a lit window are this wide.
  static const _curtain = 11.0;

  /// The glass is drawn this much bigger than the frame's opening, so a
  /// sub-pixel offset between the glass and the holds never shows a
  /// sliver of wall.
  static const _bleed = 1.0;

  /// Ink at 50%, 1 larger than each hold on every side, so the route reads
  /// over lit windows and on every facade.
  static final underStroke = Palette.uiInk.withAlpha(128);

  static final _p = Paint();

  // Every shape around the origin, built once: hazards draw a window
  // every frame, so nothing is allocated while playing.
  static final _glassBled = glass.inflate(_bleed);
  static final _curtainLeft = Rect.fromLTWH(
    glass.left,
    glass.top,
    _curtain,
    glass.height,
  );
  static final _curtainRight = Rect.fromLTWH(
    glass.right - _curtain,
    glass.top,
    _curtain,
    glass.height,
  );
  static final _reflection = Path()
    ..moveTo(glass.left, glass.top + 24)
    ..lineTo(glass.left + 24, glass.top)
    ..lineTo(glass.left + 36, glass.top)
    ..lineTo(glass.left, glass.top + 36)
    ..close();
  static final _mullionV = Rect.fromCenter(
    center: Offset.zero,
    width: 3,
    height: glass.height,
  );
  static final _mullionH = Rect.fromCenter(
    center: Offset.zero,
    width: glass.width,
    height: 3,
  );
  static final _lintelStroke = lintel.inflate(1);
  static final _sillStroke = sill.inflate(1);
  static final _frameStrokeOuter = RRect.fromRectXY(frame.inflate(1), 0, 0);
  static final _frameStrokeInner = RRect.fromRectXY(glass.deflate(1), 0, 0);
  static final _frameOuter = RRect.fromRectXY(frame, 0, 0);
  static final _frameInner = RRect.fromRectXY(glass, 0, 0);

  /// The accent ring: 2 wide over the glass's outer edge (48 × 84 inside).
  static final _accentInner = RRect.fromRectXY(glass.deflate(2), 0, 0);

  /// The pane at [centre]: [dark] with a reflection, or [lit] with
  /// [curtain]s on both sides, and the mullion cross. A building may tint
  /// its glass; a hazard's window keeps today's.
  static void drawGlass(
    Canvas c,
    Offset centre, {
    required bool lit,
    Color? curtain,
    Color dark = Palette.glassDark,
    Color litColor = Palette.glassLit,
  }) {
    c
      ..save()
      ..translate(centre.dx, centre.dy);
    _p.color = lit ? litColor : dark;
    c.drawRect(_glassBled, _p);
    if (lit && curtain != null) {
      _p.color = curtain;
      c
        ..drawRect(_curtainLeft, _p)
        ..drawRect(_curtainRight, _p);
    }
    if (!lit) {
      _p.color = Palette.glassReflect;
      c.drawPath(_reflection, _p);
    }
    _p.color = Palette.windowFrame;
    c
      ..drawRect(_mullionV, _p)
      ..drawRect(_mullionH, _p)
      ..restore();
  }

  /// The holds around the origin: the sill's shadow, the ink under-stroke
  /// (unless [outlined] by a hazard's own ink), a building's [accent] ring
  /// just inside the frame, then lintel, frame and sill.
  static void drawHolds(Canvas c, {bool outlined = false, Color? accent}) {
    _p.color = Palette.holdShadow;
    c.drawRect(_sillShadow, _p);
    if (!outlined) {
      _p.color = underStroke;
      c
        ..drawRect(_lintelStroke, _p)
        ..drawDRRect(_frameStrokeOuter, _frameStrokeInner, _p)
        ..drawRect(_sillStroke, _p);
    }
    if (accent != null) {
      _p.color = accent;
      c.drawDRRect(_frameInner, _accentInner, _p);
    }
    _p.color = Palette.ledge;
    c
      ..drawRect(lintel, _p)
      ..drawRect(sill, _p);
    _p.color = Palette.windowFrame;
    c.drawDRRect(_frameOuter, _frameInner, _p);
  }

  /// A whole window around the origin, as a hazard that sits in it draws
  /// its own: lit, or opened onto a dark [room].
  static void drawWhole(Canvas c, {Color? room}) {
    if (room == null) {
      drawGlass(c, Offset.zero, lit: true);
    } else {
      _p.color = room;
      c.drawRect(_glassBled, _p);
    }
    drawHolds(c, outlined: true);
  }
}
