import 'package:flutter/material.dart';
import 'package:ladder_rush/game/config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ladder_rush/game/daily_reward.dart';
import 'package:ladder_rush/game/ladder_rush_game.dart';
import 'package:ladder_rush/game/missions.dart';
import 'package:ladder_rush/game/progress.dart';
import 'package:ladder_rush/game/shop.dart';
import 'package:ladder_rush/services/progress_repository.dart';
import 'package:ladder_rush/services/score_repository.dart';
import 'package:ladder_rush/ui/widgets.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

/// A player who has done the tutorial and claimed today's reward, so the
/// daily popup stays away.
Progress _settled({
  int coins = 0,
  String? name = 'Bo',
  List<Mission> missions = const [],
}) => Progress(
  tutorialDone: true,
  coins: coins,
  playerName: name,
  missions: missions,
  daily: DailyState(day: 1, lastClaimDay: DailyState.dayNumber(DateTime.now())),
);

/// Taps what the screen reader calls [label], scrolled into view first.
Future<void> _tap(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
}

/// Lets timers, futures and transitions run, frame by frame.
Future<void> _wait(WidgetTester tester, [int ms = 1000]) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// From the menu, climbs and falls at [meters]; the game-over screen is
/// up and its tap guard has passed.
Future<void> _climbAndFall(
  WidgetTester tester,
  LadderRushGame game,
  int meters,
) async {
  await _tap(tester, 'Climb, start climbing');
  await crashAt(tester, game, meters);
  await _wait(tester, 350);
}

