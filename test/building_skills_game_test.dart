import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/components/obstacles.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/game/tutorial.dart';

import 'helpers/game_harness.dart';

/// A player on building [building] with [skills] and [coins].
Future<ParkourRushGame> _onBuilding(
  WidgetTester tester, {
  int building = 0,
  SkillLevels skills = SkillLevels.zero,
  int coins = 0,
}) async {
  final progress = fakeProgress(
    Progress(
      tutorialDone: true,
      trophies: allTrophies,
      trophiesBackfilled: true,
      buildingsCleared: building,
      skills: skills,
      coins: coins,
    ),
  );
  await progress.ready;
  return pumpGame(tester, progress: progress);
}

void main() {
  group('the grip', () {
    testWidgets('with Stamina 0 it runs out at 55% of the Corner House: a '
        'slip, then the fall "Ran out of grip"', (tester) async {
      final game = await _onBuilding(tester);
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun();
      await emptyWorld(tester, game);
      expect(game.hasGrip, isTrue);

      await advanceUntil(tester, game, () => game.slipTime != null);
      expect(game.climbedMeters, closeTo(60 * kGripShareAt0, 1));
      expect(events.whereType<GripLow>(), hasLength(1));
      // The moves don't count while slipping; then the fall.
      final lane = game.player.lane;
      game.moveLeft();
      expect(game.player.lane, lane);
      await advance(tester, game, kGripSlipTime + 0.05);
      expect(game.status.value, GameStatus.dying);
      await advance(tester, game, 1.5);
      expect(game.lastResult!.cause, FallCause.grip);
    });

    testWidgets('coins give some back; reaching the roof with an empty grip '
        'is a clear', (tester) async {
      final game = await _onBuilding(tester);
      game.startRun();
      await emptyWorld(tester, game);
      game.grip = 0.5;
      game.collectCoin();
      expect(
        game.grip,
        closeTo(0.5 + kGripMetersPerCoin / (60 * kGripShareAt0), 1e-9),
      );

      // A breath from empty, a breath from the roof.
      game
        ..distance = game.course.roofHeight! - 2
        ..grip = 0.001;
      await advance(tester, game, 0.1);
      expect(game.status.value, GameStatus.rooftop);
    });

    testWidgets('Second Wind after running out of grip gives back 30%', (
      tester,
    ) async {
      final game = await _onBuilding(tester, building: 1, coins: 500);
      game.startRun();
      await emptyWorld(tester, game);
      await advanceUntil(
        tester,
        game,
        () => game.status.value == GameStatus.secondWind,
        seconds: 30,
      );
      expect(game.deathCause, FallCause.grip);
      expect(game.acceptSecondWind(), isTrue);
      expect(game.grip, kSecondWindGrip);
      await advance(tester, game, 3);
      expect(game.status.value, GameStatus.playing);
    });

    testWidgets('"Grip low" is said once: a coin over 20% doesn\'t say it '
        'again', (tester) async {
      final game = await _onBuilding(tester);
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun();
      await emptyWorld(tester, game);
      game.grip = kGripLowShare + 0.01;
      await advanceUntil(tester, game, () => game.gripLow);
      for (var i = 0; i < 5; i++) {
        game.collectCoin();
      }
      expect(game.gripLow, isFalse);
      await advanceUntil(tester, game, () => game.gripLow);
      expect(events.whereType<GripLow>(), hasLength(1));
    });

    testWidgets('no grip in the Weekly Climb', (tester) async {
      final game = await _onBuilding(tester);
      game.startRun(weekly: true);
      await emptyWorld(tester, game);
      await advance(tester, game, 5);
      expect(game.hasGrip, isFalse);
      expect(game.grip, 1);
      expect(game.gripPercent.value, isNull);
    });
  });

  testWidgets('the tutorial shows the grip; its coin row drops it to half '
      'and the coins fill it, all under the Corner House roof', (tester) async {
    final progress = fakeProgress(
      Progress(trophies: allTrophies, trophiesBackfilled: true),
    );
    await progress.ready;
    final game = await pumpGame(tester, progress: progress);
    game.startRun();
    expect(game.inTutorial, isTrue);
    await advanceUntil(
      tester,
      game,
      () => game.tutorialPrompt.value?.step == TutorialStep.coins,
      seconds: 90,
    );
    expect(game.tutorialPrompt.value?.step, TutorialStep.coins);
    expect(game.grip, kTutorialGripShare);
    await advance(tester, game, 0.3);
    expect(game.gripPercent.value, 50);
    game.collectCoin();
    expect(game.grip, greaterThan(kTutorialGripShare));
    await advanceUntil(tester, game, () => !game.inTutorial, seconds: 30);
    expect(game.inTutorial, isFalse);
    expect(game.status.value, GameStatus.playing);
    expect(game.climbedMeters, lessThan(game.building!.roofMeters));
  });

  group('long gaps', () {
    testWidgets('too far with Strength 0: the jump comes down on the bare '
        'wall, "A jump too far, for now"', (tester) async {
      final game = await _onBuilding(tester, building: 1);
      game.startRun(startMeters: 40);
      await emptyWorld(tester, game);
      await jumpLongGap(tester, game, floors: 2);
      expect(game.status.value, GameStatus.dying);
      await advance(tester, game, 1.5);
      expect(game.lastResult!.cause, FallCause.tooFar);
    });

    testWidgets('Strength 3 clears 2 floors: BIG JUMP! and 6 coins', (
      tester,
    ) async {
      final game = await _onBuilding(
        tester,
        building: 1,
        skills: const SkillLevels({Skill.strength: 3}),
      );
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun(startMeters: 40);
      await emptyWorld(tester, game);
      await jumpLongGap(tester, game, floors: 2);
      expect(game.status.value, GameStatus.playing);
      final big = events.whereType<BigJumpMade>().single;
      expect(big.coins, greaterThanOrEqualTo(2 * kBigJumpCoinsPerFloor));
      expect(game.stats.gapsJumped, 1);
    });

    testWidgets('a long gap not jumped is still bare wall', (tester) async {
      final game = await _onBuilding(
        tester,
        building: 1,
        skills: const SkillLevels({Skill.strength: 10}),
      );
      game.startRun(startMeters: 40);
      await emptyWorld(tester, game);
      game.world.add(
        Gap(game.player.lane, game.distance + kFloorHeight, floors: 3),
      );
      await advanceUntil(
        tester,
        game,
        () => game.status.value != GameStatus.playing,
      );
      await advance(tester, game, 1.5);
      expect(game.lastResult!.cause, FallCause.gap);
    });
  });

  testWidgets('Agility dodges a pigeon by itself: DODGE!, no close call', (
    tester,
  ) async {
    final game = await _onBuilding(
      tester,
      building: 1,
      skills: const SkillLevels({Skill.agility: kMaxSkillLevel}),
    );
    game.startRun(startMeters: 40);
    await emptyWorld(tester, game);
    // Half the pigeons are dodged: the first ten can't all hit.
    var dodged = false;
    for (var i = 0; i < 10 && !dodged; i++) {
      final pigeon = Pigeon(game.topHeight + 5, fromLeft: true);
      game.world.add(pigeon);
      await tester.pump();
      await advanceUntil(
        tester,
        game,
        () => pigeon.reached || game.status.value != GameStatus.playing,
      );
      await advance(tester, game, 0.2);
      if (game.status.value == GameStatus.playing) {
        dodged = true;
      } else {
        // Hit: start again.
        game.startRun(startMeters: 40);
        await emptyWorld(tester, game);
      }
    }
    expect(dodged, isTrue);
    expect(game.stats.pigeonsDucked, 0);
    expect(game.stats.closeCalls, 0);
    expect(game.coins.value, 0);
  });

  group('Income', () {
    testWidgets('doubles coins picked up, milestones and the roof at level '
        '10', (tester) async {
      final game = await _onBuilding(
        tester,
        skills: const SkillLevels({Skill.income: kMaxSkillLevel}),
      );
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun(startMeters: 40);
      await emptyWorld(tester, game);
      game.collectCoin();
      expect(game.coins.value, 2);
      game.grip = 1;
      await advanceUntil(
        tester,
        game,
        () => game.status.value == GameStatus.gameOver,
      );
      final r = game.lastResult!;
      expect(r.cleared, isTrue);
      expect(r.milestoneCoins, 2 * kMilestoneCoinsPerBuilding);
      expect(r.roofCoins, 2 * kRoofCoinsPerBuilding);
      expect(r.coinsPicked, 2);
    });

    testWidgets('never in the Weekly Climb', (tester) async {
      final game = await _onBuilding(
        tester,
        skills: const SkillLevels({Skill.income: kMaxSkillLevel}),
      );
      game.startRun(weekly: true);
      await emptyWorld(tester, game);
      game.collectCoin();
      expect(game.coins.value, 1);
    });
  });
}
