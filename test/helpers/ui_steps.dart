import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/daily_reward.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';

import 'game_harness.dart';

// Steps shared by the screen tests: a settled player, taps by what the
// screen reader says, and waiting frame by frame.

/// A player who has done the tutorial, claimed today's reward and has
/// every trophy, so neither the daily nor the trophies popup shows. They
/// climb the Sky Palace (800m), so a climb in a test has room below the
/// roof.
Progress settledProgress({
  int coins = 0,
  String? name = 'Bo',
  List<Mission> missions = const [],
  int buildingsCleared = 4,
}) => Progress(
  tutorialDone: true,
  coachMarkSeen: true,
  buildingsCleared: buildingsCleared,
  mapClearsSeen: buildingsCleared,
  coins: coins,
  playerName: name,
  missions: missions,
  trophies: allTrophies,
  trophiesBackfilled: true,
  daily: DailyState(day: 1, lastClaimDay: DailyState.dayNumber(DateTime.now())),
);

/// Taps what the screen reader calls [label], scrolled into view first.
Future<void> tapLabel(WidgetTester tester, Pattern label) async {
  final target = find.bySemanticsLabel(label);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
}

/// Lets timers, futures and transitions run, frame by frame.
Future<void> wait(WidgetTester tester, [int ms = 1000]) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// From the menu, climbs and falls at [meters]; the game-over screen is
/// up and its tap guard has passed.
Future<void> climbAndFall(
  WidgetTester tester,
  ParkourRushGame game,
  int meters,
) async {
  await tapLabel(tester, 'Climb, start climbing');
  await crashAt(tester, game, meters);
  await wait(tester, 350);
}
