// Plays Stage 1 with average climbs, to tune the skill prices
// (building-skills spec): how many climbs each roof takes, and the time.
//
//   dart run tool/pacing_sim.dart
//
// Each climb is laid out by the game's own spawner on the building; the
// climber goes up it row by row with the game's grip rules, picks up a
// share of the coins, and may fall at each hazard row. After each climb
// it buys the cheapest useful skill, again and again, while it can.
// What the player is like (the coins they get, how often they fall) is
// the assumptions below: change them, not the game's numbers.
import 'dart:math' as math;

import 'package:parkour_rush/game/buildings.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/course.dart';
import 'package:parkour_rush/game/skills.dart';
import 'package:parkour_rush/game/spawner.dart';

// ----------------------------------------------------------- assumptions

/// The share of the coins on the wall an average player picks up.
const _pickupShare = 0.5;

/// The chance to fall at a hazard row, at difficulty 0 and 1; a pigeon
/// row's is multiplied by the chance Agility doesn't dodge it, a row
/// dodged by a leap by the leap time's share of today's.
const _fallAt0 = 0.012;
const _fallAt1 = 0.035;

/// Close-call coins per hazard row passed (late dodges, combos).
const _closeCallCoinsPerRow = 0.4;

/// Seconds between climbs: the game over, buying, the 3-2-1 of CLIMB!.
const _secondsBetweenClimbs = 25.0;

/// Players simulated, each with their own luck.
const _players = 400;

// ------------------------------------------------------------ the climb

class _Climb {
  _Climb(this.meters, this.coins, this.cleared, this.seconds);

  final double meters;
  final double coins;
  final bool cleared;
  final double seconds;
}

/// One climb of building [index] with [levels], laid out from [seed].
_Climb _climb(int index, SkillLevels levels, math.Random luck, int seed) {
  final building = kStage1.buildings[index];
  final course = BuildingCourse(building, index: index);
  final t = SkillTuning.of(levels);
  final rows = (Spawner(
    random: math.Random(seed),
  )..reset(course: course)).generateUpTo(building.roofHeight);
  rows.sort((a, b) => a.height.compareTo(b.height));
  final capacity = t.gripShare * building.roofMeters;
  var grip = 1.0;
  var at = 0.0;
  var picked = 0.0;
  var closeCalls = 0.0;
  var milestones = 0;
  final number = index + 1;

  _Climb end(double meters, {bool cleared = false}) {
    for (final m in kBuildingMilestones) {
      if (meters >= m * building.roofMeters) milestones++;
    }
    final bonus = cleared ? kRoofCoinsPerBuilding * number : 0;
    final earned =
        (picked +
            closeCalls +
            milestones * kMilestoneCoinsPerBuilding * number +
            bonus) *
        t.incomeFactor;
    final seconds = meters * kUnitsPerMeter / course.speedAt(meters / 2);
    return _Climb(meters, earned, cleared, seconds);
  }

  double? lastRow;
  for (final e in rows) {
    final m = e.height / kUnitsPerMeter;
    // The grip runs out before this row?
    final empty = at + grip * capacity;
    if (empty < m) return end(empty);
    grip -= (m - at) / capacity;
    at = m;
    if (e.kind == SpawnKind.coin) {
      if (luck.nextDouble() < _pickupShare) {
        picked++;
        grip = math.min(1, grip + kGripMetersPerCoin / capacity);
      }
      continue;
    }
    if (lastRow == e.height) continue; // one roll per row
    lastRow = e.height;
    final d = course.difficultyAt(m);
    var fall = _fallAt0 + (_fallAt1 - _fallAt0) * d;
    if (e.kind == SpawnKind.pigeon) {
      fall *= 1 - t.dodgeChance;
    } else if (e.kind != SpawnKind.gap || !t.clears(e.floors)) {
      // Dodged by a leap (round a long gap too far to jump).
      fall *= t.leapTime / kLaneSwitchTime;
    }
    closeCalls += _closeCallCoinsPerRow * t.closeCallFactor;
    if (luck.nextDouble() < fall) return end(m);
  }
  final roof = building.roofMeters.toDouble();
  if (at + grip * capacity < roof) return end(at + grip * capacity);
  return end(roof, cleared: true);
}

// -------------------------------------------------------------- buying

/// The skills worth buying on building [index]: Strength only where long
/// gaps are, Agility only where pigeons are.
bool _useful(Skill s, int index) {
  final b = kStage1.buildings[index];
  return switch (s) {
    Skill.strength => b.longestGap > 1,
    Skill.agility => b.hazards.contains(BuildingHazard.pigeon),
    _ => true,
  };
}

// ---------------------------------------------------------------- play

class _Stage {
  final climbs = List.filled(kStage1.length, 0);
  final seconds = List.filled(kStage1.length, 0.0);
}

_Stage _play(math.Random luck) {
  final stage = _Stage();
  var coins = 0.0;
  var seed = luck.nextInt(1 << 30);
  for (var b = 0; b < kStage1.length; b++) {
    var levels = SkillLevels.zero;
    while (true) {
      final c = _climb(b, levels, luck, seed++);
      stage.climbs[b]++;
      stage.seconds[b] += c.seconds + _secondsBetweenClimbs;
      coins += c.coins;
      if (c.cleared) break;
      if (stage.climbs[b] > 200) throw StateError('building $b never cleared');
      // The cheapest useful skill, again and again (ties: the screen's
      // order).
      while (true) {
        Skill? pick;
        int? price;
        for (final s in Skill.values) {
          final p = skillPrice(levels[s], b);
          if (p == null || !_useful(s, b)) continue;
          if (price == null || p < price) (pick, price) = (s, p);
        }
        if (pick == null || price! > coins) break;
        coins -= price;
        levels = levels.raised(pick);
      }
    }
  }
  return stage;
}

void main() {
  final luck = math.Random(2026);
  final stages = [for (var i = 0; i < _players; i++) _play(luck)];
  double mean(double Function(_Stage) f) =>
      stages.fold(0.0, (n, s) => n + f(s)) / stages.length;

  final out = StringBuffer()
    ..writeln(
      'Prices: $kSkillBaseCost × $kSkillCostGrowth^k × '
      '(1 + $kSkillBuildingStep × b); grip $kGripShareAt0 → $kGripShareAtMax',
    )
    ..writeln()
    ..writeln('| Building | Level 0 → 9 price | Climbs | Target | Minutes |')
    ..writeln('|---|---|---|---|---|');
  var climbs = 0.0;
  var minutes = 0.0;
  for (var b = 0; b < kStage1.length; b++) {
    final c = mean((s) => s.climbs[b].toDouble());
    final m = mean((s) => s.seconds[b]) / 60;
    climbs += c;
    minutes += m;
    out.writeln(
      '| ${b + 1}. ${kStage1.buildings[b].name} '
      '| ${skillPrice(0, b)} → ${skillPrice(kMaxSkillLevel - 1, b)} '
      '| ${c.toStringAsFixed(1)} | ${b == 0 ? '3–5' : '≈ ${3 + 2 * (b + 1)}'} '
      '| ${m.toStringAsFixed(0)} |',
    );
  }
  out.writeln(
    '| Stage 1 | | ${climbs.toStringAsFixed(0)} | 60–80 '
    '| ${minutes.toStringAsFixed(0)} (target ≈ 120) |',
  );
  // ignore: avoid_print
  print(out);
}
