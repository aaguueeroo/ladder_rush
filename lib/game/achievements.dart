import 'dart:math' as math;

import 'buildings.dart';
import 'config.dart';
import 'missions.dart';
import 'progress.dart';
import 'shop.dart';

/// The five groups of the TROPHIES screen, in its order.
enum TrophyGroup { height, buildings, zones, skill, dedication }

/// What the trophies are judged on outside a climb: lifetime numbers from
/// the progress and the best height from the scores. A climb adds its own
/// on top ([ClimbTrophies]).
class TrophyFacts {
  const TrophyFacts({
    this.best = 0,
    this.bestZone = -1,
    this.pigeonsDucked = 0,
    this.gapsJumped = 0,
    this.climbs = 0,
    this.streak = 0,
    this.rank = 1,
    this.coinClimbers = 1,
    this.coinsEarned = 0,
    this.maxUpgrade = 0,
    this.stage = 1,
    this.buildingsCleared = 0,
  });

  /// The facts of [p] with the best height [best].
  factory TrophyFacts.of(Progress p, {int best = 0}) {
    final s = p.stats;
    return TrophyFacts(
      best: best,
      bestZone: s.bestZone,
      pigeonsDucked: s.pigeonsDucked,
      gapsJumped: s.gapsJumped,
      climbs: s.climbs,
      streak: p.daily.day,
      rank: p.rank,
      coinClimbers: kClimbers
          .where((c) => !c.supporterOnly && p.owns(c.id))
          .length,
      coinsEarned: s.coinsEarned,
      maxUpgrade: p.maxGearLevel,
      stage: p.stage,
      buildingsCleared: p.buildingsCleared,
    );
  }

  final int best;
  final int bestZone;
  final int pigeonsDucked;
  final int gapsJumped;
  final int climbs;
  final int streak;
  final int rank;
  final int coinClimbers;
  final int coinsEarned;

  /// The highest gear level, as a share of [kMaxUpgradeLevel].
  final int maxUpgrade;

  /// The stage climbed and its buildings cleared.
  final int stage;
  final int buildingsCleared;

  /// The highest building number (1 to 5) cleared in any stage.
  int get highestBuilding => stage > 1 ? kStage1.length : buildingsCleared;
}

/// The number of trophies ([Trophy.values]), and how many there were
/// before the Buildings group.
const int kTrophyCount = 32;
const int kTrophiesBeforeStages = 24;

/// How a trophy's goal is counted.
enum TrophyMeasure {
  best,
  zone,
  closeCalls,
  combo,
  withoutHelmet,
  withoutPowerUp,
  pigeons,
  gaps,
  climbs,
  streak,
  rank,
  coinClimbers,
  coinsEarned,
  maxUpgrade,

  /// A building (its number, 1 to 5) cleared in any stage.
  building,

  /// A stage cleared.
  stage;

  /// Reset every climb: no progress bar (a "best ever" bar would look
  /// like kept progress).
  bool get oneClimb =>
      this == closeCalls ||
      this == combo ||
      this == withoutHelmet ||
      this == withoutPowerUp;

  /// A climb can move it: checked as the climb goes.
  bool get countsInClimb => switch (this) {
    best || zone || pigeons || gaps || building || stage => true,
    _ => oneClimb,
  };

  /// Its value outside a climb. One-climb goals: 0 (a past climb can't be
  /// judged).
  int valueIn(TrophyFacts f) => switch (this) {
    closeCalls || combo || withoutHelmet || withoutPowerUp => 0,
    best => f.best,
    zone => f.bestZone,
    pigeons => f.pigeonsDucked,
    gaps => f.gapsJumped,
    climbs => f.climbs,
    streak => f.streak,
    rank => f.rank,
    coinClimbers => f.coinClimbers,
    coinsEarned => f.coinsEarned,
    maxUpgrade => f.maxUpgrade,
    building => f.highestBuilding,
    stage => f.stage - 1,
  };

  /// Its value mid-climb: [base], the facts when the climb started, plus
  /// the climb's own numbers [run] (banked mid-climb or not).
  int valueDuring(TrophyFacts base, RunStats run) => switch (this) {
    best => math.max(base.best, run.meters),
    zone => math.max(base.bestZone, run.zoneIndex),
    closeCalls => run.closeCalls,
    combo => run.maxCombo,
    withoutHelmet => run.helmetsPicked == 0 ? run.meters : 0,
    withoutPowerUp => run.powerUpsPicked == 0 ? run.meters : 0,
    pigeons => base.pigeonsDucked + run.pigeonsDucked,
    gaps => base.gapsJumped + run.gapsJumped,
    building => math.max(base.highestBuilding, run.clearedBuilding),
    stage => math.max(base.stage - 1, run.clearedStage),
    _ => valueIn(base),
  };
}

