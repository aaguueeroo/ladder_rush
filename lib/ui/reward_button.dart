import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/palette.dart';
import '../services/ad_service.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'widgets.dart';

/// The one button every video reward uses (rewarded-ads spec, The two
/// reward buttons).
///
/// **Video** (green, ▶): plays [watch]; dots while it opens, a check when
/// earned, then [onEarned]. A failed video shows "No video right now"; a
/// failed or closed video fades the button out and closes its space,
/// because that video is gone. **Free** ([free], gold, ★), for Supporter
/// Pack owners: no video; [watch], if given, gives the reward at the tap
/// (so leaving the screen during the check can't lose it), then the
/// check and [onEarned]. A free reward that can't be given fades out.
/// [onEarned] is then only the screen's feedback.
class RewardButton extends StatefulWidget {
  const RewardButton({
    super.key,
    required this.label,
    required this.spoken,
    required this.onEarned,
    this.watch,
    this.free = false,
    this.big = false,
    this.compact = false,
    this.tab = false,
    this.onGone,
    this.gap = 0,
    this.allowed,
    this.onBusy,
    this.sound = PressSound.press,
  }) : assert(free || watch != null);

  /// [PressSound.primary] when it is the screen's main button.
  final PressSound sound;

  final String label;

  /// What the screen reader says ("Continue with a video").
  final String spoken;

  /// The reward, once the check has shown.
  final VoidCallback onEarned;

  /// Plays the video and gives the reward when earned; for [free], gives
  /// it at once (optional: a screen may give a free reward in [onEarned]
  /// when nothing is lost by leaving during the check).
  final Future<VideoResult> Function()? watch;
  final bool free;
  final bool big;
  final bool compact;

  /// The game-over free level's tab: [RewardTab.width] at most, standing
  /// on the suggested tile with its tail ([RewardTab]).
  final bool tab;

  /// After a failed or closed video, once the button has faded out and
  /// its space closed.
  final VoidCallback? onGone;

  /// The space above the button, which closes up with it.
  final double gap;

  /// The screen's tap guard: taps are ignored while it says false.
  final bool Function()? allowed;

  /// True from the tap until the video is over: the screen ignores every
  /// other tap meanwhile.
  final ValueChanged<bool>? onBusy;

  /// Toast for a video that couldn't load or play.
  static const failedText = 'No video right now';

  @override
  State<RewardButton> createState() => _RewardButtonState();
}

enum _Phase { ready, checked, fading, gone }

class _RewardButtonState extends State<RewardButton> {
  static const _checkTime = Duration(milliseconds: 300);

  var _phase = _Phase.ready;

  /// The video is opening or playing (the tab draws its own dots).
  bool _busy = false;
  final _timers = <Timer>[];

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _after(Duration d, VoidCallback f) => _timers.add(
    Timer(d, () {
      if (mounted) f();
    }),
  );

  Future<void> _press() async {
    if (_phase != _Phase.ready || !(widget.allowed?.call() ?? true)) return;
    if (widget.free) return _giveFree();
    widget.onBusy?.call(true);
    final VideoResult result;
    try {
      result = await widget.watch!();
    } finally {
      widget.onBusy?.call(false);
    }
    if (mounted && _busy) setState(() => _busy = false);
    if (!mounted) return;
    switch (result) {
      case VideoResult.earned:
        _earned();
      case VideoResult.failed:
        Toast.show(context, RewardButton.failedText);
        _close();
      case VideoResult.closedEarly:
        _close();
    }
  }

  /// The free reward is given at the tap, before the check.
  Future<void> _giveFree() async {
    final give = widget.watch;
    final result = give == null ? VideoResult.earned : await give();
    if (!mounted) return;
    result == VideoResult.earned ? _earned() : _close();
  }

  void _earned() {
    setState(() => _phase = _Phase.checked);
    FeedbackScope.of(context)?.haptic(HapticLevel.medium);
    _after(_checkTime, widget.onEarned);
  }

  void _close() {
    setState(() => _phase = _Phase.fading);
    _after(Motion.small, () {
      setState(() => _phase = _Phase.gone);
      widget.onGone?.call();
    });
  }

  /// The tab owns its busy state (a [ChunkyButton] does it for the
  /// others).
  Future<void> _pressTab() async {
    if (_busy || _phase != _Phase.ready) return;
    if (!(widget.allowed?.call() ?? true)) return;
    if (!widget.free) setState(() => _busy = true);
    await _press();
  }

