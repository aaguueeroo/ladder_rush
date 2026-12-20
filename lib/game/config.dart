import 'dart:math' as math;

/// All world measurements are in "design units": the screen is always
/// [kDesignWidth] units wide and as tall as the device aspect ratio allows.
const double kDesignWidth = 400;

/// Height of one building floor, in design units.
const double kFloorHeight = 150;

/// Design units per displayed meter.
const double kUnitsPerMeter = 40;

/// Number of window columns (lanes).
const int kLaneCount = 3;

/// Horizontal centre of each window column.
double laneX(double lane) => kDesignWidth * (0.5 + (lane - 1) * 0.28);

/// Width of one window column: the climbing window's frame.
const double kColumnWidth = 64;

/// Player sits at this fraction of the visible height during a climb. It
/// sets how far ahead you see: don't change it.
const double kPlayerScreenFraction = 0.74;

/// On the menu the climber sits higher, between the title and the buttons,
/// so nothing covers them.
const double kMenuPlayerScreenFraction = 0.58;

/// How long the camera takes to move between the two (seconds).
const double kMenuCameraTime = 0.3;

/// Player hit box (design units).
const double kPlayerWidth = 34;
const double kPlayerHeight = 56;

/// Time to slide one lane over (seconds).
const double kLaneSwitchTime = 0.11;

/// Jump (leap up the wall) duration and speed bonus.
const double kJumpTime = 0.75;
const double kJumpSpeedFactor = 1.3;

/// Duck (press flat to the wall) duration.
const double kDuckTime = 0.65;

/// Rocket boost speed. Its duration and charge come from the upgrades.
const double kBoostSpeedFactor = 2.2;

/// Grace after a boost ends, so landing inside an obstacle is not a death.
const double kBoostGraceTime = 0.5;

/// Grace after the helmet absorbs a hit.
const double kShieldGraceTime = 1.2;

/// Magnet pull radius. Its duration comes from the upgrades.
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
const double kDifficultyMeters = 2000;

double difficultyFor(double meters) =>
    (meters / kDifficultyMeters).clamp(0.0, 1.0);

/// The climb never goes faster (units per second).
const double kMaxClimbSpeed = 760;

/// Base climbing speed of an endless climb, units per second.
double climbSpeedFor(double meters) =>
    climbSpeedAt(difficultyFor(meters), meters: meters);

/// Base climbing speed at difficulty [d] (0 to 1), units per second. Past
/// [kDifficultyMeters] an endless climb creeps faster still.
double climbSpeedAt(double d, {double meters = 0}) {
  // Ease-out so it ramps quickly at first, then levels off.
  final eased = 1 - (1 - d) * (1 - d);
  final base = 260 + 380 * eased;
  // Keep a slow creep after max difficulty so it never feels flat.
  final extra = math.max(0.0, meters - kDifficultyMeters) * 0.02;
  return math.min(base + extra, kMaxClimbSpeed);
}

/// Rows are generated this many floors above the top of the screen, so a
/// pot thrower can wind up before it scrolls into view at top speed.
const double kSpawnAheadFloors = 3;

// ------------------------------------------------------------- upgrades

/// Upgrade levels go from 0 to [kMaxUpgradeLevel].
const int kMaxUpgradeLevel = 5;

/// Price of the next level, indexed by the current level.
const List<int> kUpgradeCosts = [300, 750, 1500, 3000, 6000];

/// Values by upgrade level, 0 to [kMaxUpgradeLevel].
const List<double> kMagnetTimes = [8, 10, 12, 14, 16, 18];
const List<double> kBoostTimes = [3.2, 3.7, 4.2, 4.7, 5.2, 5.7];

/// Coins collected during a run (in total, not in a row) that fire a boost.
const List<int> kCoinsForBoost = [25, 23, 21, 19, 17, 15];

/// Lucky finds: a power-up may spawn once more than this many rows passed
/// without one, with [kPowerUpChances] per row.
const List<int> kPowerUpRows = [12, 11, 10, 9, 8, 7];
const List<double> kPowerUpChances = [0.25, 0.28, 0.31, 0.34, 0.37, 0.40];

