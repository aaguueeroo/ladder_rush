import 'package:flutter/material.dart';

import '../game/ladder_rush_game.dart';
import '../game/palette.dart';
import '../game/tutorial.dart';

/// The first-run tutorial over the HUD: the prompt card with its progress
/// dots, and Skip. Minimal for now; the full design (ghost hand, card
/// shake) is in the first-run-tutorial spec.
class TutorialOverlay extends StatelessWidget {
  const TutorialOverlay({super.key, required this.game});

  final LadderRushGame game;

  /// On screen / for the screen reader, per step.
  static const _prompts = {
    TutorialStep.switchLadders: (
      'Swipe ← or → to switch ladders',
      'Swipe left or right to switch ladders',
    ),
    TutorialStep.jumpGap: (
      'Swipe ↑ to jump the gap',
      'Swipe up to jump the gap',
    ),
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

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SafeArea(
        child: Stack(
          children: [
            Positioned(
              right: 16,
              top: 120,
              child: Semantics(
                button: true,
                label: 'Skip tutorial',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: game.skipTutorial,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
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
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Palette.uiCream,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, -0.56), // top edge near 22%
              child: IgnorePointer(
                child: ValueListenableBuilder(
                  valueListenable: game.tutorialPrompt,
                  builder: (_, prompt, _) =>
                      prompt == null ? const SizedBox.shrink() : _card(prompt),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(TutorialPrompt prompt) {
    final correct = prompt.phase == TutorialPhase.correct;
    final (text, spoken) = _prompts[prompt.step]!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          label: correct ? 'Nice!' : spoken,
          excludeSemantics: true,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: correct ? Palette.success : Palette.uiCream,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Palette.uiInk, width: 3),
            ),
            child: Text(
              correct ? 'Nice!' : text,
              style: const TextStyle(
                color: Palette.uiInk,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in TutorialStep.values)
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.uiInk, width: 2),
                  color: s.index < prompt.step.index
                      ? Palette.success
                      : s == prompt.step
                      ? Palette.uiAccent
                      : Palette.creamDeep,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
