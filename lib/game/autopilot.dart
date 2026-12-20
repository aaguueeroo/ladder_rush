import 'package:flutter/foundation.dart';

import 'components/entity.dart';
import 'components/obstacles.dart';
import 'config.dart';
import 'parkour_rush_game.dart';

/// How the debug autopilot plays (`--dart-define=AUTOPILOT=…`, debug
/// builds only): so QA can watch deep climbs on a simulator.
enum AutopilotMode {
  off,

  /// Leaps away from blocked columns, ducks pigeons (unless Agility is
  /// left to dodge them), jumps the gaps it can clear and goes round the
  /// long gaps it can't.
  on,

  /// The same, but jumps every gap, so a long gap too far is a fall.
  jumpAll,
}

const String _autopilotDefine = String.fromEnvironment('AUTOPILOT');

/// The autopilot's mode; always off in release and profile builds.
const AutopilotMode kAutopilot = !kDebugMode
    ? AutopilotMode.off
    : _autopilotDefine == 'true'
    ? AutopilotMode.on
    : _autopilotDefine == 'jumpall'
    ? AutopilotMode.jumpAll
    : AutopilotMode.off;

/// Plays the climb through the game's own moves (as a player's swipes),
/// and survives the hits it [forgives]. Debug-only: the game never calls
/// it with [kAutopilot] off.
class Autopilot {
  Autopilot(this.mode);

  final AutopilotMode mode;

  /// Seconds before a hazard reaches the climber that each move is made.
  static const _leapAhead = 0.35;
  static const _jumpAhead = 0.12;

  /// Whether a hit on [h] is forgiven (smashed, as by the rocket): moving
  /// hazards fool its simple reading, and QA watches the skills, so only
  /// the hits the skills decide count: pigeons and long gaps too far.
  bool forgives(Hazard h) => !(h is Pigeon || (h is Gap && h.tooFar));

  void drive(ParkourRushGame game) {
    final player = game.player;
    final speed = game.speed;
    if (speed <= 0) return;
    final entities = game.world.children.query<Entity>();
    final top = player.hitBottom - kPlayerHeight;

    /// Seconds until [h] reaches the climber.
    double timeTo(Hazard h) =>
        (top - (h.screenY + h.hitSize.height / 2)) / speed;

    /// Whether [h] has to be gone round, not jumped or ducked.
    bool goRound(Hazard h) =>
        h.dodge == Dodge.lane ||
        (h is Gap &&
            mode != AutopilotMode.jumpAll &&
            !game.skills.clears(h.floors));

    /// Seconds until column [lane] is blocked by something to go round
    /// (0 while it is; infinity when nothing comes).
    double clearFor(int lane) {
      var soonest = double.infinity;
      for (final e in entities) {
        if (e is! Hazard || e.isRemoving) continue;
        final Hazard h = e;
        if (!goRound(h) || !h.coversLane(lane)) continue;
        final enter = timeTo(h);
        final exit = enter + (h.hitSize.height + kPlayerHeight) / speed;
        if (exit <= 0) continue;
        if (enter < soonest) soonest = enter < 0 ? 0 : enter;
      }
      return soonest;
    }

    final settled = player.laneVisual == player.lane;
    for (final e in entities) {
      if (e is! Hazard || e.isRemoving || e.reached) continue;
      final Hazard h = e;
      final t = timeTo(h);
      if (t < 0) continue;
      if (h is Pigeon) {
        if (h.showsDuckSign &&
            !player.isDucking &&
            game.skills.dodgeChance == 0) {
          game.duck();
        }
        continue;
      }
      if (!h.coversLane(player.lane)) continue;
      if (goRound(h)) {
        if (t > _leapAhead || !settled) continue;
        // To the neighbour clear the longest, if it is clearer than here.
        var best = clearFor(player.lane);
        var move = 0;
        for (final dir in [-1, 1]) {
          final l = player.lane + dir;
          if (l < 0 || l >= kLaneCount) continue;
          final clear = clearFor(l);
          if (clear > best) {
            best = clear;
            move = dir;
          }
        }
        if (move < 0) game.moveLeft();
        if (move > 0) game.moveRight();
        if (move != 0) return;
      } else if (h.dodge == Dodge.jump &&
          t <= _jumpAhead &&
          !player.isAirborne) {
        game.jump();
      }
    }
  }
}
