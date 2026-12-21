import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/course.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/nice_round.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/game/spawner.dart';

RunRecord _climb(int building, {bool cleared = false}) => RunRecord(
  stats: RunStats()..meters = 10,
  coins: 0,
  seconds: 30,
  missions: null,
  cause: cleared ? null : FallCause.grip,
  building: building,
  cleared: cleared,
);

/// [seeds] climbs of [building] of [stage], every row up to its roof.
List<List<SpawnEvent>> _layouts(int building, {int stage = 1, int seeds = 40}) {
  final def = stageOf(stage).buildings[building];
  return [
    for (var seed = 0; seed < seeds; seed++)
      (Spawner(random: math.Random(seed))
            ..reset(course: BuildingCourse(def, index: building)))
          .generateUpTo(def.roofHeight),
  ];
}

void main() {
  group('prices', () {
    test('each level and each building costs more, in nice numbers', () {
      for (var b = 0; b < kStage1.length; b++) {
        for (var k = 0; k < kMaxSkillLevel; k++) {
          final price = skillPrice(k, b)!;
          // Nice: whole under 10, to 5 under 100, then to 10 and 50.
          expect(
            price,
            niceRound(price.toDouble()),
            reason: 'level $k, building $b: $price',
          );
          if (k > 0) expect(price, greaterThan(skillPrice(k - 1, b)!));
          if (b > 0) expect(price, greaterThan(skillPrice(k, b - 1)!));
        }
        expect(skillPrice(kMaxSkillLevel, b), isNull);
      }
    });

    test('a level is bought with the current building\'s price, up to 10', () {
      var p = const Progress(coins: 1000000, buildingsCleared: 1);
      final paid = <int>[];
      for (var k = 0; k < kMaxSkillLevel; k++) {
        final next = p.buySkill(Skill.stamina)!;
        paid.add(p.coins - next.coins);
        p = next;
      }
      expect(paid, [for (var k = 0; k < kMaxSkillLevel; k++) skillPrice(k, 1)]);
      expect(p.skills[Skill.stamina], kMaxSkillLevel);
      expect(p.buySkill(Skill.stamina), isNull);
      expect(const Progress().buySkill(Skill.income), isNull);
    });
  });

  group('effects', () {
    test('Stamina: 55% of the roof at level 0 to 300% at 10, linear', () {
      expect(gripShareFor(0), closeTo(0.55, 1e-9));
      expect(gripShareFor(4), closeTo(1.53, 1e-9));
      expect(gripShareFor(10), closeTo(3.0, 1e-9));
    });

    test('Strength: 2 floors at level 3, 3 at 6, 4 at 10; +3% speed', () {
      expect(
        [for (var l = 0; l <= 10; l++) gapFloorsFor(l)],
        [
          1, 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, //
        ],
      );
      final t = SkillTuning.of(const SkillLevels({Skill.strength: 6}));
      expect(t.clears(3), isTrue);
      expect(t.clears(4), isFalse);
      expect(jumpSpeedFactorFor(0), closeTo(1.30, 1e-9));
      expect(jumpSpeedFactorFor(10), closeTo(1.60, 1e-9));
    });

    test('Agility dodges about as often as its chance', () {
      final t = SkillTuning.of(const SkillLevels({Skill.agility: 6}));
      final random = math.Random(3);
      var dodged = 0;
      for (var i = 0; i < 10000; i++) {
        if (t.rollsDodge(random)) dodged++;
      }
      expect(dodged / 10000, closeTo(0.30, 0.02));
      expect(SkillTuning.weekly.rollsDodge(random), isFalse);
    });

    test('the Weekly Climb has no grip and today\'s moves', () {
      final w = SkillTuning.weekly;
      expect(w.grip, isFalse);
      expect(w.gapFloors, 1);
      expect(w.jumpSpeedFactor, kJumpSpeedFactor);
      expect(w.leapTime, kLaneSwitchTime);
      expect(w.closeCallFactor, 1);
      expect(w.incomeFactor, 1);
    });
  });

  group('the skills on the current building', () {
    test('clearing it starts them again; a fall keeps them', () {
      const skills = SkillLevels({Skill.stamina: 3, Skill.income: 1});
      final p = const Progress(buildingsCleared: 1, skills: skills);
      expect(p.withRun(_climb(1)).skills, skills);
      final cleared = p.withRun(_climb(1, cleared: true));
      expect(cleared.buildingIndex, 2);
      expect(cleared.skills, SkillLevels.zero);
      // The Sky Palace stays current: they start again for its next climb.
      final last = Progress(buildingsCleared: kStage1.length, skills: skills);
      expect(
        last.withRun(_climb(kStage1.length - 1, cleared: true)).skills,
        SkillLevels.zero,
      );
    });

    test('are saved; a save from before skills has all 0', () {
      const skills = SkillLevels({Skill.strength: 7, Skill.agility: 10});
      final saved = jsonDecode(
        jsonEncode(const Progress(skills: skills).toJson()),
      );
      expect(Progress.fromJson(saved as Map<String, dynamic>).skills, skills);
      final old = const Progress().toJson()..remove('skills');
      expect(Progress.fromJson(old).skills, SkillLevels.zero);
      final bad = const Progress().toJson()
        ..['skills'] = {'stamina': 99, 'speed': 3, 'income': 'x'};
      expect(
        Progress.fromJson(bad).skills,
        const SkillLevels({Skill.stamina: kMaxSkillLevel}),
      );
    });
  });

  group('long gaps', () {
    test('by height on the building: 2 floors from 150m, 3 from 400m, 4 '
        'from 900m', () {
      const from = {2: 150, 3: 400, 4: 900};
      // Stage 1's buildings, and Stage 2's Sky Palace (1,000m).
      for (final (stage, b, longest) in [
        // No bare wall below 100m (the old pace's rule).
        (1, 0, 0),
        (1, 1, 1),
        (1, 2, 2),
        (1, 3, 3),
        (1, 4, 3),
        (2, 4, 4),
      ]) {
        final gaps = [
          for (final layout in _layouts(b, stage: stage))
            for (final e in layout)
              if (e.kind == SpawnKind.gap) e,
        ];
        expect(
          {for (final e in gaps) e.floors},
          {for (var n = 1; n <= longest; n++) n},
          reason: 'stage $stage, building $b',
        );
        for (final e in gaps.where((e) => e.floors > 1)) {
          expect(
            e.height / kUnitsPerMeter,
            greaterThanOrEqualTo(from[e.floors]!),
          );
        }
      }
    });

    test('never all three columns, and the landing floor is free', () {
      for (var b = 1; b < kStage1.length; b++) {
        for (final layout in _layouts(b)) {
          for (final gap in layout.where((e) => e.floors > 1)) {
            final beside = layout.where(
              (e) => e.kind == SpawnKind.gap && e.height == gap.height,
            );
            expect(beside.length, lessThan(kLaneCount));
            // No hazard from the gap's first floor up to its landing
            // floor: only coins.
            final top = gap.topHeight + kFloorHeight;
            for (final e in layout) {
              if (e.height <= gap.height - kFloorHeight / 2 ||
                  e.height > top + kFloorHeight / 2 ||
                  e.height == gap.height) {
                continue;
              }
              expect(e.kind, SpawnKind.coin, reason: '$e over $gap');
            }
            expect(
              gap.topHeight + kFloorHeight * (kRoofCalmFloors + 0.5),
              lessThanOrEqualTo(kStage1.buildings[b].roofHeight),
            );
          }
        }
      }
    });

    test('never in the Weekly Climb', () {
      final spawner = Spawner(random: math.Random(5))
        ..reset(seed: 77, course: const EndlessCourse());
      final events = spawner.generateUpTo(kUnitsPerMeter * 3000);
      expect(events.where((e) => e.floors > 1), isEmpty);
    });

    test('a Weekly seed lays out exactly what it did before skills', () {
      // The fingerprint of seed 202651's first 2,000m, taken on main before
      // long gaps existed: everyone's week must stay the same climb.
      final events =
          (Spawner(random: math.Random(1))
                ..reset(seed: 202651, course: const EndlessCourse()))
              .generateUpTo(kUnitsPerMeter * 2000);
      var hash = 17;
      for (final e in events) {
        for (final v in [
          e.kind.index,
          e.lane,
          e.height.round(),
          if (e.fromLeft) 1 else 0,
        ]) {
          hash = (hash * 31 + v) & 0x3fffffff;
        }
      }
      expect((events.length, hash), (983, 331026111));
    });
  });
}
