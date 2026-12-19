import 'package:flutter/widgets.dart';

enum SwipeDirection { left, right, up, down }

/// Fires one swipe per finger stroke as soon as the finger has moved
/// [threshold] logical pixels, wherever the stroke starts.
///
/// It listens to raw pointer events instead of joining the gesture arena,
/// so a stroke that starts on a button (pause, a chip) doesn't lose the
/// arena's drag slop first, and buttons still get their taps.
class SwipeDetector extends StatefulWidget {
  const SwipeDetector({
    super.key,
    required this.onSwipe,
    required this.child,
    this.threshold = 22,
  });

  final ValueChanged<SwipeDirection> onSwipe;
  final Widget child;
  final double threshold;

  @override
  State<SwipeDetector> createState() => _SwipeDetectorState();
}

class _SwipeDetectorState extends State<SwipeDetector> {
  /// The finger being tracked; other fingers are ignored meanwhile.
  int? _pointer;
  Offset _travel = Offset.zero;
  bool _fired = false;

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    _travel = Offset.zero;
    _fired = false;
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer || _fired) return;
    _travel += e.delta;
    if (_travel.distance < widget.threshold) return;
    _fired = true;
    widget.onSwipe(
      _travel.dx.abs() > _travel.dy.abs()
          ? (_travel.dx < 0 ? SwipeDirection.left : SwipeDirection.right)
          : (_travel.dy < 0 ? SwipeDirection.up : SwipeDirection.down),
    );
  }

  void _end(PointerEvent e) {
    if (e.pointer == _pointer) _pointer = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _end,
    onPointerCancel: _end,
    child: widget.child,
  );
}
