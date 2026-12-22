import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/course.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';

/// A building [roof] meters tall.
BuildingCourse _course(int roof) => BuildingCourse(
  BuildingDef(
    name: 'Test Tower',
    flavour: '',
    roofMeters: roof,
    style: BuildingStyle.skyPalace,
  ),
  index: 4,
);

/// The tallest building: it caps no goal of the ranks tested here, and
/// has every hazard.
final _roof = _course(10000);

void main() {
  group('the generator', () {
    test('never gives two missions of the same type', () {
      for (var seed = 0; seed < 200; seed++) {
        final set = MissionGenerator(math.Random(seed)).newSet(
          rank: 1 + seed % 20,
          bestZone: seed % kZones.length,
          course: _roof,
          rocket: true,
        );
        expect(set, hasLength(kMissionCount));
        expect(set.map((m) => m.type).toSet(), hasLength(kMissionCount));
      }
    });

    test('scales goals by rank, rounded, capped at 4 times the base', () {
      int goal(MissionType t, int rank) => MissionGenerator.goalFor(t, rank);
      expect(goal(MissionType.height, 1), 200);
      expect(goal(MissionType.height, 2), 250);
      expect(goal(MissionType.coins, 3), 90);
      expect(goal(MissionType.totalHeight, 2), 1900);
      expect(goal(MissionType.height, 13), 800);
      expect(goal(MissionType.height, 50), 800);
      expect(goal(MissionType.rockets, 9), 2);
    });

    test('caps the height goal at 80% of the building, rounded', () {
      int heightGoal(int rank, int roof) {
        final rng = math.Random(1);
        while (true) {
          final m = MissionGenerator(
            rng,
          ).next(rank: rank, bestZone: 0, course: _course(roof), rocket: true);
          if (m.type == MissionType.height) return m.goal;
        }
      }

      // The Corner House (60m): 48m, rounded to 50m.
      expect(heightGoal(1, 60), 50);
      // The Apartment Block (150m): 120m, under rank 1's 200m.
      expect(heightGoal(1, 150), 120);
      // The Sky Palace (800m): rank 13's 800m becomes 640m.
      expect(heightGoal(13, 800), 640);
      expect(heightGoal(1, 800), 200);
    });

    test('combo goal is x3 up to rank 5, then x5', () {
      final rng = math.Random(3);
      Mission combo(int rank) {
        while (true) {
          final m = MissionGenerator(
            rng,
          ).next(rank: rank, bestZone: 0, course: _roof, rocket: true);
          if (m.type == MissionType.combo) return m;
        }
      }

      expect(combo(5).goal, 3);
      expect(combo(6).goal, 5);
    });

    test('asks only for the hazards the current building has: no gaps or '
        'pigeons on the Corner House, pigeons on the Office Tower', () {
      Set<MissionType> offered(int building) {
        final g = MissionGenerator(math.Random(7));
        final course = BuildingCourse(
          kStage1.buildings[building],
          index: building,
        );
        return {
          for (var i = 0; i < 300; i++)
            ...g
                .newSet(rank: 1, bestZone: 0, course: course, rocket: true)
                .map((m) => m.type),
        };
      }

      final house = offered(0);
      expect(house, isNot(contains(MissionType.pigeons)));
      expect(house, isNot(contains(MissionType.gaps)));
      expect(house, contains(MissionType.pots));
      expect(offered(1), isNot(contains(MissionType.pigeons)));
      expect(offered(1), contains(MissionType.gaps));
      expect(offered(2), containsAll([MissionType.pigeons, MissionType.gaps]));
    });

    test('offers a new zone only while one is left, and the next one', () {
      for (var seed = 0; seed < 100; seed++) {
        final g = MissionGenerator(math.Random(seed));
        final top = g.newSet(
          rank: 1,
          bestZone: kTopZone,
          course: _roof,
          rocket: true,
        );
        expect(top.any((m) => m.type == MissionType.newZone), isFalse);
        for (final m in g.newSet(
          rank: 1,
          bestZone: 1,
          course: _roof,
          rocket: true,
        )) {
          if (m.type == MissionType.newZone) expect(m.zone, 2);
        }
        // Before any climb (best zone -1), the next zone is DOWNTOWN.
        for (final m in g.newSet(
          rank: 1,
          bestZone: -1,
          course: _roof,
          rocket: true,
        )) {
          if (m.type == MissionType.newZone) expect(m.zone, 1);
        }
      }
    });
  });

  group('the tracker', () {
    test('resets one-climb progress and keeps total progress', () {
      final tracker = MissionTracker(const [
        Mission(type: MissionType.height, goal: 200),
        Mission(type: MissionType.gaps, goal: 10, progress: 4),
        Mission(type: MissionType.coins, goal: 60),
      ]);
      final stats = RunStats()
        ..meters = 150
        ..gapsJumped = 3
        ..coins = 20;
      expect(tracker.check(stats), isEmpty);
      expect(tracker.missions.map((m) => m.progress), [150, 7, 20]);

      final kept = tracker.onRunEnd(stats);
      expect(kept.map((m) => m.progress), [0, 7, 0]);
    });

    test('reports each mission once, when it completes, and keeps it done', () {
      final tracker = MissionTracker(const [
        Mission(type: MissionType.closeCalls, goal: 2),
        Mission(type: MissionType.newZone, goal: 1, zone: 2),
        Mission(type: MissionType.climbs, goal: 3, progress: 2),
      ]);
      final stats = RunStats()..closeCalls = 2;
      expect(tracker.check(stats).single.type, MissionType.closeCalls);
      expect(tracker.check(stats), isEmpty);

      stats.zoneIndex = 2;
      expect(tracker.check(stats).single.type, MissionType.newZone);

      stats.finished = true;
      final kept = tracker.onRunEnd(stats);
      expect(kept.every((m) => m.isDone), isTrue);
    });
  });

  test('all 3 done: rank up, coins, 3 new missions', () {
    final generator = MissionGenerator(math.Random(1));
    final done = Progress(
      coins: 10,
      rank: 3,
      missions: [
        for (final t in [MissionType.pots, MissionType.coins, MissionType.gaps])
          Mission(type: t, goal: 1, progress: 1),
      ],
    );
    expect(done.rankUpReady, isTrue);
    final (next, reward) = done.rankUp(generator)!;
    expect(reward.newRank, 4);
    expect(reward.coins, 400);
    expect(next.rank, 4);
    expect(next.coins, 410);
    expect(next.missions, hasLength(kMissionCount));
    expect(next.missions.any((m) => m.isDone), isFalse);
    expect(next.rankUp(generator), isNull);
    expect(const RankUp(12).coins, 1000);
  });
}
