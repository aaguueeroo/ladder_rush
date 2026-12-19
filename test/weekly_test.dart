import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/daily_reward.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/spawner.dart';
import 'package:parkour_rush/game/weekly.dart';
import 'package:parkour_rush/services/feedback.dart';
import 'package:parkour_rush/services/progress_repository.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

/// A store whose clock reads [now] (changeable).
class _Clock {
  _Clock(this.now);

  DateTime now;
}

ProgressStore _store(_Clock clock, [Progress? saved]) => ProgressStore(
  FakeProgressRepository(
    saved ??
        Progress(
          tutorialDone: true,
          trophies: allTrophies,
          trophiesBackfilled: true,
        ),
  ),
  random: math.Random(1),
  clock: () => clock.now,
);

/// A Monday of a week with [twist].
DateTime _mondayWith(WeeklyTwist twist) {
  var d = DateTime(2026, 12, 14);
  while (WeeklyTwist.of(WeekId.of(d)) != twist) {
    d = d.add(const Duration(days: 7));
  }
  return d;
}

void main() {
  group('the week', () {
    test('ISO weeks across the year boundary, and one twist step a week', () {
      expect(WeekId.of(DateTime(2025, 12, 29)), const WeekId(2026, 1));
      expect(WeekId.of(DateTime(2026, 12, 19)), const WeekId(2026, 51));
      expect(WeekId.of(DateTime(2026, 12, 31, 23, 59)), const WeekId(2026, 53));
      expect(WeekId.of(DateTime(2027, 1, 3)), const WeekId(2026, 53));
      expect(WeekId.of(DateTime(2027, 1, 4)), const WeekId(2027, 1));
      // Monday 00:00 starts the new week.
      expect(WeekId.of(DateTime(2026, 12, 20, 23, 59)), const WeekId(2026, 51));
      expect(WeekId.of(DateTime(2026, 12, 21)), const WeekId(2026, 52));

      expect(const WeekId(2027, 1).index - const WeekId(2026, 53).index, 1);
      final twists = [
        for (var i = 0; i < WeeklyTwist.values.length; i++)
          WeeklyTwist.of(
            WeekId.of(DateTime(2026, 12, 21).add(Duration(days: 7 * i))),
          ),
      ];
      expect(twists.toSet(), WeeklyTwist.values.toSet());
    });

    test('days left count today until Sunday', () {
      expect(weeklyDaysLeft(DateTime(2026, 12, 14)), 7);
      expect(weeklyDaysLeft(DateTime(2026, 12, 19)), 2);
      expect(weeklyDaysLeft(DateTime(2026, 12, 20, 23)), 1);
    });

    test('the same week builds the same building, twist and all, whatever '
        'the phone: its random source, Lucky Finds level and past climbs', () {
      const powerUps = {SpawnKind.helmet, SpawnKind.magnet, SpawnKind.rocket};
      for (final twist in WeeklyTwist.values) {
        final week = WeekId.of(_mondayWith(twist));

        /// Every non-coin row up to 3,000 m, by height; power-up rows only
        /// as "power-up" (luck decides which rows they replace).
        Map<double, String> rows(int phone, int lucky, {bool played = false}) {
          final s = Spawner(random: math.Random(phone));
          // A normal climb on this phone before.
          if (played) s.generateUpTo(kUnitsPerMeter * 800);
          s
            ..reset(seed: week.seed, rules: twist.rules)
            ..powerUpRows = kPowerUpRows[lucky]
            ..powerUpChance = kPowerUpChances[lucky];
          final out = <double, String>{};
          for (final e in s.generateUpTo(kUnitsPerMeter * 3000)) {
            if (e.kind == SpawnKind.coin) continue;
            out.update(
              e.height,
              (r) => '$r ${e.kind.name}${e.lane}${e.fromLeft}',
              ifAbsent: () => powerUps.contains(e.kind)
                  ? 'power-up'
                  : '${e.kind.name}${e.lane}${e.fromLeft}',
            );
          }
          return out;
        }

        final reference = rows(1, 0);
        for (var lucky = 0; lucky < kPowerUpRows.length; lucky++) {
          for (final (phone, played) in [(1, false), (99, true)]) {
            final other = rows(phone, lucky, played: played);
            final reason = '$twist, Lucky Finds $lucky, phone $phone';
            expect(
              other.keys.toList(),
              reference.keys.toList(),
              reason: reason,
            );
            for (final h in reference.keys) {
              if (reference[h] == 'power-up' || other[h] == 'power-up') {
                continue;
              }
              expect(other[h], reference[h], reason: '$reason, row $h');
            }
          }
        }
      }
    });
  });

  group('goals and best', () {
    test('each goal pays once a week; a new week starts again', () async {
      final clock = _Clock(DateTime(2026, 12, 16));
      final store = _store(clock);
      await store.ready;
      final week = store.weekly.week;
      expect(store.reachWeeklyGoal(week, 0), isTrue);
      expect(store.reachWeeklyGoal(week, 0), isFalse, reason: 'paid once');
      expect(store.weekly.goals, {0});

      store.recordWeeklyClimb(week, 412);
      store.recordWeeklyClimb(week, 300);
      expect(store.weekly.best, 412);

      expect(store.reachWeeklyGoal(week, 2), isTrue);
      expect(store.value.weekly.badges.single.week, week);

      clock.now = DateTime(2026, 12, 21);
      final next = store.weekly.week;
      expect(store.weekly.goals, isEmpty);
      expect(store.weekly.best, 0);
      expect(store.weekly.seen, isFalse, reason: 'the dot of a new week');
      expect(store.reachWeeklyGoal(next, 0), isTrue);
      expect(store.value.weekly.badges, hasLength(1), reason: 'badges stay');
    });

    test('a clock moved back to an older week pays nothing new', () async {
      final clock = _Clock(DateTime(2026, 12, 23));
      final store = _store(clock);
      await store.ready;
      expect(store.reachWeeklyGoal(store.weekly.week, 0), isTrue);

      clock.now = DateTime(2026, 12, 16);
      final old = store.weekly;
      expect(old.closed, isTrue);
      expect(store.reachWeeklyGoal(old.week, 1), isFalse);
      store.recordWeeklyClimb(old.week, 900);
      store.seeWeekly();

      clock.now = DateTime(2026, 12, 23);
      expect(store.weekly.goals, {0}, reason: 'the newer week is untouched');
      expect(store.weekly.best, 0);
    });

    test('the weekly state survives a save, and old saves load', () {
      const p = Progress(
        weekly: WeeklyState(
          weekKey: 202651,
          best: 412,
          goals: {0, 1},
          seen: true,
          badges: [WeeklyBadge(WeekId(2026, 50), WeeklyTwist.potLuck)],
        ),
      );
      final back = Progress.fromJson(p.toJson()).weekly;
      expect(back.weekKey, 202651);
      expect(back.best, 412);
      expect(back.goals, {0, 1});
      expect(back.seen, isTrue);
      expect(back.badges.single.twist, WeeklyTwist.potLuck);
      expect(back.badges.single.week, const WeekId(2026, 50));

      final old = Progress.fromJson(
        const Progress().toJson()..remove('weekly'),
      );
      expect(old.weekly.weekKey, isNull);
      expect(old.weekly.badges, isEmpty);
    });
  });

  group('a weekly climb', () {
    testWidgets('the twist applies, 300m pays 300 once, PLAY AGAIN stays '
        'weekly and the next normal climb is normal', (tester) async {
      final clock = _Clock(_mondayWith(WeeklyTwist.rocketWeek));
      final progress = _store(clock);
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      final events = <GameEvent>[];
      final sub = game.events.listen(events.add);
      addTearDown(sub.cancel);

      game.startRun(startMeters: 290, weekly: true);
      expect(game.weekly?.twist, WeeklyTwist.rocketWeek);
      expect(game.tuning.coinsForBoost, 15);
      await emptyWorld(tester, game);
      game.player.boostTime = 100;
      await advanceUntil(tester, game, () => game.climbedMeters >= 301);
      await tester.pump();
      expect(
        events.whereType<WeeklyStarted>().single.twist,
        WeeklyTwist.rocketWeek,
      );
      expect(events.whereType<WeeklyGoalReached>().single.goal.meters, 300);
      expect(game.coins.value, greaterThanOrEqualTo(300));

      // 300 coins buy a Second Wind; no thanks.
      game.player.boostTime = 0;
      game.distance = game.climbedMeters * kUnitsPerMeter;
      await blockClimber(tester, game);
      await advance(tester, game, 1.5, dt: 1 / 30);
      game.declineSecondWind();
      await advance(tester, game, 1 / 30);
      final r = game.lastResult!;
      expect(r.weeklyCoins, 300);
      expect(r.doubleableCoins, r.coins - 300);
      expect(r.weekly!.isNewBest, isTrue);
      expect(progress.weekly.best, r.meters);

      // PLAY AGAIN: weekly again, and 300m pays nothing more this week.
      events.clear();
      game.playAgain();
      expect(game.weekly, isNotNull);
      await emptyWorld(tester, game);
      game.player.boostTime = 100;
      game.distance = 290 * kUnitsPerMeter;
      await advanceUntil(tester, game, () => game.climbedMeters >= 301);
      expect(events.whereType<WeeklyGoalReached>(), isEmpty);

      game.goToMenu();
      game.startRun();
      expect(game.weekly, isNull);
      expect(game.tuning.coinsForBoost, greaterThan(15));
    });

    testWidgets('a weekly climb submits its height to the world '
        'leaderboard', (tester) async {
      final clock = _Clock(_mondayWith(WeeklyTwist.goldRush));
      final progress = _store(clock);
      await progress.ready;
      final online = FakeOnlineLeaderboard();
      final game = await pumpGame(tester, progress: progress, online: online);
      game.startRun(startMeters: 40, weekly: true);
      await emptyWorld(tester, game);
      await crashAt(tester, game, 42);
      expect(online.submitted, [game.lastResult!.meters]);
    });

    testWidgets('a weekly climb that beats its best ends with the rooftop '
        'fanfare instead of the game-over sting; one that falls short gets '
        'the sting', (tester) async {
      final clock = _Clock(_mondayWith(WeeklyTwist.goldRush));
      final progress = _store(clock);
      await progress.ready;
      progress.recordWeeklyClimb(progress.weekly.week, 20);
      final feedback = FakeFeedback();
      final game = await pumpGame(
        tester,
        progress: progress,
        feedback: feedback,
      );
      game.startRun(startMeters: 40, weekly: true);
      await emptyWorld(tester, game);
      await crashAt(tester, game, 42);
      expect(feedback.fanfares, 1);
      expect(feedback.music, isNot(contains(Music.gameOver)));

      game.startRun(weekly: true);
      await emptyWorld(tester, game);
      await crashAt(tester, game, 10);
      expect(feedback.fanfares, 1);
      expect(feedback.music.last, Music.gameOver);
    });

    testWidgets('Gold Rush: picked-up coins count 1.5', (tester) async {
      final clock = _Clock(_mondayWith(WeeklyTwist.goldRush));
      final progress = _store(clock);
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      game.startRun(weekly: true);
      await emptyWorld(tester, game);
      for (var i = 0; i < 4; i++) {
        game.collectCoin();
      }
      expect(game.coins.value, 6);
    });

    testWidgets('Night Shift: the night sky from the first meter', (
      tester,
    ) async {
      final clock = _Clock(_mondayWith(WeeklyTwist.nightShift));
      final progress = _store(clock);
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      game.startRun(startMeters: 0, weekly: true);
      expect(game.skyMeters, kNightShiftSkyMeters);
      game.goToMenu();
      game.startRun(startMeters: 0);
      expect(game.skyMeters, 0);
    });
  });

  testWidgets('the menu tile opens the weekly dialog, CLIMB WEEKLY starts '
      'the weekly climb with its HUD chip, and the dot goes', (tester) async {
    final clock = _Clock(_mondayWith(WeeklyTwist.potLuck));
    final progress = _store(
      clock,
      Progress(
        tutorialDone: true,
        playerName: 'Bo',
        trophies: allTrophies,
        trophiesBackfilled: true,
        daily: DailyState(
          day: 1,
          lastClaimDay: DailyState.dayNumber(clock.now),
        ),
      ),
    );
    final game = await pumpApp(tester, progress: progress);
    await wait(tester);
    await tapLabel(
      tester,
      'Weekly climb, Pot Luck, 0 of 3 goals, 7 days left, new week',
    );
    await wait(tester, 500);
    expect(find.text('WEEKLY CLIMB'), findsOneWidget);
    expect(
      find.text('Week ${progress.weekly.week.week} · 7 days left'),
      findsOneWidget,
    );
    expect(find.text('No weekly climb yet'), findsOneWidget);
    expect(progress.weekly.seen, isTrue);
    await tapLabel(tester, 'Climb weekly');
    await wait(tester, 1500);
    expect(game.weekly?.twist, WeeklyTwist.potLuck);
    expect(find.bySemanticsLabel('Weekly climb, Pot Luck'), findsOneWidget);

    // Game over: the weekly strip, and PLAY AGAIN climbs weekly again.
    await crashAt(tester, game, 120);
    await wait(tester, 3000);
    expect(find.text('NEW WEEKLY BEST!'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'New weekly best! 0 of 3 weekly goals\.$')),
      findsOneWidget,
    );
    await tapLabel(tester, 'Play again');
    await wait(tester, 500);
    expect(game.weekly, isNotNull);
  });
}
