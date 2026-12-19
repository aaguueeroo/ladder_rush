import 'dart:math' as math;

import 'achievements.dart';
import 'buildings.dart';
import 'config.dart';
import 'json_read.dart';
import 'weekly.dart';
import 'daily_reward.dart';
import 'fall_cause.dart';
import 'missions.dart';
import 'shop.dart';
import 'skills.dart';
import 'zone_hazards.dart';

/// The player's switches. Saved the moment they change.
class GameSettings {
  const GameSettings({
    this.music = true,
    this.sfx = true,
    this.haptics = true,
    this.reduceMotion = false,
  });

  final bool music;

  /// Sound effects: gameplay and UI sounds.
  final bool sfx;
  final bool haptics;

  /// The player's own toggle; the system setting applies as well.
  final bool reduceMotion;

  GameSettings copyWith({
    bool? music,
    bool? sfx,
    bool? haptics,
    bool? reduceMotion,
  }) => GameSettings(
    music: music ?? this.music,
    sfx: sfx ?? this.sfx,
    haptics: haptics ?? this.haptics,
    reduceMotion: reduceMotion ?? this.reduceMotion,
  );

  Map<String, dynamic> toJson() => {
    'music': music,
    'sfx': sfx,
    'haptics': haptics,
    'reduceMotion': reduceMotion,
  };

  /// Saves from before the Music toggle have one `sound` switch: it seeds
  /// both.
  factory GameSettings.fromJson(Map<String, dynamic> j) {
    final sound = jsonBool(j['sound']) ?? true;
    return GameSettings(
      music: jsonBool(j['music']) ?? sound,
      sfx: jsonBool(j['sfx']) ?? sound,
      haptics: jsonBool(j['haptics']) ?? true,
      reduceMotion: jsonBool(j['reduceMotion']) ?? false,
    );
  }
}

/// Lifetime numbers for the settings sheet. The best height lives with
/// the scores ([ScoreRepository.bestScore]).
class PlayStats {
  const PlayStats({
    this.climbs = 0,
    this.secondsPlayed = 0,
    this.bestZone = -1,
    this.coinsEarned = 0,
    this.falls = const {},
    this.pigeonsDucked = 0,
    this.gapsJumped = 0,
  });

  /// Finished climbs (a climb quit from pause doesn't count).
  final int climbs;
  final int secondsPlayed;

  /// Highest zone ever reached, an index in [kZones]; -1 before any climb.
  final int bestZone;
  final int coinsEarned;
  final Map<FallCause, int> falls;

  /// Lifetime counts for the "in total" trophies, from this version on.
  final int pigeonsDucked;
  final int gapsJumped;

  PlayStats copyWith({
    int? climbs,
    int? secondsPlayed,
    int? bestZone,
    int? coinsEarned,
    Map<FallCause, int>? falls,
    int? pigeonsDucked,
    int? gapsJumped,
  }) => PlayStats(
    climbs: climbs ?? this.climbs,
    secondsPlayed: secondsPlayed ?? this.secondsPlayed,
    bestZone: bestZone ?? this.bestZone,
    coinsEarned: coinsEarned ?? this.coinsEarned,
    falls: falls ?? this.falls,
    pigeonsDucked: pigeonsDucked ?? this.pigeonsDucked,
    gapsJumped: gapsJumped ?? this.gapsJumped,
  );

  Map<String, dynamic> toJson() => {
    'climbs': climbs,
    'secondsPlayed': secondsPlayed,
    'bestZone': bestZone,
    'coinsEarned': coinsEarned,
    'falls': {for (final e in falls.entries) e.key.name: e.value},
    'pigeonsDucked': pigeonsDucked,
    'gapsJumped': gapsJumped,
  };

  factory PlayStats.fromJson(Map<String, dynamic> j) {
    final causes = FallCause.values.asNameMap();
    final falls = <FallCause, int>{};
    final raw = j['falls'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final cause = causes[e.key];
        final n = jsonInt(e.value);
        if (cause != null && n != null) falls[cause] = n;
      }
    }
    return PlayStats(
      climbs: jsonInt(j['climbs']) ?? 0,
      secondsPlayed: jsonInt(j['secondsPlayed']) ?? 0,
      bestZone: jsonInt(j['bestZone']) ?? -1,
      coinsEarned: jsonInt(j['coinsEarned']) ?? 0,
      falls: falls,
      pigeonsDucked: jsonInt(j['pigeonsDucked']) ?? 0,
      gapsJumped: jsonInt(j['gapsJumped']) ?? 0,
    );
  }
}

