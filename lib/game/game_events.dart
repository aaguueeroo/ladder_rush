import 'dart:ui' show Offset;

import 'achievements.dart';
import 'missions.dart';
import 'weekly.dart';
import 'zone_hazards.dart';

/// Moments of a run the UI shows as banners, toasts or announcements.
/// The game emits them on [ParkourRushGame.events]; the in-world pops,
/// sounds and haptics are already handled by the game.
sealed class GameEvent {
  const GameEvent();

  /// The coins this moment added to the climb's (0 for most).
  int get coinsEarned => switch (this) {
    ZoneReached(:final coins) ||
    MilestoneReached(:final coins) ||
    RoofReached(:final coins) ||
    CloseCallMade(:final coins) ||
    BigJumpMade(:final coins) ||
    TutorialFinished(:final coins) => coins,
    TrophyUnlocked(:final trophy) => trophy.coins,
    WeeklyGoalReached(:final goal) => goal.coins,
    NewBestReached() ||
    RocketFired() ||
    MissionCompleted() ||
    HazardHintShown() ||
    GripLow() ||
    SpareHelmetOn() ||
    Glided() ||
    WeeklyStarted() => 0,
  };
}

/// Crossed into a new altitude zone (an index in `kZones`).
class ZoneReached extends GameEvent {
  const ZoneReached(this.zone, this.meters, this.coins);

  final int zone;
  final int meters;
  final int coins;
}

/// A building milestone passed: [milestone] is an index in
/// `kBuildingMilestones` (25%, 50%, 75%), [toGo] the meters to the roof.
class MilestoneReached extends GameEvent {
  const MilestoneReached(this.milestone, this.toGo, this.coins);

  final int milestone;
  final int toGo;
  final int coins;
}

/// Landed on the roof: the building is cleared, [coins] its roof bonus.
class RoofReached extends GameEvent {
  const RoofReached(this.coins);

  final int coins;
}

/// The Spare helmet went on at the climb's start; [firstTime]: the first
/// climb since it was unlocked (its one-time toast).
class SpareHelmetOn extends GameEvent {
  const SpareHelmetOn({required this.firstTime});

  final bool firstTime;
}

/// The Glider turned a hit into a glide; [left] glides remain.
class Glided extends GameEvent {
  const Glided(this.left);

  final int left;
}

/// Passed the best height in this climb.
class NewBestReached extends GameEvent {
  const NewBestReached();
}

class RocketFired extends GameEvent {
  const RocketFired();
}

/// A late dodge: [coins] for a combo of [combo].
class CloseCallMade extends GameEvent {
  const CloseCallMade(this.combo, this.coins, this.at);

  final int combo;
  final int coins;

  /// Where the pop's "+{coins}" appeared, in the game's screen coordinates.
  final Offset at;
}

/// Landed after clearing a long gap: BIG JUMP! and its [coins] (with a
/// close call's when the take-off was late).
class BigJumpMade extends GameEvent {
  const BigJumpMade(this.coins, this.at);

  final int coins;

  /// Where the pop's "+{coins}" appeared, in the game's screen coordinates.
  final Offset at;
}

/// The grip dropped below `kGripLowShare` (once per climb, again after a
/// Second Wind): the screen reader says "Grip low".
class GripLow extends GameEvent {
  const GripLow();
}

/// A mission finished mid-climb ("Mission complete!").
class MissionCompleted extends GameEvent {
  const MissionCompleted(this.mission, {this.building = ''});

  final Mission mission;

  /// The building climbed, for "Reach 75% of the {building}".
  final String building;
}

/// The tutorial was finished (not skipped): "You're ready!" and coins.
class TutorialFinished extends GameEvent {
  const TutorialFinished(this.coins);

  final int coins;
}

/// A zone hazard's first meetings: its hint pill, held until [isPast].
class HazardHintShown extends GameEvent {
  const HazardHintShown(this.hazard, this.isPast);

  final ZoneHazard hazard;

  /// True once the hazard is behind the climber.
  final bool Function() isPast;
}

/// A trophy unlocked mid-climb; its coins are in the climb's.
class TrophyUnlocked extends GameEvent {
  const TrophyUnlocked(this.trophy);

  final Trophy trophy;
}

/// A weekly climb began: its twist's banner.
class WeeklyStarted extends GameEvent {
  const WeeklyStarted(this.twist);

  final WeeklyTwist twist;
}

/// A weekly goal reached for the first time this week; its coins are in
/// the climb's.
class WeeklyGoalReached extends GameEvent {
  const WeeklyGoalReached(this.goal, this.week);

  final WeeklyGoal goal;
  final WeekId week;
}
