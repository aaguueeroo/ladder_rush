import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../game/buildings.dart';
import '../game/components/pickups.dart';
import '../game/palette.dart';
import '../services/feedback.dart';
import 'design.dart';
import 'format.dart';
import 'season_copy.dart';

// The shared design system of the menu spec. Screens are built from these
// pieces only; they don't invent colours, sizes or motion.

// ------------------------------------------------------------ pressables

/// What a pressable plays on finger down.
enum PressSound {
  press(Sfx.uiPress),

  /// The main button of a screen: PLAY, RETRY, RESUME, CLAIM...
  primary(Sfx.uiPrimary),

  /// Close, back, ✕.
  back(Sfx.uiBack);

  const PressSound(this.sfx);

  final Sfx sfx;
}

/// A tap target that clicks with [sound] the moment a finger lands on it
/// and calls [onTap] when the finger lifts. Every button, toggle and
/// tappable row is one, so they all sound alike. Draw it with [child], or
/// with [builder] to show it pressed while a finger is on it. Without
/// [onTap] it never presses and is silent; a tap then calls
/// [onDisabledTap] (the shop's "can't afford").
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    this.child,
    this.builder,
    this.sound = PressSound.press,
    this.onDisabledTap,
  }) : assert((child == null) != (builder == null));

  final VoidCallback? onTap;
  final Widget? child;
  final Widget Function(BuildContext context, bool down)? builder;

  /// Null: silent.
  final PressSound? sound;
  final VoidCallback? onDisabledTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final live = onTap != null;
    final builder = widget.builder;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: live
          ? (_) {
              final sfx = widget.sound?.sfx;
              if (sfx != null) FeedbackScope.of(context)?.play(sfx);
              _set(true);
            }
          : null,
      onTapCancel: live ? () => _set(false) : null,
      onTapUp: live
          ? (_) {
              _set(false);
              onTap();
            }
          : null,
      onTap: live ? null : widget.onDisabledTap,
      child: builder != null ? builder(context, live && _down) : widget.child,
    );
  }
}

/// A chunky surface that sinks by [depth] while pressed. The space for the
/// depth is always reserved, so pressing never moves anything around it.
class _Chunky extends StatelessWidget {
  const _Chunky({
    required this.color,
    required this.depth,
    required this.onTap,
    required this.child,
    this.enabled = true,
    this.flat = false,
    this.borderColor = Palette.uiInk,
    this.sound = PressSound.press,
    this.onDisabledTap,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  final Color color;
  final double depth;
  final VoidCallback? onTap;
  final bool enabled;

  /// Drawn pressed down in its own colour (a skill tile that can't be
  /// bought), still taking taps.
  final bool flat;
  final Color borderColor;
  final PressSound? sound;

  /// A tap while it isn't [enabled] (the shop's "can't afford").
  final VoidCallback? onDisabledTap;
  final EdgeInsets padding;
  final double? width;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final live = enabled && onTap != null;
    final depth = live && !flat ? this.depth : 0.0;
    final shade = Color.lerp(color, Colors.black, 0.3)!;
    return Pressable(
      onTap: live ? onTap : null,
      sound: sound,
      onDisabledTap: onDisabledTap,
      builder: (_, down) => Padding(
        padding: EdgeInsets.only(bottom: this.depth),
        child: AnimatedContainer(
          duration: Motion.press,
          width: width,
          height: height,
          // Flat, it sits where a pressed tile would.
          transform: Matrix4.translationValues(
            0,
            flat ? this.depth : (down ? depth : 0),
            0,
          ),
          padding: padding,
          decoration: BoxDecoration(
            color: live || flat ? color : Palette.creamDeep,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 3),
            boxShadow: down || depth == 0
                ? const []
                : [BoxShadow(color: shade, offset: Offset(0, depth))],
          ),
          child: child,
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
    this.sound = PressSound.press,
    this.onDisabledTap,
    this.focusNode,
  });

  final String label;
  final IconData? icon;

  /// Given, the button can take focus (and the screen reader's with it),
  /// e.g. to move there when it appears.
  final FocusNode? focusNode;

  /// [PressSound.primary] for the main button of a screen.
  final PressSound sound;

  /// A tap while it isn't [enabled]: say why nothing happens.
  final VoidCallback? onDisabledTap;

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
    final node = w.focusNode;
    final button = Semantics(
      container: true,
      button: true,
      enabled: w.enabled,
      focusable: node != null,
      focused: node?.hasFocus,
      label: _busy
          ? (w.busyLabel ?? w.semanticLabel ?? w.label)
          : (w.semanticLabel ?? w.label),
      excludeSemantics: true,
      child: _Chunky(
        color: w.color,
        depth: w.big ? 7 : (w.compact ? 4 : 5),
        enabled: w.enabled,
        // Busy, a tap does nothing: no click either.
        sound: _busy ? null : w.sound,
        onDisabledTap: w.onDisabledTap,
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
    if (node == null) return button;
    return Focus(
      focusNode: node,
      onFocusChange: (_) => setState(() {}),
      child: button,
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
  const QuietButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.sound = PressSound.press,
  });

  final String label;
  final VoidCallback onPressed;

  /// [PressSound.back] when it dismisses ("Not now").
  final PressSound sound;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    child: Pressable(
      sound: sound,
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
  const GoalPips({super.key, required this.done, this.pop = false});

  final List<bool> done;

  /// A pip that fills pops (1.4 to 1, 400 ms); off with reduce motion.
  final bool pop;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, d) in done.indexed) ...[
        if (i > 0) const SizedBox(width: 3),
        _Pip(done: d, pop: pop && !reduceMotionOf(context)),
      ],
    ],
  );
}

class _Pip extends StatefulWidget {
  const _Pip({required this.done, required this.pop});

  final bool done;
  final bool pop;

  @override
  State<_Pip> createState() => _PipState();
}

class _PipState extends State<_Pip> with SingleTickerProviderStateMixin {
  static const _popTime = Duration(milliseconds: 400);