/// How a climb ended, for [Progress.withRun].
class RunRecord {
  const RunRecord({
    required this.stats,
    required this.coins,
    required this.seconds,
    required this.missions,
    this.cause,
    this.pigeonsDucked = 0,
    this.gapsJumped = 0,
    this.building,
    this.cleared = false,
  });

  final RunStats stats;

  /// The building climbed (its index in the current stage), or null for
  /// an endless climb.
  final int? building;

  /// The climber reached its roof.
  final bool cleared;

  /// Pigeons ducked and gaps jumped since the last bank of this climb.
  final int pigeonsDucked;
  final int gapsJumped;

  /// Coins to bank (after any Second Wind cost taken from them).
  final int coins;
  final double seconds;

  /// The missions as the climb left them ([MissionTracker.onRunEnd]).
  final List<Mission>? missions;

  /// Null when the climb was quit from pause.
  final FallCause? cause;
}

/// Everything the player has earned and chosen, saved as one JSON blob.
///
/// Immutable: every change returns a new [Progress], and the business
/// rules (prices, rank-ups, the daily streak) live here, in plain Dart.
class Progress {
  const Progress({
    this.coins = 0,
    this.upgrades = const {},
    this.ownedClimbers = const {kDefaultClimberId},
    this.selectedClimber = kDefaultClimberId,
    this.rank = 1,
    this.missions = const [],
    this.daily = const DailyState(),
    this.settings = const GameSettings(),
    this.tutorialDone = false,
    this.playerName,
    this.stats = const PlayStats(),
    this.newUnlocks = const [],
    this.shopSeenCoins = 0,
    this.supporter = false,
    this.supporterCoinsGiven = false,
    this.hazardHints = const {},
    this.trophies = const {},
    this.newTrophies = const {},
    this.trophiesBackfilled = false,
    this.weekly = const WeeklyState(),
    this.stage = 1,
    this.buildingBest = const [],
    this.buildingsCleared = 0,
    this.mapClearsSeen = 0,
    this.skills = SkillLevels.zero,
  });

  /// Bumped when the JSON shape changes incompatibly; [fromJson] migrates.
  static const version = 1;

  final int coins;
  final Map<UpgradeTrack, int> upgrades;
  final Set<String> ownedClimbers;
  final String selectedClimber;
  final int rank;
  final List<Mission> missions;
  final DailyState daily;
  final GameSettings settings;
  final bool tutorialDone;

  /// The leaderboard name; null until the player gives one.
  final String? playerName;
  final PlayStats stats;

  /// Climbers unlocked for free and not announced yet ("Astronaut
  /// unlocked!" on the next menu).
  final List<String> newUnlocks;

  /// The balance when the shop was last opened, for the SHOP dot.
  final int shopSeenCoins;

  /// Owns the Supporter Pack: every video reward is given without a video.
  final bool supporter;

  /// The pack's coins were given on this install, so a restore never
  /// gives them twice.
  final bool supporterCoinsGiven;

  /// How many times each zone hazard's hint pill was shown.
  final Map<ZoneHazard, int> hazardHints;

  /// Unlocked trophies and when (local time).
  final Map<Trophy, DateTime> trophies;

  /// Unlocked since TROPHIES was last opened.
  final Set<Trophy> newTrophies;

  /// Past progress was checked for trophies once, after the update.
  final bool trophiesBackfilled;

  /// The latest weekly climb and every badge earned.
  final WeeklyState weekly;

  /// The stage being climbed, from 1.
  final int stage;

  /// The best height (meters) on each building of [stage], by index; a
  /// building missing from the end has none.
  final List<int> buildingBest;

  /// Buildings of [stage] cleared, in order: the first that many.
  final int buildingsCleared;

  /// Clears the city map has shown with its animation; fewer than
  /// [buildingsCleared] while one waits (the MAP tag's dot).
  final int mapClearsSeen;

