import 'dart:math' as math;

import 'config.dart';

/// How a building looks: one of the five code-drawn looks.
enum BuildingStyle {
  cornerHouse,
  apartmentBlock,
  officeTower,
  grandHotel,
  skyPalace,
}

/// One building with a roof: what is climbed in a building climb. Pure
/// data, so stages can reuse buildings. Its pace and hazards are the
/// Weekly Climb's by height on it ([BuildingCourse]): a taller building
/// reaches further up them.
class BuildingDef {
  const BuildingDef({
    required this.name,
    required this.flavour,
    required this.roofMeters,
    required this.style,
    this.stage = 1,
  });

  /// Title case: it is a name ("Clear the Corner House first").
  final String name;
  final String flavour;
  final int roofMeters;
  final BuildingStyle style;

  /// The stage it belongs to: its roof bonus and milestone coins are
  /// multiplied by it.
  final int stage;

  /// The season it is climbed in.
  Season get season => Season.of(stage);

  /// World height of the roof line (design units).
  double get roofHeight => roofMeters * kUnitsPerMeter;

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

/// Stage [number] (from 1): Stage 1's buildings, taller per stage after
/// the first.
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

/// True of each building in Stage 1, where its hazards come by height:
/// never promise one its roof is below.
const _flavours = [
  'A quiet street and a sleepy cat.',
  'Laundry lines and nosy neighbours.',
  'Glass, steel and window cleaners.',
  'Gold trim, red carpet, a long way up.',
  'Top of the city. Hold on tight.',
];

StageDef _makeStage(int number) {
  final height = math.min(1 + kStageHeightStep * (number - 1), kStageHeightCap);
  return StageDef(
    number: number,
    buildings: [
      for (var i = 0; i < _names.length; i++)
        BuildingDef(
          name: _names[i],
          flavour: _flavours[i],
          roofMeters:
              (kStage1RoofMeters[i] * height / kStageHeightRound).round() *
              kStageHeightRound,
          style: BuildingStyle.values[i],
          stage: number,
        ),
    ],
  );
}
