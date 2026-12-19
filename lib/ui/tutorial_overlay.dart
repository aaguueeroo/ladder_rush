import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/game_events.dart';
import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import '../game/tutorial.dart';
import 'design.dart';
import 'widgets.dart';

/// The first-run tutorial over the HUD: the prompt card with its progress
/// dots, the ghost hand showing the swipe, and Skip.
class TutorialOverlay extends StatefulWidget {
  const TutorialOverlay({super.key, required this.game});

  final LadderRushGame game;

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(vsync: this, duration: Motion.small)
    ..value = 1;
  late final StreamSubscription<GameEvent> _events;

  /// Every dot turns green before the overlay fades at the end.
  bool _finished = false;

  LadderRushGame get game => widget.game;

  @override
  void initState() {
    super.initState();
    _events = game.events.listen((e) {
      if (e is TutorialFinished) setState(() => _finished = true);
    });
  }

  @override
  void dispose() {
    _events.cancel();
    _fade.dispose();
    super.dispose();
  }

  void _skip() {
    _fade.reverse();
    game.skipTutorial();
  }

  /// The Skip pill's top, below the HUD's right column (from the safe area).
  static const _skipTop = 80.0;
  static const _skipHeight = 44.0;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // 22% down, but never under the Skip pill on short screens.
    final cardTop = math.max(
      size.height * 0.22,
      MediaQuery.paddingOf(context).top + _skipTop + _skipHeight + 12,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: kHudMaxTextScale,
      child: FadeTransition(
        opacity: _fade,
        child: Stack(
          children: [
            ValueListenableBuilder(
              valueListenable: game.tutorialPrompt,
              builder: (_, prompt, _) => _GhostHand(game: game, prompt: prompt),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: cardTop,
              child: IgnorePointer(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: ValueListenableBuilder(
                      valueListenable: game.tutorialPrompt,
                      builder: (_, prompt, _) => _PromptCard(
                        game: game,
                        prompt: prompt,
                        finished: _finished,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: _skipTop, right: 16),
                  child: _SkipPill(onTap: _skip),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkipPill extends StatelessWidget {
  const _SkipPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Skip tutorial',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: _TutorialOverlayState._skipHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Palette.uiInk.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Skip',
              style: TextStyle(
                color: Palette.uiCream,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: Palette.uiCream),
          ],
        ),
      ),
    ),
  );
}

/// The prompt on screen and for the screen reader, per step.
const _prompts = {
  TutorialStep.switchLadders: (
    'Swipe ← or → to switch ladders',
    'Swipe left or right to switch ladders',
  ),
  TutorialStep.jumpGap: ('Swipe ↑ to jump the gap', 'Swipe up to jump the gap'),
  TutorialStep.duckPigeon: (
    'Swipe ↓ to duck the pigeon',
    'Swipe down to duck the pigeon',
  ),
  TutorialStep.dodgePot: (
    'A flower pot is coming. Switch ladders',
    'A flower pot is coming. Switch ladders',
  ),
  TutorialStep.coins: (
    'Grab coins to charge your rocket',
    'Grab coins to charge your rocket',
  ),
};

IconData? _iconOf(TutorialStep s) => switch (s) {
  TutorialStep.switchLadders => Icons.swap_horiz_rounded,
  TutorialStep.jumpGap => Icons.north_rounded,
  TutorialStep.duckPigeon => Icons.south_rounded,
  TutorialStep.dodgePot => Icons.warning_rounded,
  TutorialStep.coins => null,
};

/// The card in the top third: shown while its row is coming, pulsing in
/// slow motion, green on the right move, shaking on a wrong one.
class _PromptCard extends StatefulWidget {
  const _PromptCard({
    required this.game,
    required this.prompt,
    required this.finished,
  });

  final LadderRushGame game;
  final TutorialPrompt? prompt;
  final bool finished;

  @override
  State<_PromptCard> createState() => _PromptCardState();
}

class _PromptCardState extends State<_PromptCard>
    with TickerProviderStateMixin {
  static const _flashTime = Duration(milliseconds: 300);

  late final AnimationController _show;
  late final AnimationController _shake;
  late final AnimationController _pulse;

  /// The last prompt shown, kept while the card fades out.
  TutorialPrompt? _last;
  bool _flash = false;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      reverseDuration: Motion.small,
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    widget.game.tutorialMistakes.addListener(_onMistake);
    _sync();
  }

  @override
  void didUpdateWidget(_PromptCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    widget.game.tutorialMistakes.removeListener(_onMistake);
    _flashTimer?.cancel();
    _show.dispose();
    _shake.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _sync() {
    final p = widget.prompt;
    if (p != null) {
      _last = p;
      _show.forward();
    } else if (!widget.finished) {
      _show.reverse();
    }
    final slow = p?.phase == TutorialPhase.slow;
    if (slow && !_pulse.isAnimating) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !reduceMotionOf(context)) {
          _pulse.repeat(reverse: true);
        }
      });
    } else if (!slow && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  /// A wrong move or a hit: shake, or with reduce motion a red border.
  void _onMistake() {
    if (reduceMotionOf(context)) {
      setState(() => _flash = true);
      _flashTimer?.cancel();
      _flashTimer = Timer(_flashTime, () {
        if (mounted) setState(() => _flash = false);
      });
    } else {
      _shake.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _last;
    if (p == null) return const SizedBox.shrink();
    final correct = p.phase == TutorialPhase.correct;
    final (text, spoken) = _prompts[p.step]!;
    final icon = _iconOf(p.step);
    final reduce = reduceMotionOf(context);
    final curve = CurvedAnimation(parent: _show, curve: Curves.easeOut);
    final card = Semantics(
      liveRegion: true,
      label: correct ? 'Nice!' : spoken,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: Motion.small,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: correct ? Palette.success : Palette.uiCream,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _flash ? Palette.dangerText : Palette.uiInk,
            width: 3,
          ),
          boxShadow: const [
            BoxShadow(color: Color(0x55000000), offset: Offset(0, 8)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: Palette.creamDeep,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: correct
                  ? const Icon(
                      Icons.check_rounded,
                      size: 32,
                      color: Palette.uiInk,
                    )
                  : icon == null
                  ? const CoinIcon(size: 28)
                  : Icon(icon, size: 32, color: Palette.uiInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                correct ? 'Nice!' : text,
                maxLines: MediaQuery.textScalerOf(context).scale(10) > 10
                    ? 3
                    : 2,
                style: const TextStyle(
                  color: Palette.uiInk,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([curve, _shake, _pulse]),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          card,
          const SizedBox(height: 8),
          _Dots(step: p.step, allDone: widget.finished),
        ],
      ),
      builder: (_, child) {
        final shake = math.sin(_shake.value * 3 * 2 * math.pi) * 6;
        return Opacity(
          opacity: curve.value,
          child: Transform.translate(
            offset: Offset(
              _shake.isAnimating ? shake : 0,
              reduce ? 0 : -24 * (1 - curve.value),
            ),
            child: Transform.scale(
              scale: 1 + 0.04 * Curves.easeInOut.transform(_pulse.value),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.step, required this.allDone});

  final TutorialStep step;
  final bool allDone;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step ${step.index + 1} of ${TutorialStep.values.length}',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in TutorialStep.values)
          AnimatedContainer(
            duration: Motion.small,
            width: 10,
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Palette.uiInk, width: 2),
              color: allDone || s.index < step.index
                  ? Palette.success
                  : s == step
                  ? Palette.uiAccent
                  : Palette.creamDeep,
            ),
          ),
      ],
    ),
  );
}

/// A cream finger that loops the needed swipe next to the climber, never
/// over the hazard. Hidden from the screen reader: the card says it.
class _GhostHand extends StatefulWidget {
  const _GhostHand({required this.game, required this.prompt});

  final LadderRushGame game;
  final TutorialPrompt? prompt;

  @override
  State<_GhostHand> createState() => _GhostHandState();
}

class _GhostHandState extends State<_GhostHand>
    with SingleTickerProviderStateMixin {
  // One loop: fade in 100, move 500, hold 150, fade out 150, wait 300.
  static const _loopMs = 1200;
  static const _travel = 90.0;
  static const _size = 44.0;

  late final AnimationController _loop;

  /// Lane changes alternate sides each loop.
  int _side = 1;

  @override
  void didUpdateWidget(_GhostHand oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _loopMs),
    )..addStatusListener(_onLoop);
    _sync();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  bool get _active {
    final p = widget.prompt;
    return p != null &&
        p.step.move != TutorialMove.none &&
        (p.phase == TutorialPhase.coming || p.phase == TutorialPhase.slow);
  }

  void _sync() {
    if (_active && !_loop.isAnimating) {
      _loop.forward(from: 0);
    } else if (!_active) {
      _loop.stop();
    }
  }

  void _onLoop(AnimationStatus s) {
    if (s != AnimationStatus.completed || !_active) return;
    setState(() => _side = -_side);
    _loop.forward(from: 0);
  }

  /// The direction of the swipe on screen.
  Offset _direction(TutorialMove move) {
    final lane = widget.game.player.lane;
    return switch (move) {
      TutorialMove.lane => Offset(
        lane == 0
            ? 1
            : lane == kLaneCount - 1
            ? -1
            : _side.toDouble(),
        0,
      ),
      TutorialMove.jump => const Offset(0, -1),
      TutorialMove.duck => const Offset(0, 1),
      TutorialMove.none => Offset.zero,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prompt;
    if (!_active || p == null) return const SizedBox.shrink();
    final g = widget.game;
    final reduce = reduceMotionOf(context);
    // The climber's centre on screen.
    final climber = Offset(
      g.player.centerX * g.baseZoom,
      g.playerScreenY * g.baseZoom,
    );
    final dir = _direction(p.step.move);
    final start =
        climber +
        switch (p.step.move) {
          TutorialMove.lane => const Offset(0, 80),
          TutorialMove.jump => const Offset(70, 45),
          _ => const Offset(70, -45),
        };
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size.infinite,
          painter: _HandPainter(
            loop: _loop,
            start: start,
            dir: dir,
            trail: !reduce,
          ),
        ),
      ),
    );
  }
}

