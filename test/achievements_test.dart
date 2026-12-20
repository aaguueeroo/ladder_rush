import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/achievements.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/daily_reward.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/shop.dart';
import 'package:parkour_rush/services/online_leaderboard.dart';
import 'package:parkour_rush/services/platform_achievements.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';
import 'helpers/ui_steps.dart';

/// Every trophy but [locked].
Map<Trophy, DateTime> allBut(Set<Trophy> locked) => {
  for (final e in allTrophies.entries)
    if (!locked.contains(e.key)) e.key: e.value,
};

class _RecordingSink implements AchievementSink {
  final reports = <(String, int, int)>[];

  @override
  Future<void> report(
    String id, {
    required int value,
    required int goal,
  }) async => reports.add((id, value, goal));
}

void main() {
  group('conditions', () {
    test('lifetime numbers, the best and the climb under way', () {
      final p = Progress(
        rank: 10,
        daily: const DailyState(day: 7),
        coins: 0,
        ownedClimbers: {for (final c in kClimbers) c.id},
        upgrades: {UpgradeTrack.magnet: kMaxUpgradeLevel},
        stats: const PlayStats(
          climbs: 100,
          bestZone: 2,
          coinsEarned: 10000,
          pigeonsDucked: 99,
          gapsJumped: 250,
        ),
      );
      final run = RunStats()
        ..meters = 1000
        ..zoneIndex = 3
        ..pigeonsDucked = 1
        ..closeCalls = 9
        ..maxCombo = kMaxCombo
        ..helmetsPicked = 1;
      List<Trophy> metInClimb(RunStats run) {
        final open = ClimbTrophies(p, best: 600);
        return [
          for (var t = open.takeMet(run); t != null; t = open.takeMet(run)) t,
        ];
      }

      final met = [
        ...trophiesMet(p, TrophyFacts.of(p, best: 600)),
        ...metInClimb(run),
      ];
      expect(
        met.toSet(),
        Trophy.values.toSet().difference({
          Trophy.cloudHopper,
          Trophy.skysNoLimit,
          Trophy.afterDark,
          Trophy.spaceCadet,
          Trophy.livingDangerously, // 9 of 10
          Trophy.helmetWhatHelmet, // a helmet was picked up
          // No building cleared yet.
          ...Trophy.values.where(
            (t) =>
                t.measure == TrophyMeasure.building ||
                t.measure == TrophyMeasure.stage,
          ),
        }),
        reason: 'the climb adds its pigeons to the lifetime ones (100)',
      );
      // Without power-ups: 1,000 m only counts with none picked up.
      expect(met, contains(Trophy.bareHands));
      run.powerUpsPicked = 1;
      expect(metInClimb(run), isNot(contains(Trophy.bareHands)));
    });

    test('one-climb goals have no progress; totals and zones do', () {
      const facts = TrophyFacts(best: 612, bestZone: 2, pigeonsDucked: 37);
      expect(Trophy.livingDangerously.measure.valueIn(facts), 0);
      expect(Trophy.livingDangerously.progressIn(facts), isNull);
      expect(Trophy.bareHands.progressIn(facts), isNull);
      expect(Trophy.kilometreClub.progressIn(facts), (value: 612, goal: 1000));
      expect(Trophy.pigeonWhisperer.progressIn(facts), (value: 37, goal: 100));
      expect(Trophy.goldenHour.progressIn(facts), (value: 0, goal: 1));
      expect(Trophy.skylineSpotter.progressIn(facts), (value: 1, goal: 1));
    });

    test('unlocks and lifetime counts survive a save, and old saves load', () {
      final p = Progress(
        trophies: {Trophy.firstSteps: DateTime(2026, 12, 12, 10, 30)},
        newTrophies: const {Trophy.firstSteps},
        trophiesBackfilled: true,
        stats: const PlayStats(pigeonsDucked: 3, gapsJumped: 4),
      );
      final back = Progress.fromJson(p.toJson());
      expect(back.trophies, p.trophies);
      expect(back.newTrophies, p.newTrophies);
      expect(back.trophiesBackfilled, isTrue);
      expect(back.stats.pigeonsDucked, 3);
      expect(back.stats.gapsJumped, 4);

      final old = Progress.fromJson(
        const Progress(coins: 5).toJson()
          ..remove('trophies')
          ..remove('newTrophies')
          ..remove('trophiesBackfilled'),
      );
      expect(old.coins, 5);
      expect(old.trophies, isEmpty);
      expect(old.trophiesBackfilled, isFalse);
    });
  });

  group('in a climb', () {
    testWidgets('crossing 250 m unlocks Getting Somewhere once: a toast, '
        'its coins in the climb, never doubled, never paid again', (
      tester,
    ) async {
      final progress = fakeProgress(
        Progress(
          tutorialDone: true,
          trophies: allBut({Trophy.gettingSomewhere}),
          trophiesBackfilled: true,
        ),
      );
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      final events = <GameEvent>[];
      final sub = game.events.listen(events.add);
      addTearDown(sub.cancel);

      game.startRun(startMeters: 240, on: endless);
      await emptyWorld(tester, game);
      game.player.boostTime = 100;
      await advanceUntil(tester, game, () => game.climbedMeters >= 251);
      await tester.pump();
      expect(events.whereType<TrophyUnlocked>().map((e) => e.trophy), [
        Trophy.gettingSomewhere,
      ]);
      expect(progress.value.trophies, contains(Trophy.gettingSomewhere));
      expect(progress.value.newTrophies, {Trophy.gettingSomewhere});
      expect(game.coins.value, greaterThanOrEqualTo(100));

      game.player.boostTime = 0;
      await crashAt(tester, game, game.climbedMeters);
      final r = game.lastResult!;
      expect(r.trophyCoins, 100);
      expect(r.doubleableCoins, r.coins - 100);
      expect(progress.value.coins, r.coins + r.missionCoins);

      // Again: already unlocked, nothing more.
      events.clear();
      game.startRun(startMeters: 240, on: endless);
      await emptyWorld(tester, game);
      game.player.boostTime = 100;
      await advanceUntil(tester, game, () => game.climbedMeters >= 251);
      await tester.pump();
      expect(events.whereType<TrophyUnlocked>(), isEmpty);
    });

    testWidgets('pigeons and gaps add up over climbs, banked once', (
      tester,
    ) async {
      final progress = fakeProgress(
        Progress(
          tutorialDone: true,
          trophies: allBut({Trophy.pigeonWhisperer}),
          trophiesBackfilled: true,
          stats: const PlayStats(pigeonsDucked: 98),
        ),
      );
      await progress.ready;
      final game = await pumpGame(tester, progress: progress);
      game.startRun(on: endless);
      await emptyWorld(tester, game);
      game.stats.pigeonsDucked = 1;
      game.lifecycleStateChange(AppLifecycleState.paused);
      expect(progress.value.stats.pigeonsDucked, 99);
      game.lifecycleStateChange(AppLifecycleState.resumed);
      game.resumeRun();
      game.stats.pigeonsDucked = 2;
      // Past the resume countdown, a meter or two higher.
      await advance(tester, game, 5);
      expect(progress.value.trophies, contains(Trophy.pigeonWhisperer));
      await crashAt(tester, game, game.climbedMeters);
      expect(progress.value.stats.pigeonsDucked, 100, reason: 'not 101');
    });
  });

  group('outside a climb', () {
    test('the update backfills past progress once, paid, after the '
        'tutorial only', () async {
      final progress = fakeProgress(
        const Progress(
          tutorialDone: true,
          coins: 10,
          rank: 3,
          stats: PlayStats(climbs: 12, bestZone: 2),
        ),
      );
      await progress.ready;
      final earned = progress.backfillTrophies(best: 600);
      expect(earned, [
        Trophy.firstSteps,
        Trophy.gettingSomewhere,
        Trophy.highFiveHundred,
        Trophy.citySlicker,
        Trophy.skylineSpotter,
        Trophy.warmingUp,
      ]);
      expect(progress.value.coins, 10 + 50 + 100 + 200 + 50 + 100 + 50);
      expect(progress.value.newTrophies, earned.toSet());
      expect(progress.backfillTrophies(best: 600), isEmpty);
      expect(progress.value.coins, 560, reason: 'paid once');

      final newPlayer = fakeProgress(const Progress());
      await newPlayer.ready;
      expect(newPlayer.backfillTrophies(best: 0), isEmpty);
      expect(newPlayer.value.trophiesBackfilled, isTrue);
    });

    test('a change outside a climb unlocks and pays at once', () async {
      final progress = fakeProgress(
        Progress(
          tutorialDone: true,
          trophies: allBut({Trophy.everySingleDay}),
          trophiesBackfilled: true,
          daily: DailyState(
            day: 6,
            lastClaimDay: DailyState.dayNumber(DateTime.now()) - 1,
          ),
        ),
      );
      await progress.ready;
      final unlocked = <List<Trophy>>[];
      final sub = progress.trophiesUnlocked.listen(unlocked.add);
      addTearDown(sub.cancel);
      final before = progress.value.coins;
      final daily = progress.claimDaily();
      await Future<void>.delayed(Duration.zero);
      expect(unlocked, [
        [Trophy.everySingleDay],
      ]);
      expect(progress.value.coins, before + daily + 300);
    });

    test('opening TROPHIES marks the new ones seen', () async {
      final progress = fakeProgress(
        Progress(
          trophies: {Trophy.firstSteps: DateTime(2026)},
          newTrophies: const {Trophy.firstSteps},
        ),
      );
      await progress.ready;
      progress.seeTrophies();
      expect(progress.value.newTrophies, isEmpty);
      expect(progress.value.trophies, contains(Trophy.firstSteps));
    });
  });

  testWidgets('after the update: the backfill popup once, before the daily '
      'reward; the SCORES dot clears when TROPHIES opens', (tester) async {
    final progress = fakeProgress(
      const Progress(
        tutorialDone: true,
        playerName: 'Bo',
        stats: PlayStats(climbs: 12, bestZone: 1),
      ),
    );
    await pumpApp(
      tester,
      progress: progress,
      scores: FakeScoreRepository(best: 120),
    );
    await wait(tester);
    expect(find.text('TROPHIES ARE HERE!'), findsWidgets);
    expect(find.text('You already earned 3 trophies!'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Claim ')), findsNothing);
    expect(progress.value.coins, 50 + 50 + 50);

    await tapLabel(tester, 'COLLECT');
    await wait(tester, 2000);
    expect(find.text('TROPHIES ARE HERE!'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('^Claim ')),
      findsWidgets,
      reason: 'the daily reward comes after',
    );
    await tester.tapAt(const Offset(8, 8));
    await wait(tester, 2000);

    await tapLabel(tester, 'Scores, new trophy');
    await wait(tester);
    await tapLabel(tester, 'Trophies, 3 of 32, new trophy');
    await wait(tester);
    expect(find.bySemanticsLabel(RegExp('^New. First Steps.')), findsOneWidget);
    expect(progress.value.newTrophies, isEmpty);
    await tapLabel(tester, 'Back');
    await wait(tester);
    expect(find.bySemanticsLabel('Scores'), findsOneWidget, reason: 'no dot');
    expect(progress.value.trophiesBackfilled, isTrue);
  });

  group('platform achievements', () {
    test('nothing is reported without IDs', () async {
      final progress = fakeProgress(
        Progress(trophies: allTrophies, trophiesBackfilled: true),
      );
      await progress.ready;
      final sink = _RecordingSink();
      final reporter = PlatformAchievements(
        progress: progress,
        status: ValueNotifier(OnlineStatus.signedIn),
        ids: const {},
        sink: sink,
      );
      addTearDown(reporter.dispose);
      progress.addCoins(5);
      expect(sink.reports, isEmpty);
    });

    test(
      'unlocks and "in total" progress are sent once, when signed in',
      () async {
        final progress = fakeProgress(
          Progress(
            trophies: {Trophy.firstSteps: DateTime(2026)},
            trophiesBackfilled: true,
            stats: const PlayStats(gapsJumped: 40),
          ),
        );
        await progress.ready;
        final status = ValueNotifier(OnlineStatus.signedOut);
        final sink = _RecordingSink();
        final reporter = PlatformAchievements(
          progress: progress,
          status: status,
          ids: const {
            Trophy.firstSteps: 'first',
            Trophy.mindTheGap: 'gaps',
            Trophy.onFire: 'combo',
          },
          sink: sink,
        );
        addTearDown(reporter.dispose);
        progress.addCoins(5);
        expect(sink.reports, isEmpty, reason: 'signed out');

        status.value = OnlineStatus.signedIn;
        expect(sink.reports, [('first', 100, 100), ('gaps', 40, 250)]);
        progress.addCoins(5);
        expect(sink.reports, hasLength(2), reason: 'nothing changed');
      },
    );
  });
}
