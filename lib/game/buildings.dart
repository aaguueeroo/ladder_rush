import 'config.dart';
import 'zone_hazards.dart';

/// The hazards a building can add to the ones every building has
/// (shutters, AC units, balconies, bare wall, flower pots).
enum BuildingHazard {
  pigeon(null),
  cradle(ZoneHazard.cradle),
  gust(ZoneHazard.gust),
  neonSign(ZoneHazard.neonSign),
  powerLine(ZoneHazard.powerLine);

  const BuildingHazard(this.zoneHazard);

  /// The same hazard as the Weekly Climb's zones know it; null for the
  /// pigeon, which every endless climb has.
  final ZoneHazard? zoneHazard;
}

/// How a building looks: one of the five code-drawn looks.
enum BuildingStyle {
  cornerHouse,
  apartmentBlock,
  officeTower,
  grandHotel,
  skyPalace,
}

/// One building with a roof: what is climbed in a building climb. Pure
/// data, so stages can reuse buildings.
class BuildingDef {
  const BuildingDef({
    required this.name,
    required this.flavour,
    required this.roofMeters,
    required this.paceStart,
    required this.paceRoof,
    required this.hazards,
    required this.newHazards,
    required this.style,
    this.longestGap = 1,
  });

  /// Title case: it is a name ("Clear the Corner House first").
  final String name;
  final String flavour;
  final int roofMeters;

  /// The difficulty (0 to 1) at the foot and at the roof.
  final double paceStart;
  final double paceRoof;

  /// The hazards it adds to every building's, oldest first.
  final List<BuildingHazard> hazards;

  /// Those of [hazards] it is the first to bring: from
  /// [kNewHazardFrom] of its height only.
  final Set<BuildingHazard> newHazards;
  final BuildingStyle style;

  /// The longest bare-wall gap, in floors: 1 is the usual gap; longer ones
  /// come from [kNewHazardFrom] of its height, so each climb starts calm.
  final int longestGap;

  /// The longest gap that can be placed at [meters].
  int longestGapAt(double meters) =>
      meters >= roofMeters * kNewHazardFrom ? longestGap : 1;

  /// World height of the roof line (design units).
  double get roofHeight => roofMeters * kUnitsPerMeter;

  /// The difficulty at [meters]: from [paceStart] to [paceRoof], linearly.
  double difficultyAt(double meters) {
    final t = (meters / roofMeters).clamp(0.0, 1.0);
    return paceStart + (paceRoof - paceStart) * t;
  }

  /// Whether [hazard] can be placed at [meters].
  bool hasHazardAt(BuildingHazard hazard, double meters) =>
      hazards.contains(hazard) &&
      (!newHazards.contains(hazard) || meters >= roofMeters * kNewHazardFrom);

  /// [meters] as the whole share of the roof climbed: rounded down, so
  /// 100 shows only on the roof; at least 1 above 0m.
  int percentOf(int meters) {
    if (meters <= 0) return 0;
    if (meters >= roofMeters) return 100;
    final p = meters * 100 ~/ roofMeters;
    return p < 1 ? 1 : p;
  }

  /// Meters from [meters] to the roof, never below 0.
  int metersToRoof(int meters) =>
      meters >= roofMeters ? 0 : roofMeters - meters;
}

/// A run of buildings climbed one after the other.
class StageDef {
  const StageDef({required this.number, required this.buildings});

  final int number;
  final List<BuildingDef> buildings;

  int get length => buildings.length;
  BuildingDef get last => buildings.last;

  /// The building after the one at [index], or null after the last.
  BuildingDef? after(int index) =>
      index + 1 < buildings.length ? buildings[index + 1] : null;
}

/// Stage 1: from a small house in a quiet street to a luxury skyscraper.
final kStage1 = StageDef(
  number: 1,
  buildings: [
    _building(
      0,
      name: 'Corner House',
      flavour: 'A quiet street and a sleepy cat.',
      hazards: const [],
      newHazards: const {},
      style: BuildingStyle.cornerHouse,
    ),
    _building(
      1,
      name: 'Apartment Block',
      flavour: 'Laundry lines, nosy neighbours, pigeons.',
      hazards: const [BuildingHazard.pigeon, BuildingHazard.cradle],
      newHazards: const {BuildingHazard.pigeon, BuildingHazard.cradle},
      style: BuildingStyle.apartmentBlock,
    ),
    _building(
      2,
      name: 'Office Tower',
      flavour: 'Glass, steel and a stiff breeze up top.',
      hazards: const [
        BuildingHazard.pigeon,
        BuildingHazard.cradle,
        BuildingHazard.gust,
      ],
      newHazards: const {BuildingHazard.gust},
      style: BuildingStyle.officeTower,
    ),
    _building(
      3,
      name: 'Grand Hotel',
      flavour: 'Gold trim, red carpet, buzzing neon.',
      hazards: const [
        BuildingHazard.pigeon,
        BuildingHazard.cradle,
        BuildingHazard.gust,
        BuildingHazard.neonSign,
      ],
      newHazards: const {BuildingHazard.neonSign},
      style: BuildingStyle.grandHotel,
    ),
    _building(
      4,
      name: 'Sky Palace',
      flavour: 'Top of the city. Mind the power lines.',
      hazards: const [
        BuildingHazard.pigeon,
        BuildingHazard.cradle,
        BuildingHazard.gust,
        BuildingHazard.neonSign,
        BuildingHazard.powerLine,
      ],
      newHazards: const {BuildingHazard.powerLine},
      style: BuildingStyle.skyPalace,
    ),
  ],
);

/// Every stage there is, by number (Stage 1 is the first).
final kStages = [kStage1];

BuildingDef _building(
  int i, {
  required String name,
  required String flavour,
  required List<BuildingHazard> hazards,
  required Set<BuildingHazard> newHazards,
  required BuildingStyle style,
}) => BuildingDef(
  name: name,
  flavour: flavour,
  roofMeters: kStage1RoofMeters[i],
  paceStart: kStage1Pace[i].$1,
  paceRoof: kStage1Pace[i].$2,
  hazards: hazards,
  newHazards: newHazards,
  style: style,
  longestGap: kStage1LongestGap[i],
);
