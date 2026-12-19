import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ladder_rush/game/ladder_rush_game.dart';
import 'package:ladder_rush/game/progress.dart';
import 'package:ladder_rush/services/feedback.dart';
import 'package:ladder_rush/services/progress_repository.dart';
import 'package:ladder_rush/services/score_repository.dart';

import 'fakes.dart';

/// A progress store over an in-memory repository holding [saved]; by
/// default a player who has done the tutorial.
ProgressStore fakeProgress([
  Progress saved = const Progress(tutorialDone: true),
]) => ProgressStore(FakeProgressRepository(saved), random: math.Random(1));

/// Mounts a [LadderRushGame] in a [GameWidget] with empty overlays, loaded
/// and ready to be driven with its own methods and [LadderRushGame.update].
Future<LadderRushGame> pumpGame(
  WidgetTester tester, {
  ScoreRepository? scores,
  ProgressStore? progress,
  GameFeedback? feedback,
}) async {
  final game = LadderRushGame(
    scores: scores ?? FakeScoreRepository(),
    progress: progress ?? fakeProgress(),
    feedback: feedback ?? FakeFeedback(),
    random: math.Random(1),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: GameWidget<LadderRushGame>(
        game: game,
        overlayBuilderMap: {
          for (final name in [
            LadderRushGame.overlayMenu,
            LadderRushGame.overlayHud,
            LadderRushGame.overlayPause,
            LadderRushGame.overlayGameOver,
          ])
            name: (_, _) => const SizedBox.shrink(),
        },
      ),
    ),
  );
  await tester.pump();
  return game;
}

/// Advances the game by [seconds] in steps of [dt], then lets components
/// added or removed meanwhile settle.
Future<void> advance(
  WidgetTester tester,
  LadderRushGame game,
  double seconds, {
  double dt = 1 / 60,
}) async {
  for (var t = 0.0; t < seconds; t += dt) {
    game.update(dt);
  }
  await tester.pump();
}
