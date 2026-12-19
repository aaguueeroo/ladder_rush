import 'package:flutter/material.dart';

import '../game/palette.dart';

/// Chunky "toy" button with a pressed-down state.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = Palette.uiAccent,
    this.textColor = Colors.white,
    this.big = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;
  final Color color;
  final Color textColor;
  final bool big;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final depth = widget.big ? 7.0 : 5.0;
    final shade = Color.lerp(widget.color, Colors.black, 0.3)!;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          widget.onPressed();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          margin: EdgeInsets.only(top: _down ? depth : 0),
          padding: EdgeInsets.symmetric(
            horizontal: widget.big ? 36 : 22,
            vertical: widget.big ? 18 : 12,
          ),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Palette.uiInk, width: 3),
            boxShadow: _down
                ? const []
                : [BoxShadow(color: shade, offset: Offset(0, depth))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  color: widget.textColor,
                  size: widget.big ? 30 : 22,
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      color: widget.textColor,
                      fontSize: widget.big ? 26 : 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cream card with an ink outline.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding ?? const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Palette.uiCream,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Palette.uiInk, width: 3),
      boxShadow: const [
        BoxShadow(color: Color(0x55000000), offset: Offset(0, 8)),
      ],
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
    return Stack(
      children: [
        Text(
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
  const StatChip({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Palette.uiInk.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(20),
    ),
    child: DefaultTextStyle(
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: 16,
      ),
      child: child,
    ),
  );
}