// ------------------------------------------------------- building skills

/// Skill levels go from 0 to [kMaxSkillLevel]; they start again at 0 on
/// each new building.
const int kMaxSkillLevel = 10;

/// Price of a skill's next level k → k+1 on building b (an index in its
/// stage): [kSkillBaseCost] × [kSkillCostGrowth]^k × (1 + [kSkillBuildingStep]
/// × b), rounded to a nice number. Tuned with `tool/pacing_sim.dart`.
const double kSkillBaseCost = 10;
const double kSkillCostGrowth = 1.4;
const double kSkillBuildingStep = 3;

/// Stamina: the grip lasts this share of the building's height at level 0
/// and at [kMaxSkillLevel], linearly between.
const double kGripShareAt0 = 0.55;
const double kGripShareAtMax = 1.50;

/// Each coin picked up gives back the grip of this many meters of climb.
/// (A share of the bar would grow with the building: on the tall ones the
/// coins alone would keep the grip full.)
const double kGripMetersPerCoin = 1.0;

/// Below this share the grip is low: the bar pulses, GRIP LOW.
const double kGripLowShare = 0.2;

/// The tutorial's coin row starts the (frozen) grip here, so its coins
/// visibly fill it.
const double kTutorialGripShare = 0.5;

/// The slip when the grip runs out, before the fall (seconds).
const double kGripSlipTime = 0.6;

/// Second Wind after running out of grip gives back this share.
const double kSecondWindGrip = 0.3;

/// Strength: the longest gap (floors) a jump clears from each level on.
const Map<int, int> kGapFloorsFromLevel = {2: 3, 3: 6, 4: 10};

/// Strength: each level adds this to the jump's speed bonus.
const double kJumpSpeedPerLevel = 0.03;

/// Agility at [kMaxSkillLevel]: the leap time, how much wider the
/// close-call windows are, and the chance to dodge a pigeon by itself.
const double kLeapTimeAtMax = 0.08;
const double kCloseCallBonusAtMax = 0.4;
const double kDodgeChanceAtMax = 0.5;

/// Income at [kMaxSkillLevel]: the coin multiplier (×1 at level 0).
const double kIncomeAtMax = 2.0;

/// The longest gap (floors) on each building of Stage 1.
const List<int> kStage1LongestGap = [1, 2, 3, 4, 4];

/// Coins for clearing a long gap: this times its floors.
const int kBigJumpCoinsPerFloor = 3;

/// Agility's dodge plays the leap this loud: softly, the player did
/// nothing.
const double kAutoDodgeLeapVolume = 0.5;

// --------------------------------------------------------------- zones

class Zone {
  const Zone(this.name, this.startMeters);

  /// Shown in capitals on screen.
  final String name;
  final int startMeters;
}

const List<Zone> kZones = [
  Zone('STREET', 0),
  Zone('DOWNTOWN', 150),
  Zone('SKYLINE', 400),
  Zone('SUNSET HEIGHTS', 900),
  Zone('NIGHT TOWER', 1600),
  Zone('STRATOSPHERE', 2600),
];

/// The last zone, STRATOSPHERE: the end of [kZones].
const int kTopZone = 5;

/// Index in [kZones] of the zone at [meters].
int zoneIndexFor(double meters) {
  var i = 0;
  while (i + 1 < kZones.length && meters >= kZones[i + 1].startMeters) {
    i++;
  }
  return i;
}

/// Coins for crossing into zone `i`: this times `i`.
const int kZoneCoinsPerIndex = 25;

/// A small "100m" pop every this many meters that isn't a zone start.
const int kMilestoneMeters = 100;

// ----------------------------------------------------------- buildings

/// The five buildings of Stage 1 (buildings-and-stages spec), in order:
/// their roof heights (meters) and their pace, the difficulty at the
/// start and at the roof.
const List<int> kStage1RoofMeters = [60, 150, 300, 500, 800];
const List<(double, double)> kStage1Pace = [
  (0.00, 0.25),
  (0.10, 0.40),
  (0.20, 0.60),
  (0.30, 0.80),
  (0.40, 1.00),
];

