import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ladder_rush/game/components/obstacles.dart';
import 'package:ladder_rush/game/config.dart';
import 'package:ladder_rush/game/game_events.dart';
import 'package:ladder_rush/game/ladder_rush_game.dart';
import 'package:ladder_rush/game/missions.dart';
import 'package:ladder_rush/game/progress.dart';
import 'package:ladder_rush/game/spawner.dart';
import 'package:ladder_rush/game/tutorial.dart';

import 'helpers/game_harness.dart';

void main() {
  testWidgets('reaching 400 m shows the SKYLINE banner once and pays '
      '50 coins', (tester) async {
    final game = await pumpGame(tester);
    final events = <GameEvent>[];
    game.events.listen(events.add);
    game.startRun(startMeters: 390);
    // The rocket smashes everything, so nothing ends the climb.
    game.player.boostTime = 100;

    await advanceUntil(tester, game, () => game.climbedMeters >= 410);
    final zones = events.whereType<ZoneReached>().toList();
    expect(zones.map((z) => (z.zone, z.meters, z.coins)), [(2, 400, 50)]);
    expect(game.coins.value, 50);
  });

  group('close calls', () {
    /// Puts a blocker on the climber's ladder [seconds] away, then
    /// switches ladders [dodgeBefore] seconds before it arrives.
    Future<void> dodge(
      WidgetTester tester,
      LadderRushGame game,
      double dodgeBefore, {
      required int dir,
    }) async {
      final blocker = Blocker(SpawnKind.balcony, game.player.lane, 0);
      // It reaches the climber when its lower edge passes their head.
      final reachGap =
          game.playerScreenY +
          blocker.hitSize.height / 2 -
          game.player.hitBottom +
          kPlayerHeight;
      blocker.h = game.distance + game.speed + reachGap;
      game.world.add(blocker);
      await tester.pump();
      final arrival = game.elapsed + 1;
      await advanceUntil(
        tester,
        game,
        () => game.elapsed >= arrival - dodgeBefore,
      );
      dir < 0 ? game.moveLeft() : game.moveRight();
      await advanceUntil(tester, game, () => blocker.reached);
      expect(game.status.value, GameStatus.playing);
    }

    testWidgets('a late dodge pays 2 coins, a second within 4 s pays ×2, '
        'an early one nothing', (tester) async {
      final game = await pumpGame(tester);
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun();
      await emptyWorld(tester, game);
      // A steady speed, so "a second away" holds.
      game.speed = climbSpeedFor(0);

      await dodge(tester, game, 0.5, dir: 1);
      expect(game.coins.value, 0);
      expect(events.whereType<CloseCallMade>(), isEmpty);

      await dodge(tester, game, 0.2, dir: -1);
      await dodge(tester, game, 0.2, dir: 1);
      expect(events.whereType<CloseCallMade>().map((e) => (e.combo, e.coins)), [
        (1, 2),
        (2, 4),
      ]);
      expect(game.coins.value, 6);
      expect(game.combo.value, 2);
    });
  });

  testWidgets('Second Wind: pay 200, 3-2-1, the way is clear, and the next '
      'fall is the end', (tester) async {
    final progress = fakeProgress(
      const Progress(tutorialDone: true, coins: 300),
    );
    await progress.ready;
    final game = await pumpGame(tester, progress: progress);
    game.startRun();
    await emptyWorld(tester, game);
    game.distance = 100 * kUnitsPerMeter;
    final above = Blocker(SpawnKind.acUnit, 0, game.distance + kFloorHeight);
    game.world.add(above);
    await blockClimber(tester, game);

    await advanceUntil(
      tester,
      game,
      () => game.status.value == GameStatus.secondWind,
    );
    expect(game.secondWindOffer!.cost, 200);
    expect(game.acceptSecondWind(), isTrue);
    expect(progress.value.coins, 100);
    expect(game.status.value, GameStatus.countdown);
    await tester.pump();
    expect(above.isMounted, isFalse, reason: 'hazards near are cleared');

    final meters = game.distance;
    await advance(tester, game, 1.4);
    expect(game.distance, meters, reason: 'the world waits for the 3-2-1');
    await advance(tester, game, 0.2);
    expect(game.status.value, GameStatus.playing);

    // Past the invulnerable seconds, the next hit ends the climb.
    await advance(tester, game, kSecondWindInvulnerableTime + 0.1);
    await blockClimber(tester, game);
    await advanceUntil(
      tester,
      game,
      () => game.status.value == GameStatus.dying,
    );
    expect(game.status.value, GameStatus.dying);
    await advance(tester, game, 1.5);
    expect(game.status.value, GameStatus.gameOver);
  });

  testWidgets('resuming from pause counts 3, 2, 1 before the climb moves', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    game.startRun();
    await emptyWorld(tester, game);
    game.pauseRun();
    final beats = <int>[];
    game.countdown.addListener(() => beats.add(game.countdown.value));
    game.resumeRun();
    await advance(tester, game, 1.6);
    expect(beats, [3, 2, 1, 0]);
    expect(game.status.value, GameStatus.playing);
  });

  testWidgets('at 2,500 m the pot\'s target column shows at least 0.85 s '
      'before it lands', (tester) async {
    final game = await pumpGame(tester);
    game.startRun(startMeters: 2500);
    await emptyWorld(tester, game);
    game.speed = climbSpeedFor(2500);
    // Where the spawner puts a new row: past the top of the screen.
    final thrower = PotThrower(
      0,
      game.topHeight + kFloorHeight * kSpawnAheadFloors,
    );
    game.world.add(thrower);
    await tester.pump();

    await advanceUntil(tester, game, () => thrower.isWindingUp);
    final warned = await advanceUntil(
      tester,
      game,
      () => thrower.pot?.reached ?? false,
    );
    expect(warned, greaterThanOrEqualTo(kPotTimeToImpact));
  });

  group('the tutorial', () {
    testWidgets('a hit does no harm, and Skip marks it done', (tester) async {
      final progress = fakeProgress(const Progress());
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      game.startRun();
      expect(game.inTutorial, isTrue);
      await blockClimber(tester, game);
      await advance(tester, game, 0.2);
      expect(game.status.value, GameStatus.playing);
      expect(game.tutorialMistakes.value, 1);

      game.skipTutorial();
      expect(game.inTutorial, isFalse);
      expect(progress.value.tutorialDone, isTrue);
    });

    testWidgets('done right, it ends with 50 coins and "You\'re ready!"', (
      tester,
    ) async {
      final progress = fakeProgress(const Progress());
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun();

      // Answer each prompt as it shows.
      await advanceUntil(tester, game, () {
        final prompt = game.tutorialPrompt.value;
        if (prompt != null && prompt.phase == TutorialPhase.slow) {
          switch (prompt.step.move) {
            case TutorialMove.lane:
              game.player.lane < 2 ? game.moveRight() : game.moveLeft();
            case TutorialMove.jump:
              game.jump();
            case TutorialMove.duck:
              game.duck();
            case TutorialMove.none:
              break;
          }
        }
        return !game.inTutorial;
      }, seconds: 60);
      expect(game.status.value, GameStatus.playing);
      expect(events.whereType<TutorialFinished>().single.coins, kTutorialCoins);
      expect(progress.value.tutorialDone, isTrue);
    });
  });

  testWidgets('going to the background banks the climb so far; finishing '
      'it later banks only the rest', (tester) async {
    final progress = fakeProgress(
      Progress(
        tutorialDone: true,
        trophies: allTrophies,
        trophiesBackfilled: true,
        missions: const [Mission(type: MissionType.totalHeight, goal: 5000)],
      ),
    );
    await progress.ready;
    final game = await pumpGame(tester, progress: progress);
    game.startRun(startMeters: 390);
    game.player.boostTime = 100;
    await advanceUntil(tester, game, () => game.climbedMeters >= 410);
    expect(game.coins.value, 50, reason: 'the SKYLINE zone pays 50');

    // The app goes away (and might be killed): the climb so far is safe.
    game.lifecycleStateChange(AppLifecycleState.paused);
    expect(game.status.value, GameStatus.paused);
    expect(progress.value.coins, 50);
    expect(progress.value.missions.single.progress, greaterThanOrEqualTo(400));
    expect(progress.value.stats.climbs, 0, reason: 'not a finished climb');
    final seconds = progress.value.stats.secondsPlayed;
    final heightSoFar = progress.value.missions.single.progress;

    // Back, and the climb goes on to its end: nothing counts twice.
    game.lifecycleStateChange(AppLifecycleState.resumed);
    game.resumeRun();
    await advance(tester, game, 1.6);
    game.player.boostTime = 0;
    await emptyWorld(tester, game);
    await crashAt(tester, game, game.climbedMeters);
    expect(progress.value.coins, game.coins.value);
    expect(progress.value.stats.climbs, 1);
    expect(progress.value.stats.coinsEarned, game.coins.value);
    expect(progress.value.stats.secondsPlayed, greaterThanOrEqualTo(seconds));
    expect(heightSoFar, lessThanOrEqualTo(game.stats.meters));
    expect(progress.value.missions.single.progress, game.stats.meters);
  });
}
