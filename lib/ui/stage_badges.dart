import 'package:flutter/material.dart';

import '../game/buildings.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import 'season_copy.dart';
import 'trophy_copy.dart';
import 'weekly_ui.dart';
import 'widgets.dart';

/// A stage badge (achievements spec, Stage badges): a shield in the
/// stage's season colour with its number, and the season's icon in a
/// cream circle on its point. [locked]: the next one, not earned yet.
/// The same drawing at 56 (TROPHIES) and 88 (the stage reward card).
class StageBadgeShield extends StatelessWidget {
  const StageBadgeShield({
    super.key,
    required this.stage,
    this.width = 56,
    this.locked = false,
  });

  final int stage;
  final double width;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final look = seasonLook(Season.of(stage));
    final k = width / 56;
    final height = 64 * k;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height + 11 * k,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            CustomPaint(
              size: Size(width, height),
              painter: _ShieldPainter(
                fill: locked ? Palette.creamDeep : look.badge,
                highlight: !locked,
                border: 3,
              ),
            ),
            SizedBox(
              width: width,
              height: height * 0.8,
              child: Center(
                child: locked
                    ? Text(
                        '$stage',
                        style: TextStyle(
                          fontSize: 26 * k,
                          fontWeight: FontWeight.w900,
                          color: Palette.uiInk.withValues(alpha: 0.3),
                        ),
                      )
                    : OutlinedText(
                        '$stage',
                        size: 26 * k,
                        stroke: 4,
                        color: Colors.white,
                      ),
              ),
            ),
            Positioned(
              top: height - 11 * k,
              child: Container(
                width: 22 * k,
                height: 22 * k,
                decoration: BoxDecoration(
                  color: Palette.uiCream,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.uiInk, width: 2),
                ),
                child: Icon(look.icon, size: 14 * k, color: Palette.uiInk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  _ShieldPainter({
    required this.fill,
    required this.highlight,
    required this.border,
  });

  final Color fill;
  final bool highlight;
  final double border;

  static final _p = Paint();
  static final _ink = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  static final _shine = Colors.white.withValues(alpha: 0.35);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 8 / 56;
    // Flat top with rounded corners, sides curving to a point.
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h * 0.45)
      ..quadraticBezierTo(w, h * 0.8, w / 2, h)
      ..quadraticBezierTo(0, h * 0.8, 0, h * 0.45)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
    _p.color = fill;
    canvas.drawPath(path, _p);
    if (highlight) {
      _p.color = _shine;
      canvas.drawCircle(Offset(w * 0.3, h * 0.22), w * 0.12, _p);
    }
    _ink.strokeWidth = border;
    canvas.drawPath(path, _ink);
  }

  @override
  bool shouldRepaint(_ShieldPainter old) =>
      old.fill != fill || old.highlight != highlight;
}

/// The STAGE BADGES group, after WEEKLY BADGES, shown from the first
/// stage badge: the next one first (locked, with its stage's progress),
/// then the earned ones, newest first.
class StageBadgesGroup extends StatelessWidget {
  const StageBadgesGroup({
    super.key,
    required this.progress,
    required this.header,
  });

  final Progress progress;
  final Widget Function(int count) header;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final earned = p.stageBadges.entries.toList()
      ..sort((a, b) => b.key - a.key);
    final total = p.stageDef.length;
    final ink60 = Palette.uiInk.withValues(alpha: 0.6);
    final name = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w900,
      color: Palette.uiInk,
    );
    final next = badgeCardShell(
      label:
          'Stage ${p.stage} badge. Clear Stage ${p.stage}. Locked, '
          '${p.buildingsCleared} of $total buildings cleared.',
      children: [
        StageBadgeShield(stage: p.stage, locked: true),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Stage ${p.stage}', maxLines: 1, style: name),
        ),
        Text(
          'Clear Stage ${p.stage}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: ink60,
          ),
        ),
        const SizedBox(height: 4),
        ProgressBar(
          value: p.buildingsCleared / total,
          compact: true,
          count: '${p.buildingsCleared}/$total',
        ),
      ],
    );
    final cards = [
      next,
      for (final e in earned)
        badgeCardShell(
          label:
              'Stage ${e.key} badge. Clear Stage ${e.key}. Unlocked '
              '${trophyDate(e.value).spoken}.',
          children: [
            StageBadgeShield(stage: e.key),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Stage ${e.key}', maxLines: 1, style: name),
            ),
            Text(
              trophyDate(e.value).text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: ink60,
              ),
            ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header(earned.length),
        const SizedBox(height: 8),
        for (var i = 0; i < cards.length; i += 3) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + 3; j++) ...[
                  if (j > i) const SizedBox(width: 12),
                  Expanded(
                    child: j < cards.length ? cards[j] : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