  late final _pop = AnimationController(
    vsync: this,
    duration: _popTime,
    value: 1,
  );
  late final _scale = Tween(
    begin: 1.4,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _pop, curve: Curves.elasticOut));

  @override
  void didUpdateWidget(_Pip old) {
    super.didUpdateWidget(old);
    if (widget.pop && widget.done && !old.done) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.done;
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: 14,
        height: 4,
        decoration: BoxDecoration(
          color: d ? Palette.success : Palette.creamDeep,
          borderRadius: BorderRadius.circular(2),
          border: d ? null : Border.all(color: Palette.uiInk, width: 1),
        ),
      ),
    );
  }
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
    this.sound = PressSound.press,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  /// [PressSound.back] for ✕ and back.
  final PressSound sound;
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
      child: Pressable(
        sound: sound,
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

/// What a [SkillButton]'s price foot says.
enum SkillTileState { canBuy, short, max }

/// A skill's chunky tile (building-skills spec): its tint, icon, name and
/// level, over a price foot (gold to buy, `locked` with a padlock when
/// short, MAX at the top level). 96 tall, as wide as its row gives it.
/// Tapping it calls [onTap] in every state but max; the state's motion is
/// the owner's to start with [SkillButtonState.pop], `shake` and `pulse`.
class SkillButton extends StatefulWidget {
  const SkillButton({
    super.key,
    required this.tint,
    required this.icon,
    required this.name,
    required this.level,
    required this.price,
    required this.state,
    required this.semanticLabel,
    required this.onTap,
    this.sizedLike,
    this.footKey,
    this.enabled = true,
    this.breathe = false,
  });

  static const height = 96.0;
  static const _depth = 5.0;
  static const _foot = 24.0;
  static const _textStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w900,
    height: 1.2,
    color: Palette.uiInk,
  );

  final Color tint;
  final Widget icon;
  final String name;
  final int level;

  /// The price shown, null at max.
  final int? price;
  final SkillTileState state;
  final String semanticLabel;
  final VoidCallback onTap;

  /// The longest name of the row: all tiles scale their text the same.
  final String? sizedLike;

  /// On the price foot, where a purchase's coins fly to.
  final Key? footKey;

  /// False until it can be used (the save is loading): drawn disabled, no
  /// taps.
  final bool enabled;

  /// The coach mark points here: the tile breathes on the pulse loop
  /// inside a gold ring. When it stops, the beat finishes and the ring
  /// fades out.
  final bool breathe;

  @override
  State<SkillButton> createState() => SkillButtonState();
}

class SkillButtonState extends State<SkillButton>
    with TickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final _pulse = AnimationController(vsync: this, duration: Motion.pulse);
  late final _breath = AnimationController(vsync: this, duration: Motion.pulse);
  bool _flashing = false;
  Timer? _flashTimer;

  /// The level went down (the reset after a clear): it rolls the other way.
  bool _down = false;

  @override
  void didUpdateWidget(SkillButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.level != oldWidget.level) {
      _down = widget.level < oldWidget.level;
    }
    if (widget.breathe != oldWidget.breathe) _syncBreath();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBreath();
  }

  void _syncBreath() {
    if (widget.breathe && !reduceMotionOf(context)) {
      if (!_breath.isAnimating) _breath.repeat();
    } else if (_breath.isAnimating) {
      // The current beat finishes, then it stops.
      _breath.animateTo(1).whenCompleteOrCancel(() {
        if (mounted) _breath.value = 0;
      });
    }
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _pop.dispose();
    _shake.dispose();
    _pulse.dispose();
    _breath.dispose();
    super.dispose();
  }

  /// A level bought: the tile pops and its border flashes gold.
  void pop() {
    setState(() => _flashing = true);
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _flashing = false);
    });
    if (!reduceMotionOf(context)) _pop.forward(from: 0);
  }

  /// Coins short: two sideways cycles of ±4.
  void shake() {
    if (!reduceMotionOf(context)) _shake.forward(from: 0);
  }

  /// One attention pulse (the suggested skill on game over).
  void pulse() {
    if (!reduceMotionOf(context)) _pulse.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final reduce = reduceMotionOf(context);
    final tile = _Chunky(
      color: w.tint,
      depth: SkillButton._depth,
      flat: w.state != SkillTileState.canBuy,
      borderColor: _flashing ? Palette.uiGold : Palette.uiInk,
      // Short, the owner says why on the tap (`cant_afford`); no click.
      sound: w.state == SkillTileState.canBuy ? PressSound.press : null,
      onTap: w.state == SkillTileState.max || !w.enabled ? null : w.onTap,
      enabled: w.state != SkillTileState.max && w.enabled,
      height: SkillButton.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          children: [
            Expanded(child: _top(reduce)),
            Container(height: 2, color: Palette.uiInk),
            KeyedSubtree(key: w.footKey, child: _foot(reduce)),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      button: w.state != SkillTileState.max,
      enabled: w.enabled,
      label: w.semanticLabel,
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: CoinChip.maxTextScale,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pop, _shake, _pulse, _breath]),
          builder: (_, child) {
            final pop = _pop.isAnimating
                ? 1 + 0.1 * math.sin(math.pi * _pop.value)
                : 1.0;
            final pulse = _pulse.isAnimating
                ? 1 + 0.06 * math.sin(math.pi * _pulse.value)
                : 1.0;
            // A buy or a shake plays over the breath, which pauses for it.
            final beat = Curves.easeInOut.transform(_breath.value);
            final breath = _pop.isAnimating || _shake.isAnimating
                ? 1.0
                : 1 + 0.06 * math.sin(math.pi * beat);
            final dx = 4 * math.sin(_shake.value * 4 * math.pi);
            final ring = _breath.isAnimating
                ? 0.3 + 0.7 * math.sin(math.pi * beat)
                : 1.0;
            return Transform.translate(
              offset: Offset(dx, 0),
              child: Transform.scale(
                scale: pop * pulse * breath,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    child!,
                    Positioned(
                      left: -_ringOut,
                      top: -_ringOut,
                      right: -_ringOut,
                      bottom: -_ringOut,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: w.breathe ? 1 : 0,
                          duration: Motion.small,
                          child: Opacity(
                            opacity: ring,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  18 + _ringOut,
                                ),
                                border: Border.all(
                                  color: Palette.uiGold,
                                  width: _ringWidth,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          child: tile,
        ),
      ),
    );
  }

  Widget _top(bool reduce) {
    final w = widget;
    final level = Text(
      'Lv ${w.level}',
      key: ValueKey(w.level),
      maxLines: 1,
      style: SkillButton._textStyle.copyWith(
        fontWeight: FontWeight.w800,
        color: Palette.uiInk.withValues(alpha: 0.7),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: _nameWidth(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 6),
              SizedBox(height: 24, child: Center(child: w.icon)),
              const SizedBox(height: 2),
              Text(
                w.name,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: SkillButton._textStyle,
              ),
              AnimatedSwitcher(
                duration: reduce ? Motion.small : _rollTime,
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeOut,
                transitionBuilder: reduce ? _fade : _roll,
                child: level,
              ),
              const SizedBox(height: 3),
            ],
          ),
        ),
      ),
    );
  }

  static const _rollTime = Duration(milliseconds: 200);

  /// The coach mark's ring: 2 outside the tile's ink border, 3 wide.
  static const _ringWidth = 3.0;
  static const _ringOut = 2.0 + _ringWidth;

  static Widget _fade(Widget child, Animation<double> a) =>
      FadeTransition(opacity: a, child: child);

  /// The new level rises in as the old one goes up and out (down and out
  /// when it went down).
  Widget _roll(Widget child, Animation<double> a) {
    final incoming = child.key == ValueKey(widget.level);
    final dir = _down ? -1.0 : 1.0;
    final from = Offset(0, (incoming ? 0.5 : -0.5) * dir);
    return ClipRect(
      child: SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(a),
        child: FadeTransition(opacity: a, child: child),
      ),
    );
  }

  Widget _foot(bool reduce) {
    final w = widget;
    final (Color color, Widget content) = switch (w.state) {
      SkillTileState.max => (
        Palette.success,
        const Text('MAX', key: ValueKey('max'), style: SkillButton._textStyle),
      ),
      SkillTileState.canBuy || SkillTileState.short => (
        w.state == SkillTileState.short ? Palette.locked : Palette.uiGold,
        Row(
          key: ValueKey((w.price, w.state)),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (w.state == SkillTileState.short) ...[
              const Icon(Icons.lock_rounded, size: 12, color: Palette.uiInk),
              const SizedBox(width: 2),
            ],
            const CoinIcon(size: 14),
            const SizedBox(width: 4),
            Text(formatCount(w.price ?? 0), style: SkillButton._textStyle),
          ],
        ),
      ),
    };
    return AnimatedContainer(
      duration: Motion.small,
      height: SkillButton._foot,
      color: color,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AnimatedSwitcher(duration: Motion.small, child: content),
      ),
    );
  }

  double _nameWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: widget.sizedLike ?? widget.name,
        style: DefaultTextStyle.of(context).style.merge(SkillButton._textStyle),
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

