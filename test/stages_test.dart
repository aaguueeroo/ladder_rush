import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/achievements.dart';
import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/fall_cause.dart';
import 'package:parkour_rush/game/missions.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/game/shop.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/services/score_repository.dart';

RunRecord _clear(int building) => RunRecord(
  stats: RunStats()..meters = 10000,
  coins: 0,
  seconds: 30,
  missions: null,
  cause: null,
  building: building,
  cleared: true,
);

RunRecord _fall(int building, int meters) => RunRecord(
  stats: RunStats()..meters = meters,
  coins: 0,
  seconds: 30,
  missions: null,
  cause: FallCause.pot,
  building: building,
  cleared: false,
);

/// Clears every building of the current stage.
Progress _clearStage(Progress p, {DateTime? now}) {
  for (var i = p.buildingsCleared; i < p.stageDef.length; i++) {
    p = p.withRun(_clear(i), now: now);
  }
  return p;
}

void main() {
  group('stage formulas', () {
    test('each stage is taller, capped at 2.5 times, rounded to 5m', () {
      List<int> heights(int stage) => [
        for (final b in stageOf(stage).buildings) b.roofMeters,
      ];
      expect(heights(1), [60, 150, 300, 500, 800]);
      expect(heights(2), [75, 190, 375, 625, 1000]);
      expect(heights(7), [150, 375, 750, 1250, 2000]);
      expect(heights(30), heights(7), reason: 'capped at 2.5 times');
    });

    test('faster: + 0.08 per stage, capped at 1; then 3% top speed per '
        'stage', () {
      final s1 = stageOf(1).buildings.first;
      final s2 = stageOf(2).buildings.first;
      expect(s2.paceStart, closeTo(s1.paceStart + kStagePaceStep, 1e-9));
      expect(s2.paceRoof, closeTo(math.min(1, s1.paceRoof + 0.08), 1e-9));
      final late = stageOf(40).buildings.first;
      expect(late.paceStart, 1);
      expect(late.paceRoof, 1);
      expect(late.speedFactor, greaterThan(1));
      expect(stageOf(2).buildings.first.speedFactor, 1);
    });

    test('hazards start one building earlier per stage; space junk from '
        'Stage 2 on the Grand Hotel and the Sky Palace', () {
      final s1 = stageOf(1).buildings;
      final s2 = stageOf(2).buildings;
      expect(s2[0].hazards, s1[1].hazards);
      expect(stageOf(3).buildings[0].hazards, s1[2].hazards);
      expect(s2[0].longestGap, s1[1].longestGap);
      for (final b in s1) {
        expect(b.hazards, isNot(contains(BuildingHazard.spaceJunk)));
      }
      expect(s2[2].hazards, isNot(contains(BuildingHazard.spaceJunk)));
      expect(s2[3].hazards, contains(BuildingHazard.spaceJunk));
      expect(s2[4].hazards, contains(BuildingHazard.spaceJunk));
    });

    test('seasons: Summer once, then Autumn, Winter, Rainy night', () {
      expect(
        [for (var s = 1; s <= 8; s++) Season.of(s)],
        [
          Season.summer,
          Season.autumn,
          Season.winter,
          Season.rainyNight,
          Season.autumn,
          Season.winter,
          Season.rainyNight,
          Season.autumn,
        ],
      );
    });

    test('prices and coins grow with the stage', () {
      expect(skillPrice(0, 0, stage: 2), (skillPrice(0, 0)! * 1.5).round());
      expect(skillPrice(0, 0, stage: 1), skillPrice(0, 0));
    });
  });

  group('a stage clear', () {
    test('pays its reward once, unlocks the gear, starts the next stage on '
        'its Corner House with skills back to 0', () {
      var p = const Progress(tutorialDone: true, coins: 100);
      expect(p.has(Gear.rocket), isFalse);
      p = p.withRun(_fall(0, 30));
      p = _clearStage(p);
      expect(p.stage, 2);
      expect(p.building.name, 'Corner House');
      expect(p.building.roofMeters, 75);
      expect(p.buildingsCleared, 0);
      expect(p.skills, SkillLevels.zero);
      expect(p.has(Gear.rocket), isTrue);
      expect(p.newGear, {Gear.rocket});
      expect(p.shopHasNews, isTrue);
      expect(p.mapWelcomePending, isTrue);
      // The bank's own coins, the roof bonuses, and the reward once.
      final paid = p.coins - 100;
      expect(paid, greaterThanOrEqualTo(kStageRewardCoins.first));
      expect(p.stageRewardsClaimed, 1);
      expect(p.earlierBests[1], hasLength(kStage1.length));

      final read = Progress.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(read.stage, 2);
      expect(read.stageRewardsClaimed, 1);
      expect(read.has(Gear.rocket), isTrue);
      expect(read.earlierBests[1], p.earlierBests[1]);
    });

    test('Stage 4 and later give a badge, dated', () {
      final day = DateTime(2026, 3, 4);
      var p = const Progress(tutorialDone: true).atStage(4, day);
      expect(p.stageBadges, isEmpty);
      expect(
        p.has(Gear.glider),
        isTrue,
        reason: 'the debug stage owns the gear',
      );
      p = _clearStage(p, now: day);
      expect(p.stage, 5);
      expect(p.stageBadges, {4: day});
      expect(StageReward(4).coins, 4000);
      final read = Progress.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(read.stageBadges, {4: day});
    });
  });

  group('gear', () {
    test('the Rocket: locked in building climbs, always on in the Weekly '
        'Climb at the levels bought; its levels wait for it', () {
      const p = Progress(upgrades: {UpgradeTrack.rocketFuel: 2});
      expect(p.tuningFor(weekly: false).rocket, isFalse);
      expect(p.tuningFor(weekly: true).rocket, isTrue);
      expect(p.tuningFor(weekly: true).coinsForBoost, kCoinsForBoost[2]);
      expect(p.canLevel(UpgradeTrack.rocketFuel), isFalse);
      final unlocked = p.atStage(2, DateTime(2026));
      expect(unlocked.tuning.rocket, isTrue);
      expect(unlocked.tuning.coinsForBoost, kCoinsForBoost[2]);
    });

    test('Spare helmet and Glider: a helmet at the start, one glide, two '
        'with level 2 at 6,000 coins, which maxes it out', () {
      var p = const Progress(coins: 7000).atStage(4, DateTime(2026));
      expect(p.tuning.spareHelmet, isTrue);
      expect(p.tuning.glides, 1);
      expect(p.gliderLevel, 1);
      expect(UpgradeTrack.glider.costAt(0), 6000);
      p = p.buyUpgrade(UpgradeTrack.glider)!;
      expect(p.coins, 1000);
      expect(p.tuning.glides, 2);
      expect(p.canLevel(UpgradeTrack.glider), isTrue);
      expect(UpgradeTrack.glider.costAt(1), isNull);
      expect(p.maxGearLevel, kMaxUpgradeLevel);
      expect(trophiesMet(p, TrophyFacts.of(p)), contains(Trophy.maxedOut));
    });

    test('an old save keeps its levels, starts on Stage 1 without the '
        'Rocket, and its trophies from past progress come once more', () {
      final old = const Progress(
        tutorialDone: true,
        buildingsCleared: 3,
        trophiesBackfilled: true,
        upgrades: {UpgradeTrack.rocketTime: 4, UpgradeTrack.magnet: 5},
      ).toJson();
      for (final k in [
        'stage',
        'stageRewardsClaimed',
        'earlierBests',
        'stageBadges',
        'gearSeen',
        'mapStageSeen',
        'backfilledTrophies',
      ]) {
        old.remove(k);
      }
      final p = Progress.fromJson(jsonDecode(jsonEncode(old)));
      expect(p.stage, 1);
      expect(p.has(Gear.rocket), isFalse);
      expect(p.upgradeLevel(UpgradeTrack.rocketTime), 4);
      expect(p.mapWelcomePending, isFalse);
      expect(p.needsBackfill, isTrue, reason: 'the new trophies backfill');
      expect(trophiesMet(p, TrophyFacts.of(p)), [
        Trophy.housewarming,
        Trophy.blockParty,
        Trophy.promotedToTheRoof,
        Trophy.maxedOut,
      ]);
    });

    test('an old save with the Sky Palace cleared has Stage 1 cleared: the '
        'reward paid once, on Stage 2 at the Corner House, told once', () {
      final old = const Progress(
        tutorialDone: true,
        coins: 200,
        buildingsCleared: 5,
        buildingBest: [60, 150, 300, 500, 800],
        mapClearsSeen: 5,
      ).toJson();
      for (final k in [
        'stageRewardsClaimed',
        'mapStageSeen',
        'stageClearUntold',
      ]) {
        old.remove(k);
      }
      final p = Progress.fromJson(jsonDecode(jsonEncode(old)));
      expect(p.stage, 2);
      expect(p.building.name, 'Corner House');
      expect(p.buildingsCleared, 0);
      expect(p.has(Gear.rocket), isTrue);
      expect(p.coins, 200 + kStageRewardCoins.first);
      expect(p.stageRewardsClaimed, 1);
      expect(p.earlierBests[1], [60, 150, 300, 500, 800]);
      expect(p.mapWelcomePending, isTrue);
      expect(p.stageClearUntold, isTrue);

      // Saved and loaded again: nothing paid twice; told once.
      final again = Progress.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(again.stage, 2);
      expect(again.coins, p.coins);
      final told = again.tellStageClear()!;
      expect(told.stageClearUntold, isFalse);
      expect(told.tellStageClear(), isNull);
    });
  });

  test('rocket missions are offered only once the Rocket is unlocked; the '
      'two new missions are', () {
    Set<MissionType> offered({required bool rocket}) {
      final g = MissionGenerator(math.Random(5));
      return {
        for (var i = 0; i < 300; i++)
          ...g
              .newSet(rank: 4, bestZone: 1, roofMeters: 300, rocket: rocket)
              .map((m) => m.type),
      };
    }

    expect(offered(rocket: false), isNot(contains(MissionType.rockets)));
    expect(offered(rocket: true), contains(MissionType.rockets));
    expect(
      offered(rocket: false),
      containsAll([MissionType.buildings, MissionType.threeQuarters]),
    );
  });

  test('32 trophies; the stage trophies count the stage being climbed', () {
    expect(Trophy.values, hasLength(kTrophyCount));
    expect(kTrophyCount, 32);
    final p = _clearStage(const Progress(tutorialDone: true));
    final met = trophiesMet(p, TrophyFacts.of(p));
    expect(
      met,
      containsAll([
        Trophy.housewarming,
        Trophy.topOfTheCity,
        Trophy.summerInTheCity,
      ]),
    );
    expect(met, isNot(contains(Trophy.sweaterWeather)));
  });

  test('a score remembers where it was climbed; old ones read without', () {
    final entry = ScoreEntry(
      name: 'Bo',
      meters: 300,
      date: DateTime(2026),
      place: const ScorePlace.building(3, 2),
    );
    final read = ScoreEntry.fromJson(jsonDecode(jsonEncode(entry.toJson())));
    expect(read.place, const ScorePlace.building(3, 2));
    final weekly = ScoreEntry(
      name: 'Bo',
      meters: 300,
      date: DateTime(2026),
      place: const ScorePlace.weekly(),
    );
    expect(
      ScoreEntry.fromJson(jsonDecode(jsonEncode(weekly.toJson()))).place,
      const ScorePlace.weekly(),
    );
    final old = entry.toJson()..remove('place');
    expect(ScoreEntry.fromJson(old).place, isNull);
  });
}
