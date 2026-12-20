import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart' hide Timer;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../services/ad_service.dart';
import '../services/feedback.dart';
import '../services/online_leaderboard.dart';
import '../services/progress_repository.dart';
import '../services/score_repository.dart';
import '../services/supporter_pack.dart';
import 'achievements.dart';
import 'buildings.dart';
import 'close_call.dart';
import 'components/building.dart';
import 'components/building_looks.dart';
import 'components/weather.dart';
import 'components/effects.dart';
import 'components/entity.dart';
import 'components/grip_bar.dart';
import 'components/height_markers.dart';
import 'components/obstacles.dart';
import 'components/particles.dart';
import 'components/pickups.dart';
import 'components/player.dart';
import 'components/pop_text.dart';
import 'components/sky.dart';
import 'config.dart';
import 'course.dart';
import 'danger_sounds.dart';
import 'fall_cause.dart';
import 'game_events.dart';
import 'missions.dart';
import 'palette.dart';
import 'progress.dart';
import 'shop.dart';
import 'autopilot.dart';
import 'skills.dart';
import 'spawner.dart';
import 'time_warp.dart';
import 'tutorial.dart';
import 'weekly.dart';
import 'zone_hazards.dart';

enum GameStatus {
  menu,
  playing,
  paused,

  /// The 3-2-1 before the climb goes on (after pause or Second Wind).
  countdown,

  /// The fall, before game over or Second Wind.
  dying,

  /// The Second Wind dialog is open; the world is frozen.
  secondWind,

  /// The roof was reached: the pull-up and the celebration, before the
  /// building-cleared screen. Input is ignored.
  rooftop,
  gameOver;

  /// A climb is under way: not on the menu or the game-over screen.
  bool get isLive => this != menu && this != gameOver;
}

/// Snapshot of the finished run, for the game-over and building-cleared
/// screens.
class RunResult {
  const RunResult({
    required this.meters,
    required this.coins,
    required this.cause,
    required this.previousBest,
    this.coinsPicked = 0,
    this.closeCallCoins = 0,
    this.zoneCoins = 0,
    this.milestoneCoins = 0,
    this.roofCoins = 0,
    this.bigJumpCoins = 0,
    this.trophyCoins = 0,
    this.weeklyCoins = 0,
    this.weekly,
    this.building,
    this.firstClimbEver = false,
    this.rankUp,
    this.missionsBefore = const [],
    this.missions = const [],
    this.stageReward,
    this.coachMark = false,
  });

  final int meters;

  /// Coins banked from the climb (after any Second Wind cost).
  final int coins;

  /// Why the climber fell; null when the roof was reached.
  final FallCause? cause;

  /// The best before this climb: on this building in a building climb.
  final int previousBest;

  /// Where the coins came from.
  final int coinsPicked;
  final int closeCallCoins;
  final int zoneCoins;
  final int milestoneCoins;
  final int roofCoins;
  final int bigJumpCoins;

  /// The building climbed, or null for a weekly climb.
  final BuildingClimb? building;

  /// The player's very first climb (the tutorial's).
  final bool firstClimbEver;

  /// The roof was reached.
  bool get cleared => cause == null;

  /// Trophies unlocked in the climb: in [coins], never doubled.
  final int trophyCoins;

  /// Weekly goals reached in the climb: in [coins], never doubled.
  final int weeklyCoins;

  /// What the game-over ×2 doubles: what the climb itself earned.
  /// Never below 0: a Second Wind may have spent them.
  int get doubleableCoins => math.max(0, coins - trophyCoins - weeklyCoins);

  /// Set after a weekly climb.
  final WeeklyResult? weekly;

  /// The rank-up the climb earned, already claimed and banked.
  final RankUp? rankUp;

  /// The missions as the climb found them and as it left them (before
  /// any rank-up replaced them), for the game-over bars.
  final List<Mission> missionsBefore;
  final List<Mission> missions;

  /// Paid by clearing the stage's last building, already in the balance;
  /// null on any other climb (and when it was paid before).
  final StageReward? stageReward;

  /// The first fall on a building after the tutorial, with the coach
  /// mark not seen yet: its game over teaches the skills (and offers no
  /// free level).
  final bool coachMark;

  /// The climb cleared its stage: the stage-clear celebration comes first.
  bool get stageCleared => cleared && building?.next == null;

  int get missionCoins => rankUp?.coins ?? 0;
  int get totalCoins => coins + missionCoins;

  bool get isNewBest => meters > previousBest;

  /// No best to beat: a first climb (on this building, in a building
  /// climb).
  bool get isFirstClimb => previousBest == 0;
}

/// A building climb's place in its stage, for the end screens.
class BuildingClimb {
  const BuildingClimb({
    required this.def,
    required this.index,
    required this.stage,
  });

  final BuildingDef def;
  final int index;
  final StageDef stage;

  /// The next building of the stage, or null after the last.
  BuildingDef? get next => stage.after(index);
}

/// How a weekly climb went, for the game-over strip.
class WeeklyResult {
  const WeeklyResult({
    required this.view,
    required this.goalsAfter,
    required this.meters,
  });

  /// The week as the climb found it.
  final WeeklyView view;

  /// The goals reached by the end of the climb.
  final Set<int> goalsAfter;
  final int meters;

  WeeklyTwist get twist => view.twist;
  int get bestBefore => view.best;
  bool get isNewBest => !view.closed && meters > view.best;
  int get best => isNewBest ? meters : view.best;

  /// A new best over one this week already had.
  bool get beatsBest => isNewBest && view.best > 0;
}

/// What the Second Wind dialog shows.
class SecondWindOffer {
  const SecondWindOffer({
    required this.meters,
    required this.best,
    required this.balance,
    this.building,
    this.video = false,
    this.free = false,
  });

  final int meters;
  final int best;

  /// The building climbed, or null in a weekly climb.
  final BuildingDef? building;

  /// Banked coins plus this climb's.
  final int balance;

  /// A video was ready when the dialog opened: it offers one.
  final bool video;

  /// A Supporter Pack owner: one free CONTINUE, no coins, no video.
  final bool free;

  int get cost => kSecondWindCost;
  bool get canAfford => balance >= cost;

  /// Meters to the best, or null when not below it.
  int? get toBest => best > meters ? best - meters : null;

  /// Meters to the roof in a building climb, else null.
  int? get toRoof => building?.metersToRoof(meters);
}

class ParkourRushGame extends FlameGame with KeyboardEvents {
  ParkourRushGame({
    required this.scores,
    required this.progress,
    required this.feedback,
    OnlineLeaderboard? online,
    RewardedAds? ads,
    this.pack,
    math.Random? random,
  }) : online = online ?? OfflineLeaderboard(),
       ads = ads ?? NoRewardedAds(),
       _rng = random ?? math.Random(),
       spawner = Spawner(random: random);

  static const overlayMenu = 'menu';
  static const overlayHud = 'hud';
  static const overlayPause = 'pause';
  static const overlayGameOver = 'gameOver';
  static const overlaySecondWind = 'secondWind';
  static const overlayTutorial = 'tutorial';

  final ScoreRepository scores;
  final ProgressStore progress;
  final GameFeedback feedback;
  final OnlineLeaderboard online;
  final RewardedAds ads;

  /// The hazards' warnings: offered by each hazard as it updates, heard
  /// at the end of the frame.
  late final danger = DangerSounds(feedback, silenced: () => isBoosting);

  /// The Supporter Pack, for the shop and Settings; null without a store.
  final SupporterPack? pack;
  final Spawner spawner;
  final math.Random _rng;

  /// The game's one source of randomness, for effects too.
  math.Random get random => _rng;

  // ---- State exposed to the Flutter UI ----
  // The HUD values are refreshed at most [kHudUpdatesPerSecond] times a
  // second; game logic reads the world state below, never these.
  final status = ValueNotifier(GameStatus.menu);
  final meters = ValueNotifier(0);

  /// Coins earned in this climb (pickups, close calls, zones, tutorial).
  final coins = ValueNotifier(0);
  final boostCharge = ValueNotifier(0.0);
  final hasShield = ValueNotifier(false);
  final magnetLeft = ValueNotifier(0.0);
  final boostLeft = ValueNotifier(0.0);
  final passedBest = ValueNotifier(false);

  /// Glides the Glider has left this climb.
  final glidesLeft = ValueNotifier(0);

  /// The close-call combo: 0 when none, the chip shows from 2.
  final combo = ValueNotifier(0);

  /// The 3-2-1 before the climb goes on: 3, 2, 1, or 0 when none.
  final countdown = ValueNotifier(0);

  /// True while TROPHIES is open: the menu and the game-over panel step
  /// aside under it, so only the world shows through its scrim.
  final trophiesOpen = ValueNotifier(false);

  /// False while the app is in the background: timers the UI runs (the
  /// Second Wind ring) stop with the world.
  final inForeground = ValueNotifier(true);

  /// The tutorial prompt, null when hidden or not in the tutorial.
  final tutorialPrompt = ValueNotifier<TutorialPrompt?>(null);

  /// Bumps on a wrong move or a hit during the tutorial: shake the card.
  final tutorialMistakes = ValueNotifier(0);

  /// The rooftop is ending: the HUD fades out before the building-cleared
  /// screen.
  final hudLeaving = ValueNotifier(false);

  /// Zones, new best, rocket, close calls, missions, tutorial end.
  final _events = StreamController<GameEvent>.broadcast();
  Stream<GameEvent> get events => _events.stream;

  RunResult? lastResult;

  /// Set when the Second Wind dialog opens.
  SecondWindOffer? secondWindOffer;

  /// What the upgrades give this run, read from the progress at
  /// [startRun]; nothing reads the progress store mid-run.
  RunTuning tuning = RunTuning.base;

  /// What the skills give this climb, read at [startRun]: a building's
  /// levels, or the Weekly Climb's (no grip, today's moves).
  SkillTuning skills = SkillTuning.weekly;

  /// The grip bar: 1 full, 0 empty. Full in a climb without one.
  double grip = 1;

  /// The grip, in whole percent, for the screen reader; null in a climb
  /// without one or while it is hidden (the tutorial).
  final gripPercent = ValueNotifier<int?>(null);

  /// The climb has a grip bar (a building climb).
  bool get hasGrip => skills.grip;

  /// The grip is below [kGripLowShare].
  bool get gripLow => hasGrip && grip < kGripLowShare;

  /// Nothing drains the grip now: the tutorial, the rocket, Second Wind's
  /// invulnerability (the 3-2-1 holds the climb still).
  bool get gripFrozen =>
      inTutorial || isBoosting || player.reviveTime > 0 || gliding;

  /// The slip when the grip ran out: seconds into it, or null.
  double? slipTime;

  /// What happened in this climb, for missions, stats and game over.
  final stats = RunStats();

  // ---- World state ----
  /// World height of the player (design units). Up is positive.
  double distance = 0;
  double speed = 0;
  double viewHeight = 800;

  /// Game time in seconds: scaled by slow motion, stopped by hit-stops.
  double elapsed = 0;

  /// The last frame's length in real time (no slow motion, no 3-2-1
  /// hold), for what animates through them.
  double realDt = 0;