/// How big a [CoinFly] shower is: it grows with the amount (menu spec,
/// `CoinFly`).
enum CoinTier {
  tiny(coins: 3, size: 16, gapMs: 40, flightMs: 350, spread: 0),
  small(coins: 6, size: 22, gapMs: 50, flightMs: 450, spread: 8),
  medium(coins: 10, size: 22, gapMs: 45, flightMs: 450, spread: 12),
  big(coins: 14, size: 24, gapMs: 40, flightMs: 500, spread: 16),
  huge(coins: 20, size: 24, gapMs: 35, flightMs: 550, spread: 24);

  const CoinTier({
    required this.coins,
    required this.size,
    required this.gapMs,
    required this.flightMs,
    required this.spread,
  });

  /// How many coins fly.
  final int coins;
  final double size;

  /// Between two coins leaving.
  final int gapMs;

  /// Each coin's flight.
  final int flightMs;

  /// How far, at most, a coin's start is moved from the source's centre.
  final double spread;

  static CoinTier forAmount(int amount) => amount <= 10
      ? tiny
      : amount < 100
      ? small
      : amount < 500
      ? medium
      : amount < 1500
      ? big
      : huge;

  /// The last landing gives the chip its bigger bump and the sparkles.
  bool get grandFinish => this == big || this == huge;
}

/// The curve a [CoinFly] coin follows.
enum CoinPath {
  /// Bends 80 pt upward and speeds up into the chip (`easeInCubic`).
  arc,

  /// Close calls: leaves fast toward the chip's side and slows down near it
  /// (`easeOutCubic`; control point: the chip's x, 120 above the start), so
  /// it clears the climber's column at once.
  swerve,
}

/// The coins a [CoinChip]'s total already holds but doesn't show yet: they
/// land with a [CoinFly] flight, or all at once. The chip shows its total
/// minus [inAir], so coins gained otherwise (a pickup) still show at once
/// and the last landing ends on the exact total.
class CoinLedger {
  final _waiting = <CoinsInAir>[];

  /// The chip showing this ledger: told when coins land, with how long the
  /// chip counts up.
  void Function(Duration countUp)? _onLand;

  /// Coins in the total that aren't shown yet.
  int get inAir {
    var n = 0;
    for (var i = 0; i < _waiting.length; i++) {
      n += _waiting[i].left;
    }
    return n;
  }

  /// [amount] coins are in the chip's total, or join it in this same turn
  /// (before the next frame): the chip keeps not showing them until they
  /// land.
  CoinsInAir reserve(int amount) {
    final coins = CoinsInAir._(this, math.max(0, amount));
    if (!coins.isDone) _waiting.add(coins);
    return coins;
  }

  /// Every coin lands now: the chip shows the exact total with one bump and
  /// no sound, counting up over [countUp].
  void landAll({Duration countUp = Duration.zero}) =>
      _landWhere((_) => true, countUp);

  /// Only the coins already flying land now; reserved coins whose flight
  /// hasn't started keep waiting for it.
  void landFlying() => _landWhere((c) => c.isFlying, Duration.zero);

  void _landWhere(bool Function(CoinsInAir) which, Duration countUp) {
    var landed = false;
    for (final c in _waiting) {
      if (!which(c)) continue;
      c._landed = c._amount;
      landed = true;
    }
    if (!landed) return;
    _waiting.removeWhere((c) => c.isDone);
    _onLand?.call(countUp);
  }

  void _land(CoinsInAir coins, int n, Duration countUp) {
    coins._landed = math.min(coins._amount, coins._landed + n);
    if (coins.isDone) _waiting.remove(coins);
    _onLand?.call(countUp);
  }
}

/// One reward's coins on a [CoinLedger]: waiting for their flight, flying,
/// or landed.
class CoinsInAir {
  CoinsInAir._(this._ledger, this._amount);

  final CoinLedger _ledger;
  int _amount;
  int _landed = 0;
  bool _flying = false;

  int get amount => _amount;
  int get left => _amount - _landed;
  bool get isDone => left <= 0;
  bool get isFlying => _flying && !isDone;

