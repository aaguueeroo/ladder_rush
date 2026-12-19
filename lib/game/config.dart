import 'dart:math' as math;

/// All world measurements are in "design units": the screen is always
/// [kDesignWidth] units wide and as tall as the device aspect ratio allows.
const double kDesignWidth = 400;

/// Height of one building floor, in design units.
const double kFloorHeight = 150;

/// Design units per displayed meter.
const double kUnitsPerMeter = 40;

/// Number of ladders.
const int kLaneCount = 3;

/// Horizontal centre of each ladder.
double laneX(double lane) => kDesignWidth * (0.5 + (lane - 1) * 0.28);

/// Width of one ladder (rail to rail).
const double kLadderWidth = 64;

/// Player sits at this fraction of the visible height.
const double kPlayerScreenFraction = 0.74;

/// Player hit box (design units).
const double kPlayerWidth = 34;
const double kPlayerHeight = 56;

/// Time to slide one lane over (seconds).
const double kLaneSwitchTime = 0.11;

/// Jump (leap up the ladder) duration and speed bonus.
const double kJumpTime = 0.75;
const double kJumpSpeedFactor = 1.3;

/// Duck (hug the ladder) duration.
const double kDuckTime = 0.65;

/// Rocket boost.
const double kBoostTime = 3.2;
const double kBoostSpeedFactor = 2.2;

/// Coins collected during a run (in total, not in a row) that fire a boost.
const int kCoinsForBoost = 25;

/// Grace after a boost ends, so landing inside an obstacle is not a death.
const double kBoostGraceTime = 0.5;

/// Grace after the helmet absorbs a hit.
const double kShieldGraceTime = 1.2;

/// Magnet.
const double kMagnetTime = 8;
const double kMagnetRadius = 170;

/// How fast the magnet closes the gap between a coin and the climber: the
/// gap shrinks by a factor e^(-rate * seconds), the same at 60 and 120 Hz.
/// 9.75 matches the original pull of 15% of the gap per 60 Hz frame.
const double kMagnetPullRate = 9.75;

/// How often the HUD counters and timers are refreshed while playing.
const double kHudUpdatesPerSecond = 30;

/// Frame rate of the idle animation behind the menu.
const double kIdleFps = 30;

/// Difficulty ramps from 0 to 1 over this many meters.
const double kDifficultyMeters = 1500;

double difficultyFor(double meters) =>
    (meters / kDifficultyMeters).clamp(0.0, 1.0);

/// Base climbing speed, units per second.
double climbSpeedFor(double meters) {
  final d = difficultyFor(meters);
  // Ease-out so it ramps quickly at first, then levels off.
  final eased = 1 - (1 - d) * (1 - d);
  final base = 260 + 380 * eased;
  // Keep a slow creep after max difficulty so it never feels flat.
  final extra = math.max(0.0, meters - kDifficultyMeters) * 0.02;
  return math.min(base + extra, 760.0);
}