  /// The skill levels on the current building; all 0 again once it is
  /// cleared.
  final SkillLevels skills;

  StageDef get stageDef => kStages[(stage - 1).clamp(0, kStages.length - 1)];

  /// The building climbed now: the first not cleared, or the last once
  /// the stage is done (climbed again for coins).
  int get buildingIndex => math.min(buildingsCleared, stageDef.length - 1);
  BuildingDef get building => stageDef.buildings[buildingIndex];

  /// Every building of the stage is cleared.
  bool get stageCleared => buildingsCleared >= stageDef.length;

  bool isCleared(int building) => building < buildingsCleared;

  /// The best height on building [i]; 0 is no best.
  int bestOn(int i) => i < buildingBest.length ? buildingBest[i] : 0;

  /// A clear the city map hasn't animated yet.
  bool get mapClearPending => mapClearsSeen < buildingsCleared;

  /// The missions, with a height goal above the current building's cap
  /// (a save from before buildings) brought down to it, progress kept;
  /// null when they already fit.
  Progress? fitMissions() {
    final cap = MissionGenerator.heightGoalCap(building.roofMeters);
    if (!missions.any((m) => m.type == MissionType.height && m.goal > cap)) {
      return null;
    }
    return copyWith(
      missions: [
        for (final m in missions)
          m.type == MissionType.height && m.goal > cap
              ? Mission(type: m.type, goal: cap).withProgress(m.progress)
              : m,
      ],
    );
  }

  /// The city map showed the latest clear.
  Progress? seeMapClear() =>
      mapClearPending ? copyWith(mapClearsSeen: buildingsCleared) : null;

  int upgradeLevel(UpgradeTrack t) => upgrades[t] ?? 0;

  RunTuning get tuning => RunTuning.forLevels(upgrades);

  Climber get climber => climberById(selectedClimber);

  bool owns(String climberId) => ownedClimbers.contains(climberId);

  /// The prices of everything still for sale: each track's next level and
  /// each climber not owned.
  Iterable<int> get _prices => [
    for (final t in UpgradeTrack.values) ?upgradeCost(upgradeLevel(t)),
    for (final c in kClimbers)
      if (!owns(c.id) && !c.supporterOnly) c.price,
  ];

  /// The SHOP dot: a climber was unlocked for free, or something became
  /// affordable since the shop was last opened.
  bool get shopHasNews =>
      newUnlocks.isNotEmpty ||
      _prices.any((price) => price <= coins && price > shopSeenCoins);

  /// The shop was opened: its news are seen.
  Progress? seeShop() => newUnlocks.isEmpty && shopSeenCoins == coins
      ? null
      : copyWith(newUnlocks: const [], shopSeenCoins: coins);

  /// All three missions done: a rank-up is waiting.
  bool get rankUpReady =>
      missions.length == kMissionCount && missions.every((m) => m.isDone);

  Progress copyWith({
    int? coins,
    Map<UpgradeTrack, int>? upgrades,
    Set<String>? ownedClimbers,
    String? selectedClimber,
    int? rank,
    List<Mission>? missions,
    DailyState? daily,
    GameSettings? settings,
    bool? tutorialDone,
    String? playerName,
    PlayStats? stats,
    List<String>? newUnlocks,
    int? shopSeenCoins,
    bool? supporter,
    bool? supporterCoinsGiven,
    Map<ZoneHazard, int>? hazardHints,
    Map<Trophy, DateTime>? trophies,
    Set<Trophy>? newTrophies,
    bool? trophiesBackfilled,
    WeeklyState? weekly,
    int? stage,
    List<int>? buildingBest,
    int? buildingsCleared,
    int? mapClearsSeen,
    SkillLevels? skills,
  }) => Progress(
    coins: coins ?? this.coins,
    upgrades: upgrades ?? this.upgrades,
    ownedClimbers: ownedClimbers ?? this.ownedClimbers,
    selectedClimber: selectedClimber ?? this.selectedClimber,
    rank: rank ?? this.rank,
    missions: missions ?? this.missions,
    daily: daily ?? this.daily,
    settings: settings ?? this.settings,
    tutorialDone: tutorialDone ?? this.tutorialDone,
    playerName: playerName ?? this.playerName,
    stats: stats ?? this.stats,
    newUnlocks: newUnlocks ?? this.newUnlocks,
    shopSeenCoins: shopSeenCoins ?? this.shopSeenCoins,
    supporter: supporter ?? this.supporter,
    supporterCoinsGiven: supporterCoinsGiven ?? this.supporterCoinsGiven,
    hazardHints: hazardHints ?? this.hazardHints,
    trophies: trophies ?? this.trophies,
    newTrophies: newTrophies ?? this.newTrophies,
    trophiesBackfilled: trophiesBackfilled ?? this.trophiesBackfilled,
    weekly: weekly ?? this.weekly,
    stage: stage ?? this.stage,
    buildingBest: buildingBest ?? this.buildingBest,
    buildingsCleared: buildingsCleared ?? this.buildingsCleared,
    mapClearsSeen: mapClearsSeen ?? this.mapClearsSeen,
    skills: skills ?? this.skills,
  );