  /// [n] more coins join these before they fly (a supporter's ×2 joins the
  /// game-over bank), in the same turn as they join the chip's total.
  void grow(int n) {
    assert(!_flying, 'coins already flying cannot grow');
    if (n <= 0) return;
    if (isDone) _ledger._waiting.add(this);
    _amount += n;
  }

  /// What is left lands now, counting up over [countUp].
  void landNow({Duration countUp = Duration.zero}) {
    if (!isDone) _ledger._land(this, left, countUp);
  }
}

/// A coin count that animates: it counts down on spends (300 ms), bumps on
/// each gain, and shows its [coins] minus the coins of its [ledger] still in
/// the air, which [CoinFly] lands coin by coin.
///
/// [CoinChip] puts it in a chip; [CoinChip.plain] shows "+46" with no
/// chip, for the game-over coins row.
class CoinChip extends StatefulWidget {
  const CoinChip({
    super.key,
    required this.coins,
    this.spinEvery = 0,
    this.gainTime = Duration.zero,
    this.ledger,
  }) : plain = false,
       prefix = '',
       countSound = false;

  /// With [countSound], a gain that counts up ticks as it counts and ends
  /// with a cha-ching (the game-over coins).
  const CoinChip.plain({
    super.key,
    required this.coins,
    this.prefix = '+',
    this.gainTime = const Duration(milliseconds: 400),
    this.countSound = false,
  }) : plain = true,
       spinEvery = 0,
       ledger = null;

  final int coins;

  /// The coin icon spins once every this many coins gained (0: never).
  final int spinEvery;

  /// How long a gain counts up; zero shows it at once.
  final Duration gainTime;
  final bool plain;
  final String prefix;
  final bool countSound;

  /// Where the coins not shown yet are kept, when the screen reserves them
  /// before the chip exists (the game-over balance) or lands them all when
  /// the climb stops (the HUD). The chip has its own otherwise.
  final CoinLedger? ledger;

  /// Its text never grows past this scale.
  static const maxTextScale = 1.3;

  @override
  State<CoinChip> createState() => CoinChipState();
}

class CoinChipState extends State<CoinChip> with TickerProviderStateMixin {
  static const _spendTime = Duration(milliseconds: 300);
  static const _maxCoinsInAir = 24;
  static const _maxCoinSounds = 8;

  late final CoinLedger ledger = widget.ledger ?? CoinLedger();
  late final AnimationController _count;
  late final AnimationController _bump;
  late final AnimationController _spin;
  late final AnimationController _shine;
  late int _from = _target;
  late int _to = _target;

  /// The bump of the last coin of a big or huge flight.
  bool _bigBump = false;
  double _bumpScale = 0.18;

  /// Coins that landed with a count-up before the chip saw them in
  /// [widget.coins]: that gain counts up over this.
  Duration? _nextGainTime;

  /// The number on screen now.
  int get _shown =>
      (_from +
              (_to - _from) *
                  Curves.easeOutCubic.transform(_count.value.clamp(0, 1)))
          .round();

  int get _target => math.max(0, widget.coins - ledger.inAir);

  @override
  void initState() {
    super.initState();
    ledger._onLand = _onLanded;
    _count = AnimationController(vsync: this)
      ..addListener(_onCount)
      ..addStatusListener(_onCountStatus);
    _bump = AnimationController(vsync: this);
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _shine = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _flightTicker = createTicker(_onFlightTick);
    _tagIn = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _tagOut = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..addStatusListener(_onTagOut);
  }

  @override
  void dispose() {
    if (ledger._onLand == _onLanded) ledger._onLand = null;
    _endAllFlights();
    _flightTicker.dispose();
    _removeTag();
    _tagHold?.cancel();
    _tagIn.dispose();
    _tagOut.dispose();
    _tagAmount.dispose();
    _repaint.dispose();
    _count.dispose();
    _bump.dispose();
    _spin.dispose();
    _shine.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CoinChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _target;
    if (target == _to) return;
    final gain = target > _to;
    _countTo(
      target,
      gain ? _nextGainTime ?? widget.gainTime : _spendTime,
      gain: gain,
    );
    _nextGainTime = null;
  }