  /// The best to beat in this climb: on this building in a building
  /// climb, the best height of all in a weekly one.
  int best = 0;

  /// The best height of all, from the scores.
  int _recordBest = 0;
  FallCause deathCause = FallCause.balcony;

  /// What is climbed: on the menu and in a normal climb the current
  /// building, in a weekly climb the endless building.
  /// What is climbed; setting it works out its [look] once.
  ClimbCourse get course => _course;
  ClimbCourse _course = const EndlessCourse();
  set course(ClimbCourse c) {
    _course = c;
    _look = switch (c) {
      final BuildingCourse b => SeasonalLook.of(
        b.building.style,
        b.building.season,
      ),
      _ => null,
    };
  }

  /// The building climbed (or shown behind the menu), or null in an
  /// endless climb.
  BuildingCourse? get buildingCourse =>
      course is BuildingCourse ? course as BuildingCourse : null;
  BuildingDef? get building => buildingCourse?.building;

  /// How the building looks; null on the endless building (zone facades).
  BuildingLook? get look => _look;
  BuildingLook? _look;

  /// Device pixels per logical pixel, for art drawn into images.
  double devicePixelRatio = 1;

  /// The camera zoom that fits [kDesignWidth] on screen, before effects.
  double baseZoom = 1;

  late final Player player;
  late final HeightMarkers markers;
  late final Effects effects;
  late final PopText pops;
  late final ScreenFlash _flash;
  final _warp = TimeWarp();
  final _combo = Combo();
  Tutorial? _tutorial;
  MissionTracker? _tracker;
  List<Mission> _missionsAtStart = const [];

  /// Per tutorial step: its row's height and its main entity.
  final _tutorialRowH = List<double?>.filled(TutorialStep.values.length, null);
  final _tutorialEntity = List<Entity?>.filled(
    TutorialStep.values.length,
    null,
  );

  double _dyingTimer = 0;
  double _invulnerable = 0;

  /// Seconds (real time) since the hit the Glider turned into a glide,
  /// until the climber holds the wall again; null when not gliding.
  double? glideTime;
  bool get gliding => glideTime != null;

  /// The Spare helmet goes on once the start transition is over.
  bool _spareHelmetDue = false;

  /// Tests: nothing hurts the climber for [seconds].
  @visibleForTesting
  set invulnerableFor(double seconds) => _invulnerable = seconds;
  double _shake = 0;
  double _hudClock = 0;
  double _countdownLeft = 0;
  double _runSeconds = 0;

  /// The gust warning or blowing now, if any: one at a time.
  Gust? _activeGust;

  /// When the last gust pushed the climber ([elapsed]); a hit soon after is
  /// the gust's fault.
  double _lastPushAt = double.negativeInfinity;

  /// When the last gust counts as ridden out, if the climber is still up.
  double? _gustRiddenAt;

  /// Hint pills shown per hazard, read at [startRun].
  final _hintsShown = <ZoneHazard, int>{};

  // What a checkpoint already banked of this climb, so the end of the
  // climb banks only the rest.
  int _bankedCoins = 0;
  double _bankedSeconds = 0;
  double _rocketZoom = 0;
  int _coinsTowardBoost = 0;
  int _coinsPicked = 0;
  int _closeCallCoins = 0;
  int _zoneCoins = 0;
  int _milestoneCoins = 0;
  int _roofCoins = 0;
  int _bigJumpCoins = 0;

  /// The grip's capacity this climb (world units of climb).
  double _gripCapacity = double.infinity;

  /// "Grip low" was said since the grip was last above it.
  bool _gripLowSaid = false;

  /// The speed when the slip started, eased to 0 over it.
  double _slipSpeed = 0;

  /// A long gap being cleared: the jump is held until [until] (a world
  /// height), then lands.
  _BigJump? _bigJump;

  /// Building milestones ([kBuildingMilestones]) passed in this climb.
  int _milestonesPassed = 0;

  /// The climb is in a building's last stretch ([kLastStretchShare]).
  bool _lastStretch = false;

  /// Seconds since the roof was reached, and the rooftop's moments.
  double _roofTime = 0;
  bool _roofLanded = false;

  /// Where the view coasts to while braking, and where the climber stands
  /// on the rooftop (world heights).
  double _roofFrom = 0;
  double _roofStand = 0;

  /// The speed when the roof was reached, braked to 0 on the rooftop.
  double _roofSpeed = 0;

  /// When the rooftop ends (after the HUD's fade), once it is leaving.
  double? _roofLeaveAt;

  /// 0 in a climb, 1 on the rooftop: the camera's last move.
  double _roofFraming = 0;
  int _trophyCoins = 0;
  int _weeklyCoins = 0;

  /// Coins picked up not credited yet: Gold Rush's halves.
  double _coinCredit = 0;

  /// The weekly climb under way, or null for a normal climb.
  WeeklyView? _weekly;
  final _weeklyGoals = <int>{};
  bool _weeklyBannerDue = false;
  int _bankedPigeons = 0;

  /// The trophies this climb can still earn (null before the first climb).
  ClimbTrophies? _climbTrophies;
  int _bankedGaps = 0;
  int _lastMilestone = 0;
  bool _usedSecondWind = false;

  /// This climb's Second Wind video was watched to the end.
  bool _secondWindEarned = false;

  /// The game-over ×2 was given for this climb.
  bool _coinsDoubled = false;

  /// The game-over free skill level was given for this climb.
  bool _freeLevelGiven = false;
  Timer? _idleTicker;

  /// The finished run as saved, for its rank and a rename.
  Future<ScoreEntry?>? _savedRun;

  /// 0 on the menu, 1 in a climb: where the camera puts the climber
  /// between [kMenuPlayerScreenFraction] and [kPlayerScreenFraction].
  double _framing = 0;

  /// The climber's y in the camera's view; follows [_framing].
  double playerScreenY = 800 * kMenuPlayerScreenFraction;

  void _applyFraming() {
    final t = Curves.easeInOut.transform(_framing);
    final roof = Curves.easeInOut.transform(_roofFraming);
    final climb =
        kMenuPlayerScreenFraction +
        (kPlayerScreenFraction - kMenuPlayerScreenFraction) * t;
    playerScreenY =
        viewHeight * (climb + (kRoofPlayerScreenFraction - climb) * roof);
  }

  /// Converts a world height to a y coordinate in the camera's view.
  double screenY(double h) => playerScreenY - (h - distance);

  /// World height at the top edge of the screen.
  double get topHeight => distance + playerScreenY;

  /// World height at the bottom edge of the screen.
  double get bottomHeight => distance - (viewHeight - playerScreenY);

  /// Whole meters climbed so far in this run: never above the roof (the
  /// pull-up onto the rooftop doesn't count).
  int get climbedMeters {
    final roof = course.roofHeight;
    final h = roof == null ? distance : math.min(distance, roof);
    return (h / kUnitsPerMeter).floor();
  }

  bool get isBoosting => player.boostTime > 0;
  bool get isPlaying => status.value == GameStatus.playing;
  bool get inTutorial => _tutorial != null;

  /// The player's own setting or the system's.
  bool get reduceMotion {
    final a = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    return progress.value.settings.reduceMotion ||
        a.disableAnimations ||
        a.reduceMotion;
  }

  /// The missions with this climb's progress, for the pause screen.
  List<Mission> get missions => _tracker?.missions ?? progress.value.missions;

  /// Seconds left in the combo window, for the HUD's draining bar.
  double get comboTimeLeft => _combo.timeLeft(elapsed);

  @override
  Color backgroundColor() => Palette.skyDayTop;

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    _fitCamera(size);
    // Typed views of the world, kept up to date as children come and go,
    // so per-frame code never filters the children.
    world.children
      ..register<Entity>()
      ..register<Gap>()
      ..register<Debris>();

