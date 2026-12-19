import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/ad_service.dart';
import 'package:parkour_rush/ui/reward_button.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

/// From the menu, climbs to [meters] and falls; returns when the Second
/// Wind dialog is up (or the climb is over).
Future<void> _fallIntoSecondWind(
  WidgetTester tester,
  ParkourRushGame game, {
  int meters = 100,
}) async {
  await tapLabel(tester, 'Climb, start climbing');
  await wait(tester, 300);
  game.distance = meters * kUnitsPerMeter;
  await blockClimber(tester, game);
  for (var i = 0; i < 30 && game.status.value == GameStatus.playing; i++) {
    await advance(tester, game, 0.1);
  }
  for (var i = 0; i < 30 && game.status.value == GameStatus.dying; i++) {
    await advance(tester, game, 0.1);
  }
  await wait(tester, 400);
}

void main() {
  group('Second Wind', () {
    for (final decline in [false, true]) {
      testWidgets('a Second Wind ${decline ? 'declined' : 'left to run out'} '
          'scores the height the HUD showed at the crash', (tester) async {
        final game = await pumpApp(
          tester,
          progress: fakeProgress(settledProgress(coins: 300)),
          ads: FakeRewardedAds(),
        );
        game.startRun(startMeters: 400, on: endless);
        await wait(tester, 1500);
        int? hudAtCrash;
        void onStatus() {
          if (game.status.value == GameStatus.dying) {
            hudAtCrash ??= game.meters.value;
          }
        }

        game.status.addListener(onStatus);
        addTearDown(() => game.status.removeListener(onStatus));
        await blockClimber(tester, game);
        await wait(tester, 2000);
        expect(game.status.value, GameStatus.secondWind);
        if (decline) await tester.tap(find.text('No thanks'));
        await wait(tester, 9000);

        expect(game.status.value, GameStatus.gameOver);
        expect(game.lastResult!.meters, hudAtCrash);
        // The count-up ends on it.
        expect(find.text('${hudAtCrash}m'), findsWidgets);
      });
    }

    testWidgets('an earned video is kept even if No thanks is tapped before '
        'the climb continues', (tester) async {
      final ads = FakeRewardedAds();
      final progress = fakeProgress(settledProgress(coins: 120));
      final game = await pumpApp(tester, progress: progress, ads: ads);
      await _fallIntoSecondWind(tester, game);
      await tapLabel(tester, 'Continue with a video');
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('No thanks'));
      await wait(tester, 1500);
      expect(game.status.value, isNot(GameStatus.gameOver));
      expect(game.status.value, isNot(GameStatus.secondWind));
    });

    testWidgets('with too few coins and a video ready the dialog shows, and '
        'the video continues the climb without spending coins', (tester) async {
      final ads = FakeRewardedAds();
      final feedback = FakeFeedback();
      final progress = fakeProgress(settledProgress(coins: 120));
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: ads,
        feedback: feedback,
      );
      await _fallIntoSecondWind(tester, game);
      expect(game.status.value, GameStatus.secondWind);
      expect(find.text('You have 120'), findsOneWidget);

      var mutedDuringVideo = false;
      final video = ads.hold = Completer();
      ads.onShow = () => mutedDuringVideo = feedback.muted;
      await tapLabel(tester, 'Continue with a video');
      await wait(tester, 6000);
      // The ring is frozen while the video is up.
      expect(game.status.value, GameStatus.secondWind);
      expect(mutedDuringVideo, isTrue);

      final wakes = feedback.wakes;
      video.complete(VideoResult.earned);
      await wait(tester, 1000);
      expect(feedback.muted, isFalse);
      // Sound comes back even if the video's player took the session.
      expect(feedback.wakes, wakes + 1);
      expect(game.status.value, isNot(GameStatus.gameOver));
      expect(game.status.value, isNot(GameStatus.secondWind));
      expect(progress.value.coins, 120);
    });

    testWidgets('a video closed early gives nothing, and the ring goes on', (
      tester,
    ) async {
      final ads = FakeRewardedAds(result: VideoResult.closedEarly);
      final game = await pumpApp(
        tester,
        progress: fakeProgress(settledProgress(coins: 300)),
        ads: ads,
      );
      await _fallIntoSecondWind(tester, game);
      await tapLabel(tester, 'Continue with a video');
      await wait(tester, 500);
      expect(game.status.value, GameStatus.secondWind);
      expect(find.bySemanticsLabel('Continue with a video'), findsNothing);
      expect(find.text(RewardButton.failedText), findsNothing);

      await wait(tester, 6000);
      expect(game.status.value, GameStatus.gameOver);
    });

    testWidgets('without coins or a video there is no dialog; a video that '
        'loads while it is open adds no button', (tester) async {
      final ads = FakeRewardedAds(ready: false);
      final game = await pumpApp(
        tester,
        progress: fakeProgress(settledProgress(coins: 120)),
        ads: ads,
      );
      await _fallIntoSecondWind(tester, game);
      expect(game.status.value, GameStatus.gameOver);

      await tapLabel(tester, 'Play again');
      await wait(tester, 300);
      game.goToMenu();
      await wait(tester, 500);

      // Enough coins now, still no video: the dialog without its button.
      game.progress.addCoins(200);
      await _fallIntoSecondWind(tester, game);
      expect(game.status.value, GameStatus.secondWind);
      ads.isReady = true;
      await wait(tester, 300);
      expect(find.bySemanticsLabel('Continue with a video'), findsNothing);
    });

    testWidgets('a supporter gets one free CONTINUE, with no coin button and '
        'no video', (tester) async {
      final ads = FakeRewardedAds();
      final progress = fakeProgress(
        settledProgress(coins: 0).copyWith(supporter: true),
      );
      final game = await pumpApp(tester, progress: progress, ads: ads);
      await _fallIntoSecondWind(tester, game);
      expect(game.status.value, GameStatus.secondWind);
      expect(find.bySemanticsLabel(RegExp('^Continue for 200')), findsNothing);
      expect(find.bySemanticsLabel('Continue with a video'), findsNothing);

      await tapLabel(tester, 'Continue for free');
      await wait(tester, 1000);
      expect(game.status.value, isNot(GameStatus.gameOver));
      expect(ads.shown, 0);
    });
  });

  group('double coins', () {
    testWidgets('banks the climb\'s coins once more, once, only after the '
        'video, and only from 10 coins', (tester) async {
      final ads = FakeRewardedAds(result: VideoResult.failed);
      final progress = fakeProgress(const Progress(tutorialDone: true));
      final game = await pumpGame(tester, progress: progress, ads: ads);

      game.startRun(on: endless);
      game.coins.value = 9;
      await crashAt(tester, game, 30);
      expect(game.canDoubleCoins, isFalse);

      game.startRun(on: endless);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      final banked = progress.value.coins;
      expect(await game.doubleLastCoins(), VideoResult.failed);
      expect(progress.value.coins, banked);

      ads.result = VideoResult.closedEarly;
      expect(await game.doubleLastCoins(), VideoResult.closedEarly);
      expect(progress.value.coins, banked);

      ads.result = VideoResult.earned;
      expect(await game.doubleLastCoins(), VideoResult.earned);
      expect(progress.value.coins, banked + 46);
      expect(await game.doubleLastCoins(), VideoResult.failed);
      expect(progress.value.coins, banked + 46);
    });

    testWidgets('a supporter\'s coins double by themselves on game over', (
      tester,
    ) async {
      final ads = FakeRewardedAds();
      final progress = fakeProgress(
        settledProgress().copyWith(supporter: true),
      );
      final game = await pumpApp(tester, progress: progress, ads: ads);
      await tapLabel(tester, 'Climb, start climbing');
      await wait(tester, 300);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      final earned = game.lastResult!.coins;
      await wait(tester, 3000);
      expect(progress.value.coins, earned * 2);
      expect(find.textContaining('$earned supporter bonus'), findsOneWidget);
      expect(ads.shown, 0);
    });

    testWidgets('the game-over ×2 button doubles the count after the video', (
      tester,
    ) async {
      final ads = FakeRewardedAds();
      final progress = fakeProgress(settledProgress());
      final game = await pumpApp(tester, progress: progress, ads: ads);
      await tapLabel(tester, 'Climb, start climbing');
      await wait(tester, 300);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      await wait(tester, 2000);
      final earned = game.lastResult!.coins;
      expect(progress.value.coins, earned);
      await tapLabel(tester, 'Double your coins with a video');
      await wait(tester, 2000);
      expect(progress.value.coins, earned * 2);
      expect(find.text('+${earned * 2}'), findsOneWidget);
      expect(find.textContaining('$earned doubled'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Double your coins with a video'),
        findsNothing,
      );
    });
  });

  group('daily ×2', () {
    testWidgets('the video doubles today\'s reward; the popup waits for a '
        'video that is still loading', (tester) async {
      final ads = FakeRewardedAds()
        ..isReady = false
        ..isLoading.value = true;
      final progress = fakeProgress(const Progress(tutorialDone: true));
      await pumpApp(tester, progress: progress, ads: ads);
      await wait(tester, 1000);
      expect(find.bySemanticsLabel(RegExp('^Claim ')), findsNothing);
      ads
        ..isReady = true
        ..isLoading.value = false;
      await wait(tester, 1000);
      await tapLabel(
        tester,
        'Claim ${kDailyRewards.first * 2} coins with a video',
      );
      await wait(tester, 2000);
      expect(progress.value.coins, kDailyRewards.first * 2);
      expect(progress.dailyOffer, isNull);
    });

    testWidgets('an earned video counts even if the popup is closed at '
        'once', (tester) async {
      final progress = fakeProgress(const Progress(tutorialDone: true));
      await pumpApp(tester, progress: progress, ads: FakeRewardedAds());
      await wait(tester, 1000);
      await tapLabel(
        tester,
        'Claim ${kDailyRewards.first * 2} coins with a video',
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(8, 8));
      await wait(tester, 2000);
      expect(progress.value.coins, kDailyRewards.first * 2);
    });

    testWidgets('a supporter sees one gold CLAIM ×2, and the scrim claims ×2 '
        'too', (tester) async {
      final progress = fakeProgress(
        const Progress(tutorialDone: true, supporter: true),
      );
      await pumpApp(tester, progress: progress, ads: FakeRewardedAds());
      await wait(tester, 1000);
      expect(
        find.bySemanticsLabel('Claim ${kDailyRewards.first * 2} coins'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('with a video')), findsNothing);
      await tester.tapAt(const Offset(8, 8));
      await wait(tester, 2000);
      expect(progress.value.coins, kDailyRewards.first * 2);
    });
  });

  // What the app runs while AdsConfig.enabled is false.
  group('videos switched off', () {
    testWidgets('no video is offered anywhere: daily, Second Wind, game '
        'over', (tester) async {
      final progress = fakeProgress(
        // On the Sky Palace: the fall at 100m is below its roof.
        const Progress(
          tutorialDone: true,
          coins: 300,
          buildingsCleared: 4,
          trophiesBackfilled: true,
        ),
      );
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: NoRewardedAds(),
      );
      await wait(tester, 1000);
      expect(find.bySemanticsLabel(RegExp('^Claim ')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('with a video')), findsNothing);
      await tester.tapAt(const Offset(8, 8));
      await wait(tester, 2000);

      await _fallIntoSecondWind(tester, game);
      expect(game.status.value, GameStatus.secondWind);
      expect(find.bySemanticsLabel(RegExp('with a video')), findsNothing);
      await tester.tap(find.text('No thanks'));
      await wait(tester, 3000);
      expect(game.status.value, GameStatus.gameOver);

      game.startRun(on: endless);
      await wait(tester, 300);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      await wait(tester, 3000);
      expect(game.canDoubleCoins, isTrue);
      expect(find.bySemanticsLabel(RegExp('with a video')), findsNothing);
    });

    testWidgets('a supporter still gets every free reward', (tester) async {
      final progress = fakeProgress(
        const Progress(tutorialDone: true, supporter: true),
      );
      final game = await pumpApp(
        tester,
        progress: progress,
        ads: NoRewardedAds(),
      );
      await wait(tester, 1000);
      await tapLabel(tester, 'Claim ${kDailyRewards.first * 2} coins');
      await wait(tester, 2000);
      expect(progress.value.coins, kDailyRewards.first * 2);

      final before = progress.value.coins;
      game.startRun(on: endless);
      await wait(tester, 300);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      await wait(tester, 3000);
      final earned = game.lastResult!.coins;
      expect(progress.value.coins, before + earned * 2);
      // The first climb makes the top 10: skip naming the climber.
      await tester.tap(find.text('Not now'));
      game.goToMenu();
      await wait(tester, 500);
      game.startRun(startMeters: 400, on: endless);
      await wait(tester, 1500);
      await blockClimber(tester, game);
      await wait(tester, 2000);
      expect(game.status.value, GameStatus.secondWind);
      await tapLabel(tester, 'Continue for free');
      await wait(tester, 1000);
      expect(game.status.value, isNot(GameStatus.gameOver));
    });
  });
}