  // ------------------------------------------------------------- rules

  /// [amount] coins fewer, or null when there aren't enough.
  Progress? spend(int amount) {
    if (amount < 0 || amount > coins) return null;
    return copyWith(coins: coins - amount);
  }

  /// One level more on [track], or null when maxed out or too expensive.
  Progress? buyUpgrade(UpgradeTrack track) {
    final level = upgradeLevel(track);
    final cost = upgradeCost(level);
    if (cost == null) return null;
    return spend(cost)?.copyWith(upgrades: {...upgrades, track: level + 1});
  }

  /// The price of [skill]'s next level on the current building, or null
  /// at the top level.
  int? skillPriceOf(Skill skill) => skillPrice(skills[skill], buildingIndex);

  /// One level more on [skill], or null when maxed out or too expensive.
  Progress? buySkill(Skill skill) {
    final price = skillPriceOf(skill);
    if (price == null) return null;
    return spend(price)?.copyWith(skills: skills.raised(skill));
  }

  /// Buys and selects [climberId], or null when owned or too expensive.
  Progress? buyClimber(String climberId) {
    final c = climberById(climberId);
    if (c.id != climberId || c.supporterOnly || owns(climberId)) return null;
    return spend(c.price)?.copyWith(
      ownedClimbers: {...ownedClimbers, climberId},
      selectedClimber: climberId,
    );
  }

  /// Selects an owned climber, or null when it isn't owned.
  Progress? selectClimber(String climberId) =>
      owns(climberId) ? copyWith(selectedClimber: climberId) : null;

  /// The building progress after a climb on building [i] that reached
  /// [meters] (and its roof when [cleared]): its best kept, the next
  /// building opened when it was the current one, and the skills started
  /// again when the current one was cleared (the last one of a stage stays
  /// current: they start again for its next climb).
  ({List<int> best, int cleared, SkillLevels? skills}) _buildingAfter(
    int i,
    int meters, {
    required bool cleared,
  }) {
    final best = [
      for (var b = 0; b < math.max(buildingBest.length, i + 1); b++)
        b == i ? math.max(bestOn(b), meters) : bestOn(b),
    ];
    final opens = cleared && i == buildingsCleared && !stageCleared;
    final restart = cleared && i == buildingIndex;
    return (
      best: best,
      cleared: buildingsCleared + (opens ? 1 : 0),
      skills: restart ? SkillLevels.zero : null,
    );
  }

