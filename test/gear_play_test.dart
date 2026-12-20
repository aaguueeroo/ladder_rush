import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';

import 'helpers/app_harness.dart';
import 'helpers/game_harness.dart';

/// A player on [stage] (its gear unlocked), on its first building.
Future<ParkourRushGame> _onStage(
  WidgetTester tester,
  int stage, {
  FakeOnlineLeaderboard? online,
}) async {
  final progress = fakeProgress(
    Progress(
      tutorialDone: true,
      trophies: allTrophies,
      trophiesBackfilled: true,
    ).atStage(stage, DateTime(2026)),
  );
  await progress.ready;
  return pumpGame(tester, progress: progress, online: online);
}

/// Hits the climber with a blocker and plays one frame (the grip full,
/// so it never slips meanwhile).
Future<void> _hit(WidgetTester tester, ParkourRushGame game) async {
  game.grip = 1;
  await blockClimber(tester, game);
  await advance(tester, game, 1 / 60);
}

void main() {
  testWidgets('while the Rocket is locked, coins never charge it', (
    tester,
  ) async {
    final game = await _onStage(tester, 1);
    game.startRun();
    await emptyWorld(tester, game);
    expect(game.tuning.rocket, isFalse);
    for (var i = 0; i < 60; i++) {
      game.collectCoin();
    }
    expect(game.boostCharge.value, 0);
    expect(game.isBoosting, isFalse);
  });

  testWidgets('the Spare helmet goes on at the start (its toast once); the '
      'Glider turns the next hit into a glide; the hit after it ends the '
      'climb', (tester) async {
    final game = await _onStage(tester, 4);
    final events = <GameEvent>[];
    game.events.listen(events.add);
    game.startRun();
    await emptyWorld(tester, game);
    expect(game.glidesLeft.value, 1);
    await advance(tester, game, kWeeklyBannerDelay + 0.1);
    expect(game.hasShield.value, isTrue);
    expect(events.whereType<SpareHelmetOn>().single.firstTime, isTrue);
    expect(game.progress.value.spareHelmetTold, isTrue);

    // The helmet breaks first.
    await _hit(tester, game);
    expect(game.status.value, GameStatus.playing);
    expect(game.player.hasShield, isFalse);
    expect(game.glidesLeft.value, 1);
    await emptyWorld(tester, game);
    game.grip = 1;
    await advance(tester, game, 3);

    // Then the glide: the hazard is gone, the climb goes on.
    await _hit(tester, game);
    expect(game.status.value, GameStatus.playing);
    expect(game.glidesLeft.value, 0);
    expect(game.gliding, isTrue);
    expect(events.whereType<Glided>(), hasLength(1));
    await advance(tester, game, kGlideFoldTime + 0.1);
    expect(game.gliding, isFalse);
    // Still invulnerable for a while after it.
    await _hit(tester, game);
    expect(game.status.value, GameStatus.playing);
    await emptyWorld(tester, game);
    game.grip = 1;
    await advance(tester, game, kGlideInvulnerableTime + 0.2);

    await _hit(tester, game);
    expect(game.status.value, GameStatus.dying);
  });

  for (final gear in ['a helmet', 'a glide']) {
    testWidgets('$gear never saves a gap too far: the fall, and it is kept', (
      tester,
    ) async {
      // Stage 4: Spare helmet and Glider; the Apartment Block has long gaps.
      final game = await _onStage(tester, 4);
      game.startRun(startMeters: 40);
      await emptyWorld(tester, game);
      await advance(tester, game, kWeeklyBannerDelay + 0.1);
      if (gear == 'a glide') game.player.hasShield = false;
      final shield = game.player.hasShield;
      game.grip = 1;
      await jumpLongGap(tester, game, floors: 3);
      expect(game.status.value, GameStatus.dying);
      expect(game.player.hasShield, shield);
      expect(game.glidesLeft.value, 1);
      await advance(tester, game, 1.5);
      expect(game.lastResult!.cause, FallCause.tooFar);
    });
  }

  testWidgets('a clear sends the buildings cleared ever to the board', (
    tester,
  ) async {
    final online = FakeOnlineLeaderboard();
    final game = await _onStage(tester, 2, online: online);
    game.startRun();
    await emptyWorld(tester, game);
    game.distance = (game.building!.roofMeters - 1) * kUnitsPerMeter;
    await advanceUntil(
      tester,
      game,
      () => game.status.value == GameStatus.gameOver,
      seconds: 8,
      dt: 1 / 30,
    );
    expect(online.buildingsCleared, [kStage1.length + 1]);
  });
}
