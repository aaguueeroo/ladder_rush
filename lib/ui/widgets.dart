import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../game/components/pickups.dart';
import '../game/palette.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';

// The shared design system of the menu spec. Screens are built from these
// pieces only; they don't invent colours, sizes or motion.

// ------------------------------------------------------------ pressables

/// A chunky surface that sinks by [depth] while pressed. The space for the
/// depth is always reserved, so pressing never moves anything around it.
class _Chunky extends StatefulWidget {
  const _Chunky({
    required this.color,
    required this.depth,
    required this.onTap,
    required this.child,
    this.enabled = true,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  final Color color;
  final double depth;
  final VoidCallback? onTap;
  final bool enabled;
  final EdgeInsets padding;
  final double? width;
  final double? height;
  final Widget child;

  @override
  State<_Chunky> createState() => _ChunkyState();
}

class _ChunkyState extends State<_Chunky> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.enabled && widget.onTap != null;
    final depth = live ? widget.depth : 0.0;
    final down = live && _down;
    final shade = Color.lerp(widget.color, Colors.black, 0.3)!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: live ? (_) => _set(true) : null,
      onTapCancel: live ? () => _set(false) : null,
      onTapUp: live
          ? (_) {
              _set(false);
              widget.onTap!();
            }
          : null,
      child: Padding(
        padding: EdgeInsets.only(bottom: widget.depth),
        child: AnimatedContainer(
          duration: Motion.press,
          width: widget.width,
          height: widget.height,
          transform: Matrix4.translationValues(0, down ? depth : 0, 0),
          padding: widget.padding,
          decoration: BoxDecoration(
            color: live ? widget.color : Palette.creamDeep,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Palette.uiInk, width: 3),
            boxShadow: down || depth == 0
                ? const []
                : [BoxShadow(color: shade, offset: Offset(0, depth))],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// A whole card that presses like a [ChunkyButton] (the Supporter Pack
/// card): radius 18, 3 px ink border, sinks by [depth].
class ChunkySurface extends StatelessWidget {
  const ChunkySurface({
    super.key,
    required this.color,
    required this.onTap,
    required this.child,
    this.depth = 5,
    this.padding = const EdgeInsets.all(16),
  });

  final Color color;
  final VoidCallback onTap;
  final Widget child;
  final double depth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => _Chunky(
    color: color,
    depth: depth,
    onTap: onTap,
    padding: padding,
    child: child,
  );
}

/// A button label: white labels get a 3 px ink stroke, because plain white
/// on the accent is too faint.
class ButtonLabel extends StatelessWidget {
  const ButtonLabel(this.text, {super.key, required this.size, this.color});

  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Palette.uiInk;
    if (c == Colors.white) {
      return OutlinedText(text, size: size, stroke: 6);
    }
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        color: c,
        fontSize: size,
        fontWeight: FontWeight.w900,
        letterSpacing: 1,
        height: 1,
      ),
    );
  }
}

/// Chunky "toy" button with a pressed-down state.
///
/// Disabled ([enabled] false): `creamDeep`, an ink label at 45%, no depth
/// and no press; the screen reader still reads it, marked as dimmed.
///
/// With [onPressedAsync] it owns its busy state: while the future runs it
/// shows three pulsing dots instead of its content, says [busyLabel] and
/// ignores taps; it recovers when the future ends, even with an error.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    this.onPressed,
    this.onPressedAsync,
    this.icon,
    this.coins,
    this.trailing,
    this.color = Palette.uiAccent,
    this.textColor = Colors.white,
    this.big = false,
    this.compact = false,
    this.enabled = true,
    this.semanticLabel,
    this.busyLabel,
  });

  final String label;
  final IconData? icon;

  /// A price after the label, with the coin icon: "BUY (coin) 1,000".
  final int? coins;

  /// Something after the label, such as a price skeleton.
  final Widget? trailing;
  final VoidCallback? onPressed;
  final Future<void> Function()? onPressedAsync;
  final Color color;
  final Color textColor;
  final bool big;

  /// 44 tall, for a row (the game-over ×2).
  final bool compact;
  final bool enabled;

  /// What the screen reader says, when it differs from [label].
  final String? semanticLabel;

  /// What the screen reader says while [onPressedAsync] runs.
  final String? busyLabel;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressedAsync!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final size = w.big ? 26.0 : 20.0;
    final ink = w.enabled ? w.textColor : Palette.uiInk.withValues(alpha: 0.45);
    final tap = _busy
        ? () {}
        : w.onPressedAsync != null
        ? _run
        : w.onPressed;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (w.icon != null) ...[
          Icon(w.icon, color: ink, size: w.big ? 30 : 22),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (w.label.isNotEmpty)
                  ButtonLabel(w.label, size: size, color: ink),
                if (w.coins != null) ...[
                  if (w.label.isNotEmpty) const SizedBox(width: 8),
                  Opacity(
                    opacity: w.enabled ? 1 : 0.45,
                    child: CoinIcon(size: w.big ? 24 : 18),
                  ),
                  const SizedBox(width: 6),
                  ButtonLabel(formatCount(w.coins!), size: size, color: ink),
                ],
                if (w.trailing != null) ...[
                  const SizedBox(width: 8),
                  w.trailing!,
                ],
              ],
            ),
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      button: true,
      enabled: w.enabled,
      label: _busy
          ? (w.busyLabel ?? w.semanticLabel ?? w.label)
          : (w.semanticLabel ?? w.label),
      excludeSemantics: true,
      child: _Chunky(
        color: w.color,
        depth: w.big ? 7 : (w.compact ? 4 : 5),
        enabled: w.enabled,
        onTap: tap,
        padding: EdgeInsets.symmetric(
          horizontal: w.big ? 32 : (w.compact ? 14 : 20),
          vertical: w.big ? 16 : (w.compact ? 8 : 11),
        ),
        // The content keeps its size under the dots, so nothing moves.
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedOpacity(
              opacity: _busy ? 0 : 1,
              duration: Motion.small,
              child: content,
            ),
            if (_busy) BusyDots(color: ink),
          ],
        ),
      ),
    );
  }
}

