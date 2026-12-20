import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/services/progress_repository.dart';

import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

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
      game.startRun(on: endless);
      await crashAt(tester, game, 100);

      // No button on the game-over screen was tapped.
      expect(scores.best, 100);
      expect(scores.entries.map((e) => (e.name, e.meters)), [('Bo', 100)]);
    });

    testWidgets('uses "Climber" without a stored name, and a name given '
        'afterwards renames the entries made under the old one', (
      tester,
    ) async {
      final scores = FakeScoreRepository();
      final game = await pumpGame(tester, scores: scores);
      game.startRun(on: endless);
      await crashAt(tester, game, 80);
      expect(scores.entries.single.name, 'Climber');
      expect(await game.lastRunRank(), 1);

      await game.renamePlayer('Ana');
      expect(scores.entries.map((e) => (e.name, e.meters)), [('Ana', 80)]);
      expect(game.progress.value.playerName, 'Ana');

      game.startRun(on: endless);
      await crashAt(tester, game, 60);
      await game.renamePlayer('Bea');
      expect(scores.entries.map((e) => e.name), ['Bea', 'Bea']);
    });

    testWidgets('the name is never asked after the very first climb, and '
        'says "top 10" only with 3 climbs on the board', (tester) async {
      final game = await pumpGame(
        tester,
        progress: fakeProgress(const Progress(tutorialDone: true)),
      );
      game.startRun(on: endless);
      await crashAt(tester, game, 40);
      expect(game.lastResult!.firstClimbEver, isTrue);
      expect(await game.namePrompt(), isNull);

      game.startRun(on: endless);
      await crashAt(tester, game, 30);
      expect((await game.namePrompt())?.topTen, isFalse);

      game.startRun(on: endless);
      await crashAt(tester, game, 20);
      expect((await game.namePrompt())?.topTen, isTrue);

      await game.renamePlayer('Ana');
      expect(await game.namePrompt(), isNull);
    });

    testWidgets('the name waits past the coach mark\'s game over', (
      tester,
    ) async {
      final progress = fakeProgress(const Progress(tutorialDone: true));
      final game = await pumpGame(
        tester,
        progress: progress,
        scores: FakeScoreRepository(best: 50),
      );
      game.startRun();
      await crashAt(tester, game, 20);
      expect(game.lastResult!.coachMark, isTrue);
      expect(await game.namePrompt(), isNull);

      progress.markCoachMarkSeen();
      game.startRun();
      await crashAt(tester, game, 20);
      expect(game.lastResult!.coachMark, isFalse);
      expect(await game.namePrompt(), isNotNull);
    });

    testWidgets('adds its climbing time to Time played, on a building '
        'fall and on a roof clear', (tester) async {
      final progress = fakeProgress(
        const Progress(
          tutorialDone: true,
          playerName: 'Bo',
          buildingsCleared: 1,
          skills: SkillLevels({Skill.stamina: kMaxSkillLevel}),
        ),
      );
      final game = await pumpGame(tester, progress: progress);

      // Climbs the Apartment Block to its roof, timing the climb.
      game.startRun();
      await emptyWorld(tester, game);
      var climbing = 0.0;
      for (var t = 0.0; t < 120; t += 1 / 60) {
        if (game.status.value == GameStatus.gameOver) break;
        if (game.status.value == GameStatus.playing) climbing += 1 / 60;
        game.update(1 / 60);
      }
      await tester.pump();
      expect(game.lastResult!.cleared, isTrue);
      expect(climbing, greaterThan(5));
      final afterRoof = progress.value.stats.secondsPlayed;
      expect(afterRoof, closeTo(climbing, 1));

      game.startRun();
      await emptyWorld(tester, game);
      await advance(tester, game, 4);
      await crashAt(tester, game, (game.distance / kUnitsPerMeter).ceil());
      expect(progress.value.stats.secondsPlayed - afterRoof, closeTo(4, 1));
    });

    testWidgets('moves the "YOUR BEST" line for the very next run', (
      tester,
    ) async {
      final scores = FakeScoreRepository(best: 50);
      final game = await pumpGame(tester, scores: scores);
      // The endless building shows the records.
      game.startRun(on: endless);
      await tester.pump();
      expect(_myBestLine(game), 50 * kUnitsPerMeter);

      await crashAt(tester, game, 100);
      game.startRun(on: endless);
      await tester.pump();

      expect(_myBestLine(game), 100 * kUnitsPerMeter);
    });
  });

  testWidgets('a boost that ends inside an obstacle gives 0.5 s of grace', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    game.startRun(on: endless);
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
    game.startRun(on: endless);
    for (var i = 0; i < 7; i++) {
      game.collectCoin();
    }
    game.pauseRun();
    game.quitRun();
    await tester.pump();

    expect(game.progress.value.coins, 7);
    expect(game.status.value, GameStatus.menu);
  });

  testWidgets('a climb waits for the saved progress to load', (tester) async {
    final gate = Completer<void>();
    final progress = ProgressStore(
      FakeProgressRepository(const Progress(tutorialDone: true), gate),
    );
    final game = await pumpGame(tester, progress: progress);
    game.startRun(on: endless);
    expect(game.status.value, GameStatus.menu);

    gate.complete();
    await tester.runAsync(() => progress.ready);
    game.startRun(on: endless);
    expect(game.status.value, GameStatus.playing);
    expect(game.inTutorial, isFalse);
  });
}

double? _myBestLine(ParkourRushGame game) {
  for (final m in game.markers.current) {
    if (m.isMine) return m.h;
  }
  return null;
}
