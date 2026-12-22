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

  /// Bare wall can be placed at [meters] (at difficulty [d]).
  bool gapsAt(double meters, double d);

  /// The longest bare-wall gap (floors) that can be placed at [meters].
  int longestGapAt(double meters);

  /// World height of the roof line, or null when the climb never ends.
  double? get roofHeight;

  /// No row reaches above this world height (the calm floors under the
  /// roof); infinite when the climb never ends.
  double get rowsEnd {
    final roof = roofHeight;
    return roof == null
        ? double.infinity
        : roof - kRoofCalmFloors * kFloorHeight;
  }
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
  bool pigeonsAt(double meters, double d) => d >= kPigeonsFromDifficulty;

  @override
  bool gapsAt(double meters, double d) => d >= kGapsFromDifficulty;

  /// The same for everyone: 1-floor gaps only.
  @override
  int longestGapAt(double meters) => 1;

  @override
  double? get roofHeight => null;
}

/// One building with a roof: the endless climb's pace and hazards by the
/// height on it, plus its roof and long gaps.
class BuildingCourse extends ClimbCourse {
  const BuildingCourse(this.building, {required this.index});

  /// Its pace and hazards: a building is no harder than the Weekly Climb
  /// at the same height.
  static const _endless = EndlessCourse();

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
  double difficultyAt(double meters) => _endless.difficultyAt(meters);

  @override
  double speedAt(double meters) => _endless.speedAt(meters);

  @override
  List<ZoneHazard> zoneHazardsAt(
    double meters, {
    bool gustsFromStart = false,
  }) => _endless.zoneHazardsAt(meters, gustsFromStart: gustsFromStart);

  @override
  bool pigeonsAt(double meters, double d) => _endless.pigeonsAt(meters, d);

  @override
  bool gapsAt(double meters, double d) => _endless.gapsAt(meters, d);

  @override
  int longestGapAt(double meters) => longestGapFor(meters);

  @override
  double get roofHeight => building.roofHeight;
}