/// Three dots pulsing in turn (8 pt, 4 apart, a 600 ms loop): something is
/// on its way. Still with reduce motion.
class BusyDots extends StatefulWidget {
  const BusyDots({super.key, this.color = Palette.uiInk});

  final Color color;

  @override
  State<BusyDots> createState() => _BusyDotsState();
}

class _BusyDotsState extends State<BusyDots>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotionOf(context)) {
      _t.stop();
    } else if (!_t.isAnimating) {
      _t.repeat();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (_, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Opacity(
            opacity: _t.isAnimating
                ? 0.35 +
                      0.65 *
                          math.max(
                            0,
                            math.sin((_t.value - i / 3) * 2 * math.pi),
                          )
                : 1,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// A quiet text button, 44 tall and full width: "No thanks", "Not now".
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Palette.uiInk.withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A red dot on a button's corner. Never alone: the button's label says
/// why it is there.
class NotificationDot extends StatelessWidget {
  const NotificationDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      color: Palette.danger,
      shape: BoxShape.circle,
      border: Border.all(color: Palette.uiCream, width: 2),
    ),
  );
}

/// Three pips under a square button (MISSIONS, WEEKLY): green for each
/// goal done.
class GoalPips extends StatelessWidget {
  const GoalPips({super.key, required this.done});

  final List<bool> done;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, d) in done.indexed) ...[
        if (i > 0) const SizedBox(width: 3),
        Container(
          width: 14,
          height: 4,
          decoration: BoxDecoration(
            color: d ? Palette.success : Palette.creamDeep,
            borderRadius: BorderRadius.circular(2),
            border: d ? null : Border.all(color: Palette.uiInk, width: 1),
          ),
        ),
      ],
    ],
  );
}

Widget _withDot(Widget child, bool dot) => !dot
    ? child
    : Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          const Positioned(top: -4, right: -4, child: NotificationDot()),
        ],
      );