/// The 32 trophies (achievements spec), in the order of the list. The name
/// is stored with the unlock dates: never rename one.
enum Trophy {
  firstSteps(TrophyGroup.height, 50, TrophyMeasure.best, 100),
  gettingSomewhere(TrophyGroup.height, 100, TrophyMeasure.best, 250),
  highFiveHundred(TrophyGroup.height, 200, TrophyMeasure.best, 500),
  kilometreClub(TrophyGroup.height, 400, TrophyMeasure.best, 1000),
  cloudHopper(TrophyGroup.height, 800, TrophyMeasure.best, 2000),
  skysNoLimit(TrophyGroup.height, 1500, TrophyMeasure.best, 3000),
  housewarming(TrophyGroup.buildings, 50, TrophyMeasure.building, 1),
  blockParty(TrophyGroup.buildings, 100, TrophyMeasure.building, 2),
  promotedToTheRoof(TrophyGroup.buildings, 200, TrophyMeasure.building, 3),
  penthouseSuite(TrophyGroup.buildings, 400, TrophyMeasure.building, 4),
  topOfTheCity(TrophyGroup.buildings, 800, TrophyMeasure.building, 5),
  summerInTheCity(TrophyGroup.buildings, 1000, TrophyMeasure.stage, 1),
  sweaterWeather(TrophyGroup.buildings, 2000, TrophyMeasure.stage, 2),
  snowProblem(TrophyGroup.buildings, 3000, TrophyMeasure.stage, 3),
  citySlicker(TrophyGroup.zones, 50, TrophyMeasure.zone, 1),
  skylineSpotter(TrophyGroup.zones, 100, TrophyMeasure.zone, 2),
  goldenHour(TrophyGroup.zones, 200, TrophyMeasure.zone, 3),
  afterDark(TrophyGroup.zones, 400, TrophyMeasure.zone, 4),
  spaceCadet(TrophyGroup.zones, 800, TrophyMeasure.zone, kTopZone),
  livingDangerously(TrophyGroup.skill, 200, TrophyMeasure.closeCalls, 10),
  onFire(TrophyGroup.skill, 300, TrophyMeasure.combo, kMaxCombo),
  helmetWhatHelmet(TrophyGroup.skill, 300, TrophyMeasure.withoutHelmet, 500),
  bareHands(TrophyGroup.skill, 500, TrophyMeasure.withoutPowerUp, 1000),
  pigeonWhisperer(TrophyGroup.skill, 200, TrophyMeasure.pigeons, 100),
  mindTheGap(TrophyGroup.skill, 200, TrophyMeasure.gaps, 250),
  warmingUp(TrophyGroup.dedication, 50, TrophyMeasure.climbs, 10),
  wallRegular(TrophyGroup.dedication, 300, TrophyMeasure.climbs, 100),
  everySingleDay(TrophyGroup.dedication, 300, TrophyMeasure.streak, 7),
  seasonedClimber(TrophyGroup.dedication, 500, TrophyMeasure.rank, 10),
  fullCrew(TrophyGroup.dedication, 1000, TrophyMeasure.coinClimbers, 5),
  coinCollector(TrophyGroup.dedication, 500, TrophyMeasure.coinsEarned, 10000),
  maxedOut(
    TrophyGroup.dedication,
    300,
    TrophyMeasure.maxUpgrade,
    kMaxUpgradeLevel,
  );

  const Trophy(this.group, this.coins, this.measure, this.goal);

  final TrophyGroup group;

  /// Paid once, when unlocked.
  final int coins;
  final TrophyMeasure measure;

  /// The value of [measure] that unlocks it. Zones: the zone's index.
  final int goal;

  bool isMet(TrophyFacts f) => measure.valueIn(f) >= goal;

  /// How far along it is, for the progress bar: null for one-climb goals.
  /// Zones and buildings count 0 or 1; a stage, the buildings cleared in
  /// it (all of them once past it).
  ({int value, int goal})? progressIn(TrophyFacts f) {
    if (measure.oneClimb) return null;
    if (measure == TrophyMeasure.zone || measure == TrophyMeasure.building) {
      return (value: isMet(f) ? 1 : 0, goal: 1);
    }
    if (measure == TrophyMeasure.stage) {
      final n = kStage1.length;
      final cleared = isMet(f) ? n : (f.stage == goal ? f.buildingsCleared : 0);
      return (value: cleared, goal: n);
    }
    return (value: math.min(measure.valueIn(f), goal), goal: goal);
  }

  /// Its share done, 0 to 1 (one-climb goals: 0).
  double shareIn(TrophyFacts f) {
    final p = progressIn(f);
    return p == null ? 0 : p.value / p.goal;
  }
}

/// The trophies a climb can still earn. The lifetime facts are taken once,
/// when it starts, so the check after every meter builds nothing; the
/// lifetime-only goals are judged by the progress store when it changes.
class ClimbTrophies {
  ClimbTrophies(Progress p, {required int best})
    : _base = TrophyFacts.of(p, best: best),
      _open = [
        for (final t in Trophy.values)
          if (t.measure.countsInClimb && !p.trophies.containsKey(t)) t,
      ];

  final TrophyFacts _base;
  final List<Trophy> _open;

  /// The first trophy, in list order, that [run] now meets, taken off the
  /// list; null when there is none.
  Trophy? takeMet(RunStats run) {
    for (var i = 0; i < _open.length; i++) {
      final t = _open[i];
      if (t.measure.valueDuring(_base, run) >= t.goal) return _open.removeAt(i);
    }
    return null;
  }
}

/// The trophies [facts] meet that [p] hasn't unlocked yet, in list order.
List<Trophy> trophiesMet(Progress p, TrophyFacts facts) => [
  for (final t in Trophy.values)
    if (!p.trophies.containsKey(t) && t.isMet(facts)) t,
];