/// A building's newest hazards appear from this share of its height, so
/// each climb starts calm.
const double kNewHazardFrom = 0.2;

/// The last this many floors below a roof have no hazards and no bare
/// wall.
const int kRoofCalmFloors = 2;

/// Coins for the roof: this times the building's number (1 to 5).
const int kRoofCoinsPerBuilding = 50;

/// The milestones of a building climb, as shares of its height, and their
/// coins: this times the building's number.
const List<double> kBuildingMilestones = [0.25, 0.5, 0.75];
const int kMilestoneCoinsPerBuilding = 10;

/// The "Climb {n}m in one climb" mission's goal is at most this share of
/// the current building's height.
const double kHeightMissionRoofShare = 0.8;

/// The rooftop arrival (seconds from reaching the roof): the pull-up, the
/// landing, the roof bonus's flight and the building-cleared screen.
const double kRoofPullUpStart = 0.25;
const double kRoofLandTime = 0.6;
const double kRoofCameraTime = 0.8;
const double kRoofSquashTime = 0.08;
const double kRoofClearedTime = 2.6;

/// The climb brakes to a stop over this long at the roof (seconds).
const double kRoofBrakeTime = 0.25;

/// The HUD fades out over this long before the building-cleared screen
/// (seconds).
const double kHudFadeTime = 0.15;

/// Where the camera holds the climber on the rooftop (share of the screen
/// height from the top).
const double kRoofPlayerScreenFraction = 0.60;

// -------------------------------------------------------------- stages

/// Each stage after the first makes the roofs this share of Stage 1's
/// taller, up to [kStageHeightCap] times, rounded to [kStageHeightRound]
/// meters.
const double kStageHeightStep = 0.25;
const double kStageHeightCap = 2.5;
const int kStageHeightRound = 5;

/// Each stage after the first adds this to the difficulty at the foot and
/// at the roof (each capped at 1).
const double kStagePaceStep = 0.08;

/// Once a building's pace is 1 at its foot, each further stage climbs
/// this much faster (up to [kMaxClimbSpeed]).
const double kStageTopSpeedStep = 0.03;

/// Skill prices grow by this share of Stage 1's per stage after the first.
const double kStageSkillPriceStep = 0.5;

/// Space junk joins the buildings from this index (the Grand Hotel) from
/// this stage on.
const int kSpaceJunkFromStage = 2;
const int kSpaceJunkFromBuilding = 3;

/// The stage reward's coins for Stages 1, 2 and 3; then this times the
/// stage (with a stage badge).
const List<int> kStageRewardCoins = [1000, 2000, 3000];
const int kStageBadgeCoinsPerStage = 1000;

// ----------------------------------------------------------------- gear

/// The Glider's second glide costs this.
const int kGliderLevel2Cost = 6000;

/// The Glider's levels: glides a climb.
const int kGliderMaxLevel = 2;

/// The glide (seconds from the hit): the wing opens, the climber glides
/// and grabs the wall again, then is invulnerable for
/// [kGlideInvulnerableTime].
const double kGlideHitStopTime = 0.08;
const double kGlideWingTime = 0.15;
const double kGlideTime = 0.7;
const double kGlideFoldTime = 0.85;
const double kGlideInvulnerableTime = 1.5;

/// The world's speed during the glide eases to this share and back.
const double kGlideSlowShare = 0.4;

// --------------------------------------------------- close calls, combo

/// How late a dodge may be and still count as a close call (seconds
/// between the dodge and the hazard reaching the climber).
const double kCloseCallLaneWindow = 0.35;
const double kCloseCallJumpWindow = 0.30;
const double kCloseCallDuckWindow = 0.30;

/// A close call within this many seconds of the previous one raises the
/// combo; after it without one the combo is back to x1.
const double kComboWindow = 4.0;
const int kMaxCombo = 5;

/// Coins per close call: this times the combo.
const int kCloseCallCoinsPerCombo = 2;