/// A round icon button (44 or 56), with an optional label under it.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.size = 44,
    this.color = Palette.uiCream,
    this.label,
    this.labelColor = Palette.uiInk,
    this.dot = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final double size;
  final Color color;
  final String? label;
  final Color labelColor;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final iconColor = color == Palette.uiInk ? Palette.uiCream : Palette.uiInk;
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _withDot(
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.uiInk, width: 3),
                ),
                child: Icon(icon, color: iconColor, size: size * 0.55),
              ),
              dot,
            ),
            if (label != null) ...[
              const SizedBox(height: 4),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: labelColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A 72 × 72 chunky tile: an icon over a short label, with an optional
/// dot and footer.
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    this.icon,
    this.glyph,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.color = Palette.uiCream,
    this.ink = Palette.uiInk,
    this.dot = false,
    this.footer,
    this.sizedLike,
  }) : assert((icon == null) != (glyph == null));

  static const size = 72.0;

  /// The widest label of the tile's row: every tile of the row sizes its
  /// content as if its label were this one, so all labels scale the same.
  final String? sizedLike;

  /// Kept for the footer in every tile, so the content heights match.
  static const _footerSlot = 7.0;

  static const _labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w900,
    height: 1.2,
  );

  final IconData? icon;

  /// Drawn instead of [icon], 30 square.
  final Widget? glyph;

  /// The icon and label colour.
  final Color ink;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;
  final Color color;
  final bool dot;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: _withDot(
      _Chunky(
        color: color,
        depth: 5,
        onTap: onTap,
        width: size,
        height: size,
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: _labelWidth(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                glyph ?? Icon(icon, size: 30, color: ink),
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: _labelStyle.copyWith(color: ink),
                ),
                SizedBox(
                  height: _footerSlot,
                  child: footer == null
                      ? null
                      : Align(alignment: Alignment.bottomCenter, child: footer),
                ),
              ],
            ),
          ),
        ),
      ),
      dot,
    ),
  );

  /// The content's width: [sizedLike]'s label at this text size.
  double _labelWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: sizedLike ?? label,
        style: DefaultTextStyle.of(context).style.merge(_labelStyle),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return math.max(width, 30);
  }
}

// ------------------------------------------------------------ surfaces

/// Cream card with an ink outline.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding,
    this.radius = const BorderRadius.all(Radius.circular(24)),
  });

  final Widget child;
  final EdgeInsets? padding;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding ?? const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Palette.uiCream,
      borderRadius: radius,
      border: Border.all(color: Palette.uiInk, width: 3),
      boxShadow: const [
        BoxShadow(color: Color(0x55000000), offset: Offset(0, 8)),
      ],
    ),
    child: child,
  );
}

/// A `creamDeep` well that groups rows inside a panel.
class Well extends StatelessWidget {
  const Well({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Palette.creamDeep,
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );
}

/// Big white text with an ink outline, for titles and the height counter.
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    this.size = 40,
    this.color = Colors.white,
    this.stroke = 6,
    this.align = TextAlign.center,
  });

  final String text;
  final double size;
  final Color color;
  final double stroke;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: 1,
      letterSpacing: 1,
    );
    // Given more room than it needs (a stretched column), the text sits
    // where [align] says, not at the top left.
    final alignment = switch (align) {
      TextAlign.left || TextAlign.start => AlignmentDirectional.centerStart,
      TextAlign.right || TextAlign.end => AlignmentDirectional.centerEnd,
      _ => AlignmentDirectional.center,
    };
    return Stack(
      alignment: alignment,
      children: [
        // The same text twice, outline under fill: read once.
        ExcludeSemantics(
          child: Text(
            text,
            textAlign: align,
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = stroke
                ..strokeJoin = StrokeJoin.round
                ..color = Palette.uiInk,
            ),
          ),
        ),
        Text(
          text,
          textAlign: align,
          style: style.copyWith(color: color),
        ),
      ],
    );
  }
}

class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Palette.coin,
      shape: BoxShape.circle,
      border: Border.all(color: Palette.coinEdge, width: size * 0.12),
    ),
    child: Center(
      child: Container(
        width: size * 0.16,
        height: size * 0.45,
        color: Palette.coinEdge,
      ),
    ),
  );
}

class StatChip extends StatelessWidget {
  const StatChip({super.key, required this.child, this.color});

  final Widget child;

  /// The fill; ink at 75% by default (with white text). A light fill gets
  /// ink text.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final light = color != null && color!.computeLuminance() > 0.4;
    return AnimatedContainer(
      duration: Motion.small,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color ?? Palette.uiInk.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
        border: light ? Border.all(color: Palette.uiInk, width: 2) : null,
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          color: light ? Palette.uiInk : Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 17,
        ),
        child: child,
      ),
    );
  }
}

// --------------------------------------------------------------- coins

/// A coin count that animates: it counts down on spends (300 ms), bumps on
/// each gain, and lets [CoinFly] step it up coin by coin.
///
/// [CoinChip] puts it in a chip; [CoinChip.plain] shows "+46" with no
/// chip, for the game-over coins row.
class CoinChip extends StatefulWidget {
  const CoinChip({
    super.key,
    required this.coins,
    this.spinEvery = 0,
    this.gainTime = Duration.zero,
  }) : plain = false,
       prefix = '';

