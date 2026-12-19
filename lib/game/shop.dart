import 'dart:ui';

import 'config.dart';
import 'palette.dart';

/// The levelled gear tracks (shop spec). The name is stored in the save:
/// never rename one ([rocketFuel] is shown as Rocket recharge).
enum UpgradeTrack {
  magnet,
  rocketTime,
  rocketFuel,
  lucky,

  /// The Glider's second glide: one level, once the Glider is unlocked.
  glider;

  /// The gear it needs, or null from the start.
  Gear? get needs => switch (this) {
    rocketTime || rocketFuel => Gear.rocket,
    glider => Gear.glider,
    _ => null,
  };

  /// The levels that can be bought.
  int get maxLevel => this == glider ? 1 : kMaxUpgradeLevel;

  /// The price of the level after [level], or null at the top.
  int? costAt(int level) => level >= maxLevel
      ? null
      : this == glider
      ? kGliderLevel2Cost
      : kUpgradeCosts[level];
}

/// The gear a stage clear unlocks, kept for ever: the Rocket after Stage
/// 1, the Spare helmet after Stage 2, the Glider after Stage 3.
enum Gear {
  rocket(1),
  spareHelmet(2),
  glider(3);

  const Gear(this.stage);

  /// Clearing this stage unlocks it.
  final int stage;

  /// The gear clearing [stage] unlocks, or null (a stage badge instead).
  static Gear? forStage(int stage) {
    for (final g in values) {
      if (g.stage == stage) return g;
    }
    return null;
  }
}

/// What clearing a stage gives, paid once (buildings-and-stages spec):
/// gear and coins for Stages 1 to 3, then coins and a stage badge.
class StageReward {
  const StageReward(this.stage);

  /// The stage cleared.
  final int stage;

  /// The gear it unlocks, or null for a stage badge.
  Gear? get gear => Gear.forStage(stage);

  int get coins => stage <= kStageRewardCoins.length
      ? kStageRewardCoins[stage - 1]
      : kStageBadgeCoinsPerStage * stage;
}

/// What the gear gives one run. Read once at the start of a run.
class RunTuning {
  const RunTuning({
    required this.magnetTime,
    required this.boostTime,
    required this.coinsForBoost,
    required this.powerUpRows,
    required this.powerUpChance,
    this.rocket = true,
    this.spareHelmet = false,
    this.glides = 0,
  });

  /// The tuning of [levels] with the gear [gear] unlocked. With [weekly]
  /// the rocket works whether it is unlocked or not (the same for
  /// everyone).
  factory RunTuning.forLevels(
    Map<UpgradeTrack, int> levels, {
    Set<Gear> gear = const {},
    bool weekly = false,
  }) {
    int level(UpgradeTrack t) => (levels[t] ?? 0).clamp(0, t.maxLevel);
    final lucky = level(UpgradeTrack.lucky);
    return RunTuning(
      magnetTime: kMagnetTimes[level(UpgradeTrack.magnet)],
      boostTime: kBoostTimes[level(UpgradeTrack.rocketTime)],
      coinsForBoost: kCoinsForBoost[level(UpgradeTrack.rocketFuel)],
      powerUpRows: kPowerUpRows[lucky],
      powerUpChance: kPowerUpChances[lucky],
      rocket: weekly || gear.contains(Gear.rocket),
      spareHelmet: gear.contains(Gear.spareHelmet),
      glides: gear.contains(Gear.glider) ? 1 + level(UpgradeTrack.glider) : 0,
    );
  }

  /// No gear bought, the rocket working (tests of the climb itself).
  static final base = RunTuning.forLevels(const {}, weekly: true);

  /// The same, with the rocket charging at [coins] if that's fewer.
  RunTuning withCoinsForBoost(int? coins) =>
      coins == null || coins >= coinsForBoost
      ? this
      : RunTuning(
          magnetTime: magnetTime,
          boostTime: boostTime,
          coinsForBoost: coins,
          powerUpRows: powerUpRows,
          powerUpChance: powerUpChance,
          rocket: rocket,
          spareHelmet: spareHelmet,
          glides: glides,
        );

  final double magnetTime;
  final double boostTime;
  final int coinsForBoost;
  final int powerUpRows;
  final double powerUpChance;

