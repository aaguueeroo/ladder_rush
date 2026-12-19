import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';
import 'obstacles.dart';
import 'sky.dart';

/// The endless facade: brick wall, floors, windows, and the three ladders.
/// Only the floors on screen are drawn, so it never ends and costs the same
/// at 10 m as at 10 km.
class Building extends Component with HasGameReference<LadderRushGame> {
  Building() : super(priority: 1);

  static const left = 14.0;
  static const right = kDesignWidth - 14.0;
  static const rungStep = 26.0;
  static const windowW = 68.0;
  static const windowH = 88.0;

  final _p = Paint();
  final _signs = <int, TextPainter>{};

  @override
  void render(Canvas canvas) {
    final top = game.topHeight + 40;
    final bottom = game.bottomHeight - 40;
    final night = Sky.nightness(game.distance / kUnitsPerMeter);

    // Wall.
    final wallTop = game.screenY(top);
    final wallBottom = game.screenY(math.max(bottom, 0));
    _p.color = Palette.facade;
    canvas.drawRect(Rect.fromLTRB(left, wallTop, right, wallBottom), _p);
    _p.color = Palette.facadeShade;
    canvas.drawRect(Rect.fromLTRB(left, wallTop, left + 8, wallBottom), _p);
    canvas.drawRect(Rect.fromLTRB(right - 8, wallTop, right, wallBottom), _p);

    final firstFloor = math.max(0, (bottom / kFloorHeight).floor());
    final lastFloor = (top / kFloorHeight).ceil();

    for (var f = firstFloor; f <= lastFloor; f++) {
      _drawFloor(canvas, f, night);
    }

    if (bottom < 0) _drawStreet(canvas);

    if (night > 0) {
      // Dusk: dim the wall, then re-light the lit windows on top.
      _p.color = Color.fromRGBO(10, 14, 50, 0.45 * night);
      canvas.drawRect(Rect.fromLTRB(left, wallTop, right, wallBottom), _p);
      for (var f = firstFloor; f <= lastFloor; f++) {
        for (var l = 0; l < kLaneCount; l++) {
          if (_isLit(f, l, night)) {
            _drawGlass(canvas, f, l, lit: true, glow: night);
          }
        }
      }
    }

    _drawLadders(canvas, math.max(bottom, 8), top);
  }

  // Deterministic per-window randomness, so a floor looks the same every
  // time it scrolls past.
  int _hash(int f, int l) => ((f * 73856093) ^ (l * 19349663)) & 0x7fffffff;

  bool _isLit(int f, int l, double night) =>
      _hash(f, l) % 100 < 25 + 45 * night;

  void _drawFloor(Canvas canvas, int f, double night) {
    final yTop = game.screenY((f + 1) * kFloorHeight);
    final yBottom = game.screenY(f * kFloorHeight);

    // Brick courses.
    _p.color = Palette.brickLine;
    for (var y = yTop + 15; y < yBottom; y += 15) {
      canvas.drawRect(Rect.fromLTRB(left + 8, y, right - 8, y + 1.2), _p);
    }

    // Pillars between ladders with a drainpipe.
    for (final x in [laneX(0.5), laneX(1.5)]) {
      _p.color = Palette.pillar;
      canvas.drawRect(Rect.fromLTRB(x - 9, yTop, x + 9, yBottom), _p);
      _p.color = const Color(0xFF8D8D8D);
      canvas.drawRect(Rect.fromLTRB(x - 2.5, yTop, x + 2.5, yBottom), _p);
    }

    if (f == 0) {
      _drawShopFront(canvas, yTop, yBottom);
    } else {
      for (var l = 0; l < kLaneCount; l++) {
        _drawWindow(canvas, f, l, night);
      }
    }

    // Ledge at the bottom of the floor.
    _p.color = Palette.ledge;
    canvas.drawRect(Rect.fromLTRB(left, yBottom - 9, right, yBottom), _p);
    _p.color = Palette.ledgeShadow;
    canvas.drawRect(Rect.fromLTRB(left, yBottom, right, yBottom + 5), _p);

    if (f > 0 && f % 10 == 0) _drawFloorSign(canvas, f, yBottom);
  }