  const CoinChip.plain({
    super.key,
    required this.coins,
    this.prefix = '+',
    this.gainTime = const Duration(milliseconds: 400),
  }) : plain = true,
       spinEvery = 0;

  final int coins;

  /// The coin icon spins once every this many coins gained (0: never).
  final int spinEvery;

  /// How long a gain counts up; zero shows it at once.
  final Duration gainTime;
  final bool plain;
  final String prefix;

  @override
  State<CoinChip> createState() => CoinChipState();
}

class CoinChipState extends State<CoinChip> with TickerProviderStateMixin {
  static const _spendTime = Duration(milliseconds: 300);

  late final AnimationController _count;
  late final AnimationController _bump;
  late final AnimationController _spin;
  late int _from = widget.coins;
  late int _to = widget.coins;

  /// Set while a [CoinFly] steps the count; [widget.coins] waits.
  int? _held;

  /// The number on screen now.
  int get shown =>
      _held ??
      (_from +
              (_to - _from) *
                  Curves.easeOutCubic.transform(_count.value.clamp(0, 1)))
          .round();

  @override
  void initState() {
    super.initState();
    _count = AnimationController(vsync: this);
    _bump = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void dispose() {
    _count.dispose();
    _bump.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CoinChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_held != null || widget.coins == _to) return;
    _countTo(
      widget.coins,
      widget.coins > _to ? widget.gainTime : _spendTime,
      gain: widget.coins > _to,
    );
  }

  void _countTo(int target, Duration time, {required bool gain}) {
    final start = shown;
    if (gain) {
      _bumpOnce();
      final every = widget.spinEvery;
      if (every > 0 && target ~/ every > start ~/ every) {
        _spin.forward(from: 0);
      }
    }
    _from = start;
    _to = target;
    if (time == Duration.zero || reduceMotionOf(context) && !gain) {
      _count.value = 1;
    } else {
      _count
        ..duration = time
        ..forward(from: 0);
    }
  }

  void _bumpOnce() {
    if (!reduceMotionOf(context)) _bump.forward(from: 0);
  }

  /// Freezes the number on screen; [widget.coins] waits until [release].
  void hold() => _held = shown;

  /// One coin of a flight landed: show [value] and bump.
  void land(int value) {
    setState(() => _held = value);
    _bumpOnce();
  }

  /// Ends a hold, counting to [widget.coins] over [time].
  void release({Duration time = Duration.zero}) {
    if (!mounted) return;
    final from = _held ?? shown;
    _held = null;
    _from = from;
    _to = from;
    _countTo(widget.coins, time, gain: widget.coins > from);
  }

  @override
  Widget build(BuildContext context) {
    final iconSize = widget.plain ? 22.0 : 20.0;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _spin,
          builder: (_, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(
              math.cos(_spin.value * math.pi).abs(),
              1,
              1,
            ),
            child: child,
          ),
          child: CoinIcon(size: iconSize),
        ),
        const SizedBox(width: 6),
        AnimatedBuilder(
          animation: _count,
          builder: (_, _) => Text(
            '${widget.prefix}${formatCount(shown)}',
            style: widget.plain
                ? const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Palette.uiInk,
                  )
                : null,
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      label: coinsSpoken(widget.coins),
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _bump,
        builder: (_, child) => Transform.scale(
          scale: 1 + 0.18 * math.sin(_bump.value * math.pi),
          child: child,
        ),
        child: widget.plain ? content : StatChip(child: content),
      ),
    );
  }
}

/// Flies coins between a rectangle and a [CoinChip].
abstract final class CoinFly {
  static const _count = 8;
  static const _gap = Duration(milliseconds: 50);
  static const _flight = Duration(milliseconds: 450);
  static const _bend = 80.0;

  /// Freezes [chip], applies [commit] (which banks the coins and returns
  /// how many), then flies 8 coins from [from] into the chip, which adds
  /// 1/8 of the amount on each landing. With reduce motion there is no
  /// flight: the chip counts up over 400 ms.
  static Future<void> toChip(
    BuildContext context, {
    required Rect? from,
    required GlobalKey<CoinChipState> chip,
    required int Function() commit,
  }) async {
    final state = chip.currentState;
    final to = rectOf(chip);
    if (state == null || to == null || from == null) {
      commit();
      return;
    }
    final start = state.shown;
    state.hold();
    final amount = commit();
    if (amount <= 0 || reduceMotionOf(context)) {
      state.release(time: const Duration(milliseconds: 400));
      return;
    }
    final feedback = FeedbackScope.of(context);
    await _fly(
      context,
      from,
      to,
      onLand: (i) {
        feedback?.coin();
        if (state.mounted) {
          state.land(start + amount * (i + 1) ~/ _count);
        }
      },
    );
    state.release();
  }

