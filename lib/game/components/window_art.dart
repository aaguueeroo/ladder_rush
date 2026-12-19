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

  /// The pane at [centre]: dark with a reflection, or lit with [curtain]s
  /// on both sides, and the mullion cross.
  static void drawGlass(
    Canvas c,
    Offset centre, {
    required bool lit,
    Color? curtain,
  }) {
    final r = glass.shift(centre);
    _p.color = lit ? Palette.glassLit : Palette.glassDark;
    c.drawRect(r.inflate(_bleed), _p);
    if (lit && curtain != null) {
      _p.color = curtain;
      c.drawRect(Rect.fromLTWH(r.left, r.top, _curtain, r.height), _p);
      c.drawRect(
        Rect.fromLTWH(r.right - _curtain, r.top, _curtain, r.height),
        _p,
      );
    }
    if (!lit) {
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
    }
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

  /// The holds around the origin: the sill's shadow, the ink under-stroke
  /// (unless [outlined] by a hazard's own ink), then lintel, frame and sill.
  static void drawHolds(Canvas c, {bool outlined = false}) {
    _p.color = Palette.holdShadow;
    c.drawRect(_sillShadow, _p);
    if (!outlined) {
      _p.color = underStroke;
      c
        ..drawRect(lintel.inflate(1), _p)
        ..drawDRRect(
          RRect.fromRectXY(frame.inflate(1), 0, 0),
          RRect.fromRectXY(glass.deflate(1), 0, 0),
          _p,
        )
        ..drawRect(sill.inflate(1), _p);
    }
    _p.color = Palette.ledge;
    c
      ..drawRect(lintel, _p)
      ..drawRect(sill, _p);
    _p.color = Palette.windowFrame;
    c.drawDRRect(
      RRect.fromRectXY(frame, 0, 0),
      RRect.fromRectXY(glass, 0, 0),
      _p,
    );
  }

  /// A whole window around the origin, as a hazard that sits in it draws
  /// its own: lit, or opened onto a dark [room].
  static void drawWhole(Canvas c, {Color? room}) {
    if (room == null) {
      drawGlass(c, Offset.zero, lit: true);
    } else {
      _p.color = room;
      c.drawRect(glass.inflate(_bleed), _p);
    }
    drawHolds(c, outlined: true);
  }
}
