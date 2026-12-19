import 'dart:ui';

import 'package:flame/components.dart';

import '../close_call.dart';
import '../config.dart';
import '../fall_cause.dart';
import '../parkour_rush_game.dart';
import '../zone_hazards.dart';
import 'player.dart';

export '../close_call.dart' show Dodge;

/// Anything that lives on the building facade and scrolls with the climb.
///
/// Entities store their *world* height [h] (up is positive). Each frame
/// their on-screen position is derived from the player's climb distance, so
/// the whole building moves together without per-entity scroll logic.
/// Rendering is done around the local origin, which is the entity centre.
abstract class Entity extends PositionComponent
    with HasGameReference<ParkourRushGame> {
  Entity({required this.lane, required this.h, int priority = 2})
    : x0 = laneX(lane.toDouble()),
      super(priority: priority);

  int lane;

  /// World height of the centre.
  double h;

  /// Horizontal centre in view coordinates.
  double x0;

  Size get hitSize;

  /// False once the entity can no longer interact (e.g. a coin in flight).
  bool get isActive => true;

  Color get debrisColor;

  /// Hazards, and what throws them: never hidden behind decoration.
  bool get hasHazardArt => false;

  double get screenY => game.screenY(h);

  Rect get hitRect => Rect.fromCenter(
    center: Offset(x0, screenY),
    width: hitSize.width,
    height: hitSize.height,
  );

  /// Whether [hitRect] overlaps the box from [left], [top] to [right],
  /// [bottom] (touching edges don't count, as in [Rect.overlaps]), without
  /// building a [Rect]: it runs for every entity on every frame.
  bool overlaps(double left, double top, double right, double bottom) {
    final size = hitSize;
    final halfW = size.width / 2;
    final halfH = size.height / 2;
    final y = screenY;
    return x0 + halfW > left &&
        right > x0 - halfW &&
        y + halfH > top &&
        bottom > y - halfH;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final y = screenY;
    position.setValues(x0, y);
    if (y > game.viewHeight + 260) removeFromParent();
  }
}

/// Something that ends the run (or eats a shield) when touched.
mixin Hazard on Entity {
  /// Whether the player, in their current pose, actually gets hit.
  bool hits(Player player);

  FallCause get cause;

  Dodge get dodge;

  /// Set by the game the first frame this hazard [reaches] the climber,
  /// so a dodge is judged once.
  bool reached = false;

  /// Whether it is in the way on column [l] (most hazards cover their own
  /// column only).
  bool coversLane(int l) => l == lane;

  /// Whether the hazard is now level with the climber: its lower edge is
  /// below the top of the standing climber's hit box.
  bool reaches(Player player) =>
      screenY + hitSize.height / 2 > player.hitBottom - kPlayerHeight;

  @override
  bool get hasHazardArt => true;
}

abstract class Pickup extends Entity {
  Pickup({required super.lane, required super.h}) : super(priority: 3);

  void collect(ParkourRushGame game);
}

/// A zone hazard: it tells the game when its telegraph starts (for the
/// hint pill) and when it is behind the climber.
mixin Telegraphed on Entity {
  ZoneHazard get zoneHazard;

  /// [ParkourRushGame.elapsed] when the telegraph started, or null before.
  double? telegraphAt;

  /// Below the climber now: the hint pill can go.
  bool get isPast => h < game.distance - kPlayerHeight;

  void startTelegraph() {
    if (telegraphAt != null) return;
    telegraphAt = game.elapsed;
    game.onTelegraph(this);
  }

  /// Seconds until the height [reach] gets to the climber's head at the
  /// current speed.
  double secondsUntil(double reach) =>
      (reach - game.distance - kPlayerHeight / 2) /
      (game.speed < 1 ? 1 : game.speed);
}
