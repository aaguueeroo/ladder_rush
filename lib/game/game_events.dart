import 'achievements.dart';
import 'missions.dart';
import 'weekly.dart';
import 'zone_hazards.dart';

/// Moments of a run the UI shows as banners, toasts or announcements.
/// The game emits them on [LadderRushGame.events]; the in-world pops,
/// sounds and haptics are already handled by the game.
sealed class GameEvent {
  const GameEvent();
}

/// Crossed into a new altitude zone (an index in `kZones`).
class ZoneReached extends GameEvent {
  const ZoneReached(this.zone, this.meters, this.coins);

  final int zone;
  final int meters;
  final int coins;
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
  const CloseCallMade(this.combo, this.coins);

  final int combo;
  final int coins;
}

/// A mission finished mid-climb ("Mission complete!").
class MissionCompleted extends GameEvent {
  const MissionCompleted(this.mission);

  final Mission mission;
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