  /// Banks a climb: coins, missions, stats, free unlocks and, on a
  /// building, its best and whether it was cleared.
  Progress withRun(RunRecord run) {
    final i = run.building;
    final after = i == null
        ? null
        : _buildingAfter(i, run.stats.meters, cleared: run.cleared);
    final zone = math.max(stats.bestZone, run.stats.zoneIndex);
    final cause = run.cause;
    final unlocked = [
      for (final c in kClimbers)
        if (c.freeAtZone != null && zone >= c.freeAtZone! && !owns(c.id)) c.id,
    ];
    return copyWith(
      coins: coins + run.coins,
      missions: run.missions,
      ownedClimbers: unlocked.isEmpty ? null : {...ownedClimbers, ...unlocked},
      newUnlocks: unlocked.isEmpty ? null : [...newUnlocks, ...unlocked],
      stats: stats.copyWith(
        // A climb that ended: a fall or the roof (not one left early).
        climbs: stats.climbs + (cause != null || run.cleared ? 1 : 0),
        secondsPlayed: stats.secondsPlayed + run.seconds.round(),
        bestZone: zone,
        coinsEarned: stats.coinsEarned + math.max(0, run.coins),
        falls: cause == null
            ? null
            : {...stats.falls, cause: (stats.falls[cause] ?? 0) + 1},
        pigeonsDucked: stats.pigeonsDucked + run.pigeonsDucked,
        gapsJumped: stats.gapsJumped + run.gapsJumped,
      ),
      buildingBest: after?.best,
      buildingsCleared: after?.cleared,
      skills: after?.skills,
    );
  }

  /// Unlocks those of [trophies] not unlocked yet, dated [now], marked new;
  /// with [pay] their coins go to the balance (a climb pays its own).
  /// Null when none is new.
  Progress? unlockTrophies(
    Iterable<Trophy> trophies,
    DateTime now, {
    required bool pay,
  }) {
    final fresh = [
      for (final t in trophies)
        if (!this.trophies.containsKey(t)) t,
    ];
    if (fresh.isEmpty) return null;
    return copyWith(
      trophies: {...this.trophies, for (final t in fresh) t: now},
      newTrophies: {...newTrophies, ...fresh},
      coins: pay ? coins + fresh.fold<int>(0, (n, t) => n + t.coins) : null,
    );
  }

  /// TROPHIES was opened: its NEW ribbons and the SCORES dot are seen.
  Progress? seeTrophies() =>
      newTrophies.isEmpty ? null : copyWith(newTrophies: const {});

  /// The rank-up reward and three new missions, or null when the missions
  /// aren't all done.
  (Progress, RankUp)? rankUp(MissionGenerator generator) {
    if (!rankUpReady) return null;
    final reward = RankUp(rank + 1);
    return (
      copyWith(
        rank: reward.newRank,
        coins: coins + reward.coins,
        missions: generator.newSet(
          rank: reward.newRank,
          bestZone: stats.bestZone,
          roofMeters: building.roofMeters,
        ),
      ),
      reward,
    );
  }

  /// Today's daily reward at [now], or null when already claimed.
  DailyOffer? dailyOffer(DateTime now) => dailyOfferFor(daily, now);

  /// Claims today's reward [times] over (2 with a video or the Supporter
  /// Pack), or null when there is none.
  Progress? claimDaily(DateTime now, {int times = 1}) {
    final offer = dailyOffer(now);
    if (offer == null) return null;
    return copyWith(
      coins: coins + offer.coins * times,
      daily: claimDailyReward(offer, now),
    );
  }

  /// The Supporter Pack: ad-free rewards and the Gold Climber, and its
  /// coins unless this install already got them. [select] puts the Gold
  /// Climber on (a purchase, not a restore).
  Progress grantSupporter({required bool select}) => copyWith(
    supporter: true,
    supporterCoinsGiven: true,
    coins: coins + (supporterCoinsGiven ? 0 : kSupporterCoins),
    ownedClimbers: {...ownedClimbers, kGoldClimberId},
    selectedClimber: select ? kGoldClimberId : null,
  );

  // -------------------------------------------------------------- JSON

  Map<String, dynamic> toJson() => {
    'version': version,
    'coins': coins,
    'upgrades': {for (final e in upgrades.entries) e.key.name: e.value},
    'ownedClimbers': ownedClimbers.toList(),
    'selectedClimber': selectedClimber,
    'rank': rank,
    'missions': [for (final m in missions) m.toJson()],
    'daily': daily.toJson(),
    'settings': settings.toJson(),
    'tutorialDone': tutorialDone,
    'playerName': playerName,
    'stats': stats.toJson(),
    'newUnlocks': newUnlocks,
    'shopSeenCoins': shopSeenCoins,
    'supporter': supporter,
    'supporterCoinsGiven': supporterCoinsGiven,
    'hazardHints': {for (final e in hazardHints.entries) e.key.name: e.value},
    'trophies': {
      for (final e in trophies.entries)
        e.key.name: e.value.millisecondsSinceEpoch,
    },
    'newTrophies': [for (final t in newTrophies) t.name],
    'trophiesBackfilled': trophiesBackfilled,
    'weekly': weekly.toJson(),
    'stage': stage,
    'buildingBest': buildingBest,
    'buildingsCleared': buildingsCleared,
    'mapClearsSeen': mapClearsSeen,
    'skills': skills.toJson(),
  };

