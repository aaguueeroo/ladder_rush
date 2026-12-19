import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../config.dart';
import '../ladder_rush_game.dart';
import '../palette.dart';

class HeightMarker {
  const HeightMarker(this.h, this.label, this.isMine);
  final double h;
  final String label;
  final bool isMine;
}

/// Lines painted across the building at your best height and at the
/// leaderboard heights, so you see the record coming and know when you
/// beat it.
class HeightMarkers extends Component with HasGameReference<LadderRushGame> {
  HeightMarkers() : super(priority: 4);

  final _markers = <(HeightMarker, TextPainter)>[];

  void setMarkers(List<HeightMarker> markers) {
    _markers
      ..clear()
      ..addAll(
        markers.map((m) {
          final text = '${m.label}  ${(m.h / kUnitsPerMeter).round()}m';
          final tp = TextPainter(
            text: TextSpan(
              text: text,
              style: TextStyle(
                color: m.isMine ? Palette.uiInk : Palette.uiCream,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          return (m, tp);
        }),
      );
  }

  @override
  void render(Canvas canvas) {
    for (final (m, tp) in _markers) {
      final y = game.screenY(m.h);
      if (y < -30 || y > game.viewHeight + 30) continue;
      final color = m.isMine ? Palette.uiGold : Palette.uiInk;
      final dash = Paint()
        ..color = color
        ..strokeWidth = 3;
      for (var x = 0.0; x < kDesignWidth; x += 22) {
        canvas.drawLine(Offset(x, y), Offset(x + 12, y), dash);
      }
      final r = Rect.fromLTWH(12, y - 26, tp.width + 16, 22);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(11)),
        Paint()..color = color,
      );
      tp.paint(canvas, Offset(r.left + 8, r.top + 3));
    }
  }
}