  /// Flies coins out of [chip] to [to] (a purchase). The chip counts down
  /// by itself.
  static Future<void> fromChip(
    BuildContext context, {
    required GlobalKey chip,
    required Rect? to,
  }) async {
    final from = rectOf(chip);
    if (from == null || to == null || reduceMotionOf(context)) return;
    await _fly(context, from, to);
  }

  static Future<void> _fly(
    BuildContext context,
    Rect from,
    Rect to, {
    void Function(int coin)? onLand,
  }) {
    final done = Completer<void>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CoinFlight(
        from: from.center,
        to: to.center,
        onLand: onLand,
        onDone: () {
          entry.remove();
          done.complete();
        },
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    return done.future;
  }
}

/// The global rectangle of the widget under [key], or null when it isn't
/// on screen.
Rect? rectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

class _CoinFlight extends StatefulWidget {
  const _CoinFlight({
    required this.from,
    required this.to,
    required this.onDone,
    this.onLand,
  });

  final Offset from;
  final Offset to;
  final VoidCallback onDone;
  final void Function(int coin)? onLand;

  @override
  State<_CoinFlight> createState() => _CoinFlightState();
}

class _CoinFlightState extends State<_CoinFlight>
    with SingleTickerProviderStateMixin {
  static final _total = CoinFly._gap * (CoinFly._count - 1) + CoinFly._flight;
  late final _t = AnimationController(vsync: this, duration: _total)
    ..addListener(_checkLandings)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  int _landed = 0;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  double _progressOf(int i) {
    final ms = _t.value * _total.inMilliseconds;
    return ((ms - i * CoinFly._gap.inMilliseconds) /
            CoinFly._flight.inMilliseconds)
        .clamp(0.0, 1.0);
  }

  void _checkLandings() {
    while (_landed < CoinFly._count && _progressOf(_landed) >= 1) {
      widget.onLand?.call(_landed);
      _landed++;
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _t,
      builder: (_, _) {
        final a = widget.from;
        final b = widget.to;
        final control = Offset(
          (a.dx + b.dx) / 2,
          math.min(a.dy, b.dy) - CoinFly._bend,
        );
        return Stack(
          children: [
            for (var i = 0; i < CoinFly._count; i++)
              if (_progressOf(i) > 0 && _progressOf(i) < 1)
                Builder(
                  builder: (_) {
                    final t = Curves.easeInCubic.transform(_progressOf(i));
                    final u = 1 - t;
                    final p = a * (u * u) + control * (2 * u * t) + b * (t * t);
                    return Positioned(
                      left: p.dx - 11,
                      top: p.dy - 11,
                      child: const CoinIcon(size: 22),
                    );
                  },
                ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------- bars

/// A progress bar: `creamDeep` track, 2 px ink border, gold fill (or
/// `success` when complete), animating from its old value to the new one.
class ProgressBar extends StatefulWidget {
  const ProgressBar({
    super.key,
    required double this.value,
    this.compact = false,
    this.height,
    this.width,
    this.fill = Palette.uiGold,
    this.completeFill = Palette.success,
    this.count,
  }) : driven = null;

  /// A bar that follows [value] frame by frame (the combo drain), painted
  /// without rebuilding.
  const ProgressBar.driven({
    super.key,
    required Animation<double> value,
    this.compact = true,
    this.height,
    this.width,
    this.fill = Palette.uiGold,
  }) : driven = value,
       value = null,
       completeFill = fill,
       count = null;

  final double? value;
  final Animation<double>? driven;
  final bool compact;
  final double? height;
  final double? width;
  final Color fill;
  final Color completeFill;

  /// The trailing count, e.g. "87 / 150".
  final String? count;

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      value: (widget.value ?? 0).clamp(0, 1),
    );
  }

  @override
  void didUpdateWidget(ProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final v = widget.value;
    if (v == null || v == oldWidget.value) return;
    if (reduceMotionOf(context)) {
      _anim.value = v.clamp(0, 1);
    } else {
      _anim.animateTo(
        v.clamp(0, 1),
        duration: Motion.barFill,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height ?? (widget.compact ? 8.0 : 12.0);
    final done = (widget.value ?? 0) >= 1;
    final bar = SizedBox(
      height: h,
      width: widget.width,
      child: CustomPaint(
        painter: _BarPainter(
          widget.driven ?? _anim,
          done ? widget.completeFill : widget.fill,
        ),
      ),
    );
    if (widget.count == null) {
      return widget.width == null
          ? SizedBox(width: double.infinity, child: bar)
          : bar;
    }
    return Row(
      mainAxisSize: widget.width == null ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (widget.width == null) Expanded(child: bar) else bar,
        const SizedBox(width: 8),
        Text(
          widget.count!,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Palette.uiInk,
          ),
        ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.value, this.fill) : super(repaint: value);

  final Animation<double> value;
  final Color fill;

  static final _track = Paint()..color = Palette.creamDeep;
  static final _border = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final _fill = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final outer = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.drawRRect(outer, _track);
    final v = value.value.clamp(0.0, 1.0);
    if (v > 0) {
      canvas
        ..save()
        ..clipRRect(outer)
        ..drawRect(
          Rect.fromLTWH(0, 0, size.width * v, size.height),
          _fill..color = fill,
        )
        ..restore();
    }
    canvas.drawRRect(outer.deflate(1), _border);
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.value != value || old.fill != fill;
}

// ------------------------------------------------------------- toggles

/// The 56 × 32 on/off pill. Use [ToggleRow] for a whole settings row.
class ChunkyToggle extends StatelessWidget {
  const ChunkyToggle({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Motion.small,
    curve: Curves.easeOut,
    width: 56,
    height: 32,
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: value ? Palette.success : Palette.creamDeep,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Palette.uiInk, width: 2),
    ),
    child: AnimatedAlign(
      duration: Motion.small,
      curve: Curves.easeOut,
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: Palette.uiCream,
          shape: BoxShape.circle,
          border: Border.all(color: Palette.uiInk, width: 2),
        ),
      ),
    ),
  );
}

/// A settings row with a [ChunkyToggle]; the whole row is the tap target
/// and one control for the screen reader ("Sound, on"). A change plays
/// `ui_tap` and a haptic (after it is saved, so turning sound on is its
/// own preview).
class ToggleRow extends StatelessWidget {
  const ToggleRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.caption,
    this.minHeight = 48,
    this.haptic = HapticLevel.light,
  });

  final IconData icon;
  final String label;
  final String? caption;
  final bool value;
  final ValueChanged<bool> onChanged;
  final double minHeight;
  final HapticLevel haptic;

  @override
  Widget build(BuildContext context) {
    final spoken = caption == null
        ? label
        : '$label, ${caption!.toLowerCase()}';
    return Semantics(
      container: true,
      toggled: value,
      enabled: true,
      label: spoken,
      excludeSemantics: true,
      onTap: () => _toggle(context),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggle(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Row(
            children: [
              Icon(icon, size: 24, color: Palette.uiInk),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: rowTextStyle),
                      if (caption != null)
                        Text(
                          caption!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Palette.uiInk.withValues(alpha: 0.6),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ChunkyToggle(value: value),
            ],
          ),
        ),
      ),
    );
  }

  void _toggle(BuildContext context) {
    onChanged(!value);
    FeedbackScope.of(context)
      ?..play(Sfx.uiTap)
      ..haptic(haptic);
  }
}

/// List rows and names: 17 w800 ink.
const rowTextStyle = TextStyle(
  fontSize: 17,
  fontWeight: FontWeight.w800,
  color: Palette.uiInk,
);

/// Body text: 15 w800 ink.
const bodyTextStyle = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w800,
  color: Palette.uiInk,
);

// ---------------------------------------------------------------- tabs

class SegmentedTab<T> {
  const SegmentedTab({
    required this.value,
    required this.icon,
    required this.label,
    required this.spoken,
  });

  final T value;
  final IconData icon;
  final String label;

  /// The screen reader's name for the tab ("My best").
  final String spoken;
}

/// Two or more tabs in a bordered row; the selected one is ink-filled.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
    this.background,
  });

  final List<SegmentedTab<T>> tabs;
  final T selected;
  final ValueChanged<T> onChanged;
  final Color? background;

  @override
  Widget build(BuildContext context) => Semantics(
    role: SemanticsRole.tabBar,
    container: true,
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: Row(
        children: [
          for (final t in tabs) Expanded(child: _tab(t, t.value == selected)),
        ],
      ),
    ),
  );

  Widget _tab(SegmentedTab<T> t, bool on) => Semantics(
    role: SemanticsRole.tab,
    selected: on,
    button: true,
    label: t.spoken,
    excludeSemantics: true,
    onTap: () => onChanged(t.value),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(t.value),
      child: AnimatedContainer(
        duration: Motion.small,
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: on ? Palette.uiInk : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(t.icon, size: 18, color: on ? Colors.white : Palette.uiInk),
              const SizedBox(width: 6),
              Text(
                t.label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: on ? Colors.white : Palette.uiInk,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------- dialogs

/// Opens [builder]'s [AppDialog] over the `scrim` with the shared dialog
/// motion: in, a scale from 0.85 plus a fade (280 ms `easeOutBack`); out,
/// a 150 ms fade. With reduce motion both are 150 ms fades.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) => Navigator.of(context).push<T>(
  _AppDialogRoute<T>(
    builder: builder,
    dismissible: dismissible,
    reduce: reduceMotionOf(context),
  ),
);

class _AppDialogRoute<T> extends PopupRoute<T> {
  _AppDialogRoute({
    required this.builder,
    required this.dismissible,
    required this.reduce,
  });

  final WidgetBuilder builder;
  final bool dismissible;
  final bool reduce;

  @override
  Color get barrierColor => Palette.scrim;

  @override
  bool get barrierDismissible => dismissible;

  @override
  String get barrierLabel => 'Close';

  @override
  Duration get transitionDuration => reduce ? Motion.small : Motion.dialogIn;

  @override
  Duration get reverseTransitionDuration => Motion.dialogOut;

  @override
  Widget buildPage(context, animation, secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(context, animation, secondaryAnimation, child) {
    final fade = FadeTransition(opacity: animation, child: child);
    if (reduce || animation.status == AnimationStatus.reverse) return fade;
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: 0.85, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
    );
  }
}

/// The shared dialog: a [Panel] at most [maxWidth] wide, 24 from the screen
/// edges (16 above the keyboard when it is open), scrolling when tall.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    this.title,
    required this.children,
    this.maxWidth = 360,
    this.foreground,
  });

  /// Ink w900 26; celebrations put their own title in [children].
  final String? title;
  final List<Widget> children;
  final double maxWidth;

  /// Drawn over the panel, such as [Confetti].
  final Widget? foreground;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: kPanelMaxTextScale,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            keyboard > 0 ? keyboard + 16 : 24,
          ),
          child: Center(
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Material(
                  type: MaterialType.transparency,
                  child: Stack(
                    children: [
                      Panel(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (title != null) ...[
                              Text(
                                title!,
                                textAlign: TextAlign.center,
                                style: dialogTitleStyle,
                              ),
                              const SizedBox(height: 12),
                            ],
                            ...children,
                          ],
                        ),
                      ),
                      if (foreground != null)
                        Positioned.fill(child: foreground!),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog and panel titles: ink w900 26.
const dialogTitleStyle = TextStyle(
  fontSize: 26,
  fontWeight: FontWeight.w900,
  color: Palette.uiInk,
);

// --------------------------------------------------------------- toast

/// A short message near the bottom: one at a time, 1.6 s, never takes a
/// touch, read by the screen reader.
abstract final class Toast {
  static OverlayEntry? _current;

  static void show(BuildContext context, String text, {double bottom = 24}) =>
      _show(context, _ToastText(text), announcement: text, bottom: bottom);

  /// The same, holding a [ToastPill] (a trophy unlocked outside a climb).
  static void showPill(
    BuildContext context,
    ToastPill pill, {
    required String announcement,
    double bottom = 24,
  }) => _show(context, pill, announcement: announcement, bottom: bottom);

  static void _show(
    BuildContext context,
    Widget child, {
    required String announcement,
    required double bottom,
  }) {
    _current?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastView(
        bottom: bottom,
        onDone: () {
          if (_current == entry) _current = null;
          entry.remove();
        },
        child: child,
      ),
    );
    _current = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
    SemanticsService.sendAnnouncement(
      View.of(context),
      announcement,
      Directionality.of(context),
    );
  }
}

/// The ink pill of the toasts: a small tile, a bold line and a second one.
/// Used by the toast slot under the HUD and by [Toast.showPill].
class ToastPill extends StatelessWidget {
  const ToastPill({
    super.key,
    required this.leading,
    required this.title,
    required this.line,
    this.lineAlpha = 0.85,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String line;
  final double lineAlpha;

  /// After the second line, such as a coin icon.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.2;
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      decoration: BoxDecoration(
        color: Palette.uiInk.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Palette.uiCream,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    decoration: TextDecoration.none,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        line,
                        maxLines: large ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Palette.uiCream.withValues(alpha: lineAlpha),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 4),
                      trailing!,
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToastText extends StatelessWidget {
  const _ToastText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
    decoration: BoxDecoration(
      color: Palette.uiInk.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Palette.uiCream,
        fontSize: 15,
        fontWeight: FontWeight.w800,
        decoration: TextDecoration.none,
      ),
    ),
  );
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.child,
    required this.bottom,
    required this.onDone,
  });

  final Widget child;
  final double bottom;
  final VoidCallback onDone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  static const _hold = Duration(milliseconds: 1600);
  late final _fade = AnimationController(vsync: this, duration: Motion.small)
    ..forward();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_hold, () async {
      if (!mounted) return;
      await _fade.reverse();
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    left: 24,
    right: 24,
    bottom: MediaQuery.paddingOf(context).bottom + widget.bottom,
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: _fade,
          child: Center(child: widget.child),
        ),
      ),
    ),
  );
}

