import 'dart:math' as math;

import 'config.dart';
import 'course.dart';
import 'json_read.dart';
import 'nice_round.dart';

/// What happened in one climb, counted by the game and read by missions,
/// stats and the game-over screen. Reset at the start of every climb.
class RunStats {
  int meters = 0;
  int coins = 0;
  int gapsJumped = 0;
  int pigeonsDucked = 0;
  int potsDodged = 0;
  int closeCalls = 0;
  int maxCombo = 0;
  int boosts = 0;
  int helmetsUsed = 0;

  /// Gusts got through without falling, held or pushed.
  int gustsRidden = 0;

  /// Neon signs passed on their column while dark.
  int neonDarkPassed = 0;

  /// Pickups collected (trophies: without a helmet, without a power-up).
  int helmetsPicked = 0;
  int powerUpsPicked = 0;

  /// Highest zone reached in this climb, an index in [kZones].
  int zoneIndex = 0;

  /// The share of the building's roof reached, in whole percent (0 in a
  /// Weekly Climb).
  int roofPercent = 0;

  /// The building whose roof this climb reached, by its number in its
  /// stage (1 to 5), or 0; and the stage it cleared, or 0.
  int clearedBuilding = 0;
  int clearedStage = 0;

  /// True once the climb ended with a fall (not quit from pause).
  bool finished = false;

  void reset() {
    meters = coins = gapsJumped = pigeonsDucked = potsDodged = 0;
    closeCalls = maxCombo = boosts = helmetsUsed = zoneIndex = 0;
    gustsRidden = neonDarkPassed = helmetsPicked = powerUpsPicked = 0;
    roofPercent = clearedBuilding = clearedStage = 0;
    finished = false;
  }
}

enum MissionScope { oneClimb, total }

enum MissionType {
  height(MissionScope.oneClimb, 200),
  coins(MissionScope.oneClimb, 60),
  gaps(MissionScope.total, 10),
  pigeons(MissionScope.total, 5),
  pots(MissionScope.total, 4),
  closeCalls(MissionScope.oneClimb, 5),
  combo(MissionScope.oneClimb, 3, scaled: false),
  rockets(MissionScope.oneClimb, 2, scaled: false),
  helmets(MissionScope.total, 2, scaled: false),
  newZone(MissionScope.oneClimb, 1, scaled: false),
  climbs(MissionScope.total, 3, scaled: false),
  totalHeight(MissionScope.total, 1500),
  gusts(MissionScope.oneClimb, 3, scaled: false, fromZone: 2),
  neonSigns(MissionScope.oneClimb, 5, scaled: false, fromZone: 3),

  /// Clear buildings in total (any stage).
  buildings(MissionScope.total, 1, cap: kBuildingsMissionCap),

  /// Reach 75% of the current building in one climb.
  threeQuarters(MissionScope.oneClimb, 1, scaled: false);

  const MissionType(
    this.scope,
    this.base, {
    this.scaled = true,
    this.fromZone = 0,
    this.cap,
  });

  final MissionScope scope;
  final int base;

  /// Whether the goal grows with the rank.
  final bool scaled;

  /// Offered only once the player has reached this zone (an index in
  /// [kZones]): its hazard is needed.
  final int fromZone;

  /// The highest goal, if lower than the scale's cap allows.
  final int? cap;

  /// How much this climb adds to a mission of this type.
  int valueIn(RunStats s, {int zone = 0}) => switch (this) {
    height || totalHeight => s.meters,
    coins => s.coins,
    gaps => s.gapsJumped,
    pigeons => s.pigeonsDucked,
    pots => s.potsDodged,
    closeCalls => s.closeCalls,
    combo => s.maxCombo,
    rockets => s.boosts,
    helmets => s.helmetsUsed,
    newZone => s.zoneIndex >= zone ? 1 : 0,
    climbs => s.finished ? 1 : 0,
    gusts => s.gustsRidden,
    neonSigns => s.neonDarkPassed,
    buildings => s.clearedBuilding > 0 ? 1 : 0,
    threeQuarters => s.roofPercent >= kThreeQuartersPercent ? 1 : 0,
  };
}

/// One mission and how far along it is.
class Mission {
  const Mission({
    required this.type,
    required this.goal,
    this.progress = 0,
    this.zone = 0,
  });

  final MissionType type;
  final int goal;
  final int progress;

  /// New-zone missions only: the zone to reach, an index in [kZones].
  final int zone;

  bool get isDone => progress >= goal;