    world.addAll([
      Sky(),
      Building(),
      // Under every hazard, pickup and pop (added after it at its
      // priority, so it draws over the wall).
      Weather(),
      markers = HeightMarkers(),
      player = Player(),
      effects = Effects(),
      pops = PopText(),
      GripBar(),
      _flash = ScreenFlash(),
    ]);
    _dressMenuClimber();
    course = _currentBuilding();
    // Records load in the background: the first frame doesn't wait.
    unawaited(_refreshRecords());
    // Sign-in finishes after launch; refresh the record lines when it does.
    online.status.addListener(_onOnlineStatus);
    progress.addListener(_onProgress);
  }

  @override
  void onMount() {
    super.onMount();
    if (status.value == GameStatus.menu) {
      _startIdle();
      feedback.playMusic(Music.menu, fade: kMenuFadeIn);
    }
  }

  @override
  void onRemove() {
    online.status.removeListener(_onOnlineStatus);
    progress.removeListener(_onProgress);
    _stopIdle();
    unawaited(_events.close());
    super.onRemove();
  }

  void _onOnlineStatus() {
    if (online.status.value == OnlineStatus.signedIn && !isPlaying) {
      _loadMarkers();
    }
  }

  /// The climber on the menu wears the selected look as soon as it
  /// changes, in front of the current building.
  void _onProgress() {
    if (status.value.isLive) return;
    player.look = progress.value.climber.look;
    if (status.value == GameStatus.menu) {
      course = _currentBuilding();
      _dressMenuClimber();
    }
  }

  /// The climber on the menu: the selected look, and the Spare helmet
  /// once it is unlocked.
  void _dressMenuClimber() {
    final p = progress.value;
    player
      ..look = p.climber.look
      ..hasShield = p.has(Gear.spareHelmet);
  }

  /// The building the player climbs now; in debug builds `BUILDING` may
  /// pick another.
  BuildingCourse _currentBuilding() {
    final p = progress.value;
    final debug =
        kDebugMode && kDebugBuilding >= 0 && kDebugBuilding < p.stageDef.length;
    final i = debug ? kDebugBuilding : p.buildingIndex;
    return BuildingCourse(p.stageDef.buildings[i], index: i);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    devicePixelRatio =
        WidgetsBinding
            .instance
            .platformDispatcher
            .implicitView
            ?.devicePixelRatio ??
        1;
    _fitCamera(size);
  }

  void _fitCamera(Vector2 size) {
    if (size.x <= 0) return;
    baseZoom = size.x / kDesignWidth;
    camera.viewfinder.zoom = baseZoom;
    viewHeight = size.y / baseZoom;
    _applyFraming();
  }

  Future<void> _refreshRecords() async {
    _recordBest = await scores.bestScore();
    if (!status.value.isLive && buildingCourse == null) best = _recordBest;
    await _loadMarkers();
  }

  /// Bumped by each [_loadMarkers]: an older load that finishes late
  /// leaves the markers alone.
  int _markersLoad = 0;

  Future<void> _loadMarkers() async {
    final load = ++_markersLoad;
    final c = buildingCourse;
    if (c != null) {
      // On a building only its own best: the records may be above its
      // roof.
      final mine = progress.value.bestOn(c.index);
      markers.setMarkers([
        if (mine > 0) HeightMarker(mine * kUnitsPerMeter, 'YOUR BEST', true),
      ]);
      return;
    }
    final best = _recordBest;
    final top = await scores.topScores(limit: 5);
    final world = await online.topScores(limit: 5) ?? const [];
    if (load != _markersLoad) return;
    markers.setMarkers([
      if (best > 0) HeightMarker(best * kUnitsPerMeter, 'YOUR BEST', true),
      for (final e in top)
        if (e.meters != best)
          HeightMarker(e.meters * kUnitsPerMeter, e.name, false),
      // World leaders, when signed in to Game Center or Play Games.
      for (final w in world)
        if (w.meters > best && !top.any((e) => e.meters == w.meters))
          HeightMarker(
            w.meters * kUnitsPerMeter,
            '#${w.rank} ${w.name}',
            false,
          ),
    ]);
  }

  // ---------------------------------------------------------------- flow

  /// Starts a climb of the current building at [startMeters] (debug
  /// builds: `START_METERS`, kept below the roof); with [weekly], this
  /// week's weekly climb: its seeded endless building and twist, never the
  /// tutorial. [on] climbs another course instead (store screenshots,
  /// tests).
  void startRun({
    int startMeters = kDebugMode ? kDebugStartMeters : 0,
    bool weekly = false,
    ClimbCourse? on,
  }) {
    // The climb needs the player's upgrades, climber and tutorial state.
    if (!progress.isLoaded) return;
    _clearWorld();
    final p = progress.value;
    final w = _weekly = weekly ? progress.weekly : null;
    final course = this.course =
        on ?? (w != null ? const EndlessCourse() : _currentBuilding());
    final building = buildingCourse;
    if (building != null) {
      final calm = kRoofCalmFloors * kFloorHeight / kUnitsPerMeter;
      startMeters = math.min(
        startMeters,
        (building.building.roofMeters - calm).floor(),
      );
    }
    best = building == null ? _recordBest : p.bestOn(building.index);
    // The markers of what is climbed: the building's best, or the records.
    unawaited(_loadMarkers());
    final twist = w?.twist;
    tuning = p
        .tuningFor(weekly: w != null)
        .withCoinsForBoost(twist?.coinsForBoost);
    skills = building == null ? SkillTuning.weekly : SkillTuning.of(p.skills);
    _gripCapacity = building == null
        ? double.infinity
        : skills.gripShare * building.building.roofHeight;
    grip = 1;
    _gripLowSaid = false;
    slipTime = null;
    _bigJump = null;
    player
      ..leapTime = skills.leapTime
      ..reset()
      ..look = p.climber.look
      ..hasShield = tuning.spareHelmet;
    _spareHelmetDue = tuning.spareHelmet;
    glideTime = null;
    glidesLeft.value = tuning.glides;
    _tutorial = p.tutorialDone || w != null ? null : Tutorial();
    _tutorialRowH.fillRange(0, _tutorialRowH.length, null);
    _tutorialEntity.fillRange(0, _tutorialEntity.length, null);

    final start = startMeters * kUnitsPerMeter;
    // From the ground, the first rows show at once; mid-building, nothing
    // appears on screen or within its warning (it would skip it).
    final screenAbove =
        viewHeight *
            math.max(kMenuPlayerScreenFraction, kPlayerScreenFraction) +
        course.speedAt(startMeters.toDouble()) * kLongestWarnTime;
    spawner
      ..reset(
        fromHeight: start,
        tutorial: inTutorial,
        seed: w?.week.seed,
        rules: twist?.rules ?? SpawnRules.normal,
        firstRowAbove: start > 0 ? start + screenAbove + kFloorHeight : 0,
        course: course,
      )
      ..powerUpRows = tuning.powerUpRows
      ..powerUpChance = tuning.powerUpChance
      ..rockets = tuning.rocket;
    distance = start;
    speed = course.speedAt(start / kUnitsPerMeter);
    elapsed = 0;
    _dyingTimer = 0;
    _invulnerable = 0;
    _countdownLeft = 0;
    _runSeconds = 0;
    _bankedCoins = 0;
    _bankedSeconds = 0;
    _rocketZoom = 0;
    _coinsTowardBoost = 0;
    _coinsPicked = _closeCallCoins = _zoneCoins = _trophyCoins = 0;
    _milestoneCoins = _roofCoins = _bigJumpCoins = 0;
    _roofTime = _roofFraming = 0;
    _roofLanded = false;
    hudLeaving.value = false;
    _weeklyCoins = 0;
    _coinCredit = 0;
    _weeklyGoals
      ..clear()
      ..addAll(w?.goals ?? const {});
    _weeklyBannerDue = w != null;
    _bankedPigeons = _bankedGaps = 0;
    _climbTrophies = ClimbTrophies(p, best: _recordBest);
    _usedSecondWind = false;
    _secondWindEarned = false;
    _coinsDoubled = false;
    _freeLevelGiven = false;
    _activeGust = null;
    _lastPushAt = double.negativeInfinity;
    _gustRiddenAt = null;
    _hintsShown
      ..clear()
      ..addAll(p.hazardHints);
    _savedRun = null;
    secondWindOffer = null;
    _warp.reset();
    _combo.reset();

    // Zones are the endless building's: a building climb reaches none.
    stats
      ..reset()
      ..meters = climbedMeters
      ..zoneIndex = building == null
          ? zoneIndexFor(climbedMeters.toDouble())
          : 0;
    _lastMilestone = climbedMeters ~/ kMilestoneMeters;
    _milestonesPassed = building == null
        ? 0
        : kBuildingMilestones
              .where((m) => climbedMeters >= m * building.building.roofMeters)
              .length;
    _lastStretch = building != null && _inLastStretch(building, climbedMeters);
    _missionsAtStart = p.missions;
    _tracker = inTutorial ? null : MissionTracker(p.missions);

    _publishHud(force: true);
    coins.value = 0;
    boostCharge.value = 0;
    passedBest.value = false;
    combo.value = 0;
    countdown.value = 0;
    tutorialPrompt.value = null;

    // The menu plays its exit and then removes itself.
    overlays
      ..remove(overlayGameOver)
      ..remove(overlayPause)
      ..remove(overlaySecondWind)
      ..add(overlayHud);
    if (inTutorial) overlays.add(overlayTutorial);
    status.value = GameStatus.playing;
    // A new climb's music, whatever played before.
    feedback
      ..stopMusic(fade: kClimbFadeOut)
      ..climbMusic(_climbMix);
    _stopIdle();
    resumeEngine();
  }

  /// PLAY AGAIN: another climb of the same kind as the last.
  void playAgain() => startRun(weekly: lastResult?.weekly != null);

  /// This weekly climb, or null in a normal climb.
  WeeklyView? get weekly => _weekly;

  /// The height the sky and the building's lights follow: the night from
  /// the start in a Night Shift.
  double get skyMeters {
    final m = distance / kUnitsPerMeter;
    return _weekly?.twist.nightFromStart ?? false
        ? math.max(m, kNightShiftSkyMeters)
        : m;
  }

  /// How much dusk dims the wall and lights the windows (0 to 1): a
  /// building's own, or on the endless building the sky's at [skyMeters].
  double get night => look?.night ?? Sky.nightness(skyMeters);

  void pauseRun() {
    final s = status.value;
    if (s != GameStatus.playing && s != GameStatus.countdown) return;
    countdown.value = 0;
    status.value = GameStatus.paused;
    overlays.add(overlayPause);
    feedback.muffleMusic(true);
    // The engine stops: no frame will turn the hums off.
    _syncLoops();
    _syncDanger();
    pauseEngine();
  }

  /// Leaves the pause screen; the climb goes on after a 3-2-1.
  void resumeRun() {
    if (status.value != GameStatus.paused) return;
    overlays.remove(overlayPause);
    // The music stays muffled through the 3-2-1: GO opens it.
    _startCountdown();
    resumeEngine();
  }

  /// Leaves a paused run for the menu. The coins collected still count,
  /// and so does mission progress, but not as a finished climb.
  void quitRun() {
    if (status.value == GameStatus.paused) {
      _bank(missions: _tracker?.onRunEnd(stats));
    }
    goToMenu();
  }

  SkillLevels? _skillsReset;

  final _autopilot = Autopilot(kAutopilot);

  /// The skill levels the building just cleared had, once (the menu rolls
  /// them down to 0); null after, or when nothing was reset.
  SkillLevels? takeSkillsReset() {
    final r = _skillsReset;
    _skillsReset = null;
    return r;
  }

  /// The menu opens the city map as soon as it shows (NEXT BUILDING on
  /// the building-cleared screen); the menu clears it.
  bool mapOnMenu = false;

  /// Back to the menu; with [openMap] it opens the city map at once.
  void goToMenu({bool openMap = false}) {
    mapOnMenu = openMap;
    overlays
      ..remove(overlayHud)
      ..remove(overlayPause)
      ..remove(overlayGameOver)
      ..remove(overlaySecondWind)
      ..remove(overlayTutorial);
    _clearWorld();
    _tutorial = null;
    _tracker = null;
    _weekly = null;
    course = _currentBuilding();
    best = _recordBest;
    _roofFraming = 0;
    _applyFraming();
    tutorialPrompt.value = null;
    countdown.value = 0;
    distance = 0;
    glideTime = null;
    player.reset();
    _dressMenuClimber();
    status.value = GameStatus.menu;
    overlays.add(overlayMenu);
    // After a sting it waits for the sting's end; already on, it carries on.
    feedback.playMusic(Music.menu, fade: kQuitFadeIn);
    _startIdle();
    _loadMarkers();
  }

  void _clearWorld() {
    danger.reset();
    for (final e in world.children.query<Entity>()) {
      e.removeFromParent();
    }
    for (final d in world.children.query<Debris>()) {
      d.removeFromParent();
    }
    effects.clear();
    pops.clear();
  }

  /// The last finished run's place in the on-phone top 10, or null when
  /// it isn't in it (or wasn't saved).
  Future<int?> lastRunRank() async {
    final saved = await _savedRun;
    if (saved == null) return null;
    final top = await scores.topScores();
    final i = top.indexWhere(saved.isSameRun);
    return i < 0 ? null : i + 1;
  }

  /// Whether the name dialog opens for the last finished climb: once, with
  /// no name stored, for a climb in the on-phone top 10, never after the
  /// tutorial's climb (it would cover the first clear) and never on the
  /// coach mark's game over (asked at the next one instead). `topTen`: say
  /// "You made the top 10!" ([kNameTopTenMinEntries] climbs on the board).
  Future<({bool topTen})?> namePrompt() async {
    final r = lastResult;
    if (r == null || r.firstClimbEver || r.coachMark) return null;
    if (progress.value.playerName != null) return null;
    if (await lastRunRank() == null) return null;
    final entries = (await scores.topScores()).length;
    return (topTen: entries >= kNameTopTenMinEntries);
  }

  /// Stores the player's name and renames the on-phone entries made under
  /// the old one (or "Climber", before any name was given).
  Future<void> renamePlayer(String name) async {
    await progress.ready;
    final old = progress.value.playerName ?? ScoreEntry.defaultName;
    progress.setPlayerName(name);
    await _savedRun;
    if (old == name) return;
    for (final e in await scores.topScores()) {
      if (e.name == old) await scores.rename(e, name);
    }
    final saved = await _savedRun;
    if (saved != null && saved.name == old) {
      _savedRun = Future.value(saved.withName(name));
    }
    await _loadMarkers();
  }

  // ----------------------------------------------------- the idle menu

  /// On the menu only the climber's idle sway moves: tick it at a low rate
  /// instead of drawing at the display's full refresh rate.
  void _startIdle() {
    pauseEngine();
    _idleTicker?.cancel();
    _idleTicker = Timer.periodic(
      Duration(microseconds: (1e6 / kIdleFps).round()),
      (_) => stepEngine(stepTime: 1 / kIdleFps),
    );
  }

  void _stopIdle() {
    _idleTicker?.cancel();
    _idleTicker = null;
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    inForeground.value = state == AppLifecycleState.resumed;
    feedback.inBackground = state != AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      unawaited(feedback.wake());
      if (status.value == GameStatus.menu) _startIdle();
    } else {
      pauseRun();
      _stopIdle();
      // The app may be killed now: nothing earned so far is lost. On the
      // rooftop the climb is won: it ends now.
      if (status.value == GameStatus.rooftop) {
        _finishRun();
      } else if (_climbing) {
        _bank();
      }
    }
  }

  /// A climb is on, from the first move until its game-over.
  bool get _climbing => switch (status.value) {
    GameStatus.playing ||
    GameStatus.countdown ||
    GameStatus.paused ||
    GameStatus.secondWind ||
    GameStatus.dying => true,
    _ => false,
  };

  /// Banks what the climb earned since the last bank: coins, time and
  /// mission progress. A climb that ends with a fall also counts as one.
  /// [missions] default to the tracker's, as last checked.
  void _bank({
    FallCause? cause,
    bool cleared = false,
    List<Mission>? missions,
  }) {
    progress.recordRun(
      RunRecord(
        stats: stats,
        coins: coins.value - _bankedCoins,
        seconds: _runSeconds - _bankedSeconds,
        missions: missions ?? _tracker?.kept,
        cause: cause,
        cleared: cleared,
        building: buildingCourse?.index,
        pigeonsDucked: stats.pigeonsDucked - _bankedPigeons,
        gapsJumped: stats.gapsJumped - _bankedGaps,
      ),
    );
    _bankedCoins = coins.value;
    _bankedSeconds = _runSeconds;
    _bankedPigeons = stats.pigeonsDucked;
    _bankedGaps = stats.gapsJumped;
  }

  // --------------------------------------------------------------- input

  void moveLeft() => _shift(-1);
  void moveRight() => _shift(1);

  /// The player's moves count: playing, and not slipping off the wall.
  bool get _canMove => isPlaying && slipTime == null;

  void jump() {
    if (!_canMove || !player.jump()) return;
    feedback
      ..play(Sfx.jump)
      ..haptic(HapticLevel.light);
    _tutorialMove(TutorialMove.jump);
  }

  void duck() {
    if (!_canMove) return;
    player.duck();
    feedback
      ..play(Sfx.duck)
      ..haptic(HapticLevel.light);
    _tutorialMove(TutorialMove.duck);
  }

  void _shift(int dir) {
    if (!_canMove) return;
    // Into a gust's wind during its warning: lean and hold, never move.
    final gust = _activeGust;
    if (gust != null &&
        gust.phase == GustPhase.warning &&
        dir == -gust.pushDir) {
      if (!gust.held) {
        gust.held = true;
        player.leanInto(dir);
        feedback.haptic(HapticLevel.light);
      }
      return;
    }
    final from = player.laneVisual;
    // Against the building edge: a tiny shake, no haptic.
    if (!player.shiftLane(dir)) return;
    effects.puff(laneX(from), distance);
    feedback
      ..play(Sfx.leap)
      ..haptic(HapticLevel.light);
    _tutorialMove(TutorialMove.lane);
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      moveLeft();
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.keyD) {
      moveRight();
    } else if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.keyW ||
        k == LogicalKeyboardKey.space) {
      if (status.value == GameStatus.menu) {
        startRun();
      } else if (status.value == GameStatus.gameOver) {
        playAgain();
      } else {
        jump();
      }
    } else if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.keyS) {
      duck();
    } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
      status.value == GameStatus.paused ? resumeRun() : pauseRun();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // -------------------------------------------------------------- update

  @override
  void update(double dt) {
    // Long frames (app resumed, debugger) would teleport through obstacles.
    dt = math.min(dt, 1 / 30);
    final realDt = this.realDt = dt;
    _flash.tick(realDt);
    final scale = _warp.step(realDt);
    // The countdown holds the world still.
    final gameDt = status.value == GameStatus.countdown ? 0.0 : dt * scale;
    elapsed += gameDt;

    switch (status.value) {
      case GameStatus.playing:
        _runSeconds += realDt;
        _updatePlaying(gameDt);
        _updateTutorial(realDt);
        if (_weeklyBannerDue && _runSeconds >= kWeeklyBannerDelay) {
          _weeklyBannerDue = false;
          _events.add(WeeklyStarted(_weekly!.twist));
        }
        if (_spareHelmetDue && _runSeconds >= kWeeklyBannerDelay) {
          _wearSpareHelmet();
        }
        _updateGlide(realDt);
      case GameStatus.countdown:
        _updateCountdown(realDt);
      case GameStatus.rooftop:
        _updateRooftop(realDt);
      case GameStatus.dying:
        final before = _dyingTimer;
        _dyingTimer += realDt;
        // After the hit-stop's bonk, the whistle over the slow motion.
        if (before < kHitStopTime && _dyingTimer >= kHitStopTime) {
          feedback.play(Sfx.fallWhistle);
        }
        if (_dyingTimer >= kSecondWindDelay && _canOfferSecondWind) {
          _offerSecondWind();
        } else if (_dyingTimer >= kDeathDelay) {
          _finishRun();
        }
      case GameStatus.menu:
      case GameStatus.paused:
      case GameStatus.secondWind:
      case GameStatus.gameOver:
        break;
    }

    _updateFraming(realDt);
    _updateCamera(realDt);
    _syncLoops();
    super.update(gameDt);
    // After the hazards, so a warning is heard the frame it is offered.
    _syncDanger();
  }

  /// The hazards' warnings are heard only while the climb moves, and not
  /// in the rocket (it smashes them).
  void _syncDanger() => danger.endFrame(elapsed, heard: isPlaying);

  /// The rocket and magnet hum while they last, in a climb that moves; the
  /// rocket's pitch follows the climb's speed.
  void _syncLoops() {
    final moving = status.value == GameStatus.playing;
    feedback
      ..loop(
        SfxLoop.rocket,
        on: moving && isBoosting,
        pitch: rocketLoopPitch(speed),
      )
      ..loop(SfxLoop.magnet, on: moving && player.magnetTime > 0);
  }

  /// Eases the climber between the menu and climb positions; jumps with
  /// reduce motion. The rooftop's own move is [_updateRooftop]'s.
  void _updateFraming(double realDt) {
    final target = status.value == GameStatus.menu ? 0.0 : 1.0;
    if (_framing == target) return;
    final step = reduceMotion ? 1.0 : realDt / kMenuCameraTime;
    _framing = target > _framing
        ? math.min(target, _framing + step)
        : math.max(target, _framing - step);
    _applyFraming();
  }

  void _updatePlaying(double dt) {
    final slip = slipTime;
    if (slip != null) {
      // Out of grip: hanging by one hand, the climb slows to a stop.
      final t = slip + dt;
      slipTime = t;
      speed =
          _slipSpeed *
          (1 - Curves.easeOut.transform((t / kGripSlipTime).clamp(0, 1)));
    } else {
      final m = distance / kUnitsPerMeter;
      var s = course.speedAt(m) * _glideSpeedShare;
      if (player.isAirborne) s *= skills.jumpSpeedFactor;
      if (isBoosting) s *= kBoostSpeedFactor;
      // Smooth speed changes so boosts ease in and out.
      speed += (s - speed) * math.min(1, dt * 6);
    }
    distance += speed * dt;
    final roof = course.roofHeight;
    // The roof comes first: reaching it with an empty grip is a clear.
    if (roof != null && distance >= roof) {
      _reachRoof(roof);
      return;
    }
    if (slipTime case final t? when t >= kGripSlipTime) {
      _die(FallCause.grip);
      return;
    }
    if (slipTime == null && hasGrip) _drainGrip(speed * dt);
    if (_invulnerable > 0) _invulnerable -= dt;

    if (!passedBest.value && best > 0 && climbedMeters > best) {
      passedBest.value = true;
      _events.add(const NewBestReached());
      feedback
        ..play(Sfx.newBest)
        ..haptic(HapticLevel.medium);
    }
    if (climbedMeters != stats.meters) _onMeters(climbedMeters);

    final c = _combo.valueAt(elapsed);
    if (c != combo.value) combo.value = c;
    final ridden = _gustRiddenAt;
    if (ridden != null && elapsed >= ridden) {
      _gustRiddenAt = null;
      stats.gustsRidden++;
      _checkMissions();
    }

    _spawnAhead();
    final boostBefore = player.boostTime;
    final magnetBefore = player.magnetTime;
    final wasSliding = player.isSliding;
    final wasJumping = player.jumpTime > 0;
    final big = _bigJump;
    if (big != null && !big.released && distance >= big.until) {
      big.released = true;
      player.holdJump = false;
    }
    player.tick(dt);
    if (big != null && big.released && player.jumpTime <= 0) _landBigJump();
    _powerUpSounds(boostBefore, magnetBefore);
    // A leap ends on the wall only if not in the air (a leap mid-jump
    // lands with the jump).
    final landed =
        wasSliding && !player.isSliding && !player.isAirborne ||
        wasJumping && player.jumpTime == 0;
    if (landed && !isBoosting) feedback.play(Sfx.grab);
    if (boostBefore > 0 && !isBoosting) {
      _invulnerable = math.max(_invulnerable, kBoostGraceTime);
    }
    _hudClock += dt;
    _publishHud();
    // Slipping, nothing more can happen but the fall.
    if (slipTime == null) {
      // Debug builds only: the climber plays itself (`AUTOPILOT`).
      if (kAutopilot != AutopilotMode.off && isPlaying) _autopilot.drive(this);
      _checkCollisions(dt);
    }
  }

  // ------------------------------------------------------------- the grip

  /// The grip drains by [climbed] (world units) of its capacity.
  void _drainGrip(double climbed) {
    if (gripFrozen) return;
    grip = math.max(0, grip - climbed / _gripCapacity);
    if (grip < kGripLowShare && !_gripLowSaid) {
      _gripLowSaid = true;
      _events.add(const GripLow());
      feedback.play(Sfx.tired);
    }
    if (grip <= 0) _startSlip();
  }

  /// The grip is empty: the hands slip, then the fall.
  void _startSlip() {
    slipTime = 0;
    _slipSpeed = speed;
    _bigJump = null;
    player.hang();
    _publishHud(force: true);
  }

  /// A coin gives back the grip of [kGripMetersPerCoin] of climb.
  void _refillGrip() {
    if (!hasGrip || slipTime != null) return;
    grip = math.min(
      1,
      grip + kGripMetersPerCoin * kUnitsPerMeter / _gripCapacity,
    );
  }

  /// The warning [kPowerUpWarnTime] s before the rocket or the magnet ends,
  /// and their end, from what was left before this step.
  void _powerUpSounds(double boostBefore, double magnetBefore) {
    final boost = player.boostTime;
    final magnet = player.magnetTime;
    if (boostBefore > kPowerUpWarnTime && boost <= kPowerUpWarnTime ||
        magnetBefore > kPowerUpWarnTime && magnet <= kPowerUpWarnTime) {
      feedback.play(Sfx.powerUpEnding);
    }
    if (boostBefore > 0 && boost == 0) {
      feedback
        ..play(Sfx.rocketEnd)
        ..rocketMusic(false);
    }
    if (magnetBefore > 0 && magnet == 0) feedback.play(Sfx.magnetEnd);
  }

  /// Copies the run's state to the HUD, at most [kHudUpdatesPerSecond]
  /// times a second unless [force]d.
  void _publishHud({bool force = false}) {
    if (!force && _hudClock < 1 / kHudUpdatesPerSecond) return;
    _hudClock = 0;
    meters.value = climbedMeters;
    // The Spare helmet shows in the HUD when it pops in.
    hasShield.value = player.hasShield && !_spareHelmetDue;
    magnetLeft.value = player.magnetTime;
    boostLeft.value = player.boostTime;
    gripPercent.value = hasGrip ? (grip * 100).floor() : null;
  }

  void _spawnAhead() {
    final events = spawner.generateUpTo(
      topHeight + kFloorHeight * kSpawnAheadFloors,
    );
    for (var i = 0; i < events.length; i++) {
      final e = events[i];
      final entity = _entityFor(e);
      world.add(entity);
      final step = e.tutorialStep;
      if (step != null && _tutorialEntity[step] == null) {
        _tutorialEntity[step] = entity;
        _tutorialRowH[step] = e.height;
      }
    }
  }

  Entity _entityFor(SpawnEvent e) => switch (e.kind) {
    SpawnKind.shutters ||
    SpawnKind.acUnit ||
    SpawnKind.balcony => Blocker(e.kind, e.lane, e.height),
    SpawnKind.gap => Gap(e.lane, e.height, floors: e.floors),
    SpawnKind.potThrower => PotThrower(
      e.lane,
      e.height,
      followsClimber: e.tutorialStep != null,
    ),
    SpawnKind.pigeon => Pigeon(e.height, fromLeft: e.fromLeft),
    SpawnKind.cradle => Cradle(e.lane, e.height, right: e.fromLeft),
    SpawnKind.gust => Gust(e.height, fromLeft: e.fromLeft),
    SpawnKind.neonSign => NeonSign(e.lane, e.height, phase: e.phase),
    SpawnKind.powerLine => PowerLine(e.height),
    SpawnKind.spaceJunk => SpaceJunk(e.lane, e.height),
    SpawnKind.coin => Coin(e.lane, e.height),
    SpawnKind.helmet => PowerUp(PowerUpKind.helmet, e.lane, e.height),
    SpawnKind.magnet => PowerUp(PowerUpKind.magnet, e.lane, e.height),
    SpawnKind.rocket => PowerUp(PowerUpKind.rocket, e.lane, e.height),
  };

  void _checkCollisions(double dt) {
    final left = player.hitLeft;
    final top = player.hitTop;
    final right = player.hitRight;
    final bottom = player.hitBottom;
    final entities = world.children.query<Entity>();
    for (var i = 0; i < entities.length; i++) {
      final e = entities.elementAt(i);
      if (e.isRemoving || !e.isActive) continue;
      if (e is Coin && player.magnetTime > 0) e.attractTo(player, dt);
      if (e is Hazard) {
        final Hazard hazard = e;
        if (!hazard.reached && hazard.reaches(player)) {
          hazard.reached = true;
          _judgeDodge(hazard);
        }
        if (hazard is NeonSign &&
            hazard.passingDark &&
            hazard.isBehind(player)) {
          // Passed under it dark, unhurt.
          hazard.passingDark = false;
          stats.neonDarkPassed++;
          _checkMissions();
        }
      }
      if (!e.overlaps(left, top, right, bottom)) continue;

      if (e is Pickup) {
        e.collect(this);
        continue;
      }
      if (e is! Hazard) continue;
      final Hazard hazard = e;
      if (!hazard.hits(player)) continue;
      // Lit while the climber is under it: not a dark pass.
      if (hazard is NeonSign) hazard.passingDark = false;

      if (isBoosting || _invulnerable > 0) {
        if (isBoosting) _smash(e);
        continue;
      }
      if (inTutorial) {
        _tutorialHit(e);
        continue;
      }
      if (kAutopilot != AutopilotMode.off && _autopilot.forgives(hazard)) {
        _smash(e);
        continue;
      }
      if (hazard is Pigeon && skills.rollsDodge(_rng)) {
        hazard.dodged = true;
        _autoDodge();
        continue;
      }
      // A gap too far is Strength's gate: no helmet or glide saves it,
      // and both are kept.
      final gate = hazard.cause == FallCause.tooFar;
      if (player.hasShield && !gate) {
        _breakShield(e);
        continue;
      }
      if (glidesLeft.value > 0 && !gate) {
        _glide(e);
        continue;
      }
      _die(hazard.cause);
      return;
    }
  }

  void _smash(Entity e) {
    world.add(Debris.burst(e.x0, e.screenY, e.debrisColor, _rng));
    addShake(0.25);
    e.removeFromParent();
  }

  void _breakShield(Entity hazard) {
    player.hasShield = false;
    _invulnerable = kShieldGraceTime;
    stats.helmetsUsed++;
    _smash(hazard);
    world.add(
      Debris.burst(
        player.centerX,
        playerScreenY - 26,
        Palette.helmet,
        _rng,
        count: 6,
      ),
    );
    effects.shieldRing();
    _warp.hitStop(kShieldHitStopTime);
    pops.show('SAVED!', color: Palette.shieldBreak);
    feedback
      ..play(Sfx.helmetBreak)
      ..haptic(HapticLevel.heavy);
    _checkMissions();
  }

  // ------------------------------------------------- dodges, close calls

  /// A hazard just reached the climber's height: was it dodged, and late?
  void _judgeDodge(Hazard hazard) {
    if (isBoosting) return;
    switch (hazard.dodge) {
      case Dodge.lane:
        if (hazard.coversLane(player.lane)) {
          // Under a dark neon sign on its column: counted once passed.
          if (hazard is NeonSign && !hazard.isLit) hazard.passingDark = true;
          return;
        }
        if (hazard is Pot) stats.potsDodged++;
        if (hazard.coversLane(player.previousLane)) {
          _maybeCloseCall(Dodge.lane, player.lastLaneChangeAt);
        }
      case Dodge.jump:
        if (!hazard.coversLane(player.lane) || player.jumpTime <= 0) return;
        if (hazard is Gap && hazard.isLong) {
          if (!skills.clears(hazard.floors)) {
            // The jump plays out and lands on its bare wall.
            hazard.tooFar = true;
            return;
          }
          stats.gapsJumped++;
          _startBigJump(hazard);
          break;
        }
        stats.gapsJumped++;
        if (hazard is PowerLine) {
          effects.sparkles(player.centerX, distance - kPlayerHeight / 2);
        }
        _maybeCloseCall(Dodge.jump, player.lastJumpAt);
      case Dodge.duck:
        if (!player.isDucking) return;
        stats.pigeonsDucked++;
        _maybeCloseCall(
          Dodge.duck,
          player.lastDuckAt,
          factor: hazard is Pigeon
              ? _weekly?.twist.pigeonCloseCallFactor ?? 1
              : 1,
        );
    }
    _checkMissions();
  }

  /// [factor]: what the week's twist multiplies the reward by.
  /// Whether a dodge at [dodgedAt] was late enough, with Agility's
  /// windows.
  bool _isLate(Dodge dodge, double dodgedAt) =>
      isCloseCall(dodge, elapsed - dodgedAt, factor: skills.closeCallFactor);

  /// A close call's combo, stats and coins (with Income); its combo.
  ({int combo, int reward}) _countCloseCall({int factor = 1}) {
    final c = _combo.register(elapsed);
    final base = kCloseCallCoinsPerCombo * c * factor;
    final reward = _withIncome(base);
    stats
      ..closeCalls += 1
      ..maxCombo = math.max(stats.maxCombo, c);
    _closeCallCoins += reward;
    _addCoins(reward);
    // The rocket charges as before Income: Income is coins only.
    _chargeBoost(base);
    combo.value = c;
    return (combo: c, reward: reward);
  }

  void _maybeCloseCall(Dodge dodge, double dodgedAt, {int factor = 1}) {
    if (inTutorial || !_isLate(dodge, dodgedAt)) return;
    final counted = _countCloseCall(factor: factor);
    final c = counted.combo;
    final reward = counted.reward;
    if (c == 1) {
      pops.show('CLOSE CALL!', color: Palette.uiCream, sub: '+$reward');
    } else {
      pops.show('×$c', color: Palette.uiGold, size: 26, sub: '+$reward');
    }
    final at = camera.localToGlobal(pops.subCentre);
    _events.add(CloseCallMade(c, reward, Offset(at.x, at.y)));
    feedback
      ..play(Sfx.closeCall)
      ..haptic(HapticLevel.light);
  }

  // ---------------------------------------------------- long gaps, dodges

  /// Takes off over a long gap Strength clears: the jump holds at the top
  /// of its arc until past the gap, then lands ([_landBigJump]).
  void _startBigJump(Gap gap) {
    _bigJump = _BigJump(
      floors: gap.floors,
      until: gap.topEdge + kPlayerHeight / 2,
      late: !inTutorial && _isLate(Dodge.jump, player.lastJumpAt),
    );
    player.holdJump = true;
    effects
      ..puff(player.centerX - 10, distance)
      ..puff(player.centerX + 10, distance);
  }

  /// Landed after a long gap: BIG JUMP! and its coins; a late take-off is
  /// a close call too (its combo, without its pop).
  void _landBigJump() {
    final big = _bigJump!;
    _bigJump = null;
    final coins = kBigJumpCoinsPerFloor * big.floors;
    _bigJumpCoins += coins;
    _addCoins(coins);
    final closeCall = big.late ? _countCloseCall().reward : 0;
    pops.show('BIG JUMP!', color: Palette.uiGold, size: 26, sub: '+$coins');
    final at = camera.localToGlobal(pops.subCentre);
    _events.add(BigJumpMade(coins + closeCall, Offset(at.x, at.y)));
    feedback
      ..play(Sfx.closeCall)
      ..haptic(HapticLevel.medium);
    _checkMissions();
  }

  /// Agility ducks a pigeon by itself: DODGE!, no close call, no haptic.
  void _autoDodge() {
    player.dodgeDuck();
    pops.show('DODGE!', color: Palette.uiCream);
    feedback.play(Sfx.leap, volume: kAutoDodgeLeapVolume);
  }

  /// [n] coins with Income's multiplier (pickups, close calls, milestones
  /// and the roof; never missions, trophies, daily or weekly coins).
  int _withIncome(int n) => (n * skills.incomeFactor).round();

  // -------------------------------------------------------- zone hazards

  /// A zone hazard's telegraph started: the hint pill, on the first
  /// [kHazardHintMeetings] meetings, never in the tutorial or the rocket.
  void onTelegraph(Telegraphed e) {
    if (inTutorial || isBoosting) return;
    final hazard = e.zoneHazard;
    final shown = _hintsShown[hazard] ?? 0;
    if (shown >= kHazardHintMeetings) return;
    _hintsShown[hazard] = shown + 1;
    progress.countHazardHint(hazard);
    _events.add(HazardHintShown(hazard, () => e.isPast || !e.isMounted));
  }

  /// A gust is about to warn. False when another one is on, or its push
  /// would put the climber near a hazard: then it is never shown.
  bool beginGust(Gust gust) {
    if (_activeGust != null) return false;
    final target = player.lane + gust.pushDir;
    if (target >= 0 &&
        target < kLaneCount &&
        !_pushIsSafe(target, distance + speed * kGustWarnTime)) {
      return false;
    }
    _activeGust = gust;
    // From the side it blows from.
    danger.say(gust, Sfx.gust, pan: -gust.pushDir * kDangerPan);
    return true;
  }

  /// The end of a gust's warning: it pushes the climber one column, unless
  /// held (STEADY!), at the downwind edge, or the push is no longer safe
  /// because the climber moved: then they lean by themselves.
  void gustBlows(Gust gust) {
    final into = -gust.pushDir;
    final target = player.lane + gust.pushDir;
    final holdPan = dangerPan(player.centerX);
    if (gust.held) {
      pops.show('STEADY!');
      danger.say(gust, Sfx.gustHold, pan: holdPan);
      feedback.haptic(HapticLevel.light);
    } else if (target < 0 ||
        target >= kLaneCount ||
        !_pushIsSafe(target, distance)) {
      player.leanInto(into);
      danger.say(gust, Sfx.gustHold, pan: holdPan);
    } else {
      effects.puff(player.centerX, distance);
      player.pushLane(gust.pushDir);
      _lastPushAt = elapsed;
      // Toward where it pushes.
      danger.say(gust, Sfx.gustPush, pan: gust.pushDir * kDangerPan);
      feedback.haptic(HapticLevel.medium);
    }
    _gustRiddenAt = elapsed + kGustBlameTime;
  }

  void gustOver(Gust gust) {
    if (_activeGust == gust) _activeGust = null;
    player.stopLeaning();
  }

  /// No hazard on column [lane] within [kGustSafeFloors] floors of the
  /// height [at]; nothing falling down it from above either.
  bool _pushIsSafe(int lane, double at) {
    const safe = kGustSafeFloors * kFloorHeight;
    for (final e in world.children.query<Entity>()) {
      if (e.isRemoving || !e.hasHazardArt) continue;
      final covers = e is Hazard ? e.coversLane(lane) : e.lane == lane;
      if (!covers) continue;
      final gap = e.h - at;
      final falling = e is Pot || e is SpaceJunk || e is PotThrower;
      if (falling ? gap > -safe && gap < 4 * safe : gap.abs() < safe) {
        return false;
      }
    }
    return true;
  }

  /// A power-up was picked up (trophies count the climbs without).
  void countPowerUp(PowerUpKind kind) {
    stats.powerUpsPicked++;
    if (kind == PowerUpKind.helmet) stats.helmetsPicked++;
  }

  // ------------------------------------------------- zones, milestones

  void _onMeters(int m) {
    stats.meters = m;
    final building = buildingCourse;
    if (building != null) stats.roofPercent = building.building.percentOf(m);
    final zone = building == null ? zoneIndexFor(m.toDouble()) : 0;
    final milestone = building == null ? null : _milestoneAt(building, m);
    if (milestone != null) {
      _payMilestone(building!, milestone, m);
    } else if (building != null && m >= building.building.roofMeters) {
      // The roof is its own moment.
    } else if (zone > stats.zoneIndex) {
      stats.zoneIndex = zone;
      final reward = kZoneCoinsPerIndex * zone;
      _zoneCoins += reward;
      _addCoins(reward);
      _lastMilestone = m ~/ kMilestoneMeters;
      _events.add(ZoneReached(zone, kZones[zone].startMeters, reward));
      feedback
        ..play(Sfx.zone)
        ..haptic(HapticLevel.medium)
        ..climbMusic(_climbMix);
    } else if (m ~/ kMilestoneMeters > _lastMilestone) {
      _lastMilestone = m ~/ kMilestoneMeters;
      pops.show('${_lastMilestone * kMilestoneMeters}m', size: 17);
      feedback
        ..play(Sfx.milestone)
        ..haptic(HapticLevel.light);
    }
    if (building != null && !_lastStretch && _inLastStretch(building, m)) {
      _lastStretch = true;
      feedback.climbMusic(_climbMix);
    }
    _checkWeeklyGoals(m);
    _checkMissions();
  }

  static bool _inLastStretch(BuildingCourse c, int m) =>
      m >= kLastStretchShare * c.building.roofMeters;

  /// What the climb music plays now: a building's by its milestones and
  /// last stretch, the Weekly Climb's by its zone.
  ClimbMix get _climbMix {
    final c = buildingCourse;
    return c == null
        ? ClimbMix.zone(stats.zoneIndex)
        : ClimbMix.building(
            c.index,
            milestones: _milestonesPassed,
            lastStretch: _lastStretch,
          );
  }

  /// The building milestone [m] passes (an index in
  /// [kBuildingMilestones]), or null.
  int? _milestoneAt(BuildingCourse c, int m) {
    final i = _milestonesPassed;
    if (i >= kBuildingMilestones.length) return null;
    return m >= kBuildingMilestones[i] * c.building.roofMeters ? i : null;
  }

  void _payMilestone(BuildingCourse c, int i, int m) {
    _milestonesPassed = i + 1;
    final reward = _withIncome(c.milestoneCoins);
    _milestoneCoins += reward;
    _addCoins(reward);
    // It stands in for a "100m" pop on the same meter.
    _lastMilestone = m ~/ kMilestoneMeters;
    _events.add(MilestoneReached(i, c.building.metersToRoof(m), reward));
    feedback
      ..play(Sfx.zone)
      ..haptic(HapticLevel.medium)
      ..climbMusic(_climbMix);
  }

  // ------------------------------------------------------------- the roof

  /// The roof: the climb is won. The world stops, every input is ignored,
  /// and the rooftop plays out ([_updateRooftop]).
  void _reachRoof(double roof) {
    if (inTutorial) _endTutorial();
    distance = roof;
    _roofSpeed = speed;
    if (climbedMeters != stats.meters) _onMeters(climbedMeters);
    _publishHud(force: true);
    status.value = GameStatus.rooftop;
    _roofTime = 0;
    _roofLanded = false;
    _roofLeaveAt = null;
    _roofFrom = distance;
    _roofStand = roof + look!.standHeight(player.lane) + kPlayerHeight / 2;
    _activeGust = null;
    _gustRiddenAt = null;
    slipTime = null;
    _bigJump = null;
    combo.value = 0;
    _combo.reset();
    _warp.reset();
    player.arrive();
  }

  void _updateRooftop(double realDt) {
    _roofTime += realDt;
    final t = _roofTime;
    // The climb brakes to a stop, the view coasting a little past the
    // roof; the pull-up then eases from there onto the rooftop.
    final brake = (t / kRoofBrakeTime).clamp(0.0, 1.0);
    speed = _roofSpeed * (1 - Curves.easeOut.transform(brake));
    _roofFrom += speed * realDt;
    final pull = ((t - kRoofPullUpStart) / (kRoofLandTime - kRoofPullUpStart))
        .clamp(0.0, 1.0);
    distance =
        _roofFrom +
        (_roofStand - _roofFrom) * Curves.easeOutCubic.transform(pull);
    _roofFraming = (t / kRoofCameraTime).clamp(0.0, 1.0);
    _applyFraming();
    if (!_roofLanded && t >= kRoofLandTime) _land();
    if (_roofLeaveAt == null && t >= kRoofClearedTime - kHudFadeTime) {
      _leaveRooftop();
    }
    if (_roofLeaveAt case final at? when t >= at) _finishRun();
  }

  /// The HUD fades out, then the building-cleared screen shows.
  void _leaveRooftop() {
    _roofLeaveAt = _roofTime + kHudFadeTime;
    hudLeaving.value = true;
  }

  /// On the rooftop: the cheer, ROOFTOP! and the roof bonus.
  void _land() {
    _roofLanded = true;
    player.cheer(squash: !reduceMotion);
    final reward = _withIncome(buildingCourse!.roofCoins);
    _roofCoins = reward;
    _addCoins(reward);
    final c = buildingCourse!;
    stats.clearedBuilding = c.number;
    if (c.number == kStage1.length) stats.clearedStage = c.building.stage;
    _events.add(RoofReached(reward));
    // The climb is won: the biggest fanfare.
    feedback
      ..fanfare()
      ..haptic(HapticLevel.heavy);
    _checkMissions();
  }

  /// A tap on the rooftop after the landing: straight to the
  /// building-cleared screen.
  void skipRooftop() {
    if (status.value != GameStatus.rooftop || !_roofLanded) return;
    if (_roofLeaveAt == null) _leaveRooftop();
  }

  /// Each weekly goal is paid once a week: coins to the climb, or the
  /// week's badge; never in a week older than one already played.
  void _checkWeeklyGoals(int m) {
    final w = _weekly;
    if (w == null || w.closed) return;
    for (var i = 0; i < kWeeklyGoals.length; i++) {
      final goal = kWeeklyGoals[i];
      if (m < goal.meters || !_weeklyGoals.add(i)) continue;
      if (!progress.reachWeeklyGoal(w.week, i)) continue;
      _weeklyCoins += goal.coins;
      _addCoins(goal.coins);
      _events.add(WeeklyGoalReached(goal, w.week));
      feedback
        ..play(Sfx.mission)
        ..haptic(HapticLevel.medium);
    }
  }

  void _checkMissions() {
    _checkTrophies();
    final tracker = _tracker;
    if (tracker == null) return;
    final done = tracker.check(stats);
    for (var i = 0; i < done.length; i++) {
      _events.add(
        MissionCompleted(
          done[i],
          building: building?.name ?? progress.value.building.name,
        ),
      );
      feedback
        ..play(Sfx.mission)
        ..haptic(HapticLevel.medium);
    }
  }

  /// Trophies this climb earned: unlocked in the store at once (never
  /// paid twice), their coins added to the climb's, a toast each.
  void _checkTrophies() {
    final open = _climbTrophies;
    if (open == null || inTutorial) return;
    for (var t = open.takeMet(stats); t != null; t = open.takeMet(stats)) {
      if (!progress.unlockTrophy(t)) continue;
      _trophyCoins += t.coins;
      _addCoins(t.coins);
      _events.add(TrophyUnlocked(t));
      feedback
        ..play(Sfx.trophy)
        ..haptic(HapticLevel.medium);
    }
  }

  // ------------------------------------------------------------- pickups

  void _addCoins(int n) {
    coins.value += n;
    stats.coins += n;
  }

  void collectCoin() {
    feedback.coin();
    // Gold Rush: each coin counts 1.5, Income up to 2, credited in whole
    // coins.
    _coinCredit += (_weekly?.twist.coinFactor ?? 1) * skills.incomeFactor;
    _refillGrip();
    final n = _coinCredit.floor();
    _coinCredit -= n;
    _coinsPicked += n;
    _addCoins(n);
    _chargeBoost(1);
    _checkMissions();
  }

  /// Coins collected (and close-call coins) charge the rocket.
  void _chargeBoost(int n) {
    if (isBoosting || !tuning.rocket) return;
    _coinsTowardBoost += n;
    boostCharge.value = math.min(1, _coinsTowardBoost / tuning.coinsForBoost);
    if (_coinsTowardBoost >= tuning.coinsForBoost) {
      _coinsTowardBoost = 0;
      boostCharge.value = 0;
      startBoost();
    }
  }

  void startBoost() {
    player.boostTime = tuning.boostTime;
    stats.boosts++;
    _events.add(const RocketFired());
    feedback
      ..play(Sfx.rocketStart)
      ..haptic(HapticLevel.medium)
      ..rocketMusic(true);
    _checkMissions();
  }

  void giveShield() {
    player.hasShield = true;
    feedback
      ..play(Sfx.helmetGet)
      ..haptic(HapticLevel.medium);
  }

  void giveMagnet() {
    player.magnetTime = tuning.magnetTime;
    feedback
      ..play(Sfx.magnet)
      ..haptic(HapticLevel.medium);
  }

  // ----------------------------------------------------------------- gear

  /// The Spare helmet's pop-in, once the start transition is over.
  void _wearSpareHelmet() {
    _spareHelmetDue = false;
    player.shine();
    final first = !progress.value.spareHelmetTold;
    if (first) progress.markSpareHelmetTold();
    _events.add(SpareHelmetOn(firstTime: first));
    _publishHud(force: true);
    feedback
      ..play(Sfx.helmetGet)
      ..haptic(HapticLevel.light);
  }

  /// The Glider turns the hit by [hazard] into a glide back to the wall:
  /// the hazard bursts, GLIDE!, then a while of invulnerability.
  void _glide(Entity hazard) {
    glidesLeft.value--;
    _smash(hazard);
    _warp.hitStop(kGlideHitStopTime);
    glideTime = 0;
    _bigJump = null;
    player.holdJump = false;
    // Game time stops for the hit-stop: the rest of the glide, then the
    // blink.
    _invulnerable = math.max(
      _invulnerable,
      kGlideFoldTime - kGlideHitStopTime + kGlideInvulnerableTime,
    );
    pops.show('GLIDE!', color: Palette.helmetWhite, size: 26);
    _events.add(Glided(glidesLeft.value));
    feedback
      ..play(Sfx.glide)
      ..haptic(HapticLevel.medium);
  }

  void _updateGlide(double realDt) {
    final t = glideTime;
    if (t == null) return;
    final next = t + realDt;
    if (next >= kGlideFoldTime) {
      glideTime = null;
      player.landGlide(blink: kGlideInvulnerableTime, squash: !reduceMotion);
    } else {
      glideTime = next;
    }
  }

  /// The share of its speed the climb keeps while gliding: down to
  /// [kGlideSlowShare] and back between the wing opening and folding.
  double get _glideSpeedShare {
    final t = glideTime;
    if (t == null || t < kGlideHitStopTime || t > kGlideTime) return 1;
    final u = (t - kGlideHitStopTime) / (kGlideTime - kGlideHitStopTime);
    final there = Curves.easeInOut.transform(u < 0.5 ? 2 * u : 2 - 2 * u);
    return 1 - (1 - kGlideSlowShare) * there;
  }

  // --------------------------------------------------------------- death

  void _die(FallCause cause) {
    // The gust never hits by itself: a hit just after its push is its doing.
    deathCause =
        cause != FallCause.grip && elapsed - _lastPushAt <= kGustBlameTime
        ? FallCause.gust
        : cause;
    _bigJump = null;
    if (cause == FallCause.tooFar) {
      // Landed on bare wall: the hands scrape.
      effects
        ..puff(player.centerX - 12, distance + kPlayerHeight / 2)
        ..puff(player.centerX + 12, distance + kPlayerHeight / 2);
    }
    _gustRiddenAt = null;
    // The HUD stops at the exact height the climb scores.
    _publishHud(force: true);
    status.value = GameStatus.dying;
    _dyingTimer = 0;
    combo.value = 0;
    _combo.reset();
    player.die();
    // Hit-stop, then a flash and slow motion while the climber falls.
    _warp.hitStop(kHitStopTime);
    addShake(0.5);
    if (!reduceMotion) {
      _flash.flash(kDeathFlashOpacity, kDeathFlashTime);
      _warp.deathSlowMo();
    }
    feedback
      ..play(Sfx.crash)
      ..haptic(HapticLevel.heavy)
      ..fallMusic();
  }

  /// The climb's coins a checkpoint hasn't banked yet.
  int get _unbankedCoins => coins.value - _bankedCoins;

  /// Banked coins first, then the climb's.
  int get _balance => progress.value.coins + _unbankedCoins;

  /// Supporters always get the offer; others when they can pay or watch.
  bool get _canOfferSecondWind =>
      !_usedSecondWind &&
      !inTutorial &&
      climbedMeters >= kSecondWindMinMeters &&
      progress.isLoaded &&
      (progress.value.supporter ||
          _balance >= kSecondWindCost ||
          ads.ready.value);

  void _offerSecondWind() {
    final free = progress.value.supporter;
    secondWindOffer = SecondWindOffer(
      meters: climbedMeters,
      best: best,
      building: building,
      balance: _balance,
      video: !free && ads.ready.value,
      free: free,
    );
    _usedSecondWind = true;
    status.value = GameStatus.secondWind;
    overlays.add(overlaySecondWind);
    feedback.secondWindMusic();
    pauseEngine();
  }

  /// Carries on after a 3-2-1: for free after the Second Wind video or for
  /// a supporter, else paying its cost. False when there is no offer open
  /// or it can't be paid.
  bool acceptSecondWind() {
    if (status.value != GameStatus.secondWind) return false;
    final free = _secondWindEarned || progress.value.supporter;
    if (!free) {
      final fromBank = math.min(kSecondWindCost, progress.value.coins);
      final fromRun = kSecondWindCost - fromBank;
      if (fromRun > _unbankedCoins) return false;
      if (fromBank > 0 && !progress.spend(fromBank)) return false;
      coins.value -= fromRun;
    }
    overlays.remove(overlaySecondWind);
    _clearAroundClimber();
    _warp.reset();
    if (deathCause == FallCause.grip) {
      // Back on the wall with some grip; "Grip low" may be said again.
      grip = kSecondWindGrip;
      slipTime = null;
      _gripLowSaid = false;
    }
    player.revive(kSecondWindInvulnerableTime);
    _invulnerable = kSecondWindInvulnerableTime;
    feedback.continueMusic();
    _startCountdown();
    resumeEngine();
    return true;
  }

  /// The Second Wind video, once per climb. When it is [VideoResult.earned]
  /// the next [acceptSecondWind] is free.
  Future<VideoResult> watchSecondWindVideo() async {
    if (status.value != GameStatus.secondWind || _secondWindEarned) {
      return VideoResult.failed;
    }
    final result = await watchVideo();
    if (result == VideoResult.earned) _secondWindEarned = true;
    return result;
  }

  void declineSecondWind() {
    if (status.value != GameStatus.secondWind) return;
    overlays.remove(overlaySecondWind);
    _finishRun();
  }

  /// Every hazard from one floor below to three floors above the climber
  /// bursts into debris.
  void _clearAroundClimber() {
    final low = distance - kSecondWindClearBelowFloors * kFloorHeight;
    final high = distance + kSecondWindClearAboveFloors * kFloorHeight;
    for (final e in world.children.query<Entity>()) {
      if (e.hasHazardArt && e.h >= low && e.h <= high) _smash(e);
    }
  }

  void _startCountdown() {
    status.value = GameStatus.countdown;
    _countdownLeft = kCountdownBeats * kCountdownBeatTime;
    _beat(kCountdownBeats);
  }

  void _updateCountdown(double realDt) {
    _countdownLeft -= realDt;
    final beat = (_countdownLeft / kCountdownBeatTime).ceil();
    if (beat <= 0) {
      countdown.value = 0;
      status.value = GameStatus.playing;
      feedback
        ..play(Sfx.go)
        ..muffleMusic(false);
    } else if (beat != countdown.value) {
      _beat(beat);
    }
  }

  void _beat(int n) {
    countdown.value = n;
    feedback
      ..play(Sfx.countdown)
      ..haptic(HapticLevel.light);
  }

  /// Ends the climb: a fall, or the roof (the building-cleared screen).
  void _finishRun() {
    final cleared = status.value == GameStatus.rooftop;
    // Ended before the landing (the app went to the background): the roof
    // bonus is still paid.
    if (cleared && !_roofLanded) _land();
    final building = buildingCourse;
    // The score is the height reached: the roof's on a clear, wherever
    // the pull-up put the climber.
    final meters = cleared ? building!.building.roofMeters : climbedMeters;
    stats
      ..finished = true
      ..meters = meters;
    final missions = _tracker?.onRunEnd(stats);
    // Taken before the bank, which pays it and moves on to the next stage.
    final stageReward = cleared
        ? progress.value.stageRewardFor(building!.index)
        : null;
    _bank(
      cause: cleared ? null : deathCause,
      cleared: cleared,
      missions: missions,
    );
    if (cleared) {
      unawaited(
        online.submitBuildingsCleared(progress.value.buildingsClearedEver),
      );
    }
    final rankUp = progress.claimRankUp();
    final result = RunResult(
      meters: meters,
      coins: coins.value,
      cause: cleared ? null : deathCause,
      previousBest: best,
      coinsPicked: _coinsPicked,
      closeCallCoins: _closeCallCoins,
      zoneCoins: _zoneCoins,
      milestoneCoins: _milestoneCoins,
      roofCoins: _roofCoins,
      bigJumpCoins: _bigJumpCoins,
      trophyCoins: _trophyCoins,
      weeklyCoins: _weeklyCoins,
      weekly: _weeklyResult(),
      building: building == null
          ? null
          : BuildingClimb(
              def: building.building,
              index: building.index,
              stage: stageOf(building.building.stage),
            ),
      firstClimbEver: _recordBest == 0,
      rankUp: rankUp,
      missionsBefore: _missionsAtStart,
      missions: missions ?? _missionsAtStart,
      stageReward: stageReward,
      coachMark:
          !cleared &&
          building != null &&
          progress.value.tutorialDone &&
          !progress.value.coachMarkSeen,
    );
    lastResult = result;
    // The skills start again: the next menu shows them rolling down.
    if (cleared && skills.levels != SkillLevels.zero) {
      _skillsReset = skills.levels;
    }
    final w = _weekly;
    if (w != null && !w.closed) {
      progress.recordWeeklyClimb(w.week, result.meters);
      unawaited(online.submitWeekly(result.meters));
    }
    if (kDebugMode) {
      debugPrint(
        'Run: ${result.meters}m, ${result.totalCoins} coins '
        '(${(result.totalCoins / math.max(1, result.meters)).toStringAsFixed(2)}'
        ' per meter)',
      );
    }
    _publishHud(force: true);
    status.value = GameStatus.gameOver;
    overlays
      ..remove(overlayHud)
      ..add(overlayGameOver);
    // A cleared building's fanfare already plays; a Weekly Climb that
    // beats its best gets the fanfare instead of the sting.
    if (result.weekly?.beatsBest ?? false) {
      feedback.fanfare();
    } else if (!cleared) {
      feedback.playMusic(Music.gameOver);
    }
    // Nothing moves behind the game-over screen.
    pauseEngine();
    _savedRun = _saveRun(result);
  }

  WeeklyResult? _weeklyResult() {
    final w = _weekly;
    if (w == null) return null;
    return WeeklyResult(
      view: w,
      goalsAfter: {..._weeklyGoals},
      meters: climbedMeters,
    );
  }

  // ------------------------------------------------------ rewarded videos

  /// Plays a rewarded video with the world, its idle ticker and its sounds
  /// stopped, and puts them back afterwards.
  Future<VideoResult> watchVideo() async {
    _stopIdle();
    pauseEngine();
    feedback.muted = true;
    try {
      return await ads.show();
    } finally {
      feedback.muted = false;
      // The video's player may have taken the audio session.
      unawaited(feedback.wake());
      if (status.value == GameStatus.menu) _startIdle();
    }
  }

  /// The game-over ×2 can be offered: the climb earned enough coins and
  /// hasn't been doubled.
  bool get canDoubleCoins {
    final r = lastResult;
    return status.value == GameStatus.gameOver &&
        r != null &&
        !_coinsDoubled &&
        r.doubleableCoins >= kDoubleCoinsMinCoins;
  }

  /// Banks the last climb's coins once more: after a video, or at once for
  /// a supporter. Returns how it went; the coins are in on
  /// [VideoResult.earned].
  Future<VideoResult> doubleLastCoins() async {
    final r = lastResult;
    if (!canDoubleCoins || r == null) return VideoResult.failed;
    final result = progress.value.supporter
        ? VideoResult.earned
        : await watchVideo();
    if (result != VideoResult.earned || lastResult != r || _coinsDoubled) {
      return result == VideoResult.earned ? VideoResult.failed : result;
    }
    _coinsDoubled = true;
    progress.addCoins(r.doubleableCoins);
    return result;
  }

  /// The game-over free level can be offered on [skill]: a fall on a
  /// building (not the coach mark's game over), [skill] not maxed, and no
  /// free level given for this climb yet.
  bool canGiveFreeSkillLevel(Skill skill) {
    final r = lastResult;
    return status.value == GameStatus.gameOver &&
        r != null &&
        r.building != null &&
        !r.cleared &&
        !r.coachMark &&
        !_freeLevelGiven &&
        !progress.value.skills.isMax(skill);
  }

  /// One free level of [skill]: after a video, or at once for a
  /// supporter. Saved the moment it is earned; once per climb.
  Future<VideoResult> freeSkillLevel(Skill skill) async {
    final r = lastResult;
    if (!canGiveFreeSkillLevel(skill)) return VideoResult.failed;
    final result = progress.value.supporter
        ? VideoResult.earned
        : await watchVideo();
    if (result != VideoResult.earned) return result;
    if (lastResult != r || !canGiveFreeSkillLevel(skill)) {
      return VideoResult.failed;
    }
    _freeLevelGiven = true;
    return progress.giveSkillLevel(skill) ? result : VideoResult.failed;
  }

  /// The stage reward of the last climb can be doubled (once per stage,
  /// saved: never twice, even after the app is killed on the card).
  bool get canDoubleStageReward {
    final reward = lastResult?.stageReward;
    return status.value == GameStatus.gameOver &&
        reward != null &&
        progress.value.canDoubleStageReward(reward.stage);
  }

  /// The stage reward's coins once more: after a video, or at once for a
  /// supporter. Saved the moment it is earned.
  Future<VideoResult> doubleStageReward() async {
    final reward = lastResult?.stageReward;
    if (!canDoubleStageReward || reward == null) return VideoResult.failed;
    final result = progress.value.supporter
        ? VideoResult.earned
        : await watchVideo();
    if (result != VideoResult.earned) return result;
    return progress.doubleStageReward(reward.stage)
        ? result
        : VideoResult.failed;
  }

  /// Saves a finished run straight away, under the stored name, so it
  /// counts even if the player never taps a button on the game-over screen.
  Future<ScoreEntry?> _saveRun(RunResult result) async {
    // Only weekly climbs reach the world leaderboard.
    if (result.weekly != null) unawaited(online.submit(result.meters));
    try {
      await progress.ready;
      final name = progress.value.playerName ?? ScoreEntry.defaultName;
      final b = result.building;
      final entry = ScoreEntry(
        name: name,
        meters: result.meters,
        date: DateTime.now(),
        place: b != null
            ? ScorePlace.building(b.index, b.stage.number)
            : result.weekly != null
            ? const ScorePlace.weekly()
            : null,
      );
      await scores.submit(entry);
      await _refreshRecords();
      return entry;
    } catch (e) {
      if (kDebugMode) debugPrint('Saving the run failed: $e');
      return null;
    }
  }

  // ------------------------------------------------------------ tutorial

  void _tutorialMove(TutorialMove move) {
    final t = _tutorial;
    if (t == null) return;
    // The pot step needs the pot in the air: the thrower follows the
    // climber until then, so an early move neither helps nor hurts.
    final counts =
        t.step != TutorialStep.dodgePot ||
        _thrownPot(TutorialStep.dodgePot) != null;
    switch (t.onMove(move, counts: counts)) {
      case MoveResult.correct:
        feedback.haptic(HapticLevel.light);
      case MoveResult.wrong:
        tutorialMistakes.value++;
      case MoveResult.ignored:
        break;
    }
    _publishTutorial();
  }

  /// A hit is harmless in the tutorial: the obstacle bursts, the run goes
  /// on.
  void _tutorialHit(Entity e) {
    world.add(Debris.burst(e.x0, e.screenY, e.debrisColor, _rng));
    e.removeFromParent();
    addShake(0.15);
    pops.show('No harm done', color: Palette.uiCream);
    tutorialMistakes.value++;
  }

  Pot? _thrownPot(TutorialStep step) {
    final e = _tutorialEntity[step.index];
    return e is PotThrower ? e.pot : null;
  }

  void _updateTutorial(double realDt) {
    final t = _tutorial;
    if (t == null) return;
    final step = t.step!;
    final rowH = _tutorialRowH[step.index];
    var above = double.infinity;
    var passed = false;
    if (rowH != null) {
      final e = _tutorialEntity[step.index]!;
      switch (step) {
        case TutorialStep.switchLanes:
        case TutorialStep.jumpGap:
          above = e.h - distance;
          passed = above < -kFloorHeight / 2;
        case TutorialStep.duckPigeon:
          above = e.h - distance;
          passed = (e as Hazard).reached || e.isRemoving || !e.isMounted;
        case TutorialStep.dodgePot:
          final pot = _thrownPot(step);
          if (pot == null) {
            above = e.h - distance;
          } else {
            above = pot.h - distance;
            passed = pot.reached || pot.isRemoving || !pot.isMounted;
          }
        case TutorialStep.coins:
          above = rowH - distance;
          passed = distance > rowH + Spawner.coinArcTop + kFloorHeight / 2;
      }
    }
    t.update(realDt, distanceAbove: above, passed: passed);
    _warp.tutorialSlow = t.wantsSlowMotion;
    _publishTutorial();
    if (t.finished) _finishTutorial();
  }

  void _publishTutorial() {
    final prompt = _tutorial?.prompt;
    if (prompt == tutorialPrompt.value) return;
    // The coin row: the grip drops so its coins visibly fill it.
    if (prompt?.step == TutorialStep.coins &&
        tutorialPrompt.value?.step != TutorialStep.coins) {
      grip = math.min(grip, kTutorialGripShare);
    }
    tutorialPrompt.value = prompt;
  }

  void _endTutorial() {
    _tutorial = null;
    _warp.tutorialSlow = false;
    tutorialPrompt.value = null;
    spawner.endTutorial();
    overlays.remove(overlayTutorial);
    progress.setTutorialDone(true);
    // Missions and close calls count from here.
    final meters = stats.meters;
    final zone = stats.zoneIndex;
    stats
      ..reset()
      ..meters = meters
      ..zoneIndex = zone;
    _bankedPigeons = _bankedGaps = 0;
    _missionsAtStart = progress.value.missions;
    _tracker = MissionTracker(_missionsAtStart);
  }

  void _finishTutorial() {
    _endTutorial();
    _addCoins(kTutorialCoins);
    _events.add(const TutorialFinished(kTutorialCoins));
    feedback
      ..play(Sfx.mission)
      ..haptic(HapticLevel.medium);
  }

  /// Ends the tutorial now and marks it done.
  void skipTutorial() {
    if (_tutorial == null) return;
    _endTutorial();
  }

  // --------------------------------------------------------------- juice

  /// Zoom-out while the rocket flies: in over 200 ms, back over 300 ms.
  static const _rocketZoomOut = 0.04;
  static const _rocketZoomIn = 0.2;
  static const _rocketZoomBack = 0.3;

  void _updateCamera(double realDt) {
    if (_shake > 0) _shake = math.max(0, _shake - realDt);
    final flying = status.value == GameStatus.playing && isBoosting;
    _rocketZoom = flying
        ? math.min(1, _rocketZoom + realDt / _rocketZoomIn)
        : math.max(0, _rocketZoom - realDt / _rocketZoomBack);
    final eased = 1 - (1 - _rocketZoom) * (1 - _rocketZoom);
    final z = 1 - _rocketZoomOut * eased;
    final viewfinder = camera.viewfinder;
    if (viewfinder.zoom != baseZoom * z) viewfinder.zoom = baseZoom * z;
    // Keep the building centred and the climber where they were.
    var x = -(kDesignWidth / z - kDesignWidth) / 2;
    var y = playerScreenY * (1 - 1 / z);
    if (_shake > 0) {
      final mag = _shake * 14;
      x += (_rng.nextDouble() - 0.5) * mag;
      y += (_rng.nextDouble() - 0.5) * mag;
    }
    final position = viewfinder.position;
    if (position.x != x || position.y != y) {
      viewfinder.position = position..setValues(x, y);
    }
  }

  void addShake(double amount) {
    if (reduceMotion) return;
    _shake = math.max(_shake, amount);
  }
}

/// A long gap being cleared.
class _BigJump {
  _BigJump({required this.floors, required this.until, required this.late});

  final int floors;

  /// The world height past which the jump stops holding.
  final double until;

  /// The take-off was a close call.
  final bool late;

  /// Past the gap: the jump comes down.
  bool released = false;
}
