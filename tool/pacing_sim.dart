// Plays Stages 1 to 3 with average climbs, to tune the skill prices
// (building-skills spec) and the stages (buildings-and-stages spec): how
// many climbs each roof takes, and the time.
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
import 'package:parkour_rush/game/stage_rewards.dart';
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

/// The climbs each building's roof should take (building-skills spec):
/// the Corner House's on the 1st–2nd climb.
const _targets = [2, 3, 4, 6, 8];

/// Players simulated, each with their own luck.
const _players = 400;

/// The stages played, one after the other, the coins carried over.
const _stages = 3;

// ------------------------------------------------------------ the climb

class _Climb {
  _Climb(this.meters, this.coins, this.cleared, this.seconds);

  final double meters;
  final double coins;
  final bool cleared;
  final double seconds;
}

/// One climb of building [index] of [stage] with [levels], laid out from
/// [seed].
_Climb _climb(
  StageDef stage,
  int index,
  SkillLevels levels,
  math.Random luck,
  int seed,
) {
  final building = stage.buildings[index];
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
  // Gear kept from the stages cleared: the Spare helmet forgives the
  // first hit, the Glider one more. The Rocket isn't played (left out,
  // so the numbers err on the slow side).
  var saves =
      (stage.number > Gear.spareHelmet.stage ? 1 : 0) +
      (stage.number > Gear.glider.stage ? 1 : 0);

  _Climb end(double meters, {bool cleared = false}) {
    for (final m in kBuildingMilestones) {
      if (meters >= m * building.roofMeters) milestones++;
    }
    final bonus = cleared ? course.roofCoins : 0;
    final earned =
        (picked + closeCalls + milestones * course.milestoneCoins + bonus) *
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
    if (luck.nextDouble() < fall) {
      if (saves == 0) return end(m);
      saves--;
    }
  }
  final roof = building.roofMeters.toDouble();
  if (at + grip * capacity < roof) return end(at + grip * capacity);
  return end(roof, cleared: true);
}

// -------------------------------------------------------------- buying

/// The skills worth buying on building [index]: Strength only where long
/// gaps are, Agility only where pigeons are (both come by height, so the
/// roof has them if anywhere does).
bool _useful(Skill s, BuildingCourse c) {
  final roof = c.building.roofMeters.toDouble();
  return switch (s) {
    Skill.strength => c.longestGapAt(roof) > 1,
    Skill.agility => c.pigeonsAt(roof, c.difficultyAt(roof)),
    _ => true,
  };
}

// ---------------------------------------------------------------- play

class _Stage {
  final climbs = List.filled(kStage1.length, 0);
  final seconds = List.filled(kStage1.length, 0.0);
}

/// One player through [_stages] stages; the stage rewards' coins are
/// spent like the climbs'.
List<_Stage> _play(math.Random luck) {
  final played = <_Stage>[];
  var coins = 0.0;
  var seed = luck.nextInt(1 << 30);
  for (var n = 1; n <= _stages; n++) {
    final def = stageOf(n);
    final stage = _Stage();
    played.add(stage);
    for (var b = 0; b < def.length; b++) {
      coins = _playBuilding(def, b, stage, coins, luck, seed);
      seed += 1000;
    }
    coins += StageReward(n).coins;
  }
  return played;
}

/// Plays building [b] of [def] until its roof; returns the coins left.
double _playBuilding(
  StageDef def,
  int b,
  _Stage stage,
  double coins,
  math.Random luck,
  int seed,
) {
  var levels = SkillLevels.zero;
  final course = BuildingCourse(def.buildings[b], index: b);
  while (true) {
    final c = _climb(def, b, levels, luck, seed++);
    stage.climbs[b]++;
    stage.seconds[b] += c.seconds + _secondsBetweenClimbs;
    coins += c.coins;
    if (c.cleared) return coins;
    if (stage.climbs[b] > 200) {
      throw StateError('stage ${def.number}, building $b never cleared');
    }
    // The cheapest useful skill, again and again (ties: the screen's
    // order).
    while (true) {
      Skill? pick;
      int? price;
      for (final s in Skill.values) {
        final p = skillPrice(levels[s], b, stage: def.number);
        if (p == null || !_useful(s, course)) continue;
        if (price == null || p < price) (pick, price) = (s, p);
      }
      if (pick == null || price! > coins) break;
      coins -= price;
      levels = levels.raised(pick);
    }
  }
}

void main() {
  final luck = math.Random(2026);
  final players = [for (var i = 0; i < _players; i++) _play(luck)];
  double mean(double Function(List<_Stage>) f) =>
      players.fold(0.0, (n, p) => n + f(p)) / players.length;

  final out = StringBuffer()
    ..writeln(
      'Prices: $kSkillBaseCost × $kSkillCostGrowth^k × '
      '(1 + $kSkillBuildingStep × b) × (1 + $kStageSkillPriceStep × '
      '(stage − 1)); grip $kGripShareAt0 → $kGripShareAtMax',
    )
    ..writeln()
    ..writeln(
      '| Stage | Building | Roof | Level 0 → 9 price | Climbs | Target '
      '| Minutes |',
    )
    ..writeln('|---|---|---|---|---|---|---|');
  for (var n = 1; n <= _stages; n++) {
    final def = stageOf(n);
    var climbs = 0.0;
    var minutes = 0.0;
    for (var b = 0; b < def.length; b++) {
      final c = mean((p) => p[n - 1].climbs[b].toDouble());
      final m = mean((p) => p[n - 1].seconds[b]) / 60;
      climbs += c;
      minutes += m;
      out.writeln(
        '| $n | ${b + 1}. ${def.buildings[b].name} '
        '| ${def.buildings[b].roofMeters}m '
        '| ${skillPrice(0, b, stage: n)} → '
        '${skillPrice(kMaxSkillLevel - 1, b, stage: n)} '
        '| ${c.toStringAsFixed(1)} | ≈ ${_targets[b]} '
        '| ${m.toStringAsFixed(0)} |',
      );
    }
    out.writeln(
      '| $n | Stage $n | | | ${climbs.toStringAsFixed(0)} '
      '| ≈ ${_targets.fold(0, (a, b) => a + b)} '
      '| ${minutes.toStringAsFixed(0)} |',
    );
  }
  // ignore: avoid_print
  print(out);
}
