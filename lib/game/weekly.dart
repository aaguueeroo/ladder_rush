import 'dart:math' as math;

import 'json_read.dart';
import 'spawner.dart';

/// An ISO week: Monday to Sunday, numbered 1 to 53, in the ISO year of
/// its Thursday (so 29 Dec 2025 is week 1 of 2026).
class WeekId implements Comparable<WeekId> {
  const WeekId(this.year, this.week);

  /// The week of the local calendar date of [t].
  factory WeekId.of(DateTime t) {
    final day = DateTime.utc(t.year, t.month, t.day);
    final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
    final firstDay = DateTime.utc(thursday.year);
    final dayOfYear = thursday.difference(firstDay).inDays;
    return WeekId(thursday.year, dayOfYear ~/ 7 + 1);
  }

  /// From [key], as stored.
  factory WeekId.fromKey(int key) => WeekId(key ~/ 100, key % 100);

  final int year;
  final int week;

  /// 202652: sorts by time, stored in the progress.
  int get key => year * 100 + week;

  /// The building's seed: the same for every player that week.
  int get seed => key;

  /// Weeks since an epoch, for the twist rotation: one step a week, even
  /// across a year with 53 weeks.
  int get index {
    // The Monday of week 1 is the Monday of the week holding 4 January.
    final jan4 = DateTime.utc(year, 1, 4);
    final monday1 = jan4.subtract(Duration(days: jan4.weekday - 1));
    final monday = monday1.add(Duration(days: 7 * (week - 1)));
    return monday.millisecondsSinceEpoch ~/ (7 * Duration.millisecondsPerDay);
  }

  @override
  int compareTo(WeekId other) => key.compareTo(other.key);

  bool operator <(WeekId other) => key < other.key;

  @override
  bool operator ==(Object other) => other is WeekId && other.key == key;

  @override
  int get hashCode => key;
}

/// Days left in the week of [t], today included: 7 on Monday, 1 on
/// Sunday (the last day).
int weeklyDaysLeft(DateTime t) => DateTime.sunday - t.weekday + 1;

/// The six twists, in their rotation. The name is stored with the badges:
/// never rename one.
enum WeeklyTwist {
  pigeonParade(rules: SpawnRules(pigeonFactor: 2), pigeonCloseCallFactor: 2),
  goldRush(coinFactor: 1.5),
  rocketWeek(coinsForBoost: 15),
  potLuck(rules: SpawnRules(potFactor: 1.6, helmetEveryMeters: 300)),
  nightShift(nightFromStart: true),
  windyWeek(rules: SpawnRules(gustsFromStart: true));

  const WeeklyTwist({
    this.rules = SpawnRules.normal,
    this.coinFactor = 1,
    this.pigeonCloseCallFactor = 1,
    this.coinsForBoost,
    this.nightFromStart = false,
  });

  /// What the spawner does differently.
  final SpawnRules rules;

  /// Coins picked up count this much (Gold Rush).
  final double coinFactor;

  /// Close calls on pigeons pay this much more.
  final int pigeonCloseCallFactor;

  /// The rocket charges with this many coins, if fewer than the upgrades.
  final int? coinsForBoost;

  /// The night sky from the first meter.
  final bool nightFromStart;

  static WeeklyTwist of(WeekId week) => values[week.index % values.length];
}

/// A weekly goal: a height, paid in coins or with the week's badge.
class WeeklyGoal {
  const WeeklyGoal(this.meters, {this.coins = 0});

  final int meters;
  final int coins;

  bool get isBadge => coins == 0;
}

const kWeeklyGoals = [
  WeeklyGoal(300, coins: 300),
  WeeklyGoal(600, coins: 600),
  WeeklyGoal(1000),
];

/// A weekly badge earned: the week and its twist.
class WeeklyBadge {
  const WeeklyBadge(this.week, this.twist);

  final WeekId week;
  final WeeklyTwist twist;

  Map<String, dynamic> toJson() => {'week': week.key, 'twist': twist.name};

  static WeeklyBadge? fromJson(Object? json) {
    if (json is! Map) return null;
    final key = jsonInt(json['week']);
    final twist = WeeklyTwist.values.asNameMap()[json['twist']];
    if (key == null || twist == null) return null;
    return WeeklyBadge(WeekId.fromKey(key), twist);
  }
}

