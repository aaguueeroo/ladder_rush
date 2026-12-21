import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/course.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/shop.dart';
import 'package:parkour_rush/game/spawner.dart';
import 'package:parkour_rush/game/zone_hazards.dart';
import 'package:parkour_rush/services/online_leaderboard.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_harness.dart';
import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

RunRecord _climb(int building, int meters, {bool cleared = false}) => RunRecord(
  stats: RunStats()..meters = meters,
  coins: 0,
  seconds: 30,
  missions: null,
  cause: cleared ? null : FallCause.pot,
  building: building,
  cleared: cleared,
);

/// The height (meters on the building) each hazard comes from: the
/// endless climb's, as before buildings.
const _hazardFrom = {
  SpawnKind.cradle: 150,
  SpawnKind.pigeon: 160,
  SpawnKind.gust: 400,
  SpawnKind.neonSign: 900,
  SpawnKind.powerLine: 1600,
  SpawnKind.spaceJunk: 2600,
};

/// Every building of Stages 1, 2 and 7 (the tallest: 2,000m).
final _buildings = [
  for (final n in [1, 2, 7])
    for (final (i, b) in stageOf(n).buildings.indexed)
      BuildingCourse(b, index: i),
];

/// A world leaderboard whose top scores come only when the test says.
class _SlowLeaderboard extends FakeOnlineLeaderboard {
  final pending = <Completer<List<OnlineScore>?>>[];

  @override
  Future<List<OnlineScore>?> topScores({int limit = 10}) {
    final c = Completer<List<OnlineScore>?>();
    pending.add(c);
    return c.future;
  }
}

