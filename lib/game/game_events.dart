import 'missions.dart';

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