  Mission withProgress(int p) =>
      Mission(type: type, goal: goal, progress: math.min(p, goal), zone: zone);

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'goal': goal,
    'progress': progress,
    if (type == MissionType.newZone) 'zone': zone,
  };

  /// Null when the stored mission is not one this version knows.
  static Mission? fromJson(Map<String, dynamic> json) {
    final type = MissionType.values.asNameMap()[json['type']];
    final goal = jsonInt(json['goal']);
    if (type == null || goal == null || goal <= 0) return null;
    return Mission(
      type: type,
      goal: goal,
      progress: jsonInt(json['progress']) ?? 0,
      zone: jsonInt(json['zone']) ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Mission &&
      other.type == type &&
      other.goal == goal &&
      other.progress == progress &&
      other.zone == zone;

  @override
  int get hashCode => Object.hash(type, goal, progress, zone);

  @override
  String toString() => 'Mission(${type.name} $progress/$goal)';
}

/// Picks missions for a rank: never two of the same type at once.
class MissionGenerator {
  MissionGenerator(this._rng);

  final math.Random _rng;

  /// [kMissionCount] fresh missions for [rank], given the best zone ever
  /// reached ([bestZone], an index in [kZones]) and the current building
  /// ([course]), whose height caps the height goal and whose hazards are
  /// the only ones asked for. Rocket missions only once the [rocket] is
  /// unlocked.
  List<Mission> newSet({
    required int rank,
    required int bestZone,
    required BuildingCourse course,
    required bool rocket,
  }) {
    final out = <Mission>[];
    for (var i = 0; i < kMissionCount; i++) {
      out.add(
        next(
          rank: rank,
          bestZone: bestZone,
          course: course,
          rocket: rocket,
          exclude: {for (final m in out) m.type},
        ),
      );
    }
    return out;
  }

  Mission next({
    required int rank,
    required int bestZone,
    required BuildingCourse course,
    required bool rocket,
    Set<MissionType> exclude = const {},
  }) {
    final pool = [
      for (final t in MissionType.values)
        if (!exclude.contains(t) &&
            canMeet(t, course) &&
            (t != MissionType.rockets || rocket) &&
            (t.fromZone == 0 || bestZone >= t.fromZone) &&
            (t != MissionType.newZone || bestZone < kZones.length - 1))
          t,
    ];
    final type = pool[_rng.nextInt(pool.length)];
    return switch (type) {
      // Before any climb (-1) the next zone is still DOWNTOWN, not STREET.
      MissionType.newZone => Mission(
        type: type,
        goal: 1,
        zone: math.max(bestZone, 0) + 1,
      ),
      MissionType.combo => Mission(type: type, goal: rank <= 5 ? 3 : 5),
      // Doable on any building: at most a nice share of its height.
      MissionType.height => Mission(
        type: type,
        goal: math.min(
          goalFor(type, rank),
          heightGoalCap(course.building.roofMeters),
        ),
      ),
      _ => Mission(type: type, goal: goalFor(type, rank)),
    };
  }

  /// Whether [type]'s hazard can come on [course]: somewhere below its
  /// calm floors, by the spawner's own rules. Hazards come by height and
  /// stay, so its highest row decides.
  static bool canMeet(MissionType type, BuildingCourse course) {
    final top = (course.rowsEnd - kFloorHeight / 2) / kUnitsPerMeter;
    final d = course.difficultyAt(top);
    return switch (type) {
      MissionType.pigeons => course.pigeonsAt(top, d),
      MissionType.gaps => course.gapsAt(top, d),
      _ => true,
    };
  }

  /// The goal of [type] at [rank]: the base times 1 + 0.25 per rank above
  /// the first, capped at 4 times the base, rounded to a nice number.
  static int goalFor(MissionType type, int rank) {
    if (!type.scaled) return type.base;
    final scale = math.min(
      1 + kMissionScalePerRank * (rank - 1),
      kMissionScaleCap,
    );
    final goal = type.base * scale;
    final cap = type.cap;
    // Small counts round to whole ones, not to a nice number.
    return cap == null ? niceRound(goal) : math.min(goal.round(), cap);
  }

  /// The most a "Climb {n}m in one climb" goal asks on a building
  /// [roofMeters] tall.
  static int heightGoalCap(int roofMeters) =>
      niceRound(roofMeters * kHeightMissionRoofShare);
}

/// Follows the three missions through one climb.
///
/// One-climb missions count only this climb; total missions add this
/// climb to what they had before it. A mission done stays done.
class MissionTracker {
  MissionTracker(List<Mission> missions)
    : _start = List.unmodifiable(missions),
      _current = List.of(missions);

  final List<Mission> _start;
  final List<Mission> _current;

  List<Mission> get missions => List.unmodifiable(_current);

  /// Updates the progress from [stats]. Returns the missions completed by
  /// this update, usually none.
  List<Mission> check(RunStats stats) {
    List<Mission>? done;
    for (var i = 0; i < _current.length; i++) {
      final m = _current[i];
      if (m.isDone) continue;
      final updated = m.withProgress(_progressOf(_start[i], stats));
      if (updated.progress == m.progress) continue;
      _current[i] = updated;
      if (updated.isDone) (done ??= []).add(updated);
    }
    return done ?? const [];
  }

  /// The missions to keep after the climb: one-climb progress that didn't
  /// finish goes back to 0, totals keep what they reached.
  List<Mission> onRunEnd(RunStats stats) {
    check(stats);
    return kept;
  }

  /// The missions to keep if the climb ended now, as last checked.
  List<Mission> get kept => [
    for (final m in _current)
      m.isDone || m.type.scope == MissionScope.total ? m : m.withProgress(0),
  ];

  static int _progressOf(Mission start, RunStats stats) {
    final value = start.type.valueIn(stats, zone: start.zone);
    return start.type.scope == MissionScope.total
        ? start.progress + value
        : value;
  }
}

/// The reward for finishing all three missions of [rank].
class RankUp {
  const RankUp(this.newRank);

  final int newRank;

  int get coins => math.min(kRankUpCoinsPerRank * newRank, kRankUpMaxCoins);
}
