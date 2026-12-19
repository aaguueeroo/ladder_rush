import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/ui/format.dart';
import 'package:parkour_rush/ui/widgets.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

/// The number a [CoinChip] shows; [index] picks one when several are up.
String chipText(WidgetTester tester, {int index = 0}) => tester
    .widget<Text>(
      find
          .descendant(of: find.byType(CoinChip), matching: find.byType(Text))
          .at(index),
    )
    .data!;

void main() {
  test('the shower grows with the amount', () {
    expect(CoinTier.forAmount(2), CoinTier.tiny);
    expect(CoinTier.forAmount(10), CoinTier.tiny);
    expect(CoinTier.forAmount(11), CoinTier.small);
    expect(CoinTier.forAmount(99), CoinTier.small);
    expect(CoinTier.forAmount(100), CoinTier.medium);
    expect(CoinTier.forAmount(499), CoinTier.medium);
    expect(CoinTier.forAmount(500), CoinTier.big);
    expect(CoinTier.forAmount(1499), CoinTier.big);
    expect(CoinTier.forAmount(1500), CoinTier.huge);
    expect(CoinTier.forAmount(2000), CoinTier.huge);
  });

  testWidgets('overlapping flights and coins picked up meanwhile add up: '
      'the chip never shows coins still in the air and ends on the exact '
      'total', (tester) async {
    final coins = ValueNotifier(100);
    final ledger = CoinLedger();
    final chip = GlobalKey<CoinChipState>();
    final source = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Positioned(
              top: 400,
              left: 100,
              child: SizedBox(key: source, width: 10, height: 10),
            ),
            Positioned(
              top: 40,
              right: 16,
              child: ValueListenableBuilder(
                valueListenable: coins,
                builder: (_, c, _) =>
                    CoinChip(key: chip, coins: c, ledger: ledger),
              ),
            ),
          ],
        ),
      ),
    );
    void reward(int n) {
      coins.value += n;
      CoinFly.launch(
        tester.element(find.byKey(source)),
        ledger.reserve(n),
        from: rectOf(source),
        chip: chip,
      );
    }

    int shown() => int.parse(chipText(tester).replaceAll(',', ''));

    reward(50);
    await tester.pump();
    expect(shown(), 100);
    await tester.pump(const Duration(milliseconds: 100));
    reward(400);
    coins.value += 1; // a coin picked up shows at once
    await tester.pump();
    expect(shown(), 101);

    // 6 + 10 coins are flying: 14 more would pass 24, so the oldest flight
    // (the 50) lands at once.
    reward(600);
    await tester.pump();
    expect(shown(), 151);

    var last = shown();
    for (var i = 0; i < 40; i++) {
      if (i == 10) coins.value += 1;
      await tester.pump(const Duration(milliseconds: 50));
      expect(shown(), greaterThanOrEqualTo(last));
      expect(shown(), lessThanOrEqualTo(coins.value));
      last = shown();
    }
    expect(shown(), 1152);
    expect(ledger.inAir, 0);
  });

  testWidgets('a zone bonus waits in the air, and pausing lands it at once', (
    tester,
  ) async {
    final feedback = FakeFeedback();
    final game = await pumpApp(
      tester,
      progress: fakeProgress(settledProgress()),
      feedback: feedback,
    );
    // Zones are the endless building's.
    game.startRun(on: endless);
    await wait(tester, 300);
    await emptyWorld(tester, game);
    game.distance = 400 * kUnitsPerMeter;
    await advance(tester, game, 1 / 60);
    expect(game.coins.value, 50);
    await tester.pump(const Duration(milliseconds: 300));
    // The banner hasn't settled: the coins haven't left yet.
    expect(chipText(tester), '0');

    game.pauseRun();
    await tester.pump();
    expect(chipText(tester), '50');
    expect(feedback.coins, 0);
    await wait(tester, 2000);
  });

  testWidgets('a zone bonus flies into the chip once its banner settles', (
    tester,
  ) async {
    final feedback = FakeFeedback();
    final game = await pumpApp(
      tester,
      progress: fakeProgress(settledProgress()),
      feedback: feedback,
    );
    // Zones are the endless building's.
    game.startRun(on: endless);
    await wait(tester, 300);
    await emptyWorld(tester, game);
    game.distance = 400 * kUnitsPerMeter;
    await advance(tester, game, 1 / 60);
    await wait(tester, 1500);
    expect(chipText(tester), '50');
    expect(feedback.coins, greaterThan(0));
    game.pauseRun();
    await wait(tester, 2000);
  });

  group('game over', () {
    const doneMissions = [
      Mission(type: MissionType.climbs, goal: 3, progress: 3),
      Mission(type: MissionType.gaps, goal: 10, progress: 10),
      Mission(type: MissionType.pigeons, goal: 5, progress: 5),
    ];

    testWidgets('the balance starts at the old balance and ends at old '
        'balance + the climb + the rank-up + the ×2', (tester) async {
      final feedback = FakeFeedback();
      final progress = fakeProgress(
        settledProgress(coins: 1000, missions: doneMissions),
      );
      final game = await pumpApp(
        tester,
        progress: progress,
        feedback: feedback,
        ads: FakeRewardedAds(),
      );
      await tapLabel(tester, 'Climb, start climbing');
      await wait(tester, 300);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      final earned = game.lastResult!.coins;
      final rankUp = game.lastResult!.missionCoins;
      expect(rankUp, greaterThan(0));
      String balance(int n) => formatCount(1000 + n);
      // Everything is saved, but the balance shows it as it lands.
      expect(progress.value.coins, 1000 + earned + rankUp);
      expect(find.text('1,000'), findsOneWidget);

      await wait(tester, 3000);
      expect(find.text(balance(earned)), findsOneWidget);
      expect(feedback.coins, greaterThan(0));

      await tapLabel(tester, 'NICE!');
      await wait(tester, 2000);
      expect(find.text(balance(earned + rankUp)), findsOneWidget);

      await tapLabel(tester, 'Double your coins with a video');
      await wait(tester, 2500);
      final total = earned * 2 + rankUp;
      expect(progress.value.coins, 1000 + total);
      expect(find.text(balance(total)), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('You now have ${balance(total)} coins')),
        findsOneWidget,
      );
    });

    testWidgets('a tap on the score before the bank: no flight, the balance '
        'counts up', (tester) async {
      final feedback = FakeFeedback();
      final game = await pumpApp(
        tester,
        progress: fakeProgress(settledProgress(coins: 1000)),
        feedback: feedback,
      );
      await tapLabel(tester, 'Climb, start climbing');
      await wait(tester, 300);
      await emptyWorld(tester, game);
      game.coins.value = 46;
      await crashAt(tester, game, 30);
      final earned = game.lastResult!.coins;
      final sounds = feedback.coins;
      await tester.tap(find.text(game.lastResult!.cause!.message));
      await wait(tester, 2000);
      expect(find.text(formatCount(1000 + earned)), findsOneWidget);
      expect(feedback.coins, sounds);
    });
  });

  testWidgets('reduce motion: no flights, in the climb or on game over; the '
      'chips count up', (tester) async {
    final feedback = FakeFeedback();
    final game = await pumpApp(
      tester,
      progress: fakeProgress(
        // Too few coins for a Second Wind.
        settledProgress().copyWith(
          settings: const GameSettings(reduceMotion: true),
        ),
      ),
      feedback: feedback,
    );
    // Zones are the endless building's.
    game.startRun(on: endless);
    await wait(tester, 300);
    await emptyWorld(tester, game);
    game.distance = 400 * kUnitsPerMeter;
    await advance(tester, game, 1 / 60);
    await wait(tester, 500);
    expect(chipText(tester), '50');

    await crashAt(tester, game, 410);
    await wait(tester, 1000);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('+50'), findsOneWidget);
    expect(feedback.coins, 0);
    await wait(tester, 2000);
  });
}
