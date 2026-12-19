import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/components/climber_art.dart';
import '../game/config.dart';
import '../game/palette.dart';
import '../game/shop.dart';
import 'design.dart';

// The game's own climber art in Flutter: shop cards, the shop's preview,
// and the Supporter Pack's dialog and celebration.

/// The climber's top half at 1.2× in a circle of [size] (72 in the shop).
class ClimberThumb extends StatelessWidget {
  const ClimberThumb({
    super.key,
    required this.look,
    this.silhouette = false,
    this.size = 72,
    this.background = Palette.creamDeep,
    this.border = false,
  });

  final ClimberLook look;

  /// Locked and out of reach: the climber shows as an ink shape only.
  final bool silhouette;
  final double size;
  final Color background;

  /// A 2 px ink border (the Supporter card).
  final bool border;

  @override
  Widget build(BuildContext context) {
    Widget climber = CustomPaint(
      painter: ClimberPainter(look, scale: 1.2 * size / 72, dy: 0.25),
    );
    if (silhouette) {
      climber = ColorFiltered(
        colorFilter: ColorFilter.mode(
          Palette.uiInk.withValues(alpha: 0.35),
          BlendMode.srcIn,
        ),
        child: climber,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: border ? Border.all(color: Palette.uiInk, width: 2) : null,
      ),
      child: ClipOval(child: climber),
    );
  }
}

/// Paints one climber with the game's own art, centred, at [scale];
/// [dy] moves it down by that fraction of the box height.
class ClimberPainter extends CustomPainter {
  ClimberPainter(this.look, {required this.scale, this.dy = 0, this.motion})
    : super(repaint: motion);

  final ClimberLook look;
  final double scale;
  final double dy;

  /// Drives the idle sway and the jump: x is the climbing phase, y the
  /// jump (0 to 1).
  final ValueListenable<Offset>? motion;

  static final _art = ClimberArt();

  @override
  void paint(Canvas canvas, Size size) {
    final m = motion?.value ?? Offset.zero;
    final jumpK = math.sin(math.pi * m.dy.clamp(0, 1));
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2 + size.height * dy)
      ..scale(scale * kClimberDrawScale)
      ..translate(0, -18 * jumpK)
      ..scale(1 - 0.08 * jumpK, 1 + 0.1 * jumpK);
    _art.draw(canvas, look, phase: m.dx);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ClimberPainter old) =>
      old.look != look || old.scale != scale;
}

/// What a preview box must hold, in art units: the climber is drawn about
/// its centre and reaches 41.5 up (raised hand) and 38 down (boots), so
/// 2 × 46 keeps the resting climber whole with a little air. A jump may
/// still lift the hand past the top for a moment.
const _climberHeight = 92.0;

/// A short ladder with the climber idling on it: the shop's brick wall
/// (by default) or the Supporter Pack's `creamDeep` well.
class ClimberPreview extends StatefulWidget {
  const ClimberPreview({
    super.key,
    required this.look,
    required this.jumps,
    this.scale = 2.2,
    this.rungs = 4,
    this.background = Palette.facade,
    this.radius = 24,
    this.border = true,
    this.sparkles = false,
  });

  final ClimberLook look;

  /// Each change is one jump.
  final ValueListenable<int> jumps;

  /// The largest scale; smaller when the box is too short for the climber
  /// (raised hand to boots, with room for the jump).
  final double scale;
  final int rungs;
  final Color background;
  final double radius;
  final bool border;

  /// Four `coinShine` sparkles twinkle around the climber (still with
  /// reduce motion): the Gold Climber.
  final bool sparkles;

  @override
  State<ClimberPreview> createState() => _ClimberPreviewState();
}

class _ClimberPreviewState extends State<ClimberPreview>
    with TickerProviderStateMixin {
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  late final _jump = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (kJumpTime * 1000).round()),
  );
  final _motion = ValueNotifier(Offset.zero);

  @override
  void initState() {
    super.initState();
    void sync() => _motion.value = Offset(
      0.15 * math.sin(_idle.value * 2 * math.pi),
      _jump.value,
    );
    _idle.addListener(sync);
    _jump.addListener(sync);
    widget.jumps.addListener(_onJump);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotionOf(context)) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  /// The run's squash and stretch, once.
  void _onJump() {
    if (!reduceMotionOf(context)) _jump.forward(from: 0);
  }

  @override
  void dispose() {
    widget.jumps.removeListener(_onJump);
    _idle.dispose();
    _jump.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inner = widget.border ? widget.radius - 3 : widget.radius;
    return ExcludeSemantics(
      child: Container(
        decoration: BoxDecoration(
          color: widget.background,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.border
              ? Border.all(color: Palette.uiInk, width: 3)
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(inner),
          child: LayoutBuilder(
            builder: (context, box) {
              final scale = math.min(
                widget.scale,
                box.maxHeight / (_climberHeight * kClimberDrawScale),
              );
              return CustomPaint(
                painter: _LadderPainter(scale, widget.rungs),
                foregroundPainter: ClimberPainter(
                  widget.look,
                  scale: scale,
                  motion: _motion,
                ),
                child: widget.sparkles
                    ? CustomPaint(
                        painter: _SparklePainter(_idle, scale),
                        child: const SizedBox.expand(),
                      )
                    : const SizedBox.expand(),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Two rails and [rungs] rungs down the middle.
class _LadderPainter extends CustomPainter {
  _LadderPainter(this.scale, this.rungs);

  final double scale;
  final int rungs;

  static final _rail = Paint()
    ..color = Palette.rail
    ..strokeWidth = 6;
  static final _rung = Paint()
    ..color = Palette.rung
    ..strokeWidth = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final half = kLadderWidth * scale / 2;
    for (final x in [cx - half, cx + half]) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _rail);
    }
    for (var i = 1; i <= rungs; i++) {
      final y = size.height * i / (rungs + 1);
      canvas.drawLine(Offset(cx - half, y), Offset(cx + half, y), _rung);
    }
  }

  @override
  bool shouldRepaint(_LadderPainter old) =>
      old.scale != scale || old.rungs != rungs;
}

/// Four four-pointed `coinShine` sparkles around the climber, each
/// twinkling in turn with [t].
class _SparklePainter extends CustomPainter {
  _SparklePainter(this.t, this.scale) : super(repaint: t);

  final Animation<double> t;
  final double scale;
  final _paint = Paint();

  static const _spots = [(-1.0, -0.8), (1.0, -0.4), (-0.9, 0.5), (0.8, 0.9)];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final reach = 30 * scale;
    for (final (i, (x, y)) in _spots.indexed) {
      final k = t.isAnimating
          ? 0.4 + 0.6 * math.max(0, math.sin((t.value + i / 4) * 2 * math.pi))
          : 1.0;
      final p = c + Offset(x * reach, y * reach * 0.6);
      final r = 3 * scale * (0.6 + 0.4 * k);
      _paint.color = Palette.coinShine.withValues(alpha: k);
      canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy - r)
          ..quadraticBezierTo(p.dx, p.dy, p.dx + r, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r)
          ..quadraticBezierTo(p.dx, p.dy, p.dx - r, p.dy)
          ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => false;
}