// -------------------------------------------------------- celebrations

/// The attention pulse: 1 → [to] → 1 over 1.2 s, looping. Still with
/// reduce motion or when not [active].
class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    required this.child,
    this.active = true,
    this.to = 1.05,
  });

  final Widget child;
  final bool active;
  final double to;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: Motion.pulse);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Pulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final on = widget.active && !reduceMotionOf(context);
    if (on && !_c.isAnimating) {
      _c.repeat();
    } else if (!on && _c.isAnimating) {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _c.drive(
      TweenSequence([
        TweenSequenceItem(tween: Tween(begin: 1.0, end: widget.to), weight: 1),
        TweenSequenceItem(tween: Tween(begin: widget.to, end: 1.0), weight: 1),
      ]).chain(CurveTween(curve: Curves.easeInOut)),
    ),
    child: widget.child,
  );
}

/// 24 falling paper rectangles for 1.2 s over the top of a panel. Nothing
/// with reduce motion.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  static const _colors = [
    Palette.uiAccent,
    Palette.uiGold,
    Palette.success,
    Palette.skyDayTop,
    Palette.uiCream,
  ];
  late final AnimationController _t;
  final _pieces = List.generate(24, (i) {
    final r = math.Random(i * 7 + 3);
    return (
      x: r.nextDouble(),
      delay: r.nextDouble() * 0.3,
      spin: (r.nextDouble() - 0.5) * 12,
      drift: (r.nextDouble() - 0.5) * 40,
      color: _colors[i % _colors.length],
    );
  });

  @override
  void initState() {
    super.initState();
    _t = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotionOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_t, _pieces),
        ),
      ),
    );
  }
}

