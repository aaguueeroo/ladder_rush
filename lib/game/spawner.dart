import 'dart:math' as math;

import 'config.dart';
import 'course.dart';
import 'zone_hazards.dart';

/// What can be placed on the building. Pure data, no rendering, so the
/// generation rules can be unit tested.
enum SpawnKind {
  /// Wooden shutters swung open across the window: switch columns.
  shutters,

  /// Air-conditioner box fitted in the window: switch columns.
  acUnit,

  /// Balcony with plants blocking the window: switch columns.
  balcony,

  /// Bare wall, no window to hold: jump (swipe up) or switch columns.
  gap,

  /// Someone leans out of a window and throws a flower pot down the lane.
  potThrower,

  /// A pigeon flies across the lanes: duck (swipe down) or dodge.
  pigeon,

  /// A window-washer cradle sliding across the facade: switch columns.
  cradle,

  /// The wind pushes the climber one column over, unless they hold on.
  gust,

  /// A sign over two columns that hurts only while lit.
  neonSign,

  /// A cable across all three columns: jump.
  powerLine,

  /// Falls down one column after a ring warns where: switch columns.
  spaceJunk,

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
    this.phase = 0,
    this.tutorialStep,
    this.floors = 1,
  });

  final SpawnKind kind;
  final int lane;

  /// World height (design units, up is positive) of the entity's centre.
  final double height;

  /// Pigeons and gusts: which side they come from. Cradles: true when
  /// they start sliding right.
  final bool fromLeft;

  /// Gaps: how many floors of bare wall, from [height] up (more than 1
  /// is a long gap).
  final int floors;

  /// The same, [by] units higher.
  SpawnEvent lifted(double by) => SpawnEvent(
    kind,
    lane,
    height + by,
    fromLeft: fromLeft,
    phase: phase,
    tutorialStep: tutorialStep,
    floors: floors,
  );

  /// World height of the centre of its top floor.
  double get topHeight => height + (floors - 1) * kFloorHeight;

  /// Neon signs: seconds into their lit/dark cycle when placed.
  final double phase;

  /// The tutorial step (an index in `TutorialStep`) this row teaches.
  final int? tutorialStep;

  @override
  String toString() => 'SpawnEvent($kind, lane $lane, h ${height.round()})';
}

/// What a weekly twist changes in the building. The default is the
/// normal climb.
class SpawnRules {
  const SpawnRules({
    this.pigeonFactor = 1,
    this.potFactor = 1,
    this.helmetEveryMeters,
    this.gustsFromStart = false,
  });

  static const normal = SpawnRules();

  final double pigeonFactor;
  final double potFactor;

  /// A helmet row every this many meters, or null.
  final int? helmetEveryMeters;

  /// Gusts from 0 m instead of from SKYLINE.
  final bool gustsFromStart;
}

/// The spawn kind of each zone hazard.
SpawnKind spawnKindOf(ZoneHazard h) => switch (h) {
  ZoneHazard.cradle => SpawnKind.cradle,
  ZoneHazard.gust => SpawnKind.gust,
  ZoneHazard.neonSign => SpawnKind.neonSign,
  ZoneHazard.powerLine => SpawnKind.powerLine,
  ZoneHazard.spaceJunk => SpawnKind.spaceJunk,
};

/// Generates rows of obstacles and pickups ahead of the player.
///
/// Rules that keep every run fair:
///  * a row never blocks all three columns with hard blockers;
///  * rows are spaced so that switching two columns is always possible;
///  * pot throwers and pigeons get a row of their own;
///  * coins never overlap a blocker;
///  * zone hazards come only from their zone's start (or, on a building,
///    from its rule), on a row of their own; after a gust the next row is
///    three floors up, so its push never meets a hazard;
///  * on a building nothing is placed above the roof, and the last
///    [kRoofCalmFloors] floors below it stay calm;
///  * a long gap covers one or two columns, never three, and the floor
///    above it is free for the landing.
///
/// With the same seed and rules the rows are the same: power-ups draw from
/// their own random source, so the upgrades never move the obstacles.
class Spawner {
  Spawner({math.Random? random}) : _random = random ?? math.Random();

  /// The source of normal climbs.
  final math.Random _random;

  /// The layout's source: [_random], or a seeded one in a weekly climb.
  late math.Random _rng = _random;