  void _onLanded(Duration countUp) {
    if (!mounted) return;
    _dropLandedFlights();
    final target = _target;
    if (target == _to) {
      // The total hasn't reached the chip yet (it does in this frame).
      if (countUp > Duration.zero) {
        _nextGainTime = countUp;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _nextGainTime = null,
        );
      }
      return;
    }
    setState(() => _countTo(target, countUp, gain: target > _to));
  }

  /// A gain counting up with [CoinChip.countSound]: the number last
  /// ticked for, or null when not ticking.
  int? _ticked;

  void _onCount() {
    final ticked = _ticked;
    if (ticked == null) return;
    final shown = _shown;
    if (shown == ticked) return;
    _ticked = shown;
    FeedbackScope.of(context)?.countTick(_count.value);
  }

  void _onCountStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _ticked == null) return;
    _ticked = null;
    FeedbackScope.of(context)?.play(Sfx.chaChing);
  }

  void _countTo(int target, Duration time, {required bool gain}) {
    final start = _shown;
    _ticked = gain && widget.countSound ? start : null;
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
      // At once: no ticks, the cha-ching only.
      if (_ticked != null) _onCountStatus(AnimationStatus.completed);
      _count.value = 1;
    } else {
      _count
        ..duration = time
        ..forward(from: 0);
    }
  }

  void _bumpOnce() {
    if (reduceMotionOf(context)) return;
    _bumpScale = _bigBump ? 0.3 : 0.18;
    _bump
      ..duration = Duration(milliseconds: _bigBump ? 220 : 140)
      ..forward(from: 0);
  }

  // ------------------------------------------------------------ flights

  late final Ticker _flightTicker;
  final _flights = <_Flight>[];
  final _repaint = _Repaint();
  OverlayEntry? _flightLayer;
  double _nowMs = 0;

  /// Coins drawn in the air now.
  int get _coinsFlying {
    var n = 0;
    for (final f in _flights) {
      n += f.tier.coins - f.landed;
    }
    return n;
  }

  Future<void> _fly(_Flight f, BuildContext context) {
    // Too many coins in the air: the oldest flights land at once.
    while (_flights.isNotEmpty &&
        _coinsFlying + f.tier.coins > _maxCoinsInAir) {
      final oldest = _flights.first;
      oldest.coins?.landNow();
      _endFlight(oldest);
    }
    f.coins?._flying = true;
    f.startMs = _nowMs;
    _flights.add(f);
    if (_flightLayer == null) {
      final layer = _flightLayer = OverlayEntry(
        builder: (_) => IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: SizedBox.expand(
                child: CustomPaint(painter: _FlightPainter(this)),
              ),
            ),
          ),
        ),
      );
      Overlay.of(context, rootOverlay: true).insert(layer);
    }
    if (!_flightTicker.isActive) {
      _nowMs = 0;
      f.startMs = 0;
      _flightTicker.start();
    }
    return f.done.future;
  }

  void _onFlightTick(Duration elapsed) {
    _nowMs = elapsed.inMicroseconds / 1000;
    // A landing can end flights (this one or others): the index moves on
    // only while this flight is still in its place, so none is skipped.
    var i = 0;
    while (i < _flights.length) {
      final f = _flights[i];
      final ms = _nowMs - f.startMs;
      while (f.landed < f.tier.coins &&
          ms >= f.landed * f.tier.gapMs + f.tier.flightMs) {
        _landCoin(f);
        if (!_flights.contains(f)) break;
      }
      if (i < _flights.length && identical(_flights[i], f)) i++;
    }
    _dropLandedFlights();
    if (_flights.isEmpty) {
      _flightTicker.stop();
      _flightLayer?.remove();
      _flightLayer = null;
    } else {
      _repaint.ping();
    }
  }

  void _landCoin(_Flight f) {
    final i = f.landed++;
    final n = f.tier.coins;
    final last = f.landed == n;
    final coins = f.coins;
    if (coins == null) {
      if (last) _endFlight(f);
      return;
    }
    if (i == 0 && f.tag) _tagAdd(f.amount);
    final feedback = f.feedback;
    if (f.sound && feedback != null && _soundOn(i, f.tier)) feedback.coin();
    if (last) {
      if (feedback != null) {
        if (f.tier == CoinTier.big) feedback.haptic(HapticLevel.light);
        if (f.tier == CoinTier.huge) feedback.haptic(HapticLevel.medium);
      }
      _bigBump = f.tier.grandFinish;
      if (_bigBump && !reduceMotionOf(context)) _shine.forward(from: 0);
      coins.landNow();
      _bigBump = false;
    } else {
      final share = f.amount * (i + 1) ~/ n - f.amount * i ~/ n;
      if (share > 0) coins._ledger._land(coins, share, Duration.zero);
    }
  }

  /// The coin sound on at most 8 landings, spread over the flight; a tiny
  /// flight plays it once, on its last landing.
  static bool _soundOn(int i, CoinTier tier) {
    final n = tier.coins;
    if (tier == CoinTier.tiny) return i == n - 1;
    if (n <= _maxCoinSounds) return true;
    return (i + 1) * _maxCoinSounds ~/ n != i * _maxCoinSounds ~/ n;
  }

  /// Flights whose coins have all landed (by themselves or at once) end.
  void _dropLandedFlights() {
    for (var i = _flights.length - 1; i >= 0; i--) {
      final f = _flights[i];
      final over = f.coins?.isDone ?? f.landed >= f.tier.coins;
      if (over) _endFlight(f);
    }
  }

  void _endFlight(_Flight f) {
    if (!_flights.remove(f)) return;
    f.coins?._flying = false;
    if (f.tag && f.landed > 0) _tagRelease();
    f.done.complete();
  }

  void _endAllFlights() {
    for (final f in [..._flights]) {
      _flights.remove(f);
      f.coins?._flying = false;
      f.done.complete();
    }
    _flightLayer?.remove();
    _flightLayer = null;
  }

  // ------------------------------------------------------------ gain tag

  late final AnimationController _tagIn;
  late final AnimationController _tagOut;
  final _tagAmount = ValueNotifier(0);
  OverlayEntry? _tagEntry;
  int _taggedFlights = 0;
  Timer? _tagHold;
  static const _tagReduceHold = Duration(milliseconds: 800);

  /// A flight's first coin landed: "+[amount]" joins the tag beside the
  /// chip, which holds until the last tagged flight has landed.
  void _tagAdd(int amount) {
    _showTag(amount);
    _taggedFlights++;
  }

  void _tagRelease() {
    _taggedFlights = math.max(0, _taggedFlights - 1);
    if (_taggedFlights == 0) _tagOut.forward(from: 0);
  }

  /// No flight (reduce motion): the tag fades in, holds, and fades out.
  void _tagFlash(int amount) {
    _showTag(amount);
    _tagHold = Timer(_tagReduceHold, () {
      if (mounted && _taggedFlights == 0) _tagOut.forward(from: 0);
    });
  }

  void _showTag(int amount) {
    _tagHold?.cancel();
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    if (_tagEntry == null) {
      _tagAmount.value = 0;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final width = MediaQuery.sizeOf(context).width;
      final entry = _tagEntry = OverlayEntry(
        builder: (context) => _GainTag(
          chip: rect,
          screenWidth: width,
          amount: _tagAmount,
          fadeIn: _tagIn,
          out: _tagOut,
          rise: !reduceMotionOf(this.context),
        ),
      );
      Overlay.of(context, rootOverlay: true).insert(entry);
      _tagIn.forward(from: 0);
    }
    _tagOut.value = 0;
    _tagAmount.value += amount;
  }

  void _onTagOut(AnimationStatus s) {
    if (s == AnimationStatus.completed) _removeTag();
  }

  void _removeTag() {
    _tagEntry?.remove();
    _tagEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    final iconSize = widget.plain ? 22.0 : 20.0;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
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
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _ShinePainter(_shine)),
              ),
            ),
          ],
        ),
        const SizedBox(width: 6),
        AnimatedBuilder(
          animation: _count,
          builder: (_, _) => Text(
            '${widget.prefix}${formatCount(_shown)}',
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
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CoinChip.maxTextScale,
      child: Semantics(
        container: true,
        label: coinsSpoken(widget.coins),
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _bump,
          builder: (_, child) => Transform.scale(
            scale: 1 + _bumpScale * math.sin(_bump.value * math.pi),
            child: child,
          ),
          child: widget.plain ? content : StatChip(child: content),
        ),
      ),
    );
  }
}

/// One shower of coins between two points.
class _Flight {
  _Flight({
    required this.coins,
    required this.tier,
    required this.path,
    required this.from,
    required this.to,
    required this.sound,
    required this.tag,
    required this.feedback,
  }) : amount = coins?.left ?? 0;