  /// Reads a saved blob field by field, so one bad field never loses the
  /// rest; unknown upgrades, climbers and missions are skipped.
  factory Progress.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> obj(String key) =>
        j[key] is Map ? Map<String, dynamic>.from(j[key] as Map) : const {};
    List<dynamic> list(String key) =>
        j[key] is List ? j[key] as List : const [];

    final tracks = UpgradeTrack.values.asNameMap();
    final upgrades = <UpgradeTrack, int>{
      for (final e in obj('upgrades').entries)
        if (tracks[e.key] != null && jsonInt(e.value) != null)
          tracks[e.key]!: jsonInt(e.value)!.clamp(0, kMaxUpgradeLevel),
    };
    final owned = {
      kDefaultClimberId,
      for (final id in list('ownedClimbers'))
        if (id is String && climberById(id).id == id) id,
    };
    final hazards = ZoneHazard.values.asNameMap();
    final trophyNames = Trophy.values.asNameMap();
    final selected = j['selectedClimber'];
    // A save from before buildings has none of these: the Corner House.
    final stage = (jsonInt(j['stage']) ?? 1).clamp(1, kStages.length);
    final buildings = kStages[stage - 1].length;
    final cleared = (jsonInt(j['buildingsCleared']) ?? 0).clamp(0, buildings);
    return Progress(
      coins: math.max(0, jsonInt(j['coins']) ?? 0),
      upgrades: upgrades,
      ownedClimbers: owned,
      selectedClimber: selected is String && owned.contains(selected)
          ? selected
          : kDefaultClimberId,
      rank: math.max(1, jsonInt(j['rank']) ?? 1),
      missions: [
        for (final m in list('missions'))
          if (m is Map) ?Mission.fromJson(Map<String, dynamic>.from(m)),
      ],
      daily: DailyState.fromJson(obj('daily')),
      settings: GameSettings.fromJson(obj('settings')),
      tutorialDone: jsonBool(j['tutorialDone']) ?? false,
      playerName: jsonString(j['playerName']),
      stats: PlayStats.fromJson(obj('stats')),
      newUnlocks: [
        for (final id in list('newUnlocks'))
          if (id is String) id,
      ],
      shopSeenCoins: math.max(0, jsonInt(j['shopSeenCoins']) ?? 0),
      supporter: jsonBool(j['supporter']) ?? false,
      supporterCoinsGiven: jsonBool(j['supporterCoinsGiven']) ?? false,
      hazardHints: {
        for (final e in obj('hazardHints').entries)
          if (hazards[e.key] != null && jsonInt(e.value) != null)
            hazards[e.key]!: jsonInt(e.value)!,
      },
      trophies: {
        for (final e in obj('trophies').entries)
          if (trophyNames[e.key] != null && jsonInt(e.value) != null)
            trophyNames[e.key]!: DateTime.fromMillisecondsSinceEpoch(
              jsonInt(e.value)!,
            ),
      },
      newTrophies: {
        for (final n in list('newTrophies'))
          if (trophyNames[n] != null) trophyNames[n]!,
      },
      trophiesBackfilled: jsonBool(j['trophiesBackfilled']) ?? false,
      weekly: WeeklyState.fromJson(obj('weekly')),
      stage: stage,
      buildingBest: [
        for (final m in list('buildingBest').take(buildings))
          math.max(0, jsonInt(m) ?? 0),
      ],
      buildingsCleared: cleared,
      mapClearsSeen: (jsonInt(j['mapClearsSeen']) ?? cleared).clamp(0, cleared),
      // A save from before skills: all 0.
      skills: SkillLevels.fromJson(obj('skills')),
    );
  }
}
