import 'dart:math' as math;

import 'config.dart';
import 'missions.dart';
import 'progress.dart';
import 'shop.dart';

/// The four groups of the TROPHIES screen, in its order.
enum TrophyGroup { height, zones, skill, dedication }

/// What the trophies are judged on: lifetime numbers from the progress,
/// the best height from the scores, and the climb under way, if any.
class TrophyFacts {
  const TrophyFacts({
    this.best = 0,
    this.bestZone = -1,
    this.closeCalls = 0,
    this.maxCombo = 0,
    this.metersWithoutHelmet = 0,
    this.metersWithoutPowerUp = 0,
    this.pigeonsDucked = 0,
    this.gapsJumped = 0,
    this.climbs = 0,
    this.streak = 0,
    this.rank = 1,
    this.coinClimbers = 1,
    this.coinsEarned = 0,
    this.maxUpgrade = 0,
  });

  /// The facts of [p] with the best height [best] and, mid-climb, [run].
  /// Its pigeons and gaps not banked yet ([unbanked], all of them by
  /// default) are added to the lifetime ones.
  factory TrophyFacts.of(
    Progress p, {
    int best = 0,
    RunStats? run,
    ({int pigeons, int gaps})? unbanked,
  }) {
    final s = p.stats;
    final meters = run?.meters ?? 0;
    final fresh =
        unbanked ??
        (pigeons: run?.pigeonsDucked ?? 0, gaps: run?.gapsJumped ?? 0);
    return TrophyFacts(
      best: math.max(best, meters),
      bestZone: math.max(s.bestZone, run?.zoneIndex ?? -1),
      closeCalls: run?.closeCalls ?? 0,
      maxCombo: run?.maxCombo ?? 0,
      metersWithoutHelmet: run != null && run.helmetsPicked == 0 ? meters : 0,
      metersWithoutPowerUp: run != null && run.powerUpsPicked == 0 ? meters : 0,
      pigeonsDucked: s.pigeonsDucked + fresh.pigeons,
      gapsJumped: s.gapsJumped + fresh.gaps,
      climbs: s.climbs,
      streak: p.daily.day,
      rank: p.rank,
      coinClimbers: kClimbers
          .where((c) => !c.supporterOnly && p.owns(c.id))
          .length,
      coinsEarned: s.coinsEarned,
      maxUpgrade: UpgradeTrack.values.map(p.upgradeLevel).fold(0, math.max),
    );
  }

  final int best;
  final int bestZone;
  final int closeCalls;
  final int maxCombo;
  final int metersWithoutHelmet;
  final int metersWithoutPowerUp;
  final int pigeonsDucked;
  final int gapsJumped;
  final int climbs;
  final int streak;
  final int rank;
  final int coinClimbers;
  final int coinsEarned;
  final int maxUpgrade;
}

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
  maxUpgrade;

  /// Reset every climb: no progress bar (a "best ever" bar would look
  /// like kept progress).
  bool get oneClimb =>
      this == closeCalls ||
      this == combo ||
      this == withoutHelmet ||
      this == withoutPowerUp;

  /// Only known from a climb's own numbers: a past one can't be judged.
  int valueIn(TrophyFacts f) => switch (this) {
    best => f.best,
    zone => f.bestZone,
    closeCalls => f.closeCalls,
    combo => f.maxCombo,
    withoutHelmet => f.metersWithoutHelmet,
    withoutPowerUp => f.metersWithoutPowerUp,
    pigeons => f.pigeonsDucked,
    gaps => f.gapsJumped,
    climbs => f.climbs,
    streak => f.streak,
    rank => f.rank,
    coinClimbers => f.coinClimbers,
    coinsEarned => f.coinsEarned,
    maxUpgrade => f.maxUpgrade,
  };
}

/// The 24 trophies (achievements spec), in the order of the list. The name
/// is stored with the unlock dates: never rename one.
enum Trophy {
  firstSteps(TrophyGroup.height, 50, TrophyMeasure.best, 100),
  gettingSomewhere(TrophyGroup.height, 100, TrophyMeasure.best, 250),
  highFiveHundred(TrophyGroup.height, 200, TrophyMeasure.best, 500),
  kilometreClub(TrophyGroup.height, 400, TrophyMeasure.best, 1000),
  cloudHopper(TrophyGroup.height, 800, TrophyMeasure.best, 2000),
  skysNoLimit(TrophyGroup.height, 1500, TrophyMeasure.best, 3000),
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
  ladderRegular(TrophyGroup.dedication, 300, TrophyMeasure.climbs, 100),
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
  /// Zones count 0 or 1.
  ({int value, int goal})? progressIn(TrophyFacts f) {
    if (measure.oneClimb) return null;
    if (measure == TrophyMeasure.zone) {
      return (value: isMet(f) ? 1 : 0, goal: 1);
    }
    return (value: math.min(measure.valueIn(f), goal), goal: goal);
  }

  /// Its share done, 0 to 1 (one-climb goals: 0).
  double shareIn(TrophyFacts f) {
    final p = progressIn(f);
    return p == null ? 0 : p.value / p.goal;
  }
}

/// The trophies [facts] meet that [p] hasn't unlocked yet, in list order.
List<Trophy> trophiesMet(Progress p, TrophyFacts facts) => [
  for (final t in Trophy.values)
    if (!p.trophies.containsKey(t) && t.isMet(facts)) t,
];