  /// The coins it lands; null for a spend (out of the chip).
  final CoinsInAir? coins;
  final int amount;
  final CoinTier tier;
  final CoinPath path;
  final Offset from;
  final Offset to;
  final bool sound;
  final bool tag;
  final GameFeedback? feedback;
  final done = Completer<void>();
  double startMs = 0;
  int landed = 0;
}

class _Repaint extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Draws every coin of a chip's flights, with no allocation per frame:
/// one coin shape, moved and scaled.
class _FlightPainter extends CustomPainter {
  _FlightPainter(this.chip) : super(repaint: chip._repaint);

  final CoinChipState chip;

  static const _unit = 22.0;
  static final _fill = Paint()..color = Palette.coin;
  static final _edge = Paint()
    ..color = Palette.coinEdge
    ..style = PaintingStyle.stroke
    ..strokeWidth = _unit * 0.12;
  static final _bar = Paint()..color = Palette.coinEdge;
  static final _barRect = Rect.fromCenter(
    center: Offset.zero,
    width: _unit * 0.16,
    height: _unit * 0.45,
  );

  /// Each coin's fixed start offset, as a fraction of the tier's spread:
  /// the same every time, so the coins leave as a shower.
  static final _spread = () {
    final s = Float64List(CoinTier.huge.coins * 2);
    for (var i = 0; i < CoinTier.huge.coins; i++) {
      final angle = i * 2.39996; // the golden angle
      final r = math.sqrt((i + 0.5) / CoinTier.huge.coins);
      s[i * 2] = r * math.cos(angle);
      s[i * 2 + 1] = r * math.sin(angle);
    }
    return s;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final now = chip._nowMs;
    final flights = chip._flights;
    for (var k = 0; k < flights.length; k++) {
      final f = flights[k];
      final tier = f.tier;
      final scale = tier.size / _unit;
      for (var i = f.landed; i < tier.coins; i++) {
        final p = (now - f.startMs - i * tier.gapMs) / tier.flightMs;
        if (p <= 0 || p >= 1) continue;
        final ax = f.from.dx + _spread[i * 2] * tier.spread;
        final ay = f.from.dy + _spread[i * 2 + 1] * tier.spread;
        final bx = f.to.dx;
        final by = f.to.dy;
        final double cx;
        final double cy;
        final double t;
        switch (f.path) {
          case CoinPath.arc:
            cx = (ax + bx) / 2;
            cy = math.min(ay, by) - 80;
            t = Curves.easeInCubic.transform(p);
          case CoinPath.swerve:
            cx = bx;
            cy = ay - 120;
            t = Curves.easeOutCubic.transform(p);
        }
        final u = 1 - t;
        final x = ax * u * u + cx * 2 * u * t + bx * t * t;
        final y = ay * u * u + cy * 2 * u * t + by * t * t;
        canvas
          ..save()
          ..translate(x, y)
          ..scale(scale)
          ..drawCircle(Offset.zero, _unit / 2, _fill)
          ..drawCircle(Offset.zero, _unit / 2 - _unit * 0.06, _edge)
          ..drawRect(_barRect, _bar)
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_FlightPainter old) => old.chip != chip;
}

/// The 6 sparkles that fly out of the chip's coin when a big or huge
/// flight lands.
class _ShinePainter extends CustomPainter {
  _ShinePainter(this.t) : super(repaint: t);

  final Animation<double> t;
  static final _paint = Paint()
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= 0 || v >= 1) return;
    _paint.color = Palette.coinShine.withValues(alpha: 1 - v);
    final c = size.center(Offset.zero);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final d = size.width / 2 + 14 * v;
      final p = c + Offset(math.cos(a), math.sin(a)) * d;
      canvas
        ..drawLine(p.translate(-3, 0), p.translate(3, 0), _paint)
        ..drawLine(p.translate(0, -3), p.translate(0, 3), _paint);
    }
  }

  @override
  bool shouldRepaint(_ShinePainter old) => old.t != t;
}

/// "+{n}" beside a chip, on its side toward the screen's centre, while its
/// coins land; then it rises 16 and fades out.
class _GainTag extends StatelessWidget {
  const _GainTag({
    required this.chip,
    required this.screenWidth,
    required this.amount,
    required this.fadeIn,
    required this.out,
    required this.rise,
  });

