import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ladder_rush/game/config.dart';
import 'package:ladder_rush/game/spawner.dart';

void main() {
  group('Spawner', () {
    for (final seed in [1, 2, 3, 42, 1234]) {
      test('never blocks all three ladders (seed $seed)', () {
        final spawner = Spawner(random: math.Random(seed));
        final events = spawner.generateUpTo(kUnitsPerMeter * 5000);
        final byRow = <double, Set<int>>{};
        for (final e in events.where((e) => isBlocker(e.kind))) {
          byRow.putIfAbsent(e.height, () => {}).add(e.lane);
        }
        expect(byRow, isNotEmpty);
        for (final lanes in byRow.values) {
          expect(lanes.length, lessThan(kLaneCount));
        }
      });

      test('coins never sit on a blocker (seed $seed)', () {
        final spawner = Spawner(random: math.Random(seed));
        final events = spawner.generateUpTo(kUnitsPerMeter * 3000);
        final blockers = events.where((e) => isBlocker(e.kind)).toList();
        for (final c in events.where((e) => e.kind == SpawnKind.coin)) {
          for (final b in blockers.where((b) => b.lane == c.lane)) {
            expect(
              (c.height - b.height).abs(),
              greaterThan(40),
              reason: '$c overlaps $b',
            );
          }
        }
      });
    }

    test('rows are at least two floors apart', () {
      final spawner = Spawner(random: math.Random(7));
      final events = spawner.generateUpTo(kUnitsPerMeter * 3000);
      final rows =
          events
              .where((e) => isBlocker(e.kind))
              .map((e) => e.height)
              .toSet()
              .toList()
            ..sort();
      for (var i = 1; i < rows.length; i++) {
        expect(rows[i] - rows[i - 1], greaterThanOrEqualTo(kFloorHeight * 2));
      }
    });

    test('generates ahead incrementally without duplicates', () {
      final spawner = Spawner(random: math.Random(9));
      final a = spawner.generateUpTo(2000);
      final b = spawner.generateUpTo(2000);
      expect(a, isNotEmpty);
      expect(b, isEmpty);
    });
  });

  group('difficulty', () {
    test('speed increases with height and is capped', () {
      expect(climbSpeedFor(0), lessThan(climbSpeedFor(500)));
      expect(climbSpeedFor(500), lessThan(climbSpeedFor(1500)));
      expect(climbSpeedFor(100000), lessThanOrEqualTo(760));
    });
  });
}