  void _drawWindow(Canvas canvas, int f, int l, double night) {
    final cx = laneX(l.toDouble());
    final cy = game.screenY(f * kFloorHeight + kFloorHeight / 2);
    final r = Rect.fromCenter(
      center: Offset(cx, cy),
      width: windowW,
      height: windowH,
    );
    _p.color = Palette.windowFrame;
    canvas.drawRect(r.inflate(4), _p);
    _drawGlass(canvas, f, l, lit: _isLit(f, l, night) && night == 0, glow: 0);
    // Sill.
    _p.color = Palette.ledge;
    canvas.drawRect(
      Rect.fromLTRB(r.left - 7, r.bottom + 2, r.right + 7, r.bottom + 9),
      _p,
    );
    // Flower box on some windows.
    if (_hash(f, l) % 7 == 0) {
      _p.color = Palette.pot;
      canvas.drawRect(
        Rect.fromLTRB(r.left + 4, r.bottom - 8, r.right - 4, r.bottom + 2),
        _p,
      );
      _p.color = Palette.plant;
      for (var x = r.left + 10; x < r.right - 6; x += 12) {
        canvas.drawCircle(Offset(x, r.bottom - 10), 6, _p);
      }
    }
  }

  void _drawGlass(
    Canvas canvas,
    int f,
    int l, {
    required bool lit,
    required double glow,
  }) {
    final cx = laneX(l.toDouble());
    final cy = game.screenY(f * kFloorHeight + kFloorHeight / 2);
    final r = Rect.fromCenter(
      center: Offset(cx, cy),
      width: windowW,
      height: windowH,
    );
    if (glow > 0) {
      _p.color = Palette.glassLit.withValues(alpha: 0.18 * glow);
      canvas.drawRect(r.inflate(10), _p);
    }
    _p.color = lit ? Palette.glassLit : Palette.glassDark;
    canvas.drawRect(r, _p);
    final h = _hash(f, l);
    if (lit && h % 3 != 0) {
      // Curtains.
      const curtains = [Palette.curtainA, Palette.curtainB, Palette.curtainC];
      _p.color = curtains[h % 3];
      canvas.drawRect(Rect.fromLTWH(r.left, r.top, 14, r.height), _p);
      canvas.drawRect(Rect.fromLTWH(r.right - 14, r.top, 14, r.height), _p);
    }
    if (!lit) {
      _p.color = Palette.glassReflect;
      final path = Path()
        ..moveTo(r.left, r.top + 30)
        ..lineTo(r.left + 30, r.top)
        ..lineTo(r.left + 44, r.top)
        ..lineTo(r.left, r.top + 44)
        ..close();
      canvas.drawPath(path, _p);
    }
    // Mullions.
    _p.color = Palette.windowFrame;
    canvas.drawRect(
      Rect.fromCenter(center: r.center, width: 3, height: r.height),
      _p,
    );
    canvas.drawRect(
      Rect.fromCenter(center: r.center, width: r.width, height: 3),
      _p,
    );
  }

  void _drawShopFront(Canvas canvas, double yTop, double yBottom) {
    // Awning.
    const stripes = 12;
    const w = (right - left) / stripes;
    for (var i = 0; i < stripes; i++) {
      _p.color = i.isEven ? Palette.awningA : Palette.awningB;
      final x = left + i * w;
      final path = Path()
        ..moveTo(x, yTop + 18)
        ..lineTo(x + w, yTop + 18)
        ..lineTo(x + w, yTop + 44)
        ..arcToPoint(Offset(x, yTop + 44), radius: Radius.circular(w / 2))
        ..close();
      canvas.drawPath(path, _p);
    }
    // Door and shop windows.
    _p.color = Palette.door;
    canvas.drawRect(
      Rect.fromLTRB(laneX(1) - 26, yTop + 60, laneX(1) + 26, yBottom),
      _p,
    );
    _p.color = Palette.coin;
    canvas.drawCircle(Offset(laneX(1) + 16, yTop + 110), 3, _p);
    for (final l in [0, 2]) {
      final r = Rect.fromLTRB(
        laneX(l.toDouble()) - 40,
        yTop + 62,
        laneX(l.toDouble()) + 40,
        yBottom - 16,
      );
      _p.color = Palette.windowFrame;
      canvas.drawRect(r.inflate(4), _p);
      _p.color = Palette.glassLit;
      canvas.drawRect(r, _p);
    }
  }