/// Paints one frame of the hand's loop; repaints with [loop], never
/// rebuilding.
class _HandPainter extends CustomPainter {
  _HandPainter({
    required this.loop,
    required this.start,
    required this.dir,
    required this.trail,
  }) : super(repaint: loop);

  final Animation<double> loop;
  final Offset start;
  final Offset dir;
  final bool trail;

  static const _dotGap = 12.0;
  static const _moveMs = 500.0;
  static const _trailFade = 300.0;
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final ms = loop.value * _GhostHandState._loopMs;
    final move = Curves.easeInOut.transform(
      ((ms - 100) / _moveMs).clamp(0.0, 1.0),
    );
    final opacity =
        0.85 *
        (ms < 100
            ? ms / 100
            : ms < 750
            ? 1.0
            : ms < 900
            ? 1 - (ms - 750) / 150
            : 0.0);
    final travel = _GhostHandState._travel * move;
    final paint = _paint..style = PaintingStyle.fill;
    if (trail) {
      // Each dot was dropped when the hand passed it, and fades over 300 ms.
      final moving = ms - 100;
      for (var d = _dotGap; d < travel; d += _dotGap) {
        final droppedAt = _moveMs * d / _GhostHandState._travel;
        final a = (1 - (moving - droppedAt) / _trailFade).clamp(0.0, 1.0);
        if (a <= 0) continue;
        paint.color = Palette.uiCream.withValues(alpha: a * 0.85);
        canvas.drawCircle(start + dir * d, 3, paint);
      }
    }
    if (opacity <= 0) return;
    final at = start + dir * travel;
    const r = _GhostHandState._size / 2;
    paint.color = Palette.uiCream.withValues(alpha: opacity);
    canvas.drawCircle(at, r, paint);
    paint
      ..color = Palette.uiInk.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(at, r - 1.5, paint);
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(at, 4, paint);
  }

  @override
  bool shouldRepaint(_HandPainter old) =>
      old.start != start || old.dir != dir || old.trail != trail;
}
