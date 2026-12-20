import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/game/stage_rewards.dart';
import 'package:parkour_rush/services/ad_service.dart';
import 'package:parkour_rush/ui/design.dart';
import 'package:parkour_rush/ui/skill_copy.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

/// What a relaunch reads back: the saved progress through its JSON.
Progress _relaunched(Progress p) => Progress.fromJson(
  jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
);

/// From the menu, climbs the Sky Palace from near its roof to the stage
/// reward card.
Future<void> _clearStage(WidgetTester tester, ParkourRushGame game) async {
  await tapLabel(tester, RegExp('^Climb, start climbing'));
  await wait(tester, 300);
  await emptyWorld(tester, game);
  game.distance = (game.building!.roofMeters - 2) * kUnitsPerMeter;
  await advanceUntil(
    tester,
    game,
    () => game.status.value == GameStatus.rooftop,
  );
  await wait(tester, 4500);
  expect(game.status.value, GameStatus.gameOver);
  // The celebration's clock, to the ×2's time.
  await wait(tester, 2500);
}

const _freeTab = 'Level up Stamina with a video';
final _reward = StageReward(1).coins;

void main() {
  group('once-only rules', () {
    test('a stage reward is doubled once, even after the app is killed on '
        'the card', () {
      const paid = Progress(stage: 2, stageRewardsClaimed: 1, coins: 1000);
      expect(paid.canDoubleStageReward(1), isTrue);
      final doubled = paid.doubleStageReward(1)!;
      expect(doubled.coins, 1000 + _reward);

      final relaunched = _relaunched(doubled);
      expect(relaunched.stageDoubleClaimed, 1);
      expect(relaunched.doubleStageReward(1), isNull);
      // Never before it is paid.
      expect(const Progress().doubleStageReward(1), isNull);
    });

    testWidgets('one free skill level per climb, only for an earned video, '
        'and never on the coach mark\'s game over', (tester) async {
      final ads = FakeRewardedAds(result: VideoResult.failed);
      final progress = fakeProgress(settledProgress(coins: 50));
      final game = await pumpGame(tester, progress: progress, ads: ads);

      game.startRun();
      await crashAt(tester, game, 30);
      expect(await game.freeSkillLevel(Skill.stamina), VideoResult.failed);
      ads.result = VideoResult.closedEarly;
      expect(await game.freeSkillLevel(Skill.stamina), VideoResult.closedEarly);
      expect(progress.value.skills[Skill.stamina], 0);

      ads.result = VideoResult.earned;
      expect(await game.freeSkillLevel(Skill.stamina), VideoResult.earned);
      expect(progress.value.skills[Skill.stamina], 1);
      expect(progress.value.coins, 50 + game.lastResult!.coins);
      // Once per climb.
      expect(game.canGiveFreeSkillLevel(Skill.agility), isFalse);
      expect(await game.freeSkillLevel(Skill.agility), VideoResult.failed);

      game.startRun();
      await crashAt(tester, game, 30);
      expect(game.canGiveFreeSkillLevel(Skill.stamina), isTrue);
    });

    testWidgets('no free level for a skill already at the top level', (
      tester,
    ) async {
      final ads = FakeRewardedAds();
      final maxed = settledProgress().copyWith(
        skills: const SkillLevels({Skill.stamina: kMaxSkillLevel}),
      );
      final progress = fakeProgress(maxed);
      final game = await pumpGame(tester, progress: progress, ads: ads);
      game.startRun();
      await crashAt(tester, game, 30);
      expect(game.canGiveFreeSkillLevel(Skill.stamina), isFalse);
      expect(await game.freeSkillLevel(Skill.stamina), VideoResult.failed);
      expect(ads.shown, 0);
      expect(progress.value.skills[Skill.stamina], kMaxSkillLevel);
      expect(maxed.giveSkillLevel(Skill.stamina), isNull);
      // Another skill still can.
      expect(game.canGiveFreeSkillLevel(Skill.agility), isTrue);
    });

    testWidgets('the coach mark\'s game over is the first building fall '
        'after the tutorial, offers no free level, and comes once', (
      tester,
    ) async {
      final progress = fakeProgress(
        settledProgress().copyWith(coachMarkSeen: false),
      );
      final game = await pumpGame(tester, progress: progress);
      game.startRun();
      await crashAt(tester, game, 30);
      expect(game.lastResult!.coachMark, isTrue);
      expect(game.canGiveFreeSkillLevel(Skill.stamina), isFalse);

      // Not seen yet (the bubble never showed): still due.
      game.startRun();
      await crashAt(tester, game, 30);
      expect(game.lastResult!.coachMark, isTrue);

      progress.markCoachMarkSeen();
      expect(_relaunched(progress.value).coachMarkSeen, isTrue);
      game.startRun();
      await crashAt(tester, game, 30);
      expect(game.lastResult!.coachMark, isFalse);
      expect(game.canGiveFreeSkillLevel(Skill.stamina), isTrue);
    });
  });

  group('free skill level on game over', () {
    testWidgets('the +1 tab gives the suggested skill a level without '
        'coins, then the arrow is back', (tester) async {
      final progress = fakeProgress(settledProgress());
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: FakeRewardedAds(),
        size: const Size(375, 667),
      );
      await climbAndFall(tester, game, 40);
      await wait(tester, 3000);
      final coins = progress.value.coins;
      expect(find.bySemanticsLabel(_freeTab), findsOneWidget);

      await tapLabel(tester, _freeTab);
      await wait(tester, 1000);
      expect(progress.value.skills[Skill.stamina], 1);
      expect(progress.value.coins, coins);
      expect(find.bySemanticsLabel(_freeTab), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'^Stamina, level 1 of 10, .*suggested')),
        findsOneWidget,
      );
    });

    testWidgets('a supporter gets the FREE tab, and the tile says the next '
        'level is free', (tester) async {
      final progress = fakeProgress(
        settledProgress().copyWith(supporter: true),
      );
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: NoRewardedAds(),
      );
      await climbAndFall(tester, game, 40);
      await wait(tester, 3000);
      expect(
        find.bySemanticsLabel(RegExp(r'^Stamina, .*next level free, sugg')),
        findsOneWidget,
      );
      await tapLabel(tester, 'Level up Stamina for free');
      await wait(tester, 1000);
      expect(progress.value.skills[Skill.stamina], 1);
    });

    testWidgets('a supporter\'s free level is saved at the tap, even when '
        'the game over closes right after it', (tester) async {
      final progress = fakeProgress(
        settledProgress().copyWith(supporter: true),
      );
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: NoRewardedAds(),
      );
      await climbAndFall(tester, game, 40);
      await wait(tester, 3000);
      await tapLabel(tester, 'Level up Stamina for free');
      game.goToMenu();
      await wait(tester, 1000);
      expect(find.text('PLAY AGAIN'), findsNothing);
      expect(progress.value.skills[Skill.stamina], 1);
    });
  });

  group('stage reward ×2', () {
    testWidgets('the ×2 beside the amount doubles the reward once, saved at '
        'once; COLLECT then collects all of it', (tester) async {
      final progress = fakeProgress(settledProgress());
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: FakeRewardedAds(),
      );
      await _clearStage(tester, game);
      final before = progress.value.coins;
      await tapLabel(tester, 'Double to 2,000 coins with a video');
      await wait(tester, 1000);
      expect(progress.value.coins, before + _reward);
      expect(progress.value.stageDoubleClaimed, 1);
      expect(find.bySemanticsLabel(RegExp('^Double to')), findsNothing);
      await tapLabel(tester, 'Collect 2,000 coins');
      await wait(tester, 2500);
      expect(find.text('Sky Palace cleared!'), findsWidgets);
      expect(progress.value.coins, before + _reward);
    });

    testWidgets('a supporter\'s reward doubles by itself', (tester) async {
      final ads = FakeRewardedAds();
      final progress = fakeProgress(
        settledProgress().copyWith(supporter: true),
      );
      final game = await pumpApp(tester, progress: progress, ads: ads);
      final start = progress.value.coins;
      await _clearStage(tester, game);
      expect(progress.value.stageDoubleClaimed, 1);
      expect(find.bySemanticsLabel('Collect 2,000 coins'), findsOneWidget);
      expect(progress.value.coins, greaterThanOrEqualTo(start + 2 * _reward));
      expect(ads.shown, 0);
    });

    // The iPhone 17e and a small phone, at the default and the largest text.
    for (final (size, scale) in const [
      (Size(390, 844), 1.0),
      (Size(390, 844), kPanelMaxTextScale),
      (Size(375, 667), 1.0),
      (Size(375, 667), kPanelMaxTextScale),
    ]) {
      testWidgets('with the ×2 the coins row stays pinned right above '
          'COLLECT, both on screen '
          '(${size.width.round()}×${size.height.round()}, text ×$scale)', (
        tester,
      ) async {
        final game = await pumpApp(
          tester,
          progress: fakeProgress(settledProgress()),
          ads: FakeRewardedAds(),
          size: size,
          textScale: scale,
        );
        await _clearStage(tester, game);
        final collect = tester.getRect(
          find.bySemanticsLabel('Collect 1,000 coins'),
        );
        final double = tester.getRect(
          find.bySemanticsLabel('Double to 2,000 coins with a video'),
        );
        expect(collect.bottom, lessThanOrEqualTo(size.height));
        expect(double.top, greaterThanOrEqualTo(0));
        expect(double.bottom, lessThanOrEqualTo(collect.top));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('coach mark', () {
    testWidgets('the first building fall after the tutorial shows the '
        'bubble instead of a free level, once', (tester) async {
      final progress = fakeProgress(
        settledProgress().copyWith(coachMarkSeen: false, skills: _bought),
      );
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: FakeRewardedAds(),
        size: const Size(375, 667),
      );
      await climbAndFall(tester, game, 40);
      await wait(tester, 3000);
      expect(find.text(coachMarkText), findsOneWidget);
      expect(find.bySemanticsLabel(_freeTab), findsNothing);
      expect(progress.value.coachMarkSeen, isTrue);

      await tester.tap(find.text(coachMarkText));
      await wait(tester, 500);
      expect(find.text(coachMarkText), findsNothing);

      await tapLabel(tester, 'Play again');
      await wait(tester, 300);
      await crashAt(tester, game, 40);
      await wait(tester, 3000);
      expect(find.text(coachMarkText), findsNothing);
      expect(find.bySemanticsLabel(_freeTab), findsOneWidget);
    });

    testWidgets('on the menu, when no skill was bought: over Stamina, gone '
        'at the first tap, never again', (tester) async {
      final progress = fakeProgress(
        settledProgress().copyWith(coachMarkSeen: false),
      );
      await pumpApp(tester, progress: progress);
      await wait(tester, 2000);
      final bubble = find.text(coachMarkText);
      expect(bubble, findsOneWidget);
      final stamina = tester.getRect(
        find.bySemanticsLabel(RegExp('^Stamina, level 0')),
      );
      final rect = tester.getRect(bubble);
      expect(rect.bottom, lessThan(stamina.top));
      expect(progress.value.coachMarkSeen, isTrue);

      await tester.tapAt(const Offset(200, 120));
      await wait(tester, 500);
      expect(bubble, findsNothing);
    });
  });
}

/// A skill already bought: the menu shows no coach mark, so the game over
/// is where it appears.
const _bought = SkillLevels({Skill.income: 1});