  /// Power-up luck, apart from the layout in seeded climbs.
  late math.Random _luck = _random;

  SpawnRules rules = SpawnRules.normal;

  /// What is climbed: its pace, its hazards and its roof.
  ClimbCourse course = const EndlessCourse();
  double _nextHelmetHeight = double.infinity;

  /// No row reaches above this (the calm floors under a roof).
  double _rowsEnd = double.infinity;

  /// World height of the next row.
  double nextRowHeight = kFloorHeight * 5;

  int _rowsSinceCalm = 0;
  int _rowsSincePowerUp = 0;

  /// Lucky finds: a power-up may come once more than [powerUpRows] rows
  /// passed without one, with [powerUpChance] per row.
  int powerUpRows = kPowerUpRows.first;
  double powerUpChance = kPowerUpChances.first;

  /// False while the Rocket is locked: a rocket's turn brings a helmet
  /// (the same draw, so the layout around it doesn't change).
  bool rockets = true;

  /// Tutorial rows still to place, each built at the height it lands on.
  final _tutorialRows = <List<SpawnEvent> Function(double rowH)>[];

  bool get hasTutorialRows => _tutorialRows.isNotEmpty;

  /// Starts again at [fromHeight] (the climber's height). With [tutorial],
  /// the first rows are the five tutorial rows, [kTutorialRowFloors] apart.
  ///
  /// With a [seed] (the weekly climb) the rows come from that seed alone;
  /// [rules] are the week's twist. The first row is never below
  /// [firstRowAbove] (a start mid-building: above the screen). [course]
  /// sets the pace, the hazards and the roof.
  void reset({
    double fromHeight = 0,
    bool tutorial = false,
    int? seed,
    SpawnRules rules = SpawnRules.normal,
    double firstRowAbove = 0,
    ClimbCourse course = const EndlessCourse(),
  }) {
    if (seed != null) {
      _rng = math.Random(seed);
      _luck = math.Random(seed ^ 0x5DEECE66);
    } else {
      _rng = _luck = _random;
    }
    this.rules = rules;
    this.course = course;
    final roof = course.roofHeight;
    _rowsEnd = roof == null
        ? double.infinity
        : roof - kRoofCalmFloors * kFloorHeight;
    final every = rules.helmetEveryMeters;
    _nextHelmetHeight = every == null
        ? double.infinity
        : ((fromHeight / kUnitsPerMeter) ~/ every + 1) * every * kUnitsPerMeter;
    final floors = tutorial
        ? kTutorialFirstRowFloors
        : math.max(5, ((firstRowAbove - fromHeight) / kFloorHeight).ceil());
    nextRowHeight = fromHeight + kFloorHeight * floors;
    _lastSpacing = double.infinity;
    _rowIsGust = false;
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
        out.addAll(_tutorialRows.removeAt(0)(rowCentre(nextRowHeight)));
        nextRowHeight += kTutorialRowFloors * kFloorHeight;
        continue;
      }
      final meters = nextRowHeight / kUnitsPerMeter;
      final d = course.difficultyAt(meters);
      _belowIsGust = _rowIsGust;
      _rowIsGust = false;
      var row = _row(nextRowHeight, d);
      // Decided by the layout's row, before any power-up took its place,
      // so the power-up luck never moves the building.
      final gust = _rowIsGust;
      if (gust) {
        // Lifted until the floors below it are clear for its warning.
        final lift = (kGustClearFloors * kFloorHeight - _lastSpacing).clamp(
          0.0,
          double.infinity,
        );
        if (lift > 0) {
          row = [for (final e in row) e.lifted(lift)];
          nextRowHeight += lift;
        }
      }
      if (_reachesRoof(row)) {
        // The calm floors under the roof: nothing more on this building.
        nextRowHeight = double.infinity;
        break;
      }
      out.addAll(row);
      // After a long gap, its floors and the landing floor stay free.
      final landing = (_longGapFloors(row) + 1) * kFloorHeight;
      _lastSpacing = math.max(_spacing(d, afterGust: gust), landing);
      nextRowHeight += _lastSpacing;
    }
    return out;
  }

  /// Whether any of [row] (with a hazard's warning or a coin above it)
  /// reaches the calm floors under the roof.
  bool _reachesRoof(List<SpawnEvent> row) {
    if (_rowsEnd == double.infinity) return false;
    for (final e in row) {
      if (rowCentre(e.topHeight) + kFloorHeight / 2 > _rowsEnd) return true;
    }
    return false;
  }

  /// The longest long gap in [row], or 0 when it has none.
  static int _longGapFloors(List<SpawnEvent> row) {
    var floors = 0;
    for (final e in row) {
      if (e.kind == SpawnKind.gap && e.floors > 1) {
        floors = math.max(floors, e.floors);
      }
    }
    return floors;
  }

  /// The row being made is a gust's (set by [_zoneHazardRow]).
  bool _rowIsGust = false;

  /// The row below the one being made was a gust's: no flower pot then,
  /// whose fall could reach the climber during the gust's warning.
  bool _belowIsGust = false;

  /// The gap below the row being made.
  double _lastSpacing = double.infinity;

  double _spacing(double d, {required bool afterGust}) {
    // Whole floors, so blockers line up with the facade windows. Never less
    // than two floors: enough time to slide across two columns at top speed.
    final threeFloorChance = 0.55 * (1 - d);
    final floors = _rng.nextDouble() < threeFloorChance || afterGust ? 3 : 2;
    return floors * kFloorHeight;
  }

  List<SpawnEvent> _row(double h, double d) {
    _rowsSinceCalm++;
    _rowsSincePowerUp++;

    final rowH = rowCentre(h);

    // A twist's helmet every few hundred meters.
    if (h >= _nextHelmetHeight) {
      _nextHelmetHeight += rules.helmetEveryMeters! * kUnitsPerMeter;
      return _powerUpRow(SpawnKind.helmet, rowH);
    }

    // Breathing room every few rows: just coins.
    if (_rowsSinceCalm > 6 + _rng.nextInt(3)) {
      _rowsSinceCalm = 0;
      return _coinArc(rowH);
    }

    final row = _hazardRow(rowH, d);

    // Occasional power-up, in place of the row.
    if (_rowsSincePowerUp > powerUpRows && _luck.nextDouble() < powerUpChance) {
      _rowsSincePowerUp = 0;
      const kinds = [SpawnKind.helmet, SpawnKind.magnet, SpawnKind.rocket];
      final kind = kinds[_luck.nextInt(kinds.length)];
      return _powerUpRow(
        kind == SpawnKind.rocket && !rockets ? SpawnKind.helmet : kind,
        rowH,
      );
    }
    return row;
  }

  List<SpawnEvent> _powerUpRow(SpawnKind kind, double rowH) {
    final lane = _luck.nextInt(kLaneCount);
    final coinLane = (lane + 1 + _luck.nextInt(2)) % kLaneCount;
    return [SpawnEvent(kind, lane, rowH), ..._coinLine(coinLane, rowH, 4)];
  }

  /// The zone hazards unlocked at [meters], oldest first.
  List<ZoneHazard> zoneHazardsAt(double meters) =>
      course.zoneHazardsAt(meters, gustsFromStart: rules.gustsFromStart);

  List<SpawnEvent> _hazardRow(double rowH, double d) {
    // Each zone's own hazard, the newest twice as likely as each older one.
    final zoneHazards = zoneHazardsAt(rowH / kUnitsPerMeter);
    final zoneRoll = _rng.nextDouble();
    if (zoneHazards.isNotEmpty &&
        zoneRoll < 0.12 + 0.03 * (zoneHazards.length - 1)) {
      final pick = _rng.nextInt(zoneHazards.length + 1);
      final hazard = zoneHazards[math.min(pick, zoneHazards.length - 1)];
      return _zoneHazardRow(hazard, rowH);
    }

    final roll = _rng.nextDouble();
    // Specials get more common as it gets harder.
    final potChance = _belowIsGust ? 0.0 : (0.10 + 0.12 * d) * rules.potFactor;
    final pigeonChance = course.pigeonsAt(rowH / kUnitsPerMeter, d)
        ? (0.07 + 0.08 * d) * rules.pigeonFactor
        : 0.0;
    final gapRowChance = d < 0.05 ? 0.0 : 0.10 + 0.08 * d;
    // Never on the endless building: its layouts stay what they were.
    final longest = course.longestGapAt(rowH / kUnitsPerMeter);
    final longGapChance = longest > 1 ? 0.10 + 0.06 * d : 0.0;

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
      // Bare wall across every column: you must jump.
      final coinLane = _rng.nextInt(kLaneCount);
      return [
        for (var l = 0; l < kLaneCount; l++) SpawnEvent(SpawnKind.gap, l, rowH),
        ..._coinLine(coinLane, rowH + 70, 3),
      ];
    }
    if (roll < potChance + pigeonChance + gapRowChance + longGapChance) {
      return _longGapRow(rowH, d, longest);
    }

    return _blockerRow(rowH, d);
  }

  /// A long gap of 2 to [longest] floors on one or two columns; the other
  /// has its windows (and coins): there is always a way round.
  List<SpawnEvent> _longGapRow(double rowH, double d, int longest) {
    final floors = 2 + _rng.nextInt(longest - 1);
    final lanes = [0, 1, 2]..shuffle(_rng);
    final two = _rng.nextDouble() < 0.3 + 0.3 * d;
    final gaps = lanes.take(two ? 2 : 1).toList();
    final free = lanes.firstWhere((l) => !gaps.contains(l));
    return [
      for (final l in gaps) SpawnEvent(SpawnKind.gap, l, rowH, floors: floors),
      ..._coinLine(free, rowH - 60, 4),
    ];
  }

  List<SpawnEvent> _zoneHazardRow(ZoneHazard hazard, double rowH) {
    final lane = _rng.nextInt(kLaneCount);
    final kind = spawnKindOf(hazard);
    return switch (hazard) {
      ZoneHazard.cradle => [
        SpawnEvent(kind, lane, rowH, fromLeft: _rng.nextBool()),
      ],
      ZoneHazard.gust => () {
        _rowIsGust = true;
        return [SpawnEvent(kind, 1, rowH, fromLeft: _rng.nextBool())];
      }(),
      // Over columns 0 and 1 or 1 and 2; coins on the free one.
      ZoneHazard.neonSign => () {
        final left = _rng.nextInt(2);
        return [
          SpawnEvent(
            kind,
            left,
            rowH,
            phase: _rng.nextDouble() * (kNeonOnTime + kNeonOffTime),
          ),
          ..._coinLine(left == 0 ? 2 : 0, rowH - 60, 4),
        ];
      }(),
      ZoneHazard.powerLine => [
        SpawnEvent(kind, 1, rowH),
        ..._coinLine(lane, rowH + 70, 3),
      ],
      ZoneHazard.spaceJunk => [
        SpawnEvent(kind, lane, rowH),
        ..._coinLine(_otherLane(lane), rowH - kFloorHeight * 0.6, 3),
      ],
    };
  }

  List<SpawnEvent> _blockerRow(double rowH, double d) {
    // How many columns get a hard blocker: 1 or 2, never 3.
    final twoBlocked = _rng.nextDouble() < 0.25 + 0.5 * d;
    final lanes = [0, 1, 2]..shuffle(_rng);
    final blocked = lanes.take(twoBlocked ? 2 : 1).toList();
    final free = lanes.firstWhere((l) => !blocked.contains(l));

    const blockers = [SpawnKind.shutters, SpawnKind.acUnit, SpawnKind.balcony];
    final out = <SpawnEvent>[
      for (final l in blocked)
        SpawnEvent(blockers[_rng.nextInt(blockers.length)], l, rowH),
    ];

    // Sometimes one of the free columns has bare wall (jumpable).
    if (d > 0.15 && _rng.nextDouble() < 0.3 * d) {
      out.add(SpawnEvent(SpawnKind.gap, free, rowH));
    } else {
      out.addAll(_coinLine(free, rowH - 60, 4));
    }
    return out;
  }

  /// The window centre of the floor at [h]: where every row sits.
  static double rowCentre(double h) =>
      (h / kFloorHeight).floor() * kFloorHeight + kFloorHeight / 2;

  int _otherLane(int lane) => (lane + 1 + _rng.nextInt(2)) % kLaneCount;

  List<SpawnEvent> _coinLine(int lane, double fromH, int count) => [
    for (var i = 0; i < count; i++)
      SpawnEvent(SpawnKind.coin, lane, fromH + i * coinSpacing),
  ];

  /// Nine coins over three columns.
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
