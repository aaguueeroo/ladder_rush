import 'package:flutter_test/flutter_test.dart';
import 'package:ladder_rush/game/components/obstacles.dart';
import 'package:ladder_rush/game/config.dart';
import 'package:ladder_rush/game/ladder_rush_game.dart';
import 'package:ladder_rush/game/progress.dart';
import 'package:ladder_rush/game/spawner.dart';

import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

/// Puts a blocker on the climber's ladder at their height.
Future<void> blockClimber(WidgetTester tester, LadderRushGame game) async {
  game.world.add(Blocker(SpawnKind.balcony, game.player.lane, game.distance));
  await tester.pump();
}

/// Crashes the climber at [meters] and plays the fall to the game-over
/// screen.
Future<void> crashAt(
  WidgetTester tester,
  LadderRushGame game,
  int meters,
) async {
  game.distance = meters * kUnitsPerMeter;
  await blockClimber(tester, game);
  await advance(tester, game, 1 / 60);
  expect(game.status.value, GameStatus.dying);
  await advance(tester, game, 1.5, dt: 1 / 30);
  expect(game.status.value, GameStatus.gameOver);
}

void main() {
  group('a finished run', () {
    testWidgets('is saved when it ends, under the stored name', (tester) async {
      final scores = FakeScoreRepository(best: 50);
      final game = await pumpGame(
        tester,
        scores: scores,
        progress: fakeProgress(
          const Progress(tutorialDone: true, playerName: 'Bo'),
        ),
      );
      game.startRun();
      await crashAt(tester, game, 100);

      // No button on the game-over screen was tapped.
      expect(scores.best, 100);
      expect(scores.entries.map((e) => (e.name, e.meters)), [('Bo', 100)]);
    });

    testWidgets('uses "Climber" without a stored name, and a name typed '
        'afterwards renames that same entry', (tester) async {
      final scores = FakeScoreRepository();
      final game = await pumpGame(tester, scores: scores);
      game.startRun();
      await crashAt(tester, game, 80);
      expect(scores.entries.single.name, 'Climber');

      final rank = await game.saveResult('Ana');
      expect(rank, 1);
      expect(scores.entries.map((e) => (e.name, e.meters)), [('Ana', 80)]);
      expect(game.progress.value.playerName, 'Ana');
    });

    testWidgets('moves the "YOUR BEST" line for the very next run', (
      tester,
    ) async {
      final scores = FakeScoreRepository(best: 50);
      final game = await pumpGame(tester, scores: scores);
      expect(_myBestLine(game), 50 * kUnitsPerMeter);

      game.startRun();
      await crashAt(tester, game, 100);
      game.startRun();

      expect(_myBestLine(game), 100 * kUnitsPerMeter);
    });
  });

  testWidgets('a boost that ends inside an obstacle gives 0.5 s of grace', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    game.startRun();
    game.player.boostTime = 1 / 120;
    await blockClimber(tester, game);

    await advance(tester, game, 1 / 60);
    expect(game.isBoosting, isFalse);
    expect(game.status.value, GameStatus.playing);

    // The grace runs out.
    await advance(tester, game, kBoostGraceTime);
    await blockClimber(tester, game);
    await advance(tester, game, 1 / 60);
    expect(game.status.value, GameStatus.dying);
  });

  testWidgets('quitting from pause banks the coins collected', (tester) async {
    final game = await pumpGame(tester);
    game.startRun();
    for (var i = 0; i < 7; i++) {
      game.collectCoin();
    }
    game.pauseRun();
    game.quitRun();
    await tester.pump();

    expect(game.progress.value.coins, 7);
    expect(game.status.value, GameStatus.menu);
  });
}

double? _myBestLine(LadderRushGame game) {
  for (final m in game.markers.current) {
    if (m.isMine) return m.h;
  }
  return null;
}
