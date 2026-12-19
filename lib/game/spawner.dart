import 'dart:math' as math;

import 'config.dart';

/// What can be placed on the building. Pure data, no rendering, so the
/// generation rules can be unit tested.
enum SpawnKind {
  /// Wooden shutters swung open across the ladder: switch ladders.
  shutters,

  /// Air-conditioner box bolted over the ladder: switch ladders.
  acUnit,

  /// Balcony with plants blocking the ladder: switch ladders.
  balcony,

  /// Missing rungs: jump (swipe up) or switch ladders.
  gap,

  /// Someone leans out of a window and throws a flower pot down the lane.
  potThrower,

  /// A pigeon flies across the lanes: duck (swipe down) or dodge.
  pigeon,

  coin,
  helmet,
  magnet,
  rocket,
}

bool isBlocker(SpawnKind k) =>
    k == SpawnKind.shutters || k == SpawnKind.acUnit || k == SpawnKind.balcony;

class SpawnEvent {
  const SpawnEvent(
    this.kind,
    this.lane,
    this.height, {
    this.fromLeft = true,
    this.tutorialStep,
  });

  final SpawnKind kind;
  final int lane;

  /// World height (design units, up is positive) of the entity's centre.
  final double height;

  /// Pigeons only: which side they enter from.
  final bool fromLeft;

  /// The tutorial step (an index in `TutorialStep`) this row teaches.
  final int? tutorialStep;

  @override
  String toString() => 'SpawnEvent($kind, lane $lane, h ${height.round()})';
}

/// Generates rows of obstacles and pickups ahead of the player.
///
/// Rules that keep every run fair:
///  * a row never blocks all three ladders with hard blockers;
///  * rows are spaced so that switching two ladders is always possible;
///  * pot throwers and pigeons get a row of their own;
///  * coins never overlap a blocker.
class Spawner {
  Spawner({math.Random? random}) : _rng = random ?? math.Random();

  final math.Random _rng;

  /// World height of the next row.
  double nextRowHeight = kFloorHeight * 5;

  int _rowsSinceCalm = 0;
  int _rowsSincePowerUp = 0;

  /// Lucky finds: a power-up may come once more than [powerUpRows] rows
  /// passed without one, with [powerUpChance] per row.
  int powerUpRows = kPowerUpRows.first;
  double powerUpChance = kPowerUpChances.first;

  /// Tutorial rows still to place, each built at the height it lands on.
  final _tutorialRows = <List<SpawnEvent> Function(double rowH)>[];

  bool get hasTutorialRows => _tutorialRows.isNotEmpty;

  /// Starts again at [fromHeight] (the climber's height). With [tutorial],
  /// the first rows are the five tutorial rows, [kTutorialRowFloors] apart.
  void reset({double fromHeight = 0, bool tutorial = false}) {
    nextRowHeight = fromHeight + kFloorHeight * 5;
    _rowsSinceCalm = 0;
    _rowsSincePowerUp = 0;
    _tutorialRows.clear();
    if (tutorial) {
      _tutorialRows.addAll([
        (h) => [SpawnEvent(SpawnKind.shutters, 1, h, tutorialStep: 0)],
        (h) => [
          for (var l = 0; l < kLaneCount; l++)
            SpawnEvent(SpawnKind.gap, l, h, tutorialStep: 1),
        ],
        (h) => [
          SpawnEvent(
            SpawnKind.pigeon,
            1,
            h,
            fromLeft: _rng.nextBool(),
            tutorialStep: 2,
          ),
        ],
        (h) => [SpawnEvent(SpawnKind.potThrower, 1, h, tutorialStep: 3)],
        (h) => _coinArc(h, tutorialStep: 4),
      ]);
    }
  }

  /// Drops the tutorial rows not placed yet (the tutorial was skipped).
  void endTutorial() => _tutorialRows.clear();

  /// Produces everything that should exist up to [aheadHeight].
  /// Called every frame, so it returns the same empty list when there is
  /// nothing new (the usual case).
  List<SpawnEvent> generateUpTo(double aheadHeight) {
    if (nextRowHeight >= aheadHeight) return const [];
    final out = <SpawnEvent>[];
    while (nextRowHeight < aheadHeight) {
      if (_tutorialRows.isNotEmpty) {
        out.addAll(_tutorialRows.removeAt(0)(_rowCentre(nextRowHeight)));
        nextRowHeight += kTutorialRowFloors * kFloorHeight;
        continue;
      }
      final meters = nextRowHeight / kUnitsPerMeter;
      final d = difficultyFor(meters);
      out.addAll(_row(nextRowHeight, d));
      nextRowHeight += _spacing(d);
    }
    return out;
  }

