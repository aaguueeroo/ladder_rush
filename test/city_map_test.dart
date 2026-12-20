import 'dart:ui';

import 'package:flutter/widgets.dart' show FocusManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/ui/design.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';

import 'helpers/app_harness.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

/// From the menu, climbs the current building from near its roof to the
/// building-cleared screen.
Future<void> _clear(WidgetTester tester, ParkourRushGame game) async {
  await tapLabel(tester, RegExp('^Climb, start climbing'));
  await wait(tester, 300);
  await emptyWorld(tester, game);
  final roof = game.building!.roofMeters;
  game.distance = (roof - 2) * kUnitsPerMeter;
  await advanceUntil(
    tester,
    game,
    () => game.status.value == GameStatus.rooftop,
  );
  // Frames of 50 ms count as 33 ms in the game.
  await wait(tester, 4500);
  expect(game.status.value, GameStatus.gameOver);
  await wait(tester, 1500);
}

void main() {
  // The iPhone 17e and a small phone, at the default and the largest text.
  for (final (size, scale) in const [
    (Size(390, 844), 1.0),
    (Size(390, 844), kPanelMaxTextScale),
    (Size(375, 667), 1.0),
    (Size(375, 667), kPanelMaxTextScale),
  ]) {
    testWidgets('the stage reward card keeps COLLECT on screen '
        '(${size.width.round()}×${size.height.round()}, text ×$scale)', (
      tester,
    ) async {
      final game = await pumpApp(
        tester,
        progress: fakeProgress(settledProgress()),
        size: size,
        textScale: scale,
      );
      await _clear(tester, game);
      final collect = find.bySemanticsLabel('Collect 1,000 coins');
      expect(collect, findsOneWidget);
      final rect = tester.getRect(collect);
      // Inside the screen and its bottom safe area (34 on these phones).
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a clear leads through the city map to the next building, on '
      'a small phone with large text', (tester) async {
    final progress = fakeProgress(settledProgress(buildingsCleared: 0));
    final game = await pumpApp(
      tester,
      progress: progress,
      size: const Size(375, 667),
      textScale: 1.6,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Stage 1, Corner House, roof at 60 meters\. City'),
      ),
      findsOneWidget,
    );

    await _clear(tester, game);
    expect(find.text('Corner House cleared!'), findsWidgets);
    expect(find.text('Apartment Block'), findsOneWidget);
    expect(find.text('UP NEXT · Roof at 150m'), findsOneWidget);

    await tapLabel(tester, 'Next building, open the city map');
    await wait(tester, 3500);
    expect(find.text('CITY MAP'), findsWidgets);
    expect(find.text('Stage 1 · Summer'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Stage 1, Summer, 1 of 5 buildings cleared'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Corner House, 60 meters, cleared'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Office Tower, 300 meters, locked. Clear the Apartment Block to open '
        'it.',
      ),
      findsOneWidget,
    );
    expect(progress.value.mapClearPending, isFalse);

    await tapLabel(tester, 'Climb the Apartment Block');
    await wait(tester, 600);
    expect(game.status.value, GameStatus.playing);
    expect(game.building!.name, 'Apartment Block');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Home after a clear: the MAP tag has a dot until the map '
      'plays the clear', (tester) async {
    final progress = fakeProgress(settledProgress(buildingsCleared: 0));
    final game = await pumpApp(tester, progress: progress);
    await _clear(tester, game);
    await tapLabel(tester, 'Home');
    await wait(tester, 600);
    expect(find.bySemanticsLabel(RegExp(r', something new$')), findsOneWidget);
    await tapLabel(
      tester,
      RegExp(r'^Stage 1, Apartment Block, roof at 150 meters'),
    );
    await wait(tester, 3500);
    expect(find.text('CITY MAP'), findsWidgets);
    await tapLabel(tester, 'Back');
    await wait(tester, 600);
    expect(find.bySemanticsLabel(RegExp(r', something new$')), findsNothing);
  });

  testWidgets('clearing the Sky Palace clears Stage 1: the reward card, '
      'then the next stage, its welcome on the map', (tester) async {
    final progress = fakeProgress(settledProgress());
    final game = await pumpApp(
      tester,
      progress: progress,
      size: const Size(375, 667),
    );
    final before = progress.value.coins;
    await _clear(tester, game);
    expect(find.text('STAGE 1 CLEARED!'), findsWidgets);
    expect(find.text('NEW GEAR'), findsOneWidget);
    expect(find.text('Rocket'), findsOneWidget);
    // Saved at the roof, before COLLECT.
    expect(progress.value.stage, 2);
    expect(progress.value.coins, greaterThanOrEqualTo(before + 1000));
    // Focus moved to COLLECT with the card.
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'COLLECT');

    await tapLabel(tester, 'Collect 1,000 coins');
    await wait(tester, 2500);
    expect(find.text('Sky Palace cleared!'), findsWidgets);
    expect(find.text('Stage 2 · Autumn'), findsOneWidget);
    expect(find.text('UP NEXT · Roof at 75m'), findsOneWidget);

    await tapLabel(tester, 'Next stage, open the city map');
    await wait(tester, 3500);
    expect(find.text('Welcome to Stage 2!'), findsWidgets);
    expect(
      find.bySemanticsLabel(
        'Corner House, 75 meters, you are here, not climbed yet',
      ),
      findsOneWidget,
    );
    await tapLabel(tester, 'Back');
    await wait(tester, 600);
    expect(
      find.bySemanticsLabel(RegExp(r'^Stage 2, Corner House, roof at 75')),
      findsOneWidget,
    );
    expect(progress.value.mapWelcomePending, isFalse);
  });
}