  @override
  Widget build(BuildContext context) {
    final icon = _phase == _Phase.checked
        ? Icons.check_rounded
        : widget.free
        ? Icons.star_rounded
        : Icons.smart_display_rounded;
    if (widget.tab) {
      return AnimatedOpacity(
        opacity: _phase == _Phase.fading || _phase == _Phase.gone ? 0 : 1,
        duration: Motion.small,
        child: RewardTab(
          label: widget.label,
          icon: icon,
          color: widget.free ? Palette.uiGold : Palette.success,
          labelSize: widget.free ? 15 : 17,
          busy: _busy,
          semanticLabel: _busy ? 'Loading video' : widget.spoken,
          onTap: _phase == _Phase.ready ? _pressTab : null,
          sound: widget.sound,
        ),
      );
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: _phase == _Phase.gone
          ? const SizedBox.shrink()
          : AnimatedOpacity(
              opacity: _phase == _Phase.fading ? 0 : 1,
              duration: Motion.small,
              child: Padding(
                padding: EdgeInsets.only(top: widget.gap),
                child: ChunkyButton(
                  label: widget.label,
                  icon: icon,
                  color: widget.free ? Palette.uiGold : Palette.success,
                  textColor: Palette.uiInk,
                  big: widget.big,
                  compact: widget.compact,
                  semanticLabel: widget.spoken,
                  busyLabel: 'Loading video',
                  sound: widget.sound,
                  onPressedAsync: _press,
                ),
              ),
            ),
    );
  }
}

/// The free level's tab (rewarded-ads spec, Free skill level on game
/// over): a [height] surface with a 3 pt depth, radius 12, a 3 px ink
/// border and a tail at its bottom centre, as one shape. Its touch target
/// is the whole [target] box, tail included; its text is clamped to 1.3×
/// and scales down to fit, so it never grows.
class RewardTab extends StatelessWidget {
  const RewardTab({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.labelSize,
    required this.semanticLabel,
    required this.onTap,
    this.busy = false,
    this.sound = PressSound.press,
  });

  /// The tab with its depth.
  static const height = 32.0;
  static const depth = 3.0;
  static const radius = 12.0;
  static const tailWidth = 12.0;
  static const tailHeight = 10.0;

  /// The touch box: the tab, its tail, down to the tail's tip.
  static const target = height + tailHeight;

  /// Never wider than this, whatever the tile.
  static const maxWidth = 92.0;

  final String label;
  final IconData icon;
  final Color color;
  final double labelSize;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool busy;
  final PressSound sound;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: Pressable(
      onTap: onTap == null ? null : (busy ? () {} : onTap),
      sound: busy ? null : sound,
      builder: (_, down) => SizedBox(
        height: target,
        child: CustomPaint(
          painter: _TabPainter(color: color, down: down),
          child: Padding(
            padding: EdgeInsets.only(
              top: down ? depth : 0,
              bottom: target - height + (down ? 0 : depth),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: CoinChip.maxTextScale,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedOpacity(
                      opacity: busy ? 0 : 1,
                      duration: Motion.small,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 18, color: Palette.uiInk),
                            const SizedBox(width: 4),
                            Text(
                              label,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: labelSize,
                                fontWeight: FontWeight.w900,
                                color: Palette.uiInk,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (busy) const BusyDots(),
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

class _TabPainter extends CustomPainter {
  _TabPainter({required this.color, required this.down});

  final Color color;
  final bool down;

  static final _stroke = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    const t = RewardTab.depth;
    final top = down ? t : 0.0;
    final body = RRect.fromLTRBR(
      1.5,
      top + 1.5,
      size.width - 1.5,
      top + RewardTab.height - t - 1.5,
      const Radius.circular(RewardTab.radius),
    );
    final mid = size.width / 2;
    final halfTail = math.min(RewardTab.tailWidth, size.width) / 2;
    final tail = Path()
      ..moveTo(mid - halfTail, body.bottom - 2)
      ..lineTo(mid + halfTail, body.bottom - 2)
      ..lineTo(mid, RewardTab.target)
      ..close();
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      tail,
    );
    if (!down) {
      canvas.drawRRect(
        body.shift(const Offset(0, t)),
        Paint()..color = Color.lerp(color, Palette.uiInk, 0.3)!,
      );
    }
    canvas
      ..drawPath(shape, Paint()..color = color)
      ..drawPath(shape, _stroke);
  }

  @override
  bool shouldRepaint(_TabPainter old) => old.color != color || old.down != down;
}