  double _spacing(double d) {
    // Whole floors, so blockers line up with the facade windows. Never less
    // than two floors: enough time to slide across two ladders at top speed.
    final threeFloorChance = 0.55 * (1 - d);
    final floors = _rng.nextDouble() < threeFloorChance ? 3 : 2;
    return floors * kFloorHeight;
  }

  List<SpawnEvent> _row(double h, double d) {
    _rowsSinceCalm++;
    _rowsSincePowerUp++;

    final rowH = _rowCentre(h);

    // Breathing room every few rows: just coins.
    if (_rowsSinceCalm > 6 + _rng.nextInt(3)) {
      _rowsSinceCalm = 0;
      return _coinArc(rowH);
    }

    // Occasional power-up.
    if (_rowsSincePowerUp > powerUpRows && _rng.nextDouble() < powerUpChance) {
      _rowsSincePowerUp = 0;
      const kinds = [SpawnKind.helmet, SpawnKind.magnet, SpawnKind.rocket];
      final kind = kinds[_rng.nextInt(kinds.length)];
      final lane = _rng.nextInt(kLaneCount);
      return [
        SpawnEvent(kind, lane, rowH),
        ..._coinLine(_otherLane(lane), rowH, 4),
      ];
    }

    final roll = _rng.nextDouble();
    // Specials get more common as it gets harder.
    final potChance = 0.10 + 0.12 * d;
    final pigeonChance = d < 0.08 ? 0.0 : 0.07 + 0.08 * d;
    final gapRowChance = d < 0.05 ? 0.0 : 0.10 + 0.08 * d;

    if (roll < potChance) {
      final lane = _rng.nextInt(kLaneCount);
      return [
        SpawnEvent(SpawnKind.potThrower, lane, rowH),
        ..._coinLine(_otherLane(lane), rowH - kFloorHeight * 0.6, 3),
      ];
    }
    if (roll < potChance + pigeonChance) {
      return [SpawnEvent(SpawnKind.pigeon, 1, rowH, fromLeft: _rng.nextBool())];
    }
    if (roll < potChance + pigeonChance + gapRowChance) {
      // A gap across every ladder: you must jump.
      final coinLane = _rng.nextInt(kLaneCount);
      return [
        for (var l = 0; l < kLaneCount; l++) SpawnEvent(SpawnKind.gap, l, rowH),
        ..._coinLine(coinLane, rowH + 70, 3),
      ];
    }

    return _blockerRow(rowH, d);
  }

  List<SpawnEvent> _blockerRow(double rowH, double d) {
    // How many ladders get a hard blocker: 1 or 2, never 3.
    final twoBlocked = _rng.nextDouble() < 0.25 + 0.5 * d;
    final lanes = [0, 1, 2]..shuffle(_rng);
    final blocked = lanes.take(twoBlocked ? 2 : 1).toList();
    final free = lanes.firstWhere((l) => !blocked.contains(l));

    const blockers = [SpawnKind.shutters, SpawnKind.acUnit, SpawnKind.balcony];
    final out = <SpawnEvent>[
      for (final l in blocked)
        SpawnEvent(blockers[_rng.nextInt(blockers.length)], l, rowH),
    ];

    // Sometimes one of the free ladders has missing rungs (jumpable).
    if (d > 0.15 && _rng.nextDouble() < 0.3 * d) {
      out.add(SpawnEvent(SpawnKind.gap, free, rowH));
    } else {
      out.addAll(_coinLine(free, rowH - 60, 4));
    }
    return out;
  }

  /// The window centre of the floor at [h].
  static double _rowCentre(double h) =>
      (h / kFloorHeight).floor() * kFloorHeight + kFloorHeight / 2;

  int _otherLane(int lane) => (lane + 1 + _rng.nextInt(2)) % kLaneCount;

  List<SpawnEvent> _coinLine(int lane, double fromH, int count) => [
    for (var i = 0; i < count; i++)
      SpawnEvent(SpawnKind.coin, lane, fromH + i * coinSpacing),
  ];

  /// Nine coins over three ladders.
  List<SpawnEvent> _coinArc(double rowH, {int? tutorialStep}) {
    final start = _rng.nextInt(kLaneCount);
    final end = _otherLane(start);
    final out = <SpawnEvent>[];
    for (var i = 0; i < coinArcLength; i++) {
      final lane = i < 3 ? start : (i < 6 ? 1 : end);
      out.add(
        SpawnEvent(
          SpawnKind.coin,
          lane,
          rowH + coinArcStart + i * coinSpacing,
          tutorialStep: tutorialStep,
        ),
      );
    }
    return out;
  }

  static const coinArcLength = 9;
  static const coinArcStart = -120.0;
  static const coinSpacing = 38.0;

  /// How far above its row the coin arc's last coin is.
  static const coinArcTop = coinArcStart + (coinArcLength - 1) * coinSpacing;
}
