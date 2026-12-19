import 'dart:async';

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
/// Pack owners: the check and [onEarned] at once, with no video.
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

  /// Plays the video.
  final Future<VideoResult> Function()? watch;
  final bool free;
  final bool big;
  final bool compact;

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
    if (widget.free) return _earned();
    widget.onBusy?.call(true);
    final VideoResult result;
    try {
      result = await widget.watch!();
    } finally {
      widget.onBusy?.call(false);
    }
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

  void _earned() {
    setState(() => _phase = _Phase.checked);
    FeedbackScope.of(context)?.haptic(HapticLevel.medium);
    _after(_checkTime, widget.onEarned);
  }

  void _close() {
    setState(() => _phase = _Phase.fading);
    _after(Motion.small, () => setState(() => _phase = _Phase.gone));
  }

  @override
  Widget build(BuildContext context) {
    final icon = _phase == _Phase.checked
        ? Icons.check_rounded
        : widget.free
        ? Icons.star_rounded
        : Icons.smart_display_rounded;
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
