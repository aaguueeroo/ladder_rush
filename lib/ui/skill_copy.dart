import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/fall_cause.dart';
import '../game/palette.dart';
import '../game/skills.dart';
import 'format.dart';

/// What a skill shows everywhere (menu row, game-over row, SKILLS cards):
/// its name, description, tint, icon, and its values in words (the
/// building-skills spec's Copy).
class SkillInfo {
  const SkillInfo._(this.name, this.description, this.tint, this.icon);

  final String name;
  final String description;

  /// Its tile and card colour: identity, never status.
  final Color tint;

  /// An ink icon; null for Income, drawn as two coins.
  final IconData? icon;

  static SkillInfo of(Skill s) => switch (s) {
    Skill.stamina => const SkillInfo._(
      'Stamina',
      'Keep your grip for longer.',
      Palette.skillStamina,
      Icons.back_hand_rounded,
    ),
    Skill.strength => const SkillInfo._(
      'Strength',
      'Jump over longer gaps.',
      Palette.skillStrength,
      Icons.keyboard_double_arrow_up_rounded,
    ),
    Skill.agility => const SkillInfo._(
      'Agility',
      'Leap quicker and dodge pigeons.',
      Palette.skillAgility,
      Icons.air_rounded,
    ),
    Skill.income => const SkillInfo._(
      'Income',
      'Earn more coins as you climb.',
      Palette.skillIncome,
      null,
    ),
  };

  /// The longest name: every tile of a row sizes its text as this one.
  static const longestName = 'Strength';
}

/// A share as whole percent, rounded down (0.93 is 93, not 92).
int _percent(double share) => (share * 100 + 1e-6).floor();

String _floors(int n) => n == 1 ? '1 floor' : '$n floors';

/// "×1.1", "×2": a trailing ".0" dropped.
String _times(double f) {
  final s = f.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// The next longer gap Strength clears after [level], and the level that
/// clears it; null at the longest.
({int floors, int level})? _nextGap(int level) {
  final floors = gapFloorsFor(level) + 1;
  final at = levelForGap(floors);
  return at == null ? null : (floors: floors, level: at);
}

/// The card's next-level line: "55% → 64% of the roof", "Jump 1 → 2
/// floors", "2 floors at level 3", "Dodge 0% → 5%", "×1 → ×1.1 coins";
/// at level 10 the max value.
String skillStepLine(Skill s, int level) {
  final max = level >= kMaxSkillLevel;
  switch (s) {
    case Skill.stamina:
      final now = _percent(gripShareFor(level));
      return max
          ? '$now% of the roof'
          : '$now% → ${_percent(gripShareFor(level + 1))}% of the roof';
    case Skill.strength:
      final now = gapFloorsFor(level);
      if (max) return 'Jump ${_floors(now)}';
      final next = gapFloorsFor(level + 1);
      if (next > now) return 'Jump $now → ${_floors(next)}';
      final gap = _nextGap(level)!;
      return '${_floors(gap.floors)} at level ${gap.level}';
    case Skill.agility:
      final now = _percent(dodgeChanceFor(level));
      return max
          ? 'Dodge $now%'
          : 'Dodge $now% → ${_percent(dodgeChanceFor(level + 1))}%';
    case Skill.income:
      final now = _times(incomeFactorFor(level));
      return max
          ? '×$now coins'
          : '×$now → ×${_times(incomeFactorFor(level + 1))} coins';
  }
}

/// The value the screen reader says: at [level] when [next] is false, or
/// what the next level gives.
String _valueSpoken(Skill s, int level, {required bool next}) {
  final at = next ? level + 1 : level;
  return switch (s) {
    Skill.stamina => '${_percent(gripShareFor(at))} percent of the roof',
    Skill.strength =>
      !next || gapFloorsFor(at) > gapFloorsFor(level)
          ? 'jump ${_floors(gapFloorsFor(at))}'
          : () {
              final gap = _nextGap(level)!;
              return '${_floors(gap.floors)} at level ${gap.level}';
            }(),
    Skill.agility =>
      '${_percent(dodgeChanceFor(at))} percent chance to dodge pigeons',
    Skill.income => 'times ${_times(incomeFactorFor(at))} coins',
  };
}

/// A skill button's or card's label: "Stamina, level 3 of 10, next 93
/// percent of the roof, buy for 120 coins[, dimmed, need 40 more]", or
/// "…, level 10 of 10, 150 percent of the roof, maxed out".
/// With [free] (a supporter's FREE tab on it) "…, next level free" in
/// place of the price.
String skillSemantics(
  Skill s,
  int level,
  int? price,
  int coins, {
  bool free = false,
}) {
  final name = SkillInfo.of(s).name;
  if (price == null) {
    return '$name, level $level of $kMaxSkillLevel, '
        '${_valueSpoken(s, level, next: false)}, maxed out';
  }
  if (free) {
    return '$name, level $level of $kMaxSkillLevel, next '
        '${_valueSpoken(s, level, next: true)}, next level free';
  }
  final short = price - coins;
  return '$name, level $level of $kMaxSkillLevel, next '
      '${_valueSpoken(s, level, next: true)}, buy for '
      '${formatCount(price)} coins'
      '${short > 0 ? ', dimmed, need ${formatCount(short)} more' : ''}';
}

/// "Need 40 more": the caption and the toast when coins are short.
String needMore(int short) => 'Need ${formatCount(short)} more';

/// The skill that would help most after a fall [cause]: Strength after a
/// jump too far, Agility after a pigeon, Stamina after anything else.
Skill suggestedSkill(FallCause? cause) => switch (cause) {
  FallCause.tooFar => Skill.strength,
  FallCause.pigeon => Skill.agility,
  _ => Skill.stamina,
};

/// The caption under the game-over row, for the pointed-at skill after a
/// fall [cause]: Stamina's grip line only after a grip fall, so it never
/// contradicts "Crashed into a balcony".
String skillHint(Skill s, FallCause? cause) => switch (s) {
  Skill.strength => 'Strength clears longer gaps',
  Skill.agility => 'Agility dodges pigeons for you',
  _ when cause == FallCause.grip => 'Stamina keeps your grip longer',
  _ => 'More Stamina, more climb',
};

/// The coach mark's line, on game over and on the menu
/// (first-run-tutorial spec, Copy).
const coachMarkText = 'Spend coins on skills to climb higher';

/// What the screen reader says when the coach mark appears.
const coachMarkSpoken = 'Tip: spend coins on skills to climb higher.';

/// The free level's tab, for the screen reader (rewarded-ads spec).
String freeLevelSpoken(Skill s) =>
    'Level up ${SkillInfo.of(s).name} with a video';
