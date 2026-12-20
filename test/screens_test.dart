import 'package:flutter/material.dart';
import 'package:parkour_rush/game/achievements.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/shop.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:parkour_rush/services/supporter_pack.dart';
import 'package:parkour_rush/ui/design.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

void main() {
  testWidgets('one tap on PLAY AGAIN starts a new climb, after the 0.3 s '
      'guard', (tester) async {
    final game = await pumpApp(
      tester,
      progress: fakeProgress(settledProgress()),
    );
    await tapLabel(tester, 'Climb, start climbing');
    await crashAt(tester, game, 120);

    // A swipe still in progress can't hit it.
    await wait(tester, 150);
    await tapLabel(tester, 'Play again');
    expect(game.status.value, GameStatus.gameOver);

    await wait(tester, 200);
    await tapLabel(tester, 'Play again');
    expect(game.status.value, GameStatus.playing);
  });

  testWidgets('the name is asked once, on the first top-10 climb after '
      'the very first one, and renames that climb', (tester) async {
    // A climb was made before (the tutorial's).
    final scores = FakeScoreRepository(best: 50);
    final progress = fakeProgress(settledProgress(name: null));
    final game = await pumpApp(tester, progress: progress, scores: scores);

    await climbAndFall(tester, game, 120);
    // Once the screen has settled; one climb on the board: no "top 10".
    await wait(tester, 1000);
    expect(find.text('Name your climber'), findsNothing);
    await wait(tester, 1500);
    expect(find.text('Name your climber'), findsOneWidget);
    expect(find.text('You made the top 10!'), findsNothing);
    await wait(tester);
    await tester.enterText(find.byType(TextField), 'Ana');
    await tapLabel(tester, 'SAVE');
    await wait(tester);
    expect(progress.value.playerName, 'Ana');
    expect(scores.entries.single.name, 'Ana');

    await wait(tester, 400);
    await tapLabel(tester, 'Play again');
    await crashAt(tester, game, 60);
    await wait(tester, 2000);
    expect(find.text('Name your climber'), findsNothing);
    expect(scores.entries.map((e) => e.name), everyElement('Ana'));
  });

  testWidgets('the name never opens over Scores: it waits until Scores '
      'closes', (tester) async {
    final progress = fakeProgress(settledProgress(name: null));
    final game = await pumpApp(
      tester,
      progress: progress,
      scores: FakeScoreRepository(best: 50),
    );
    await climbAndFall(tester, game, 120);
    await wait(tester, 400);
    await tapLabel(tester, 'Scores');
    await wait(tester, 4000);
    expect(find.text('Name your climber'), findsNothing);

    await tapLabel(tester, 'CLOSE');
    await wait(tester, 1000);
    expect(find.text('Name your climber'), findsOneWidget);
  });

  testWidgets('the shop buys a climber and puts it in use, then selects '
      'another owned one', (tester) async {
    final progress = fakeProgress(settledProgress(coins: 1200));
    await pumpApp(tester, progress: progress);

    await tapLabel(tester, 'Shop, something new to buy');
    await wait(tester, 400);
    await tester.tap(find.text('CLIMBERS'));
    await wait(tester, 400);

    await tester.tap(find.text('Window Washer').last);
    await tester.pump();
    await tester.tap(
      find.bySemanticsLabel('Buy Window Washer for 1,000 coins'),
    );
    await wait(tester, 2000);
    expect(progress.value.coins, 200);
    expect(progress.value.owns('washer'), isTrue);
    expect(progress.value.selectedClimber, 'washer');
    expect(find.bySemanticsLabel('In use'), findsOneWidget);

    // Not enough for the next one: the action says so and does nothing.
    await tester.tap(find.text('Firefighter').last);
    await tester.pump();
    expect(find.bySemanticsLabel('Need 2,300 more coins'), findsOneWidget);

    await tester.tap(find.text('Builder').last);
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Select Builder'));
    await wait(tester, 1000);
    expect(progress.value.selectedClimber, kDefaultClimberId);
    expect(progress.value.coins, 200);
  });

  testWidgets('every climber card scrolls clear of the pinned button, '
      'on an iPhone 17e at the largest text', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
    addTearDown(tester.view.resetPadding);
    await pumpApp(
      tester,
      progress: fakeProgress(settledProgress()),
      size: const Size(390, 844),
      textScale: kPanelMaxTextScale,
    );
    await tapLabel(tester, RegExp('^Shop'));
    await wait(tester, 400);
    await tester.tap(find.text('CLIMBERS'));
    await wait(tester, 400);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await wait(tester, 600);
    final button = tester.getRect(find.bySemanticsLabel('In use')).top;
    for (final c in kClimbers) {
      final name = tester.getRect(find.text(c.name).last);
      expect(name.bottom, lessThan(button), reason: c.name);
    }
  });

  testWidgets('the daily reward opens on the menu, and closing it any way '
      'still claims the coins', (tester) async {
    final progress = fakeProgress(const Progress(tutorialDone: true));
    await pumpApp(tester, progress: progress);
    await wait(tester, 1000);
    expect(find.bySemanticsLabel(RegExp('^Claim ')), findsOneWidget);

    // A tap on the scrim, outside the panel.
    await tester.tapAt(const Offset(8, 8));
    await wait(tester, 2000);
    expect(progress.value.coins, kDailyRewards.first);
    expect(progress.dailyOffer, isNull);
    expect(find.bySemanticsLabel(RegExp('^Claim ')), findsNothing);
  });

  testWidgets('three done missions rank up from the missions panel and pay '
      'the reward once', (tester) async {
    const done = [
      Mission(type: MissionType.climbs, goal: 3, progress: 3),
      Mission(type: MissionType.gaps, goal: 10, progress: 10),
      Mission(type: MissionType.pigeons, goal: 5, progress: 5),
    ];
    final progress = fakeProgress(settledProgress(missions: done));
    await pumpApp(tester, progress: progress);

    await tapLabel(tester, 'Missions, rank up ready');
    await wait(tester);
    await tapLabel(tester, 'RANK UP!');
    await wait(tester, 1000);
    expect(find.bySemanticsLabel('NICE!'), findsOneWidget);

    await tapLabel(tester, 'NICE!');
    await wait(tester, 2000);
    expect(progress.value.rank, 2);
    expect(progress.value.coins, const RankUp(2).coins);
    expect(progress.value.missions.where((m) => m.isDone), isEmpty);
    expect(progress.value.missions, hasLength(3));
  });

  testWidgets('settings toggles are saved', (tester) async {
    final repository = FakeProgressRepository(settledProgress());
    final progress = ProgressStore(repository);
    await pumpApp(tester, progress: progress);

    await tapLabel(tester, 'Settings');
    await wait(tester);
    await tester.tap(find.text('Music'));
    await tester.tap(find.text('Reduce motion'));
    await tester.pump();
    expect(repository.saved!.settings.music, isFalse);
    expect(repository.saved!.settings.sfx, isTrue);
    expect(repository.saved!.settings.haptics, isTrue);
    expect(repository.saved!.settings.reduceMotion, isTrue);
  });

  testWidgets('the leaderboard hides WORLD without a games service', (
    tester,
  ) async {
    await pumpApp(tester, progress: fakeProgress(settledProgress()));
    await tapLabel(tester, 'Scores');
    await wait(tester);
    expect(find.text('TOP CLIMBERS'), findsOneWidget);
    expect(find.text('WORLD'), findsNothing);
    expect(
      find.text('No climbs yet. Your best climbs show up here.'),
      findsOneWidget,
    );
  });

  testWidgets('the Second Wind ring stops while the app is in the '
      'background', (tester) async {
    final game = await pumpApp(
      tester,
      progress: fakeProgress(settledProgress(coins: 300)),
    );
    await tapLabel(tester, 'Climb, start climbing');
    await wait(tester, 300);
    game.distance = 100 * kUnitsPerMeter;
    await blockClimber(tester, game);
    for (var i = 0; i < 60 && game.status.value != GameStatus.secondWind; i++) {
      await advance(tester, game, 0.1);
    }
    expect(game.status.value, GameStatus.secondWind);
    await wait(tester, 1000);

    game.lifecycleStateChange(AppLifecycleState.paused);
    await wait(tester, 10000);
    expect(game.status.value, GameStatus.secondWind);

    game.lifecycleStateChange(AppLifecycleState.resumed);
    await wait(tester, 5000);
    expect(game.status.value, GameStatus.gameOver);
  });

  testWidgets('the menu, shop, settings, scores and game over fit a small '
      'phone with the largest text', (tester) async {
    // Today's reward not claimed yet, so the daily popup opens first.
    // Some trophies locked (cards with bars and rewards), one new; none
    // that a short climb could earn.
    const locked = {
      Trophy.cloudHopper,
      Trophy.skysNoLimit,
      Trophy.spaceCadet,
      Trophy.bareHands,
      Trophy.pigeonWhisperer,
      Trophy.wallRegular,
      Trophy.fullCrew,
      Trophy.coinCollector,
    };
    final progress = fakeProgress(
      Progress(
        tutorialDone: true,
        coins: 100,
        playerName: 'Bo',
        trophies: {
          for (final e in allTrophies.entries)
            if (!locked.contains(e.key)) e.key: e.value,
        },
        newTrophies: const {Trophy.helmetWhatHelmet},
        trophiesBackfilled: true,
      ),
    );
    final pack = SupporterPack(purchases: FakePurchases(), progress: progress);
    await pack.start();
    final ads = FakeRewardedAds();
    final game = await pumpApp(
      tester,
      progress: progress,
      online: FakeOnlineLeaderboard(),
      // A video is ready for the daily popup; none by the climb's end.
      ads: ads,
      pack: pack,
      size: const Size(375, 667),
      textScale: 3,
    );

    await wait(tester);
    expect(find.bySemanticsLabel(RegExp('^Claim ')), findsWidgets);
    await tester.tapAt(const Offset(8, 8));
    await wait(tester, 2000);

    await tapLabel(tester, RegExp('^Missions'));
    await wait(tester);
    await tapLabel(tester, 'CLOSE');
    await wait(tester);

    await tapLabel(tester, 'Shop');
    await wait(tester, 400);
    await tester.tap(find.text('CLIMBERS'));
    await wait(tester, 400);
    await tapLabel(tester, RegExp('^Supporter Pack, '));
    await wait(tester);
    await tapLabel(tester, 'Not now');
    await wait(tester);
    await tapLabel(tester, 'Back');
    await wait(tester, 400);

    await tapLabel(tester, 'Settings');
    await wait(tester);
    await tapLabel(tester, 'Close');
    await wait(tester);

    await tapLabel(tester, 'Scores, new trophy');
    await wait(tester);
    await tester.tap(find.text('MY BEST'));
    await wait(tester);
    await tapLabel(tester, RegExp('^Trophies, '));
    await wait(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Kilometre Club')));
    await wait(tester);
    // The detail's CLOSE, over the Scores dialog's.
    await tester.tap(find.bySemanticsLabel('CLOSE').last);
    await wait(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await wait(tester);
    await tapLabel(tester, 'Back');
    await wait(tester);
    await tester.tapAt(const Offset(8, 8));
    await wait(tester);

    ads.isReady = false;
    // Below the Corner House's roof (60m).
    await climbAndFall(tester, game, 40);
    await wait(tester, 3000);
    // Layout errors fail the test on their own; this checks we got here.
    expect(find.bySemanticsLabel('Play again'), findsOneWidget);
  });

  testWidgets('pause, then QUIT asks first and leaves the climb', (
    tester,
  ) async {
    final game = await pumpApp(
      tester,
      progress: fakeProgress(settledProgress()),
    );
    await tapLabel(tester, 'Climb, start climbing');
    await wait(tester, 500);
    await tapLabel(tester, 'Pause');
    await wait(tester, 300);
    expect(game.status.value, GameStatus.paused);

    await tapLabel(tester, 'QUIT');
    await wait(tester, 500);
    expect(find.text('Leave this climb?'), findsOneWidget);
    await tapLabel(tester, 'KEEP CLIMBING');
    await wait(tester, 500);
    expect(game.status.value, GameStatus.paused);

    await tapLabel(tester, 'QUIT');
    await wait(tester, 500);
    await tapLabel(tester, 'LEAVE');
    await wait(tester);
    expect(game.status.value, isNot(GameStatus.paused));
    expect(game.status.value, isNot(GameStatus.playing));
  });
}