  final Rect chip;
  final double screenWidth;
  final ValueListenable<int> amount;
  final Animation<double> fadeIn;
  final Animation<double> out;
  final bool rise;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final onRight = chip.center.dx > screenWidth / 2;
    return Positioned(
      top: chip.top,
      height: chip.height,
      left: onRight ? null : chip.right + _gap,
      right: onRight ? screenWidth - chip.left + _gap : null,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: CoinChip.maxTextScale,
            child: Center(
              child: AnimatedBuilder(
                animation: Listenable.merge([fadeIn, out, amount]),
                builder: (_, _) => Opacity(
                  opacity: (fadeIn.value * (1 - out.value)).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, rise ? -16 * out.value : 0),
                    child: OutlinedText(
                      '+${formatCount(amount.value)}',
                      size: 20,
                      stroke: 4,
                      color: Palette.uiGold,
                    ),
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

/// Flies coins between a rectangle and a [CoinChip].
abstract final class CoinFly {
  /// With reduce motion (or nowhere to fly from) the chip counts up.
  static const countUp = Duration(milliseconds: 400);

  /// Applies [commit] (which banks the coins and returns how many), then
  /// flies them from [from] into [chip], the shower sized by the amount
  /// ([CoinTier]).
  static Future<void> toChip(
    BuildContext context, {
    required Rect? from,
    required GlobalKey<CoinChipState> chip,
    required int Function() commit,
  }) {
    final state = chip.currentState;
    final amount = commit();
    if (state == null || amount <= 0) return Future.value();
    return launch(
      context,
      state.ledger.reserve(amount),
      from: from,
      chip: chip,
    );
  }

  /// Flies [coins], already reserved on [chip]'s ledger, from [from] into
  /// it; each landing bumps the chip and adds its share, the last one lands
  /// on the exact total. With reduce motion, no [from], or the chip not
  /// fully on screen, there is no flight: they land now and the chip counts
  /// up over [countUp]. [tier] overrides the tier the amount picks.
  static Future<void> launch(
    BuildContext context,
    CoinsInAir coins, {
    required Rect? from,
    required GlobalKey<CoinChipState> chip,
    CoinPath path = CoinPath.arc,
    CoinTier? tier,
    bool sound = true,
    bool tag = true,
  }) {
    if (coins.isDone || coins.isFlying) return Future.value();
    final state = chip.currentState;
    final to = rectOf(chip);
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    if (state == null ||
        to == null ||
        from == null ||
        !_contains(screen, to) ||
        reduceMotionOf(context)) {
      coins.landNow(countUp: countUp);
      if (tag && state != null && state.mounted) state._tagFlash(coins.amount);
      return Future.value();
    }
    return state._fly(
      _Flight(
        coins: coins,
        tier: tier ?? CoinTier.forAmount(coins.left),
        path: path,
        from: from.center,
        to: to.center,
        sound: sound,
        tag: tag,
        feedback: FeedbackScope.of(context),
      ),
      context,
    );
  }

  /// Flies coins out of [chip] to [to] (a purchase of [amount]). The chip
  /// counts down by itself.
  static Future<void> fromChip(
    BuildContext context, {
    required GlobalKey<CoinChipState> chip,
    required Rect? to,
    int amount = 0,
  }) {
    final state = chip.currentState;
    final from = rectOf(chip);
    if (state == null || from == null || to == null) return Future.value();
    if (reduceMotionOf(context)) return Future.value();
    return state._fly(
      _Flight(
        coins: null,
        tier: CoinTier.forAmount(amount),
        path: CoinPath.arc,
        from: from.center,
        to: to.center,
        sound: false,
        tag: false,
        feedback: null,
      ),
      context,
    );
  }

  static bool _contains(Rect outer, Rect inner) =>
      inner.left >= outer.left &&
      inner.top >= outer.top &&
      inner.right <= outer.right &&
      inner.bottom <= outer.bottom;
}

/// The global rectangle of the widget under [key], or null when it isn't
/// on screen.
Rect? rectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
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
    this.animate = true,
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
       count = null,
       animate = false;

  final double? value;
  final Animation<double>? driven;
  final bool compact;
  final double? height;
  final double? width;
  final Color fill;
  final Color completeFill;

  /// The trailing count, e.g. "87 / 150".
  final String? count;

  /// Animates to each new value; false follows it at once (a bar that
  /// moves continuously, like the HUD's climb progress).
  final bool animate;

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
    if (!widget.animate || reduceMotionOf(context)) {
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
/// and one control for the screen reader ("Sound effects, on"). It clicks
/// on finger down (turning Sound effects on, the feedback service plays
/// the click as the preview) and a change plays a haptic, after it is
/// saved, so turning vibration on is its own preview.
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
      child: Pressable(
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
    FeedbackScope.of(context)?.haptic(haptic);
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
    child: Pressable(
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

/// Sheets, dialogs and panels whoosh in as they open and out as they
/// close, and a tap on the scrim that closes one plays the back sound.
mixin SheetSounds<T> on ModalRoute<T> {
  GameFeedback? get feedback;

  /// A close whoosh waits for the end of this turn: when a route opens in
  /// the same turn (one screen swapped for another), only its open plays.
  static Timer? _pendingClose;

  @override
  TickerFuture didPush() {
    _pendingClose?.cancel();
    _pendingClose = null;
    feedback?.play(Sfx.sheetOpen);
    return super.didPush();
  }

  @override
  bool didPop(T? result) {
    final feedback = this.feedback;
    if (feedback != null) {
      _pendingClose?.cancel();
      _pendingClose = Timer(Duration.zero, () {
        _pendingClose = null;
        feedback.play(Sfx.sheetClose);
      });
    }
    return super.didPop(result);
  }

  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    if (!barrierDismissible) return barrier;
    return Listener(
      onPointerDown: (_) => feedback?.play(Sfx.uiBack),
      child: barrier,
    );
  }
}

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
    feedback: FeedbackScope.of(context),
  ),
);

class _AppDialogRoute<T> extends PopupRoute<T> with SheetSounds<T> {
  _AppDialogRoute({
    required this.builder,
    required this.dismissible,
    required this.reduce,
    required this.feedback,
  });

  final WidgetBuilder builder;
  final bool dismissible;
  final bool reduce;

  @override
  final GameFeedback? feedback;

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

// -------------------------------------------------------- full screens

/// A screen over the whole game (the shop, TROPHIES, the city map): the
/// world under the scrim; it rises 24 as it fades in and only fades out.
class FullScreenRoute<T> extends PageRoute<T> with SheetSounds<T> {
  FullScreenRoute({required this.builder, required this.feedback, this.reduce});

  final WidgetBuilder builder;

  @override
  final GameFeedback? feedback;

  /// Reduce motion as sampled when it was pushed; null reads it each
  /// frame.
  final bool? reduce;

  @override
  bool get opaque => false;

  @override
  Color get barrierColor => Palette.scrim;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => Motion.dialogIn;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildPage(context, animation, secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(context, animation, secondaryAnimation, child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    final fade = FadeTransition(opacity: curved, child: child);
    if ((reduce ?? reduceMotionOf(context)) ||
        animation.status == AnimationStatus.reverse) {
      return fade;
    }
    return AnimatedBuilder(
      animation: curved,
      child: fade,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 24 * (1 - curved.value)),
        child: child,
      ),
    );
  }
}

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
    this.line = '',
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
                if (line.isNotEmpty || trailing != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          line,
                          // A mission's description may take two lines.
                          maxLines: 2,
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

/// "×2" in a pill (the game over's and the stage reward's coins row): a `success` one with a check after a video, a gold one
/// with a star for a supporter.
class DoubleBadge extends StatelessWidget {
  const DoubleBadge({super.key, required this.supporter});

  final bool supporter;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: supporter ? Palette.uiGold : Palette.success,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.uiInk, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            supporter ? Icons.star_rounded : Icons.check_rounded,
            size: 16,
            color: Palette.uiInk,
          ),
          const SizedBox(width: 2),
          const Text(
            '×2',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Palette.uiInk,
              height: 1,
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------- coach mark

/// The one-time coach mark's speech bubble (first-run-tutorial spec,
/// Coach mark on the skills row): `uiGold`, a 3 px ink border, radius 16,
/// at most [maxWidth] wide, and a tail pointing at [pointAt] (x in this
/// widget's own width): up from its top edge, or down from its bottom
/// edge. The bubble centres on [pointAt], kept inside the width; the
/// tail's tip is the widget's top (or bottom) edge. Only the body takes
/// taps: [onTap] closes it, as the screen reader's dismiss does.
class CoachBubble extends StatelessWidget {
  const CoachBubble({
    super.key,
    required this.text,
    required this.pointAt,
    required this.tailUp,
    required this.onTap,
  });

  static const maxWidth = 220.0;
  static const tailWidth = 20.0;
  static const tailHeight = 10.0;
  static const radius = 16.0;

  /// The tail keeps this far from the bubble's corners.
  static const _tailInset = 20.0;
  static const _padding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
  static const _style = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    height: 1.25,
    color: Palette.uiInk,
  );

  final String text;
  final double pointAt;
  final bool tailUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: CoinChip.maxTextScale,
    child: LayoutBuilder(
      builder: (context, c) {
        final width = math.min(c.maxWidth, maxWidth);
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: DefaultTextStyle.of(context).style.merge(_style),
          ),
          textAlign: TextAlign.center,
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: TextDirection.ltr,
          textWidthBasis: TextWidthBasis.longestLine,
        )..layout(maxWidth: width - _padding.horizontal);
        final bubble = painter.width + _padding.horizontal;
        painter.dispose();
        final left = (pointAt - bubble / 2).clamp(0.0, c.maxWidth - bubble);
        final tail = (pointAt - left).clamp(
          _tailInset + tailWidth / 2,
          bubble - _tailInset - tailWidth / 2,
        );
        final body = Semantics(
          container: true,
          button: true,
          label: text,
          onDismiss: onTap,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Padding(
              padding: _padding,
              child: Text(text, textAlign: TextAlign.center, style: _style),
            ),
          ),
        );
        return Padding(
          padding: EdgeInsets.only(left: left),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: bubble,
              child: CustomPaint(
                painter: _BubblePainter(tailAt: tail, tailUp: tailUp),
                child: Padding(
                  padding: EdgeInsets.only(
                    top: tailUp ? tailHeight : 0,
                    bottom: tailUp ? 0 : tailHeight,
                  ),
                  child: body,
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// The bubble and its tail as one shape, with the panel's shadow.
class _BubblePainter extends CustomPainter {
  _BubblePainter({required this.tailAt, required this.tailUp});

  final double tailAt;
  final bool tailUp;

  static final _fill = Paint()..color = Palette.uiGold;
  static final _shadow = Paint()..color = const Color(0x55000000);
  static final _stroke = Paint()
    ..color = Palette.uiInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    const t = CoachBubble.tailHeight;
    const half = CoachBubble.tailWidth / 2;
    final top = tailUp ? t : 0.0;
    final bottom = size.height - (tailUp ? 0 : t);
    final body = RRect.fromLTRBR(
      1.5,
      top + 1.5,
      size.width - 1.5,
      bottom - 1.5,
      const Radius.circular(CoachBubble.radius),
    );
    final edge = tailUp ? body.top + 2 : body.bottom - 2;
    final tip = tailUp ? 0.0 : size.height;
    final tail = Path()
      ..moveTo(tailAt - half, edge)
      ..lineTo(tailAt + half, edge)
      ..lineTo(tailAt, tip)
      ..close();
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      tail,
    );
    canvas
      ..drawRRect(body.shift(const Offset(0, 8)), _shadow)
      ..drawPath(shape, _fill)
      ..drawPath(shape, _stroke);
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.tailAt != tailAt || old.tailUp != tailUp;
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

/// Falling paper rectangles: by default 24 for 1.2 s over the top of a
/// panel; [Confetti.world] 40 for 1.6 s over the whole screen. Nothing
/// with reduce motion.
class Confetti extends StatefulWidget {
  const Confetti({super.key})
    : pieces = 24,
      duration = const Duration(milliseconds: 1200),
      fall = 0.6;

  /// Over the whole world, for the rooftop.
  const Confetti.world({super.key})
    : pieces = 40,
      duration = const Duration(milliseconds: 1600),
      fall = 1.1;

  /// Over the whole screen, for a stage clear.
  const Confetti.big({super.key})
    : pieces = 80,
      duration = const Duration(milliseconds: 2400),
      fall = 1.1;

  final int pieces;
  final Duration duration;

  /// How far down the pieces fall, as a share of the height.
  final double fall;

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
  late final _pieces = List.generate(widget.pieces, (i) {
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
    _t = AnimationController(vsync: this, duration: widget.duration)..forward();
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
          painter: _ConfettiPainter(_t, _pieces, widget.fall),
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
  _ConfettiPainter(this.t, this.pieces, this.fall) : super(repaint: t);

  final Animation<double> t;
  final List<_Piece> pieces;
  final double fall;
  final _paint = Paint();
  static const _piece = Rect.fromLTWH(-3, -5, 6, 10);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final k = ((t.value - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      canvas
        ..save()
        ..translate(
          p.x * size.width + p.drift * k,
          -10 + k * size.height * fall,
        )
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

/// The season pill (buildings-and-stages spec, Season identity): the
/// season's icon and "Stage 2 · Autumn" on its chip tint. On the city map
/// and the stage-clear celebration; it scales its text down to fit.
class SeasonChip extends StatelessWidget {
  const SeasonChip({super.key, required this.stage});

  final int stage;

  @override
  Widget build(BuildContext context) {
    final look = seasonLook(Season.of(stage));
    return Center(
      child: Container(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: look.chip,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Palette.uiInk, width: 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(look.icon, size: 16, color: Palette.uiInk),
              const SizedBox(width: 6),
              Text(
                stageLine(stage),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Palette.uiInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The unlock burst: 16 gold and cream pieces fly out while the card
/// bounces (1 → 1.12 → 1).
class UnlockBurst extends StatelessWidget {
  const UnlockBurst({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotionOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (_, t, child) => CustomPaint(
        foregroundPainter: _BurstPainter(t),
        child: Transform.scale(
          scale: 1 + 0.12 * math.sin(Curves.elasticOut.transform(t) * math.pi),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);

  final double t;
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 16; i++) {
      final a = i * 2 * math.pi / 16;
      final d = 20 + 60 * t;
      _paint.color = (i.isEven ? Palette.uiGold : Palette.uiCream).withValues(
        alpha: 1 - t,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: c + Offset(math.cos(a), math.sin(a)) * d,
          width: 6,
          height: 6,
        ),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