// --------------------------------------------------------- death, revive

/// Seconds from the hit to the game-over screen.
const double kDeathDelay = 0.9;

/// The world stops for a moment on a hit.
const double kHitStopTime = 0.07;
const double kShieldHitStopTime = 0.08;

/// White flash on death: opacity and fade time.
const double kDeathFlashOpacity = 0.35;
const double kDeathFlashTime = 0.12;

/// Slow motion after the hit, then back to full speed.
const double kDeathSlowMo = 0.35;
const double kDeathSlowMoTime = 0.45;
const double kDeathSlowMoRecoverTime = 0.2;

/// Second Wind: offered once per run at or above [kSecondWindMinMeters].
const int kSecondWindMinMeters = 50;
const int kSecondWindCost = 200;

/// Seconds into the fall when the Second Wind dialog appears.
const double kSecondWindDelay = 0.7;

/// Seconds the player has to decide (the dialog's ring).
const double kSecondWindSeconds = 5;

/// Hazards removed on revive, in floors below and above the climber.
const double kSecondWindClearBelowFloors = 1;
const double kSecondWindClearAboveFloors = 3;
const double kSecondWindInvulnerableTime = 2.0;

/// The 3-2-1 before a run resumes.
const int kCountdownBeats = 3;
const double kCountdownBeatTime = 0.5;

// ------------------------------------------------------ readable hazards

/// The pot is thrown when it would reach the climber in this many seconds,
/// after a windup of [kPotWindupTime].
const double kPotTimeToImpact = 0.85;
const double kPotWindupTime = 0.5;

/// Pot fall: starting speed, acceleration and top speed (units/s).
const double kPotStartFall = 120;
const double kPotFallAcceleration = 900;
const double kPotMaxFall = 420;

/// The pigeon's warning, from its row reaching the top of the screen to
/// its launch: it glides in for [kPigeonGlideTime], hovers, and pulls back
/// for the last [kPigeonWindupTime]. Then it flies at [kPigeonFlySpeed]
/// (units/s). Its timing to each column must stay what players learned:
/// near 1.25 s, middle 1.6 s, far 2.0 s after it appears.
const double kPigeonWarnTime = 1.1;
const double kPigeonGlideTime = 0.25;
const double kPigeonWindupTime = 0.15;
const double kPigeonFlySpeed = 300;

/// The pigeon's centre in screen x, for a pigeon from the left (mirrored
/// from the right): where it starts, hovers, and launches from. At the
/// hover x its beak stays left of the near column's window holds.
const double kPigeonStartX = -40;
const double kPigeonHoverX = 18;
const double kPigeonLaunchX = 10;

/// The pigeon's hit box, and the scale it is drawn at around its centre.
const double kPigeonWidth = 36;
const double kPigeonHeight = 22;
const double kPigeonArtScale = 1.25;

/// Seconds the pigeon takes to cross the climber: the bird's and the
/// climber's widths at [kPigeonFlySpeed].
const double kPigeonCrossTime = (kPigeonWidth + kPlayerWidth) / kPigeonFlySpeed;

/// Two 60 Hz frames to spare, so a duck judged long enough really is,
/// whatever the frame steps.
const double kPigeonDuckMargin = 2 / 60;

/// A pigeon's duck sign shows once it reaches the climber within this many
/// seconds (and their current duck won't last until it has crossed them):
/// a duck started from then on still covers the whole crossing.
const double kPigeonDuckSignTime =
    kDuckTime - kPigeonCrossTime - kPigeonDuckMargin;

/// Shutters swing open once they are this fraction of the screen above
/// the climber.
const double kShutterOpenScreenFraction = 0.55;
const double kShutterSwingTime = 0.18;

/// Warnings pulse at this rate (never faster than 3 Hz: photosensitivity).
const double kWarningPulseHz = 2.5;

// --------------------------------------------------------- zone hazards

/// Every zone hazard is telegraphed at least this long (seconds) before it
/// reaches the climber at the current speed: an iPhone SE shows only about
/// 0.69 s of climb above the climber at top speed.
const double kTelegraphTime = 1.0;