/// The weekly climb as stored: the latest week played or opened, its best,
/// the goals reached, and whether its dialog was opened.
///
/// Only the latest week is kept. A clock moved back to an older week sees
/// that week's climb but can earn nothing in it.
class WeeklyState {
  const WeeklyState({
    this.weekKey,
    this.best = 0,
    this.goals = const {},
    this.seen = false,
    this.badges = const [],
  });

  final int? weekKey;
  final int best;

  /// Indexes into [kWeeklyGoals].
  final Set<int> goals;

  /// The weekly dialog was opened this week (the tile's dot is gone).
  final bool seen;

  /// Every badge earned, oldest first.
  final List<WeeklyBadge> badges;

  WeekId? get week => weekKey == null ? null : WeekId.fromKey(weekKey!);

  /// The state as [now]'s week sees it: a new week starts empty; an older
  /// week than the stored one is closed.
  WeeklyView viewAt(DateTime now) {
    final w = WeekId.of(now);
    final stored = weekKey;
    if (stored == null || w.key > stored) {
      return WeeklyView(week: w, best: 0, goals: const {}, seen: false);
    }
    if (w.key < stored) {
      return WeeklyView(
        week: w,
        best: 0,
        goals: const {},
        seen: true,
        closed: true,
      );
    }
    return WeeklyView(week: w, best: best, goals: goals, seen: seen);
  }

  /// This state moved to [w] (a new week starts empty), or null when [w]
  /// is older than the stored week: nothing can change then.
  WeeklyState? _at(WeekId w) {
    final stored = weekKey;
    if (stored != null && w.key < stored) return null;
    if (stored == w.key) return this;
    return WeeklyState(weekKey: w.key, badges: badges);
  }

  /// The dialog was opened in [w]'s week.
  WeeklyState? see(WeekId w) {
    final s = _at(w);
    if (s == null || s.seen) return null;
    return s._copy(seen: true);
  }

  /// Goal [i] reached in [w]'s week; null when already reached (paid once
  /// a week) or the week is closed.
  WeeklyState? reach(WeekId w, int i) {
    final s = _at(w);
    if (s == null || s.goals.contains(i)) return null;
    final goal = kWeeklyGoals[i];
    return s._copy(
      goals: {...s.goals, i},
      badges: goal.isBadge
          ? [...s.badges, WeeklyBadge(w, WeeklyTwist.of(w))]
          : null,
    );
  }

  /// A weekly climb in [w]'s week reached [meters].
  WeeklyState? climbed(WeekId w, int meters) {
    final s = _at(w);
    if (s == null || meters <= s.best) return null;
    return s._copy(best: meters);
  }

  WeeklyState _copy({
    int? best,
    Set<int>? goals,
    bool? seen,
    List<WeeklyBadge>? badges,
  }) => WeeklyState(
    weekKey: weekKey,
    best: best ?? this.best,
    goals: goals ?? this.goals,
    seen: seen ?? this.seen,
    badges: badges ?? this.badges,
  );

  Map<String, dynamic> toJson() => {
    'week': weekKey,
    'best': best,
    'goals': goals.toList()..sort(),
    'seen': seen,
    'badges': [for (final b in badges) b.toJson()],
  };

  factory WeeklyState.fromJson(Map<String, dynamic> json) {
    final goals = json['goals'];
    final badges = json['badges'];
    return WeeklyState(
      weekKey: jsonInt(json['week']),
      best: math.max(0, jsonInt(json['best']) ?? 0),
      goals: {
        if (goals is List)
          for (final g in goals)
            if (jsonInt(g) case final i?)
              if (i >= 0 && i < kWeeklyGoals.length) i,
      },
      seen: jsonBool(json['seen']) ?? false,
      badges: [
        if (badges is List)
          for (final b in badges) ?WeeklyBadge.fromJson(b),
      ],
    );
  }
}

/// This week as the screens and the game read it.
class WeeklyView {
  const WeeklyView({
    required this.week,
    required this.best,
    required this.goals,
    required this.seen,
    this.closed = false,
  });

  final WeekId week;
  final int best;
  final Set<int> goals;
  final bool seen;

  /// An older week than one already played (the clock went back): it can
  /// be climbed, but pays nothing.
  final bool closed;

  WeeklyTwist get twist => WeeklyTwist.of(week);

  bool get badgeEarned => goals.contains(kWeeklyGoals.length - 1);
}
