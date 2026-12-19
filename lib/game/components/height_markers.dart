import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../config.dart';
import '../parkour_rush_game.dart';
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
class HeightMarkers extends Component with HasGameReference<ParkourRushGame> {
  HeightMarkers() : super(priority: 4);

  final _markers = <_Marker>[];

  /// The lines currently on the building.
  Iterable<HeightMarker> get current => _markers.map((m) => m.source);

  /// The dashed line across the screen at y = 0.
  static final _dashes = () {
    final path = Path();
    for (var x = 0.0; x < kDesignWidth; x += 22) {
      path.addRect(Rect.fromLTRB(x, -1.5, x + 12, 1.5));
    }
    return path;
  }();

  static final _mine = Paint()..color = Palette.uiGold;
  static final _others = Paint()..color = Palette.uiInk;

  void setMarkers(List<HeightMarker> markers) {
    for (final m in _markers) {
      m.dispose();
    }
    _markers
      ..clear()
      ..addAll(markers.map(_Marker.new));
  }

  @override
  void onRemove() {
    setMarkers(const []);
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < _markers.length; i++) {
      final m = _markers[i];
      final y = game.screenY(m.h);
      if (y < -30 || y > game.viewHeight + 30) continue;
      final paint = m.isMine ? _mine : _others;
      canvas
        ..save()
        ..translate(0, y)
        ..drawPath(_dashes, paint)
        ..drawRRect(m.pill, paint);
      m.text.paint(canvas, m.textOffset);
      canvas.restore();
    }
  }
}

/// A marker with its label laid out once, positioned around y = 0.
class _Marker {
  _Marker(HeightMarker m)
    : source = m,
      h = m.h,
      isMine = m.isMine,
      text = TextPainter(
        text: TextSpan(
          text: '${m.label}  ${(m.h / kUnitsPerMeter).round()}m',
          style: TextStyle(
            color: m.isMine ? Palette.uiInk : Palette.uiCream,
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout() {
    final r = Rect.fromLTWH(12, -26, text.width + 16, 22);
    pill = RRect.fromRectAndRadius(r, const Radius.circular(11));
    textOffset = Offset(r.left + 8, r.top + 3);
  }

  final HeightMarker source;
  final double h;
  final bool isMine;
  final TextPainter text;
  late final RRect pill;
  late final Offset textOffset;

  void dispose() => text.dispose();
}