/// Hazards not on screen yet get a marker at the top edge from this long
/// (seconds) before they reach the climber.
const double kTopEdgeWarnTime = 1.2;

/// The window-washer cradle slides this fast (units/s) and eases over
/// [kCradleTurnTime] s at each end.
const double kCradleSpeed = 90;
const double kCradleTurnTime = 0.2;

/// A gust warns for [kGustWarnTime] s, then pushes the climber one column
/// over [kGustPushTime] s. A hit within [kGustBlameTime] s after the push
/// is the gust's fault. A push never puts the climber within
/// [kGustSafeFloors] floors of a hazard.
const double kGustWarnTime = 0.9;
const double kGustPushTime = 0.2;
const double kGustBlameTime = 1.0;
const double kGustSafeFloors = 1;

/// The neon sign: lit, then dark, and over the last [kNeonRampTime] s of
/// the dark phase it brightens once (0.625 Hz in all, under 3 Hz).
const double kNeonOnTime = 0.8;
const double kNeonOffTime = 0.8;
const double kNeonRampTime = 0.3;

/// Space junk lands this long (seconds) after its ring appears.
const double kJunkWarnTime = 1.0;

/// The hint pill shows on the first this many meetings of each hazard, and
/// holds at most [kHintMaxHold] s.
const int kHazardHintMeetings = 3;
const double kHintMaxHold = 2.5;

/// The climber is drawn this much bigger than its hit box.
const double kClimberDrawScale = 1.15;

// ------------------------------------------------------------- feedback

/// Coins within this many seconds of each other rise one semitone each,
/// up to [kCoinPitchSteps] semitones: the coin's C6 up an octave to C7, so
/// the top of the chain stays sweet on a phone speaker.
const double kCoinChainGap = 0.6;
const int kCoinPitchSteps = 12;

/// At most one light haptic for coins this often (seconds).
const double kCoinHapticGap = 0.08;

/// Sounds heard hundreds of times (leap, grab, jump, duck, climb taps) are
/// rendered this many times, and each play picks another one, at a random
/// pitch within ±[kSfxPitchJitter] and volume within ±[kSfxVolumeJitterDb].
const int kSfxVariants = 3;
const double kSfxPitchJitter = 0.05;
const double kSfxVolumeJitterDb = 1.5;

/// Sound effects playing at once, at most: past [kAmbienceVoices] the
/// hazards' ambience is dropped, past [kMovementVoices] movement too;
/// danger and rewards always play.
const int kSfxVoices = 10;
const int kMovementVoices = 6;
const int kAmbienceVoices = 4;

/// The power-up warning beeps this many seconds before a rocket or magnet
/// ends; never twice within [kPowerUpWarnGap] s (both ending together).
const double kPowerUpWarnTime = 1.5;
const double kPowerUpWarnGap = 0.5;

/// The same sound file never starts twice within this many seconds: two
/// copies at once only sound louder and phasey.
const double kSameSoundGap = 0.08;

/// Danger sounds (settings-and-sound spec): hazards are panned from
/// -[kDangerPan] (left column) to +[kDangerPan] (right column); at most
/// [kDangerWarningVoices] warnings are heard at once, the closest; a
/// falling whistle slides down to [kWhistleLowPitch] of its pitch at
/// impact; a dark neon sign hums at [kNeonHumDarkVolume] of its lit hum.
const double kDangerPan = 0.6;
const int kDangerWarningVoices = 2;
const double kWhistleLowPitch = 0.55;
const double kNeonHumDarkVolume = 0.45;

/// Jingles (zone, milestone, mission, trophy...) that arrive together play
/// one after another, this many seconds apart, the most important first.
const double kJingleGap = 0.15;

// ---------------------------------------------------------------- music

/// How long the music takes to fade when the Music toggle changes.
const kMusicToggleFade = Duration(milliseconds: 300);

/// The music bus's low-pass when open: as high as the engine's filter goes.
const double kMusicOpenHz = 16000;