  void _drawStreet(Canvas canvas) {
    final y0 = game.screenY(0);
    _p.color = Palette.sidewalk;
    canvas.drawRect(Rect.fromLTRB(-20, y0, kDesignWidth + 20, y0 + 36), _p);
    _p.color = Palette.road;
    canvas.drawRect(
      Rect.fromLTRB(-20, y0 + 36, kDesignWidth + 20, y0 + 2000),
      _p,
    );
    _p.color = Palette.warning;
    for (var x = 0.0; x < kDesignWidth; x += 60) {
      canvas.drawRect(Rect.fromLTWH(x + 10, y0 + 80, 34, 6), _p);
    }
  }

  void _drawFloorSign(Canvas canvas, int f, double yBottom) {
    final tp = _signs.putIfAbsent(f, () {
      final t = TextPainter(
        text: TextSpan(
          text: '${(f * kFloorHeight / kUnitsPerMeter).round()}m',
          style: const TextStyle(
            color: Palette.signText,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      return t;
    });
    if (_signs.length > 40) _signs.remove(_signs.keys.first);
    final cx = laneX(0.5);
    final r = Rect.fromCenter(
      center: Offset(cx, yBottom - 26),
      width: tp.width + 12,
      height: 20,
    );
    _p.color = Palette.uiInk;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), _p);
    tp.paint(canvas, Offset(cx - tp.width / 2, r.top + 2));
  }

  void _drawLadders(Canvas canvas, double fromH, double toH) {
    final gaps = game.world.children.whereType<Gap>().toList();
    final railPaint = Paint()
      ..color = Palette.rail
      ..strokeWidth = 5;
    final shadow = Paint()
      ..color = Palette.railShadow
      ..strokeWidth = 5;
    final rungPaint = Paint()
      ..color = Palette.rung
      ..strokeWidth = 4;

    for (var l = 0; l < kLaneCount; l++) {
      final cx = laneX(l.toDouble());
      const half = kLadderWidth / 2;
      // Split the visible span around any gaps in this ladder.
      final segments = <(double, double)>[(fromH, toH)];
      for (final g in gaps.where((g) => g.lane == l)) {
        final g0 = g.h - Gap.length / 2;
        final g1 = g.h + Gap.length / 2;
        for (var i = segments.length - 1; i >= 0; i--) {
          final (a, b) = segments[i];
          if (g1 <= a || g0 >= b) continue;
          segments.removeAt(i);
          if (g0 > a) segments.add((a, g0));
          if (g1 < b) segments.add((g1, b));
        }
      }
      for (final (a, b) in segments) {
        final ya = game.screenY(a);
        final yb = game.screenY(b);
        for (final x in [cx - half, cx + half]) {
          canvas.drawLine(Offset(x + 3, ya), Offset(x + 3, yb), shadow);
          canvas.drawLine(Offset(x, ya), Offset(x, yb), railPaint);
        }
        final first = (a / rungStep).ceil();
        final last = (b / rungStep).floor();
        for (var n = first; n <= last; n++) {
          final y = game.screenY(n * rungStep);
          canvas.drawLine(
            Offset(cx - half, y + 3),
            Offset(cx + half, y + 3),
            shadow,
          );
          canvas.drawLine(
            Offset(cx - half, y),
            Offset(cx + half, y),
            rungPaint,
          );
        }
        // Wall brackets every floor.
        _p.color = const Color(0xFF6D6D6D);
        final b0 = (a / kFloorHeight).ceil();
        final b1 = (b / kFloorHeight).floor();
        for (var n = b0; n <= b1; n++) {
          final y = game.screenY(n * kFloorHeight + 20);
          canvas.drawRect(Rect.fromLTWH(cx - half - 6, y - 3, 12, 6), _p);
          canvas.drawRect(Rect.fromLTWH(cx + half - 6, y - 3, 12, 6), _p);
        }
      }
    }
  }
}