void main() {
  testWidgets('one tap on PLAY AGAIN starts a new climb, after the 0.3 s '
      'guard', (tester) async {
    final game = await pumpApp(tester, progress: fakeProgress(_settled()));
    await _tap(tester, 'Climb, start climbing');
    await crashAt(tester, game, 120);

    // A swipe still in progress can't hit it.
    await _wait(tester, 150);
    await _tap(tester, 'Play again');
    expect(game.status.value, GameStatus.gameOver);

    await _wait(tester, 200);
    await _tap(tester, 'Play again');
    expect(game.status.value, GameStatus.playing);
  });

  testWidgets('the name is asked once, on the first top-10 climb, and '
      'renames that climb', (tester) async {
    final scores = FakeScoreRepository();
    final progress = fakeProgress(_settled(name: null));
    final game = await pumpApp(tester, progress: progress, scores: scores);

    await _climbAndFall(tester, game, 120);
    await _wait(tester, 1000);
    expect(find.text('Name your climber'), findsOneWidget);
    await _wait(tester);
    await tester.enterText(find.byType(TextField), 'Ana');
    await _tap(tester, 'SAVE');
    await _wait(tester);
    expect(progress.value.playerName, 'Ana');
    expect(scores.entries.single.name, 'Ana');

    await _wait(tester, 400);
    await _tap(tester, 'Play again');
    await crashAt(tester, game, 60);
    await _wait(tester, 2000);
    expect(find.text('Name your climber'), findsNothing);
    expect(scores.entries.map((e) => e.name), everyElement('Ana'));
  });

  testWidgets('the shop buys a climber and puts it in use, then selects '
      'another owned one', (tester) async {
    final progress = fakeProgress(_settled(coins: 1200));
    await pumpApp(tester, progress: progress);

    await _tap(tester, 'Shop, something new to buy');
    await _wait(tester, 400);
    await tester.tap(find.text('CLIMBERS'));
    await _wait(tester, 400);

    await tester.tap(find.text('Window Washer').last);
    await tester.pump();
    await tester.tap(
      find.bySemanticsLabel('Buy Window Washer for 1,000 coins'),
    );
    await _wait(tester, 2000);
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
    await _wait(tester, 1000);
    expect(progress.value.selectedClimber, kDefaultClimberId);
    expect(progress.value.coins, 200);
  });

  testWidgets('the daily reward opens on the menu, and closing it any way '
      'still claims the coins', (tester) async {
    final progress = fakeProgress(const Progress(tutorialDone: true));
    await pumpApp(tester, progress: progress);
    await _wait(tester, 1000);
    expect(find.bySemanticsLabel(RegExp('^Claim ')), findsOneWidget);

    // A tap on the scrim, outside the panel.
    await tester.tapAt(const Offset(8, 8));
    await _wait(tester, 2000);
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
    final progress = fakeProgress(_settled(missions: done));
    await pumpApp(tester, progress: progress);

    await _tap(tester, 'Missions, rank up ready');
    await _wait(tester);
    await _tap(tester, 'RANK UP!');
    await _wait(tester, 1000);
    expect(find.bySemanticsLabel('NICE!'), findsOneWidget);

    await _tap(tester, 'NICE!');
    await _wait(tester, 2000);
    expect(progress.value.rank, 2);
    expect(progress.value.coins, const RankUp(2).coins);
    expect(progress.value.missions.where((m) => m.isDone), isEmpty);
    expect(progress.value.missions, hasLength(3));
  });

  testWidgets('settings toggles are saved', (tester) async {
    final repository = FakeProgressRepository(_settled());
    final progress = ProgressStore(repository);
    await pumpApp(tester, progress: progress);

    await _tap(tester, 'Settings');
    await _wait(tester);
    await tester.tap(find.text('Sound'));
    await tester.tap(find.text('Reduce motion'));
    await tester.pump();
    expect(repository.saved!.settings.sound, isFalse);
    expect(repository.saved!.settings.haptics, isTrue);
    expect(repository.saved!.settings.reduceMotion, isTrue);
  });

  testWidgets('the leaderboard hides WORLD without a games service', (
    tester,
  ) async {
    await pumpApp(tester, progress: fakeProgress(_settled()));
    await _tap(tester, 'Scores');
    await _wait(tester);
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
      progress: fakeProgress(_settled(coins: 300)),
    );
    await _tap(tester, 'Climb, start climbing');
    await _wait(tester, 300);
    game.distance = 100 * kUnitsPerMeter;
    await blockClimber(tester, game);
    for (var i = 0; i < 60 && game.status.value != GameStatus.secondWind; i++) {
      await advance(tester, game, 0.1);
    }
    expect(game.status.value, GameStatus.secondWind);
    await _wait(tester, 1000);

    game.lifecycleStateChange(AppLifecycleState.paused);
    await _wait(tester, 10000);
    expect(game.status.value, GameStatus.secondWind);

    game.lifecycleStateChange(AppLifecycleState.resumed);
    await _wait(tester, 5000);
    expect(game.status.value, GameStatus.gameOver);
  });

  testWidgets('the menu, shop, settings, scores and game over fit a small '
      'phone with the largest text', (tester) async {
    // Today's reward not claimed yet, so the daily popup opens first.
    final progress = fakeProgress(
      const Progress(tutorialDone: true, coins: 100, playerName: 'Bo'),
    );
    final game = await pumpApp(
      tester,
      progress: progress,
      online: FakeOnlineLeaderboard(),
      size: const Size(375, 667),
      textScale: 3,
    );

    await _wait(tester);
    expect(find.bySemanticsLabel(RegExp('^Claim ')), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await _wait(tester, 2000);

    await _tap(tester, RegExp('^Missions'));
    await _wait(tester);
    await _tap(tester, 'CLOSE');
    await _wait(tester);

    await _tap(tester, 'Shop');
    await _wait(tester, 400);
    await tester.tap(find.text('CLIMBERS'));
    await _wait(tester, 400);
    await _tap(tester, 'Back');
    await _wait(tester, 400);

    await _tap(tester, 'Settings');
    await _wait(tester);
    await _tap(tester, 'Close');
    await _wait(tester);

    await _tap(tester, 'Scores');
    await _wait(tester);
    await tester.tap(find.text('MY BEST'));
    await _wait(tester);
    await tester.tapAt(const Offset(8, 8));
    await _wait(tester);

    await _climbAndFall(tester, game, 120);
    await _wait(tester, 3000);
    // Layout errors fail the test on their own; this checks we got here.
    expect(find.bySemanticsLabel('Play again'), findsOneWidget);
  });

  testWidgets('pause, then QUIT asks first and leaves the climb', (
    tester,
  ) async {
    final game = await pumpApp(tester, progress: fakeProgress(_settled()));
    await _tap(tester, 'Climb, start climbing');
    await _wait(tester, 500);
    await _tap(tester, 'Pause');
    await _wait(tester, 300);
    expect(game.status.value, GameStatus.paused);

    await _tap(tester, 'QUIT');
    await _wait(tester, 500);
    expect(find.text('Leave this climb?'), findsOneWidget);
    await _tap(tester, 'KEEP CLIMBING');
    await _wait(tester, 500);
    expect(game.status.value, GameStatus.paused);

    await _tap(tester, 'QUIT');
    await _wait(tester, 500);
    await _tap(tester, 'LEAVE');
    await _wait(tester);
    expect(game.status.value, isNot(GameStatus.paused));
    expect(game.status.value, isNot(GameStatus.playing));
  });
}