typedef _Piece = ({
  double x,
  double delay,
  double spin,
  double drift,
  Color color,
});

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.pieces) : super(repaint: t);

  final Animation<double> t;
  final List<_Piece> pieces;
  final _paint = Paint();
  static const _piece = Rect.fromLTWH(-3, -5, 6, 10);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final k = ((t.value - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      canvas
        ..save()
        ..translate(p.x * size.width + p.drift * k, -10 + k * size.height * 0.6)
        ..rotate(p.spin * k)
        ..drawRect(_piece, _paint..color = p.color.withValues(alpha: 1 - k * k))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

/// The rank badge: a gold circle with the rank number.
class RankBadge extends StatelessWidget {
  const RankBadge({super.key, required this.rank, this.size = 20});

  final int rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final big = size >= 64;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Palette.uiGold,
        shape: BoxShape.circle,
        border: Border.all(color: Palette.uiInk, width: big ? 3 : 2),
      ),
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: big
              ? OutlinedText('$rank', size: 48, stroke: 7)
              : Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: size >= 28 ? 15 : 13,
                    fontWeight: FontWeight.w900,
                    color: Palette.uiInk,
                    height: 1,
                  ),
                ),
        ),
      ),
    );
  }
}

/// The game's horseshoe magnet as an icon (Material has none).
class MagnetIcon extends StatelessWidget {
  const MagnetIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _MagnetPainter()),
  );
}

class _MagnetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / kMagnetArtSize;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(k);
    paintMagnet(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MagnetPainter old) => false;
}
