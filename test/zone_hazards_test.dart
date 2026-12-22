import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/components/entity.dart';
import 'package:parkour_rush/game/components/obstacles.dart';
import 'package:parkour_rush/game/components/pickups.dart';
import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/course.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/game_events.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/spawner.dart';
import 'package:parkour_rush/game/zone_hazards.dart';

import 'helpers/game_harness.dart';

/// An iPhone SE: the least climb visible above the climber.
void useSmallPhone(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(750, 1334)
    ..devicePixelRatio = 2;
}

/// A climb at top speed (760 u/s) with nothing in it.
Future<ParkourRushGame> topSpeedClimb(WidgetTester tester) async {
  final game = await pumpGame(tester);
  useSmallPhone(tester);
  await tester.pump();
  game.startRun(startMeters: 8000, on: endless);
  await emptyWorld(tester, game);
  await advance(tester, game, 0.2);
  expect(game.speed, closeTo(760, 1));
  return game;
}

void main() {
  group('spawner', () {
    for (final seed in [1, 2, 3, 42, 1234]) {
      test('a zone hazard only appears from its zone, on a row of its own '
          '(seed $seed)', () {
        final events = Spawner(
          random: math.Random(seed),
        ).generateUpTo(kUnitsPerMeter * 4000);
        final seen = <ZoneHazard>{};
        for (final h in ZoneHazard.values) {
          final kind = spawnKindOf(h);
          final rows = events.where((e) => e.kind == kind).toList();
          if (rows.isNotEmpty) seen.add(h);
          for (final e in rows) {
            expect(
              e.height / kUnitsPerMeter,
              greaterThanOrEqualTo(h.startMeters),
            );
            final others = events.where(
              (o) =>
                  (o.height - e.height).abs() < kFloorHeight &&
                  o.kind != kind &&
                  o.kind != SpawnKind.coin,
            );
            expect(others, isEmpty, reason: '$e shares its row');
          }
        }
        expect(seen, ZoneHazard.values.toSet());
      });

      test('after a gust the next row is three floors up (seed $seed)', () {
        final events = Spawner(
          random: math.Random(seed),
        ).generateUpTo(kUnitsPerMeter * 4000);
        final rows =
            events
                .where((e) => e.kind != SpawnKind.coin)
                .map((e) => e.height)
                .toSet()
                .toList()
              ..sort();
        for (final g in events.where((e) => e.kind == SpawnKind.gust)) {
          final next = rows.firstWhere((h) => h > g.height, orElse: () => 1e9);
          expect(next - g.height, greaterThanOrEqualTo(3 * kFloorHeight));
        }
      });

      for (final windy in [false, true]) {
        test('nothing below a gust for its whole warning at top speed, and '
            'no pot right after it (seed $seed${windy ? ', windy' : ''})', () {
          final s = Spawner(random: math.Random(seed))
            ..reset(rules: SpawnRules(gustsFromStart: windy));
          final events = s.generateUpTo(kUnitsPerMeter * 4000);
          final hazards = events.where((e) => e.kind != SpawnKind.coin);
          final gusts = hazards.where((e) => e.kind == SpawnKind.gust);
          expect(gusts, isNotEmpty);
          final clear = kGustWarnTime * kMaxClimbSpeed + kFloorHeight * 0.5;
          for (final g in gusts) {
            final below = hazards.where(
              (e) => e.height < g.height && e.height > g.height - clear,
            );
            expect(below, isEmpty, reason: 'gust at ${g.height}');
            final next = hazards
                .where((e) => e.height > g.height)
                .fold<SpawnEvent?>(
                  null,
                  (m, e) => m == null || e.height < m.height ? e : m,
                );
            // A pot's fall reaches below its row: never in the next one.
            if (next?.kind == SpawnKind.potThrower) {
              expect(next!.height - g.height, greaterThan(4 * kFloorHeight));
            }
          }
        });
      }
    }

    test('a neon sign leaves the third column free, with its coins', () {
      final events = Spawner(
        random: math.Random(5),
      ).generateUpTo(kUnitsPerMeter * 4000);
      final signs = events.where((e) => e.kind == SpawnKind.neonSign);
      expect(signs, isNotEmpty);
      for (final s in signs) {
        final free = s.lane == 0 ? 2 : 0;
        final coins = events.where(
          (c) =>
              c.kind == SpawnKind.coin &&
              (c.height - s.height).abs() < kFloorHeight,
        );
        expect(coins.every((c) => c.lane == free), isTrue);
      }
    });
  });

  group('every zone hazard warns at least 1.0 s ahead at top speed on a '
      'small phone', () {
    final cases = <String, Entity Function(double h)>{
      'cradle': (h) => Cradle(0, h, right: true),
      'neon sign': (h) => NeonSign(1, h),
      'power line': PowerLine.new,
      'space junk': (h) => SpaceJunk(2, h),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      testWidgets(key, (tester) async {
        final game = await topSpeedClimb(tester);
        final hazard = value(game.topHeight + kFloorHeight * 3);
        game.world.add(hazard);
        await tester.pump();
        final h = hazard as Hazard;
        await advanceUntil(tester, game, () => h.reached, seconds: 5);
        final telegraph = (hazard as Telegraphed).telegraphAt;
        expect(telegraph, isNotNull);
        expect(h.reached, isTrue);
        // Reached on the frame [elapsed] now shows.
        expect(game.elapsed - telegraph!, greaterThanOrEqualTo(1.0 - 1 / 60));
      });
    }
  });

  group('gust', () {
    testWidgets('in a real layout at top speed, the gust warns with no '
        'hazard ahead before its row: holding into the wind never costs a '
        'dodge', (tester) async {
      final game = await pumpGame(tester);
      useSmallPhone(tester);
      await tester.pump();
      game.startRun(startMeters: 8000, on: endless);
      game.spawner.reset(
        fromHeight: game.distance,
        seed: 7,
        rules: const SpawnRules(gustsFromStart: true),
      );
      // No rocket: it would fly through everything.
      game.spawner.powerUpChance = 0;
      game.player.boostTime = 0;
      final checked = <Gust>{};
      // The climber is invulnerable here: only the layout is under test.
      for (var i = 0; i < 60 * 120 && checked.length < 5; i++) {
        game.invulnerableFor = 1;
        // No coins: they would charge the rocket.
        for (final c in game.world.children.whereType<Coin>().toList()) {
          c.removeFromParent();
        }
        game.update(1 / 60);
        for (final g in game.world.children.whereType<Gust>()) {
          if (g.phase != GustPhase.warning || !checked.add(g)) continue;
          final ahead = game.world.children.whereType<Hazard>().where(
            (e) =>
                e is! Gust &&
                e.h > game.distance + kFloorHeight / 2 &&
                e.h < g.rowHeight,
          );
          expect(
            ahead.map((e) => '${e.runtimeType} ${e.h - game.distance}'),
            isEmpty,
            reason: 'gust ${g.rowHeight - game.distance} ahead',
          );
        }
      }
      expect(checked, isNotEmpty);
    });

    Future<(ParkourRushGame, Gust)> gustAhead(
      WidgetTester tester, {
      bool fromLeft = true,
    }) async {
      final game = await pumpGame(tester);
      game.startRun(startMeters: 500, on: endless);
      await emptyWorld(tester, game);
      final gust = Gust(game.distance + kFloorHeight * 6, fromLeft: fromLeft);
      game.world.add(gust);
      await tester.pump();
      return (game, gust);
    }

    testWidgets('pushes the climber one column downwind after its warning', (
      tester,
    ) async {
      final (game, gust) = await gustAhead(tester);
      await advanceUntil(tester, game, () => gust.phase == GustPhase.warning);
      expect(game.player.lane, 1);
      await advance(tester, game, kGustWarnTime + 0.3);
      expect(game.player.lane, 2);
      // Ridden out once the blame window is over.
      await advance(tester, game, kGustBlameTime);
      expect(game.stats.gustsRidden, 1);
    });

    testWidgets('swiping into the wind holds on: no column change, STEADY', (
      tester,
    ) async {
      final (game, gust) = await gustAhead(tester);
      await advanceUntil(tester, game, () => gust.phase == GustPhase.warning);
      game.moveLeft();
      expect(game.player.lane, 1);
      await advance(tester, game, kGustWarnTime + 0.3);
      expect(game.player.lane, 1);
      expect(gust.held, isTrue);
    });

    testWidgets('never pushes into a hazard less than a floor away: it is '
        'skipped and never shown', (tester) async {
      final (game, gust) = await gustAhead(tester);
      final events = <GameEvent>[];
      game.events.listen(events.add);
      // A blocker on the downwind column where the push would land.
      final pushAt = game.distance + kFloorHeight * 6;
      game.world.add(Blocker(SpawnKind.balcony, 2, pushAt + 40));
      await tester.pump();
      await advance(tester, game, 2);
      expect(gust.isMounted, isFalse);
      expect(gust.phase, GustPhase.waiting);
      expect(game.player.lane, 1);
      expect(events.whereType<HazardHintShown>(), isEmpty);
    });

    testWidgets('a hit within 1 s after a push is "Blown off course"', (
      tester,
    ) async {
      final (game, gust) = await gustAhead(tester);
      await advanceUntil(tester, game, () => gust.phase == GustPhase.after);
      await advance(tester, game, 0.3);
      await blockClimber(tester, game);
      await advance(tester, game, 1 / 60);
      expect(game.status.value, GameStatus.dying);
      expect(game.deathCause, FallCause.gust);
      expect(game.stats.gustsRidden, 0);
    });
  });

  testWidgets('a neon sign only hurts while lit; passing it dark counts '
      'once it is behind the climber, unhurt', (tester) async {
    final game = await pumpGame(tester);
    game.startRun(startMeters: 1000, on: endless);
    await emptyWorld(tester, game);
    game.speed = climbSpeedFor(1000);
    // Lands on the climber's column (1) while dark: lit 0.8 s from phase
    // 0.8, so dark until it reaches the climber.
    final sign = NeonSign(0, game.distance + 150, phase: kNeonOnTime);
    game.world.add(sign);
    await tester.pump();
    final addedAt = game.elapsed;
    await advanceUntil(tester, game, () => sign.reached, seconds: 1);
    final toReach = game.elapsed - addedAt;
    expect(sign.isLit, isFalse);
    expect(game.stats.neonDarkPassed, 0, reason: 'still under it');
    await advanceUntil(tester, game, () => sign.isBehind(game.player));
    await advance(tester, game, 1 / 60);
    expect(game.status.value, GameStatus.playing);
    expect(game.stats.neonDarkPassed, 1);

    // Dark when it reaches the climber, lit while they're still under it:
    // the helmet saves them, but it isn't a dark pass.
    game.player.hasShield = true;
    final late = NeonSign(
      0,
      game.distance + 150,
      phase: kNeonOnTime + kNeonOffTime - toReach - 0.05,
    );
    game.world.add(late);
    await tester.pump();
    await advanceUntil(tester, game, () => late.reached, seconds: 1);
    expect(late.isLit, isFalse);
    await advance(tester, game, 0.5);
    expect(game.player.hasShield, isFalse, reason: 'it lit up on the climber');
    expect(game.status.value, GameStatus.playing);
    expect(game.stats.neonDarkPassed, 1);
  });

  for (final startMeters in [1600, 8000]) {
    testWidgets('a start at $startMeters m places nothing on screen or in '
        'its warning: the first power line warns from the top edge, and its '
        'hint reaches the HUD', (tester) async {
      final game = await pumpGame(tester);
      // Many starts, many first rows.
      for (var run = 0; run < 40; run++) {
        game.startRun(startMeters: startMeters, on: endless);
        for (var f = 0; f < 3; f++) {
          await advance(tester, game, 1 / 60);
          final early = game.world.children.whereType<Entity>().where(
            (e) => e.screenY > 0 || (e is Telegraphed && e.telegraphAt != null),
          );
          expect(early, isEmpty, reason: 'start $run, frame $f');
        }
      }
      // The HUD listens from its first frame on.
      final hints = <ZoneHazard>[];
      game.events.listen((e) {
        if (e is HazardHintShown) hints.add(e.hazard);
      });

      PowerLine? line;
      for (var i = 0; i < 60 * 60 && line == null; i++) {
        game.invulnerableFor = 1;
        await advance(tester, game, 1 / 60);
        line = game.world.children
            .whereType<PowerLine>()
            .where((l) => l.telegraphAt != null)
            .firstOrNull;
      }
      expect(line, isNotNull);
      expect(line!.screenY, lessThan(0), reason: 'warned above the screen');
      expect(hints, contains(ZoneHazard.powerLine));
    });
  }

  testWidgets('the hint pill shows on the first 3 meetings only, and never '
      'in the rocket', (tester) async {
    final progress = fakeProgress(
      const Progress(
        tutorialDone: true,
        hazardHints: {ZoneHazard.powerLine: 2},
      ),
    );
    final game = await pumpGame(tester, progress: progress);
    final hints = <HazardHintShown>[];
    game.events.listen((e) {
      if (e is HazardHintShown) hints.add(e);
    });
    game.startRun(startMeters: 1700, on: endless);
    await emptyWorld(tester, game);
    for (var i = 0; i < 2; i++) {
      game.world.add(PowerLine(game.topHeight + kFloorHeight));
      game.player.jumpTime = 0;
      await tester.pump();
      await advance(tester, game, 0.5);
      game.jump();
      await advance(tester, game, 1);
    }
    expect(hints.map((h) => h.hazard), [ZoneHazard.powerLine]);
    expect(progress.value.hazardHints[ZoneHazard.powerLine], 3);

    // In the rocket, a first meeting shows nothing.
    game.player.boostTime = 10;
    game.world.add(SpaceJunk(1, game.topHeight + kFloorHeight * 2));
    await tester.pump();
    await advance(tester, game, 1);
    expect(hints, hasLength(1));
  });

  test('gust and neon missions only come once their zone was reached', () {
    final generator = MissionGenerator(math.Random(3));
    Set<MissionType> offered(int bestZone) => {
      for (var i = 0; i < 300; i++)
        ...generator
            .newSet(
              rank: 3,
              bestZone: bestZone,
              course: BuildingCourse(kStage1.last, index: 4),
              rocket: true,
            )
            .map((m) => m.type),
    };
    expect(offered(1), isNot(contains(MissionType.gusts)));
    expect(offered(1), isNot(contains(MissionType.neonSigns)));
    expect(offered(2), contains(MissionType.gusts));
    expect(offered(2), isNot(contains(MissionType.neonSigns)));
    expect(offered(3), containsAll([MissionType.gusts, MissionType.neonSigns]));
  });
}
