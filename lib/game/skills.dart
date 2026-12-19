import 'dart:math' as math;

import 'config.dart';
import 'json_read.dart';

/// The four skills bought between climbs, for the current building only
/// (building-skills spec). The name is stored in the save: never rename
/// one. Their order is the screens' order.
enum Skill { stamina, strength, agility, income }

/// The four skill levels on the current building. Immutable.
class SkillLevels {
  const SkillLevels([this._levels = const {}]);

  static const zero = SkillLevels();

  final Map<Skill, int> _levels;

  int operator [](Skill s) => _levels[s] ?? 0;

  bool isMax(Skill s) => this[s] >= kMaxSkillLevel;

  /// One level more on [s]; the same at [kMaxSkillLevel].
  SkillLevels raised(Skill s) =>
      isMax(s) ? this : SkillLevels({..._levels, s: this[s] + 1});

  Map<String, dynamic> toJson() => {
    for (final s in Skill.values) s.name: this[s],
  };

  /// Unknown skills are skipped, levels kept within 0 to [kMaxSkillLevel].
  factory SkillLevels.fromJson(Map<String, dynamic> j) {
    final names = Skill.values.asNameMap();
    return SkillLevels({
      for (final e in j.entries)
        if (names[e.key] != null && jsonInt(e.value) != null)
          names[e.key]!: jsonInt(e.value)!.clamp(0, kMaxSkillLevel),
    });
  }

  @override
  bool operator ==(Object other) =>
      other is SkillLevels && Skill.values.every((s) => this[s] == other[s]);

  @override
  int get hashCode => Object.hashAll([for (final s in Skill.values) this[s]]);
}

/// The price of [skill]'s level after [level] on building [building] (an
/// index in its stage), or null at [kMaxSkillLevel]. The same for every
/// skill: each level and each building costs more.
int? skillPrice(int level, int building) {
  if (level >= kMaxSkillLevel) return null;
  final raw =
      kSkillBaseCost *
      math.pow(kSkillCostGrowth, level) *
      (1 + kSkillBuildingStep * building);
  return niceRound(raw);
}

/// [x] rounded to a number that reads well as a price: to 5 under 100, to
/// 10 under 1,000, to 50 under 10,000, to 100 above.
int niceRound(double x) {
  final step = x < 100
      ? 5
      : x < 1000
      ? 10
      : x < 10000
      ? 50
      : 100;
  return math.max(step, (x / step).round() * step);
}

/// [level] of [kMaxSkillLevel] along a straight line from [at0] to [atMax].
double _lerp(double at0, double atMax, int level) =>
    at0 + (atMax - at0) * level.clamp(0, kMaxSkillLevel) / kMaxSkillLevel;

/// Stamina: the grip's capacity as a share of the building's height.
double gripShareFor(int level) => _lerp(kGripShareAt0, kGripShareAtMax, level);

/// Strength: the longest gap (floors) a jump clears.
int gapFloorsFor(int level) {
  var floors = 1;
  for (final e in kGapFloorsFromLevel.entries) {
    if (level >= e.value) floors = math.max(floors, e.key);
  }
  return floors;
}

/// Strength: the level from which a jump clears [floors] floors, or null
/// past the longest.
int? levelForGap(int floors) => floors <= 1 ? 0 : kGapFloorsFromLevel[floors];

/// Strength: the jump's speed factor.
double jumpSpeedFactorFor(int level) =>
    kJumpSpeedFactor + kJumpSpeedPerLevel * level.clamp(0, kMaxSkillLevel);

/// Agility: seconds to leap one column over.
double leapTimeFor(int level) => _lerp(kLaneSwitchTime, kLeapTimeAtMax, level);

/// Agility: how much wider the close-call windows are (1 is as today).
double closeCallFactorFor(int level) =>
    _lerp(1, 1 + kCloseCallBonusAtMax, level);

/// Agility: the chance to dodge a pigeon by itself.
double dodgeChanceFor(int level) => _lerp(0, kDodgeChanceAtMax, level);

/// Income: what the listed coins are multiplied by.
double incomeFactorFor(int level) => _lerp(1, kIncomeAtMax, level);

/// What the skills give one climb, read at its start: nothing reads the
/// progress mid-climb. A Weekly Climb has today's moves and no grip.
class SkillTuning {
  SkillTuning.of(this.levels, {this.grip = true})
    : gripShare = gripShareFor(levels[Skill.stamina]),
      gapFloors = gapFloorsFor(levels[Skill.strength]),
      jumpSpeedFactor = jumpSpeedFactorFor(levels[Skill.strength]),
      leapTime = leapTimeFor(levels[Skill.agility]),
      closeCallFactor = closeCallFactorFor(levels[Skill.agility]),
      dodgeChance = dodgeChanceFor(levels[Skill.agility]),
      incomeFactor = incomeFactorFor(levels[Skill.income]);

  /// The Weekly Climb: the same for everyone that week.
  static final weekly = SkillTuning.of(SkillLevels.zero, grip: false);

  final SkillLevels levels;

  /// The climb has a grip bar.
  final bool grip;
  final double gripShare;
  final int gapFloors;
  final double jumpSpeedFactor;
  final double leapTime;
  final double closeCallFactor;
  final double dodgeChance;
  final double incomeFactor;

  /// A jump clears a gap of [floors] floors.
  bool clears(int floors) => floors <= gapFloors;

  /// A pigeon about to hit is dodged by itself, drawn from [random].
  bool rollsDodge(math.Random random) =>
      dodgeChance > 0 && random.nextDouble() < dodgeChance;
}
