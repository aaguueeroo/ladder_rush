import 'dart:math' as math;

import 'config.dart';
import 'zone_hazards.dart';

/// The hazards a building can add to the ones every building has
/// (shutters, AC units, balconies, bare wall, flower pots).
enum BuildingHazard {
  pigeon(null),
  cradle(ZoneHazard.cradle),
  gust(ZoneHazard.gust),
  neonSign(ZoneHazard.neonSign),
  powerLine(ZoneHazard.powerLine),

  /// From Stage 2, on the Grand Hotel and the Sky Palace.
  spaceJunk(ZoneHazard.spaceJunk);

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
    this.stage = 1,
    this.speedFactor = 1,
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

  /// The stage it belongs to: its roof bonus and milestone coins are
  /// multiplied by it.
  final int stage;

  /// The season it is climbed in.
  Season get season => Season.of(stage);

  /// Its climbing speed is multiplied by this (once its pace is 1
  /// throughout, each later stage climbs a little faster).
  final double speedFactor;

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

/// The look laid over the five buildings, by stage (Stage 1 is Summer).
enum Season {
  summer,
  autumn,
  winter,
  rainyNight;

  /// Stage 1 is Summer; then Autumn, Winter and Rainy night in turn.
  static Season of(int stage) =>
      stage <= 1 ? summer : const [autumn, winter, rainyNight][(stage - 2) % 3];
}

/// The five buildings climbed one after the other, in a season.
class StageDef {
  const StageDef({required this.number, required this.buildings});

  /// From 1.
  final int number;
  final List<BuildingDef> buildings;

  Season get season => Season.of(number);

  int get length => buildings.length;
  BuildingDef get last => buildings.last;

  /// The building after the one at [index], or null after the last.
  BuildingDef? after(int index) =>
      index + 1 < buildings.length ? buildings[index + 1] : null;
}

/// Stage [number] (from 1): Stage 1's buildings, taller, faster and with
/// their hazards one building earlier per stage after the first.
StageDef stageOf(int number) =>
    _stages.putIfAbsent(number, () => _makeStage(math.max(1, number)));

final _stages = <int, StageDef>{};

/// Stage 1: from a small house in a quiet street to a luxury skyscraper.
final kStage1 = stageOf(1);

const _names = [
  'Corner House',
  'Apartment Block',
  'Office Tower',
  'Grand Hotel',
  'Sky Palace',
];

const _flavours = [
  'A quiet street and a sleepy cat.',
  'Laundry lines, nosy neighbours, pigeons.',
  'Glass, steel and a stiff breeze up top.',
  'Gold trim, red carpet, buzzing neon.',
  'Top of the city. Mind the power lines.',
];

/// The hazards each building of Stage 1 adds to every building's, oldest
/// first, and those it is the first to bring.
const _hazards = [
  <BuildingHazard>[],
  [BuildingHazard.pigeon, BuildingHazard.cradle],
  [BuildingHazard.pigeon, BuildingHazard.cradle, BuildingHazard.gust],
  [
    BuildingHazard.pigeon,
    BuildingHazard.cradle,
    BuildingHazard.gust,
    BuildingHazard.neonSign,
  ],
  [
    BuildingHazard.pigeon,
    BuildingHazard.cradle,
    BuildingHazard.gust,
    BuildingHazard.neonSign,
    BuildingHazard.powerLine,
  ],
];
const _newHazards = [
  <BuildingHazard>{},
  {BuildingHazard.pigeon, BuildingHazard.cradle},
  {BuildingHazard.gust},
  {BuildingHazard.neonSign},
  {BuildingHazard.powerLine},
];

StageDef _makeStage(int number) {
  final later = number - 1;
  final height = math.min(1 + kStageHeightStep * later, kStageHeightCap);
  return StageDef(
    number: number,
    buildings: [
      for (var i = 0; i < _names.length; i++)
        _building(i, number, later: later, height: height),
    ],
  );
}

BuildingDef _building(
  int i,
  int stage, {
  required int later,
  required double height,
}) {
  // The hazards and long gaps of the building [later] places on.
  final from = math.min(i + later, _hazards.length - 1);
  final junk = stage >= kSpaceJunkFromStage && i >= kSpaceJunkFromBuilding;
  final (start, roof) = kStage1Pace[i];
  final paceStart = math.min(1.0, start + kStagePaceStep * later);
  // The stage from which the pace is 1 at the foot, and so throughout.
  final topFrom = 1 + ((1 - start) / kStagePaceStep - 1e-9).ceil();
  final roofMeters =
      (kStage1RoofMeters[i] * height / kStageHeightRound).round() *
      kStageHeightRound;
  return BuildingDef(
    name: _names[i],
    flavour: _flavours[i],
    roofMeters: roofMeters,
    paceStart: paceStart,
    paceRoof: math.min(1.0, roof + kStagePaceStep * later),
    hazards: [..._hazards[from], if (junk) BuildingHazard.spaceJunk],
    newHazards: {..._newHazards[from], if (junk) BuildingHazard.spaceJunk},
    style: BuildingStyle.values[i],
    longestGap: kStage1LongestGap[from],
    stage: stage,
    speedFactor: math
        .pow(1 + kStageTopSpeedStep, math.max(0, stage - topFrom))
        .toDouble(),
  );
}
