import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/components/obstacles.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/spawner.dart';
import 'package:parkour_rush/game/tutorial.dart';
import 'package:parkour_rush/services/feedback.dart';

import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

void main() {
  testWidgets('reaching 400 m shows the SKYLINE banner once and pays '
      '50 coins', (tester) async {
    final game = await pumpGame(tester);
    final events = <GameEvent>[];
    game.events.listen(events.add);
    game.startRun(startMeters: 390, on: endless);
    // The rocket smashes everything, so nothing ends the climb.
    game.player.boostTime = 100;

    await advanceUntil(tester, game, () => game.climbedMeters >= 410);
    final zones = events.whereType<ZoneReached>().toList();
    expect(zones.map((z) => (z.zone, z.meters, z.coins)), [(2, 400, 50)]);
    expect(game.coins.value, 50);
  });

  group('close calls', () {
    /// Puts a blocker on the climber's column [seconds] away, then
    /// switches columns [dodgeBefore] seconds before it arrives.
    Future<void> dodge(
      WidgetTester tester,
      ParkourRushGame game,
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
      game.startRun(on: endless);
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

  testWidgets('bare wall: a jump or another column clears it, staying on '
      'it slips', (tester) async {
    final game = await pumpGame(tester);
    game.startRun(on: endless);
    await emptyWorld(tester, game);

    /// Bare wall a floor above the climber, on [lane]; plays until it is
    /// behind them (or the climb ends), calling [dodge] just before.
    Future<void> pass(int lane, void Function() dodge) async {
      final gap = Gap(lane, game.distance + kFloorHeight);
      game.world.add(gap);
      await tester.pump();
      await advanceUntil(tester, game, () => gap.h - game.distance < 70);
      dodge();
      await advanceUntil(
        tester,
        game,
        () =>
            gap.h < game.distance - kFloorHeight ||
            game.status.value != GameStatus.playing,
      );
    }

    await pass(game.player.lane, game.jump);
    expect(game.status.value, GameStatus.playing);
    await advance(tester, game, kJumpTime);
    await pass(game.player.lane, game.moveRight);
    expect(game.status.value, GameStatus.playing);

    await pass(game.player.lane, () {});
    expect(game.status.value, GameStatus.dying);
    await advance(tester, game, 1.5);
    expect(game.lastResult!.cause, FallCause.gap);
  });

  testWidgets('Second Wind: pay 200, 3-2-1, the way is clear, and the next '
      'fall is the end', (tester) async {
    final progress = fakeProgress(
      const Progress(tutorialDone: true, coins: 300),
    );
    await progress.ready;
    final game = await pumpGame(tester, progress: progress);
    game.startRun(on: endless);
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
    game.startRun(on: endless);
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
    game.startRun(startMeters: 2500, on: endless);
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
      game.startRun(on: endless);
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
      game.startRun(on: endless);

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
    final feedback = FakeFeedback();
    final game = await pumpGame(tester, progress: progress, feedback: feedback);
    game.startRun(startMeters: 390, on: endless);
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

    // Back, sound woken, and the climb goes on to its end: nothing counts
    // twice.
    final wakes = feedback.wakes;
    game.lifecycleStateChange(AppLifecycleState.resumed);
    expect(feedback.wakes, wakes + 1);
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

  group('pigeons', () {
    test('reach each column when players learned to expect it', () {
      final arrivals = [
        for (var l = 0; l < kLaneCount; l++)
          kPigeonWarnTime +
              pigeonTimeToReach(
                warn: kPigeonWarnTime,
                x: kPigeonLaunchX,
                climberX: laneX(l.toDouble()),
              ),
      ];
      expect(arrivals[0], closeTo(1.25, 0.05));
      expect(arrivals[1], closeTo(1.6, 0.05));
      expect(arrivals[2], closeTo(2.0, 0.05));
    });

    /// A pigeon about to show at the top of the screen; plays until
    /// [duckWhen] says to duck, then until it reaches the climber.
    Future<ParkourRushGame> meetPigeon(
      WidgetTester tester, {
      required bool fromLeft,
      required bool Function(Pigeon) duckWhen,
    }) async {
      final game = await pumpGame(tester);
      game.startRun(on: endless);
      await emptyWorld(tester, game);
      final pigeon = Pigeon(game.topHeight + 5, fromLeft: fromLeft);
      game.world.add(pigeon);
      await tester.pump();
      await advanceUntil(tester, game, () => duckWhen(pigeon));
      game.duck();
      await advanceUntil(tester, game, () => pigeon.reached);
      await advance(tester, game, 0.3);
      return game;
    }

    for (final fromLeft in [true, false]) {
      final side = fromLeft ? 'left' : 'right';
      testWidgets('from the $side: ducking when the duck sign shows dodges, '
          'ducking at first sight is too early', (tester) async {
        var signAt = 0.0;
        var game = await meetPigeon(
          tester,
          fromLeft: fromLeft,
          duckWhen: (p) {
            signAt = p.timeToReach;
            return p.showsDuckSign;
          },
        );
        expect(signAt, lessThanOrEqualTo(kPigeonDuckSignTime));
        expect(signAt, greaterThan(kPigeonDuckSignTime - 0.05));
        expect(game.status.value, GameStatus.playing);
        expect(game.stats.pigeonsDucked, 1);
        // A warning sound as it appears, then "duck now" once, with the sign.
        final sounds = (game.feedback as FakeFeedback).sounds.where(
          (s) => s == Sfx.pigeonWarn || s == Sfx.duckNow,
        );
        expect(sounds, [Sfx.pigeonWarn, Sfx.duckNow]);

        game = await meetPigeon(
          tester,
          fromLeft: fromLeft,
          duckWhen: (p) => p.isWarning,
        );
        expect(game.status.value, isNot(GameStatus.playing));
      });
    }

    /// Ducks each time a duck sign appears, while [first] and then
    /// [second] (added [secondAfter] s later) fly in; returns the signs
    /// that appeared.
    Future<Set<Pigeon>> duckAtEachSign(
      WidgetTester tester,
      ParkourRushGame game,
      Pigeon first,
      Pigeon second, {
      required double secondAfter,
    }) async {
      game.world.add(first);
      await advance(tester, game, secondAfter);
      game.world.add(second);
      await tester.pump();
      final signs = <Pigeon>{};
      var shown = <Pigeon>{};
      await advanceUntil(tester, game, () {
        final now = {first, second}.where((p) => p.showsDuckSign).toSet();
        if (now.difference(shown).isNotEmpty) game.duck();
        signs.addAll(now);
        shown = now;
        return game.status.value != GameStatus.playing ||
            first.hasPassedClimber && second.hasPassedClimber;
      });
      expect(game.status.value, GameStatus.playing);
      expect(first.reached && second.reached, isTrue);
      return signs;
    }

    testWidgets('two at once: a second sign says duck again, and following '
        'both dodges both', (tester) async {
      final game = await pumpGame(tester);
      game.startRun(on: endless);
      await emptyWorld(tester, game);
      game.moveLeft();
      await advance(tester, game, 0.2);
      // The far one from the right reaches the left column 1.99 s after
      // it shows; the near one from the left, shown 0.6 s later, 0.15 s
      // before it: one duck can't cover both.
      final right = Pigeon(game.topHeight + 5, fromLeft: false);
      final left = Pigeon(game.topHeight + 5, fromLeft: true);
      final signs = await duckAtEachSign(
        tester,
        game,
        right,
        left,
        secondAfter: 0.6,
      );
      expect(signs, {left, right});
    });

    testWidgets('two at once: one duck covering both shows one sign', (
      tester,
    ) async {
      final game = await pumpGame(tester);
      game.startRun(on: endless);
      await emptyWorld(tester, game);
      // Both reach the middle column at the same moment.
      final right = Pigeon(game.topHeight + 5, fromLeft: false);
      final left = Pigeon(game.topHeight + 5, fromLeft: true);
      final signs = await duckAtEachSign(
        tester,
        game,
        right,
        left,
        secondAfter: 0,
      );
      expect(signs, hasLength(1));
    });
  });
}