  /// Coins and close calls charge the rocket; false while it is locked
  /// (never in a Weekly Climb).
  final bool rocket;

  /// Every climb starts wearing a helmet.
  final bool spareHelmet;

  /// Hits the Glider turns into a glide this climb.
  final int glides;
}

/// The colours of one climber. The game's climber painter draws any of
/// them; the PNG art can later replace them without touching game logic.
class ClimberLook {
  const ClimberLook({
    required this.shirt,
    required this.overalls,
    required this.overallsDark,
    this.skin = Palette.skin,
    this.boots = Palette.boots,
    this.hair = Palette.hair,
    this.stripe,
    this.headgear,
    this.visor,
  });

  final Color shirt;
  final Color overalls;
  final Color overallsDark;
  final Color skin;
  final Color boots;
  final Color hair;

  /// Reflective stripes across the shirt.
  final Color? stripe;

  /// A cap, hood or helmet over the hair.
  final Color? headgear;

  /// A visor band on the headgear.
  final Color? visor;
}

class Climber {
  const Climber({
    required this.id,
    required this.name,
    required this.flavour,
    required this.price,
    required this.look,
    this.freeAtZone,
    this.supporterOnly = false,
  });

  /// Stable id stored in the progress; never change it.
  final String id;
  final String name;
  final String flavour;

  /// 0 for the default climber.
  final int price;
  final ClimberLook look;

  /// Owned for free once this zone (an index in [kZones]) is reached.
  final int? freeAtZone;

  /// Only in the Supporter Pack: coins can't buy it.
  final bool supporterOnly;
}

const kDefaultClimberId = 'builder';

/// The Supporter Pack's climber.
const kGoldClimberId = 'gold';

const List<Climber> kClimbers = [
  Climber(
    id: kDefaultClimberId,
    name: 'Builder',
    flavour: 'Built half this city. Now climbing it.',
    price: 0,
    look: ClimberLook(
      shirt: Palette.shirt,
      overalls: Palette.overalls,
      overallsDark: Palette.overallsDark,
    ),
  ),
  Climber(
    id: 'washer',
    name: 'Window Washer',
    flavour: 'Knows every window on the block.',
    price: 1000,
    look: ClimberLook(
      shirt: Palette.washerShirt,
      overalls: Palette.washerOveralls,
      overallsDark: Palette.washerOverallsDark,
      headgear: Palette.washerCap,
    ),
  ),
  Climber(
    id: 'firefighter',
    name: 'Firefighter',
    flavour: 'Runs toward trouble, then climbs past it.',
    price: 2500,
    look: ClimberLook(
      shirt: Palette.fireJacket,
      overalls: Palette.firePants,
      overallsDark: Palette.firePantsDark,
      stripe: Palette.warning,
      headgear: Palette.fireHelmet,
    ),
  ),
  Climber(
    id: 'nightOwl',
    name: 'Night Owl',
    flavour: 'Does the best climbing after dark.',
    price: 5000,
    look: ClimberLook(
      shirt: Palette.owlHoodie,
      overalls: Palette.owlPants,
      overallsDark: Palette.owlPantsDark,
      headgear: Palette.owlHoodie,
    ),
  ),
  Climber(
    id: 'astronaut',
    name: 'Astronaut',
    flavour: 'Thinks the sky is only the warm-up.',
    price: 10000,
    freeAtZone: kTopZone,
    look: ClimberLook(
      shirt: Palette.astroSuit,
      overalls: Palette.astroSuitShade,
      overallsDark: Palette.astroSuitDark,
      boots: Palette.astroBoots,
      headgear: Palette.astroSuit,
      visor: Palette.uiGold,
    ),
  ),
  Climber(
    id: kGoldClimberId,
    name: 'Gold Climber',
    flavour: 'Shines brighter the higher it goes.',
    price: 0,
    supporterOnly: true,
    look: ClimberLook(
      shirt: Palette.goldSuit,
      overalls: Palette.goldSuitDark,
      overallsDark: Palette.goldSuitShade,
      headgear: Palette.helmetWhite,
    ),
  ),
];

/// The climber with [id], or the default one for an unknown id.
Climber climberById(String id) =>
    kClimbers.firstWhere((c) => c.id == id, orElse: () => kClimbers.first);