/// The music bus's level: each cue peaks at -3 dBFS (tool/gen_music.dart),
/// which puts its loudness level with the new-best jingle; this sits it
/// about 6 dB under the sound effects' moments.
const double kMusicLevelDb = -5.0;

/// The menu theme fades in this long at launch and after a sting.
const kMenuFadeIn = Duration(milliseconds: 1500);

/// Quitting a climb from pause: the menu theme fades in this long.
const kQuitFadeIn = Duration(milliseconds: 600);

/// CLIMB!: the music fades out this long.
const kClimbFadeOut = Duration(milliseconds: 400);

/// The pause muffles the music: low-passed to [kPauseMuffleHz] and
/// [kPauseMuffleDb] quieter, over [kPauseMuffleTime] (and back on resume).
const double kPauseMuffleHz = 700;
const double kPauseMuffleDb = -6;
const kPauseMuffleTime = Duration(milliseconds: 300);

/// A reward jingle ducks the music [kDuckDb] in [kDuckAttack], and lets
/// it back up over [kDuckRelease] once it ends.
const double kDuckDb = -4;
const kDuckAttack = Duration(milliseconds: 30);
const kDuckRelease = Duration(milliseconds: 400);

/// A hazard warning dips the music [kDangerDipDb], in and out as the
/// reward duck does ([kDuckAttack], [kDuckRelease]).
const double kDangerDipDb = -3;

/// After a rewarded video the music fades back in this long.
const kVideoFadeBack = Duration(milliseconds: 200);

/// The climb music's loop (tool/gen_music.dart): 120 BPM, 4/4, so a bar
/// lasts [kClimbBarSeconds] at speed 1; stems join on bar lines, the
/// last stretch's riser on the next beat.
const double kClimbBarSeconds = 2;
const int kClimbBeatsPerBar = 4;
const double kClimbBeatSeconds = kClimbBarSeconds / kClimbBeatsPerBar;

/// How many semitones faster the climb music plays (tempo and key
/// together), by building (Corner House first; later ones as the last)
/// and by Weekly Climb zone (STREET first).
const List<int> kBuildingMusicSemitones = [0, 1, 2, 3, 4];
const List<int> kZoneMusicSemitones = [0, 1, 2, 3, 4, 4];

/// The drums' low-pass: muffled at the start of a climb, open from the
/// first milestone (or zone), fully open ([kMusicOpenHz]) in the last
/// stretch before the roof, where the hats get brighter.
const double kDrumsMuffledHz = 2000;
const double kDrumsOpenHz = 8000;

/// The last stretch: from this share of a building's height to its roof.
const double kLastStretchShare = 0.9;

/// The rocket layer fades in over this many beats and out over this many
/// bars after the rocket.
const double kRocketMusicInBeats = 1;
const double kRocketMusicOutBars = 1;

/// The fall's tape stop: the climb music slows to [kTapeStopSpeed] of its
/// speed and closes to [kTapeStopHz] over [kTapeStopTime], then stops;
/// CONTINUE opens it again over [kContinueOpenTime].
const double kTapeStopSpeed = 0.4;
const double kTapeStopHz = 700;
const kTapeStopTime = Duration(milliseconds: 400);
const kContinueOpenTime = Duration(milliseconds: 300);

/// The rocket's hum plays at this pitch at the slowest climb, rising to
/// [kRocketLoopTopPitch] at the fastest rocket.
const double kRocketLoopLowPitch = 0.9;
const double kRocketLoopTopPitch = 1.2;

/// The rocket hum's pitch for a climb at [speed].
double rocketLoopPitch(double speed) {
  final slowest = climbSpeedFor(0);
  final t = (speed - slowest) / (kMaxClimbSpeed * kBoostSpeedFactor - slowest);
  return kRocketLoopLowPitch +
      (kRocketLoopTopPitch - kRocketLoopLowPitch) * t.clamp(0.0, 1.0);
}

/// Coin count-ups tick at most this often (seconds), rising from the
/// recorded pitch by up to [kCountTickRise] (0.5: a fifth) as they count.
const double kCountTickGap = 1 / 30;
const double kCountTickRise = 0.5;

