import 'dart:math' as math;

import 'buildings.dart';
import 'config.dart';
import 'zone_hazards.dart';

/// What is climbed: the pace, which hazards are where, and whether there
/// is a roof. Pure data the spawner and the game read, so the two kinds of
/// climb share every other rule.
sealed class ClimbCourse {
  const ClimbCourse();

  /// The difficulty (0 to 1) at [meters].
  double difficultyAt(double meters);

  /// The base climbing speed at [meters] (units per second).
  double speedAt(double meters);

  /// The zone hazards that can be placed at [meters], oldest first; with
  /// [gustsFromStart] (a weekly twist) gusts from the first meter.
  List<ZoneHazard> zoneHazardsAt(double meters, {bool gustsFromStart = false});

  /// Pigeons can be placed at [meters] (at difficulty [d]).
  bool pigeonsAt(double meters, double d);

  /// The longest bare-wall gap (floors) that can be placed at [meters].
  int longestGapAt(double meters);

  /// World height of the roof line, or null when the climb never ends.
  double? get roofHeight;
}

/// The endless building of the Weekly Climb: altitude zones, each bringing
/// its hazard, and a pace that keeps rising.
class EndlessCourse extends ClimbCourse {
  const EndlessCourse();

  @override
  double difficultyAt(double meters) => difficultyFor(meters);

  @override
  double speedAt(double meters) => climbSpeedFor(meters);

  @override
  List<ZoneHazard> zoneHazardsAt(
    double meters, {
    bool gustsFromStart = false,
  }) => [
    for (final z in ZoneHazard.values)
      if (meters >= z.startMeters || (z == ZoneHazard.gust && gustsFromStart))
        z,
  ];

  @override
  bool pigeonsAt(double meters, double d) => d >= 0.08;

  /// The same for everyone: 1-floor gaps only.
  @override
  int longestGapAt(double meters) => 1;

  @override
  double? get roofHeight => null;
}

/// One building with a roof: its own pace and hazards.
class BuildingCourse extends ClimbCourse {
  const BuildingCourse(this.building, {required this.index});

  final BuildingDef building;

  /// Its place in its stage, from 0.
  final int index;

  /// Its number in its stage, from 1: what its coins are counted by.
  int get number => index + 1;

  /// The roof bonus and each milestone's coins, before Income: by the
  /// building's number and its stage.
  int get roofCoins => kRoofCoinsPerBuilding * number * building.stage;
  int get milestoneCoins =>
      kMilestoneCoinsPerBuilding * number * building.stage;

  @override
  double difficultyAt(double meters) => building.difficultyAt(meters);

  @override
  double speedAt(double meters) => math.min(
    climbSpeedAt(difficultyAt(meters)) * building.speedFactor,
    kMaxClimbSpeed,
  );

  @override
  List<ZoneHazard> zoneHazardsAt(
    double meters, {
    bool gustsFromStart = false,
  }) => [
    for (final h in building.hazards)
      if (h.zoneHazard != null && building.hasHazardAt(h, meters))
        h.zoneHazard!,
  ];

  @override
  bool pigeonsAt(double meters, double d) =>
      building.hasHazardAt(BuildingHazard.pigeon, meters);

  @override
  int longestGapAt(double meters) => building.longestGapAt(meters);

  @override
  double get roofHeight => building.roofHeight;
}