void main() {
  group('Stage 1', () {
    final b = kStage1.buildings;

    test('five buildings, each taller', () {
      expect([for (final x in b) x.roofMeters], [60, 150, 300, 500, 800]);
    });

    test('the pace and the speed are the Weekly Climb\'s at the same '
        'height, in every stage', () {
      const endless = EndlessCourse();
      for (final course in _buildings) {
        for (var m = 0.0; m <= course.building.roofMeters; m += 25) {
          expect(course.difficultyAt(m), endless.difficultyAt(m));
          expect(course.speedAt(m), endless.speedAt(m));
        }
      }
      // The creep past 2,000m, on Stage 7's Sky Palace.
      final top = _buildings.last;
      expect(top.speedAt(2000), climbSpeedFor(2000));
      expect(climbSpeedFor(2500), greaterThan(climbSpeedFor(2000)));
    });

    test('hazards come at their old heights on every building', () {
      for (final course in _buildings) {
        for (final (m, zone) in [
          (149.0, <ZoneHazard>[]),
          (150.0, [ZoneHazard.cradle]),
          (400.0, [ZoneHazard.cradle, ZoneHazard.gust]),
          (900.0, [ZoneHazard.cradle, ZoneHazard.gust, ZoneHazard.neonSign]),
          (
            1600.0,
            [
              ZoneHazard.cradle,
              ZoneHazard.gust,
              ZoneHazard.neonSign,
              ZoneHazard.powerLine,
            ],
          ),
        ]) {
          expect(course.zoneHazardsAt(m), zone, reason: '$m');
        }
        expect(course.pigeonsAt(159, course.difficultyAt(159)), isFalse);
        expect(course.pigeonsAt(160, course.difficultyAt(160)), isTrue);
      }
    });

    test('percentages round down, show 1% above 0m and 100% only on the '
        'roof', () {
      final house = b[0];
      expect(house.percentOf(0), 0);
      expect(house.percentOf(1), 1);
      expect(house.percentOf(30), 50);
      expect(house.percentOf(59), 98);
      expect(house.percentOf(60), 100);
      expect(b.last.percentOf(7), 1);
      expect(house.metersToRoof(45), 15);
    });
  });

  group('the spawner on a building', () {
    for (final (i, building) in kStage1.buildings.indexed) {
      test('${building.name}: nothing in the last 2 floors or above the '
          'roof, no hazard below its height', () {
        final course = BuildingCourse(building, index: i);
        final calm = building.roofHeight - kRoofCalmFloors * kFloorHeight;
        for (var seed = 0; seed < 6; seed++) {
          final s = Spawner(random: math.Random(seed))..reset(course: course);
          final events = s.generateUpTo(building.roofHeight * 2);
          expect(events, isNotEmpty);
          for (final e in events) {
            expect(e.height, lessThan(calm), reason: '${e.kind}');
            final from = _hazardFrom[e.kind];
            if (from != null) {
              expect(
                e.height,
                greaterThanOrEqualTo((from - 1) * kUnitsPerMeter),
                reason: '$e',
              );
            }
          }
          expect(s.nextRowHeight, double.infinity);
        }
      });
    }
  });

  group('the save', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('a progress_v1 save from before buildings starts at the Corner '
        'House, coins and upgrades kept', () async {
      final old = const Progress(
        coins: 900,
        tutorialDone: true,
        upgrades: {UpgradeTrack.rocketFuel: 2},
      ).toJson();
      for (final k in [
        'stage',
        'buildingBest',
        'buildingsCleared',
        'mapClearsSeen',
      ]) {
        old.remove(k);
      }
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.key: jsonEncode(old),
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      final p = store.value;
      expect(p.coins, 900);
      expect(p.upgradeLevel(UpgradeTrack.rocketFuel), 2);
      expect(p.buildingIndex, 0);
      expect(p.building.name, 'Corner House');
      expect(p.bestOn(0), 0);
      expect(p.mapClearPending, isFalse);
    });

    test('clearing a building opens the next; a fall keeps its best; after '
        'the Sky Palace it stays', () {
      var p = const Progress();
      p = p.withRun(_climb(0, 30));
      expect(p.buildingIndex, 0);
      expect(p.bestOn(0), 30);
      p = p.withRun(_climb(0, 60, cleared: true));
      expect(p.buildingIndex, 1);
      expect(p.isCleared(0), isTrue);
      expect(p.mapClearPending, isTrue);
      expect(p.stats.climbs, 2, reason: 'a clear is a climb too');
      p = p.seeMapClear()!;
      expect(p.mapClearPending, isFalse);

      for (var i = 1; i < kStage1.length; i++) {
        p = p.withRun(
          _climb(i, kStage1.buildings[i].roofMeters, cleared: true),
        );
      }
      // Clearing the Sky Palace clears the stage: on to the next one.
      expect(p.stage, 2);
      expect(p.building.name, 'Corner House');
      expect(p.buildingsCleared, 0);
      expect(p.earlierBests[1]?[4], 800, reason: 'bests kept per stage');

      final read = Progress.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(read.stage, 2);
      expect(read.earlierBests[1]?[4], 800);
    });

    test('a save from before buildings: a height mission above the '
        "building's cap is brought down to it, progress kept", () async {
      final old = const Progress(
        tutorialDone: true,
        missions: [
          Mission(type: MissionType.height, goal: 500, progress: 40),
          Mission(type: MissionType.coins, goal: 200, progress: 10),
        ],
      ).toJson();
      for (final k in ['stage', 'buildingBest', 'buildingsCleared']) {
        old.remove(k);
      }
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.key: jsonEncode(old),
      });
      final store = ProgressStore(LocalProgressRepository());
      await store.ready;
      final cap = MissionGenerator.heightGoalCap(60);
      expect(cap, 50);
      expect(
        [for (final m in store.value.missions) (m.type, m.goal, m.progress)],
        [(MissionType.height, cap, 40), (MissionType.coins, 200, 10)],
      );
      // Saved, so it loads the same next time.
      final again = ProgressStore(LocalProgressRepository());
      await again.ready;
      expect(again.value.missions.first.goal, cap);
    });

    testWidgets('an old save, saved by the first launch, still climbs the '
        'Corner House on the next launch', (tester) async {
      final old = const Progress(
        coins: 4215,
        tutorialDone: true,
        stats: PlayStats(bestZone: 5),
      ).toJson();
      for (final k in [
        'stage',
        'buildingBest',
        'buildingsCleared',
        'mapClearsSeen',
      ]) {
        old.remove(k);
      }
      SharedPreferences.setMockInitialValues({
        LocalProgressRepository.key: jsonEncode(old),
      });
      for (var launch = 0; launch < 2; launch++) {
        final progress = ProgressStore(LocalProgressRepository());
        await tester.runAsync(() => progress.ready);
        // The first launch saves the migrated blob (new missions).
        progress.addCoins(1);
        final game = await pumpGame(tester, progress: progress);
        expect(game.building?.name, 'Corner House', reason: 'menu, $launch');
        game.startRun();
        expect(game.building?.name, 'Corner House', reason: 'climb, $launch');
        expect(game.course.roofHeight, isNotNull);
        await tester.pumpWidget(const SizedBox());
      }
      final saved = (await SharedPreferences.getInstance()).getString(
        LocalProgressRepository.key,
      )!;
      expect(jsonDecode(saved), containsPair('buildingsCleared', 0));
    });

    test('a save from a newer stage table is held in range', () {
      final json = const Progress().toJson()
        ..['buildingsCleared'] = 9
        ..['buildingBest'] = [10, 20, 30, 40, 50, 60, 70];
      final p = Progress.fromJson(json);
      expect(p.buildingIndex, 4);
      expect(p.buildingBest, hasLength(5));
    });
  });

  group('the roof', () {
    testWidgets('reaching it ends the climb as a success, once: the roof '
        'bonus, the next building opens, no world score', (tester) async {
      final online = FakeOnlineLeaderboard();
      final progress = fakeProgress();
      final game = await pumpGame(tester, progress: progress, online: online);
      final events = <GameEvent>[];
      game.events.listen(events.add);
      await progress.ready;
      game.startRun(startMeters: 50);
      await emptyWorld(tester, game);
      expect(game.building!.name, 'Corner House');

      await advanceUntil(
        tester,
        game,
        () => game.status.value == GameStatus.rooftop,
      );
      expect(game.status.value, GameStatus.rooftop);
      expect(game.climbedMeters, 60);
      // The view coasts on past the roof while the climb brakes.
      final roof = game.course.roofHeight!;
      var last = game.distance;
      for (var i = 0; i < 5; i++) {
        game.update(1 / 60);
        expect(game.distance, greaterThan(last));
        last = game.distance;
      }
      expect(game.climbedMeters, 60);
      // Then the climber lands on the rooftop, standing on its column.
      await advanceUntil(
        tester,
        game,
        () => events.whereType<RoofReached>().isNotEmpty,
      );
      final stand =
          roof + game.look!.standHeight(game.player.lane) + kPlayerHeight / 2;
      expect(game.distance, closeTo(stand, 0.001));
      await advance(tester, game, 3);

      expect(game.status.value, GameStatus.gameOver);
      final r = game.lastResult!;
      expect(r.cleared, isTrue);
      expect(r.meters, 60);
      expect(r.roofCoins, kRoofCoinsPerBuilding);
      expect(r.building!.next!.name, 'Apartment Block');
      expect(events.whereType<RoofReached>(), hasLength(1));
      // Milestones at 25/50/75% (15, 30, 45m) were below the start.
      expect(events.whereType<MilestoneReached>(), isEmpty);
      expect(progress.value.buildingIndex, 1);
      expect(progress.value.bestOn(0), 60);
      expect(online.submitted, isEmpty);
    });

    for (final landed in [false, true]) {
      testWidgets('going to the background on the rooftop '
          '${landed ? 'after' : 'before'} the landing clears the building '
          'once', (tester) async {
        final progress = fakeProgress();
        final game = await pumpGame(tester, progress: progress);
        final events = <GameEvent>[];
        game.events.listen(events.add);
        var gameOvers = 0;
        game.status.addListener(() {
          if (game.status.value == GameStatus.gameOver) gameOvers++;
        });
        await progress.ready;
        final climbs = progress.value.stats.climbs;
        game.startRun(startMeters: 50);
        await emptyWorld(tester, game);
        await advanceUntil(
          tester,
          game,
          () => game.status.value == GameStatus.rooftop,
        );
        if (landed) {
          await advanceUntil(
            tester,
            game,
            () => events.whereType<RoofReached>().isNotEmpty,
          );
        }
        game
          ..lifecycleStateChange(AppLifecycleState.inactive)
          ..lifecycleStateChange(AppLifecycleState.paused);
        await tester.pump();

        expect(gameOvers, 1);
        expect(game.lastResult!.cleared, isTrue);
        expect(game.lastResult!.roofCoins, kRoofCoinsPerBuilding);
        expect(events.whereType<RoofReached>(), hasLength(1));
        expect(progress.value.buildingIndex, 1);
        expect(progress.value.stats.climbs, climbs + 1);
        game.lifecycleStateChange(AppLifecycleState.resumed);
        await advance(tester, game, 3);
        expect(gameOvers, 1);
      });
    }

    testWidgets('a world score that loads late never replaces the markers '
        'of the climb started since', (tester) async {
      final online = _SlowLeaderboard();
      final game = await pumpGame(
        tester,
        scores: FakeScoreRepository(),
        progress: fakeProgress(
          Progress(
            tutorialDone: true,
            trophies: allTrophies,
            trophiesBackfilled: true,
            buildingBest: const [30],
          ),
        ),
        online: online,
      );
      game.startRun(on: endless);
      await tester.pump();
      // The endless climb's load waits for the world; a building climb
      // starts meanwhile, with its own best.
      game.goToMenu();
      game.startRun();
      await tester.pump();
      for (final c in online.pending) {
        c.complete(const [OnlineScore(rank: 1, name: 'Zed', meters: 900)]);
      }
      await tester.pump();
      expect([for (final m in game.markers.current) m.label], ['YOUR BEST']);
      expect(game.markers.current.single.h, 30 * kUnitsPerMeter);
    });

    testWidgets('the milestones pay 10 coins per building number', (
      tester,
    ) async {
      final game = await pumpGame(
        tester,
        progress: fakeProgress(
          Progress(
            tutorialDone: true,
            trophies: allTrophies,
            trophiesBackfilled: true,
            buildingsCleared: 1,
          ),
        ),
      );
      final events = <GameEvent>[];
      game.events.listen(events.add);
      game.startRun();
      await emptyWorld(tester, game);
      game.distance = 38 * kUnitsPerMeter;
      await advance(tester, game, 1 / 60);
      final m = events.whereType<MilestoneReached>().toList();
      // The Apartment Block's 25%, at 37.5m.
      expect([for (final e in m) (e.milestone, e.coins)], [(0, 20)]);
      expect(m.single.toGo, 112);
      expect(events.whereType<ZoneReached>(), isEmpty);
    });
  });

  test('the endless building keeps its zones', () {
    const endless = EndlessCourse();
    expect(endless.roofHeight, isNull);
    expect(endless.zoneHazardsAt(5000), contains(ZoneHazard.spaceJunk));
  });
}
