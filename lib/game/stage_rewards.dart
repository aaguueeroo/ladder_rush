import 'config.dart';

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