// ---------------------------------------------------- missions and rank

const int kMissionCount = 3;

/// Mission goals grow by this much per rank, up to [kMissionScaleCap]
/// times the base.
const double kMissionScalePerRank = 0.25;
const double kMissionScaleCap = 4;

/// Rank-up coins: this times the new rank, at most [kRankUpMaxCoins].
const int kRankUpCoinsPerRank = 100;
const int kRankUpMaxCoins = 1000;

/// "Clear {n} buildings in total" asks at most this many.
const int kBuildingsMissionCap = 5;

/// "Reach 75% of the {building}": the share of its roof, in percent.
const int kThreeQuartersPercent = 75;

/// The name dialog says "You made the top 10!" only once the on-phone
/// board has this many climbs (with fewer, every climb is in it).
const int kNameTopTenMinEntries = 3;

// --------------------------------------------------------- daily reward

/// Coins for each day of the 7-day streak.
const List<int> kDailyRewards = [50, 100, 150, 200, 300, 400, 750];

// -------------------------------------------------------------- tutorial

/// Tutorial rows are this many floors apart, the first this many floors
/// up, so the whole tutorial fits under the Corner House's roof.
const double kTutorialRowFloors = 3;
const int kTutorialFirstRowFloors = 1;

/// The prompt shows when its row is this many floors above the climber.
const double kTutorialPromptFloors = 3;

/// Slow motion starts when the hazard is this close (floors) and the move
/// hasn't happened yet.
const double kTutorialSlowFloors = 1.3;
const double kTutorialSlowMo = 0.2;
const double kTutorialSlowInTime = 0.15;
const double kTutorialSlowOutTime = 0.25;

/// How long "Nice!" shows after the right move.
const double kTutorialNiceTime = 0.5;

/// Coins for finishing the tutorial.
const int kTutorialCoins = 50;

// ----------------------------------------------------------------- debug

/// Debug builds start every climb this high (meters), for checking zones
/// and top speed: `flutter run --dart-define=START_METERS=390`.
const int kDebugStartMeters = int.fromEnvironment('START_METERS');

/// Debug builds climb this building (0 to 4) instead of the current one:
/// `flutter run --dart-define=BUILDING=3`. -1: the current one.
const int kDebugBuilding = int.fromEnvironment('BUILDING', defaultValue: -1);

/// Debug builds make this stage the current one, as if the stages before
/// it were cleared: `flutter run --dart-define=STAGE=2`. 0: as saved.
const int kDebugStage = int.fromEnvironment('STAGE');

// ------------------------------------------------------- monetization

/// The game-over ×2 needs a climb that earned at least this many coins.
const int kDoubleCoinsMinCoins = 10;

/// Coins the Supporter Pack gives, once per install.
const int kSupporterCoins = 2000;

/// `--dart-define=SCREENSHOTS=true`: the store screenshots mode (seeded
/// progress, staged moments, caption bands; no prices, no videos).
const bool kScreenshots = bool.fromEnvironment('SCREENSHOTS');

/// Screenshot mode: the city map's scene drawn at this scale, so the
/// whole stage reads on one screen (the ends at least half shown).
const double kScreenshotMapScale = 0.8;

// ---------------------------------------------------------- weekly climb

/// Night Shift: the sky and the building's lights as at this height.
const double kNightShiftSkyMeters = 1600;

/// The twist banner waits for the start transition (seconds).
const double kWeeklyBannerDelay = 0.5;

/// No row in a gust's warning window: the floors kept clear below a gust
/// row, enough for its whole warning at top speed plus one floor. While
/// the climber holds into the wind, no dodge must be needed.
final int kGustClearFloors =
    (kGustWarnTime * kMaxClimbSpeed / kFloorHeight).ceil() + 1;

/// The longest any hazard warns ahead, in seconds: a climb started
/// mid-building places its first row beyond it, so no warning is cut.
final double kLongestWarnTime = math.max(
  kTopEdgeWarnTime,
  kPotTimeToImpact + kPotWindupTime,
);
