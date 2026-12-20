import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/achievements.dart';
import 'package:parkour_rush/game/components/entity.dart';
import 'package:parkour_rush/game/components/obstacles.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/course.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/feedback.dart';
import 'package:parkour_rush/services/online_leaderboard.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:parkour_rush/services/score_repository.dart';
import 'package:parkour_rush/game/spawner.dart';
import 'package:parkour_rush/services/ad_service.dart';

import 'fakes.dart';

/// The Weekly Climb's endless building, for tests of the climb itself
/// (zones, top speed, heights above any roof).
const endless = EndlessCourse();

/// Every trophy unlocked, so climbs in tests that aren't about trophies
/// earn none and their coins stay what the test counts.
final allTrophies = {for (final t in Trophy.values) t: DateTime(2026)};

/// A progress store over an in-memory repository holding [saved]; by
/// default a player who has done the tutorial and has every trophy.
ProgressStore fakeProgress([Progress? saved]) => ProgressStore(
  FakeProgressRepository(
    saved ??
        Progress(
          tutorialDone: true,
          trophies: allTrophies,
          trophiesBackfilled: true,
        ),
  ),
  random: math.Random(1),
);

/// Mounts a [ParkourRushGame] in a [GameWidget] with empty overlays, loaded
/// and ready to be driven with its own methods and [ParkourRushGame.update].
Future<ParkourRushGame> pumpGame(
  WidgetTester tester, {
  ScoreRepository? scores,
  ProgressStore? progress,
  GameFeedback? feedback,
  RewardedAds? ads,
  OnlineLeaderboard? online,
}) async {
  // A portrait phone (iPhone 15 Pro), so what's on screen and how early
  // hazards show match play.
  tester.view
    ..physicalSize = const Size(1179, 2556)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final game = ParkourRushGame(
    scores: scores ?? FakeScoreRepository(),
    progress: progress ?? fakeProgress(),
    feedback: feedback ?? FakeFeedback(),
    ads: ads,
    online: online,
    random: math.Random(1),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: GameWidget<ParkourRushGame>(
        game: game,
        overlayBuilderMap: {
          for (final name in [
            ParkourRushGame.overlayMenu,
            ParkourRushGame.overlayHud,
            ParkourRushGame.overlayPause,
            ParkourRushGame.overlayGameOver,
            ParkourRushGame.overlaySecondWind,
            ParkourRushGame.overlayTutorial,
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
  ParkourRushGame game,
  double seconds, {
  double dt = 1 / 60,
}) async {
  for (var t = 0.0; t < seconds; t += dt) {
    game.update(dt);
  }
  await tester.pump();
}

/// Puts a blocker on the climber's column at their height.
Future<void> blockClimber(WidgetTester tester, ParkourRushGame game) async {
  game.world.add(Blocker(SpawnKind.balcony, game.player.lane, game.distance));
  await tester.pump();
}

/// Crashes the climber at [meters] and plays the fall to the game-over
/// screen.
Future<void> crashAt(
  WidgetTester tester,
  ParkourRushGame game,
  int meters,
) async {
  game.distance = meters * kUnitsPerMeter;
  await blockClimber(tester, game);
  await advance(tester, game, 1 / 60);
  expect(game.status.value, GameStatus.dying);
  await advance(tester, game, 1.5, dt: 1 / 30);
  expect(game.status.value, GameStatus.gameOver);
}

/// Clears the climb of everything spawned and stops new rows, so a test
/// places only what it needs.
Future<void> emptyWorld(WidgetTester tester, ParkourRushGame game) async {
  game.spawner.nextRowHeight = double.infinity;
  for (final e in game.world.children.query<Entity>()) {
    e.removeFromParent();
  }
  await tester.pump();
}

/// Advances frame by frame until [done], for at most [seconds]; returns
/// the game seconds it took.
Future<double> advanceUntil(
  WidgetTester tester,
  ParkourRushGame game,
  bool Function() done, {
  double seconds = 10,
  double dt = 1 / 60,
}) async {
  final start = game.elapsed;
  for (var t = 0.0; t < seconds && !done(); t += dt) {
    game.update(dt);
  }
  await tester.pump();
  return game.elapsed - start;
}

/// A long gap of [floors] on the climber's column, [above] units up; the
/// climber jumps just before it and plays until past it or down.
Future<Gap> jumpLongGap(
  WidgetTester tester,
  ParkourRushGame game, {
  required int floors,
  double above = 2 * kFloorHeight,
}) async {
  final gap = Gap(game.player.lane, game.distance + above, floors: floors);
  game.world.add(gap);
  await tester.pump();
  await advanceUntil(tester, game, () => gap.baseH - game.distance < 70);
  game.jump();
  await advanceUntil(
    tester,
    game,
    () =>
        game.status.value != GameStatus.playing ||
        (game.distance > gap.topEdge + kFloorHeight && !game.player.isAirborne),
  );
  return gap;
}
