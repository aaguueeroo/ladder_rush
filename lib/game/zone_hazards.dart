import 'config.dart';
import 'fall_cause.dart';

/// The hazard each zone after STREET brings (zone-hazards spec). Pure
/// data: the spawner places them, the game counts meetings for the hint
/// pill, and the UI names them.
///
/// The name is stored with the hint counts: never rename one.
enum ZoneHazard {
  cradle(1, FallCause.cradle),
  gust(2, FallCause.gust),
  neonSign(3, FallCause.neonSign),
  powerLine(4, FallCause.powerLine),
  spaceJunk(5, FallCause.spaceJunk);

  const ZoneHazard(this.zone, this.cause);

  /// The zone (an index in [kZones]) it appears from.
  final int zone;
  final FallCause cause;

  /// The height (meters) it appears from.
  int get startMeters => kZones[zone].startMeters;
}
