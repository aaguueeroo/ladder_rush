import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/achievements.dart';
import '../game/config.dart' show kScreenshots;
import '../game/daily_reward.dart';
import '../game/weekly.dart';
import '../game/missions.dart';
import '../game/progress.dart';
import '../game/shop.dart';
import '../game/skills.dart';
import '../game/zone_hazards.dart';
import 'score_repository.dart';

/// Where the player's [Progress] is kept.
abstract class ProgressRepository {
  /// The saved progress, or a fresh one (migrated from older versions'
  /// keys when they exist).
  Future<Progress> load();

  Future<void> save(Progress progress);
}

/// Progress kept in memory only: tests and store screenshot mode.
class MemoryProgressRepository implements ProgressRepository {
  MemoryProgressRepository([this.saved]);

  Progress? saved;

  @override
  Future<Progress> load() async => saved ?? const Progress();

  @override
  Future<void> save(Progress progress) async => saved = progress;
}

/// One versioned JSON blob in SharedPreferences.
class LocalProgressRepository implements ProgressRepository {
  /// Storage opens in the background, like [LocalScoreRepository].
  LocalProgressRepository([Future<SharedPreferences>? prefs])
    : _prefsReady = prefs ?? SharedPreferences.getInstance();

  final Future<SharedPreferences> _prefsReady;

  static const key = 'progress_v${Progress.version}';

  /// Keys of the version before the progress store. They are read once to
  /// migrate and left in place, so nothing is lost if the app is rolled
  /// back.
  static const legacyCoinsKey = 'total_coins';
  static const legacyNameKey = 'last_name';

  /// Where a stored blob that could not be read is kept, so the next save
  /// never destroys it.
  static const unreadableKey = '${key}_bad';

  @override
  Future<Progress> load() async {
    final prefs = await _prefsReady;
    final raw = prefs.getString(key);
    if (raw != null) {
      try {
        return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        if (kDebugMode) debugPrint('Progress unreadable, kept aside: $e');
        await prefs.setString(unreadableKey, raw);
      }
    }
    // A player of the version before the store already knows how to play.
    final returning =
        raw != null ||
        prefs.containsKey(legacyCoinsKey) ||
        prefs.containsKey(LocalScoreRepository.bestKey);
    return Progress(
      coins: prefs.getInt(legacyCoinsKey) ?? 0,
      playerName: prefs.getString(legacyNameKey),
      tutorialDone: returning,
    );
  }

  @override
  Future<void> save(Progress progress) async =>
      (await _prefsReady).setString(key, jsonEncode(progress.toJson()));
}

/// The one live copy of the player's progress, for the game and the UI.
///
/// It loads in the background (the first frame never waits) and saves
/// every change right away, in order. Listeners are notified once per
/// change, after the new value is in place. Changes asked for before the
/// load finishes are applied once it does.
class ProgressStore extends ChangeNotifier
    implements ValueListenable<Progress> {
  ProgressStore(
    this._repository, {
    math.Random? random,
    DateTime Function()? clock,
    this.debugStage = 0,
  }) : _generator = MissionGenerator(random ?? math.Random()),
       clock = clock ?? DateTime.now {
    ready = _load();
  }

  final ProgressRepository _repository;
  final MissionGenerator _generator;

  /// The device clock, injected so the daily reward can be tested.
  final DateTime Function() clock;

  /// Debug builds (`STAGE`): this stage is made the current one on load;
  /// 0 leaves the save as it is.
  final int debugStage;

  /// Completes when the saved progress is loaded.
  late final Future<void> ready;

  Progress _value = const Progress();
  bool _loaded = false;
  Future<void> _saving = Future.value();
  final _unlocked = StreamController<List<Trophy>>.broadcast();

  /// Trophies unlocked by a change outside a climb (a rank-up, the daily
  /// streak, a purchase, the climbs count), their coins already in the
  /// balance. A climb's own unlocks are game events instead.
  Stream<List<Trophy>> get trophiesUnlocked => _unlocked.stream;

  @override
  void dispose() {
    unawaited(_unlocked.close());
    super.dispose();
  }

  @override
  Progress get value => _value;

  bool get isLoaded => _loaded;

  Future<void> _load() async {
    var p = const Progress();
    try {
      p = await _repository.load();
    } catch (e) {
      if (kDebugMode) debugPrint('Loading progress failed: $e');
    }
    if (debugStage > 0) p = p.atStage(debugStage, clock());
    final fitted = p.fitMissions();
    if (fitted != null) p = fitted;
    final needsMissions = p.missions.isEmpty;
    if (needsMissions) {
      p = p.copyWith(
        missions: _generator.newSet(
          rank: p.rank,
          bestZone: p.stats.bestZone,
          roofMeters: p.building.roofMeters,
          rocket: p.has(Gear.rocket),
        ),
      );
    }
    _value = p;
    _loaded = true;
    if (needsMissions || fitted != null) _save();
    notifyListeners();
  }

  /// Applies [change] now, or once loaded. Returns false when [change]
  /// refuses (returns null) or the store isn't loaded yet and [waitForLoad]
  /// is false.
  bool _update(Progress? Function(Progress) change, {bool waitForLoad = true}) {
    if (!_loaded) {
      if (waitForLoad) unawaited(ready.then((_) => _update(change)));
      return false;
    }
    var next = change(_value);
    if (next == null) return false;
    // What the change earned by itself: trophies paid at once.
    final earned = !next.needsBackfill
        ? trophiesMet(next, TrophyFacts.of(next))
        : const <Trophy>[];
    if (earned.isNotEmpty) {
      next = next.unlockTrophies(earned, clock(), pay: true) ?? next;
    }
    _value = next;
    _save();
    notifyListeners();
    if (earned.isNotEmpty) _unlocked.add(earned);
    return true;
  }

  void _save() {
    final snapshot = _value;
    _saving = _saving.then((_) async {
      try {
        await _repository.save(snapshot);
      } catch (e) {
        if (kDebugMode) debugPrint('Saving progress failed: $e');
      }
    });
  }

  /// Completes when every change so far is written.
  Future<void> flush() async {
    await ready;
    await _saving;
  }

  // ----------------------------------------------------------- the shop

  /// Purchases need the loaded balance: false until then.
  bool buyUpgrade(UpgradeTrack track) =>
      _update((p) => p.buyUpgrade(track), waitForLoad: false);

  /// One level of [skill] on the current building.
  bool buySkill(Skill skill) =>
      _update((p) => p.buySkill(skill), waitForLoad: false);

  /// One free level of [skill] (the game-over free level); false when
  /// it is maxed out.
  bool giveSkillLevel(Skill skill) =>
      _update((p) => p.giveSkillLevel(skill), waitForLoad: false);

  /// Stage [stage]'s reward coins once more, saved at once; false when it
  /// was doubled already (or not paid).
  bool doubleStageReward(int stage) =>
      _update((p) => p.doubleStageReward(stage), waitForLoad: false);

  bool buyClimber(String id) =>
      _update((p) => p.buyClimber(id), waitForLoad: false);

  bool selectClimber(String id) =>
      _update((p) => p.selectClimber(id), waitForLoad: false);

  /// Takes [amount] banked coins; false when there aren't enough.
  bool spend(int amount) => _update((p) => p.spend(amount), waitForLoad: false);

  /// The shop was opened: clears the SHOP dot (free unlocks and newly
  /// affordable items).
  void markUnlocksSeen() => _update((p) => p.seeShop());

  /// The GEAR tab showed the new gear: clears its NEW ribbons.
  void markGearSeen() => _update((p) => p.seeGear());

  /// The Spare helmet's one-time toast was shown.
  void markSpareHelmetTold() => _update((p) => p.tellSpareHelmet());

  /// The menu told the stage cleared on load.
  void markStageClearTold() => _update((p) => p.tellStageClear());

  /// Screenshot mode only: the save a scene is staged in (a store
  /// screenshot's moment), replacing the whole progress in memory.
  void stageScene(Progress p) {
    assert(kScreenshots, 'only the store screenshots stage a scene');
    _update((_) => p);
  }

  /// The skills row's coach mark was shown: never again.
  void markCoachMarkSeen() => _update((p) => p.seeCoachMark());

  /// The city map played the latest clear: clears the MAP tag's dot.
  void markMapClearSeen() => _update((p) => p.seeMapClear());

  // ----------------------------------------------------- runs, missions

  void addCoins(int amount) =>
      _update((p) => p.copyWith(coins: p.coins + amount));

  void recordRun(RunRecord run) => _update((p) => p.withRun(run, now: clock()));

  /// Claims a waiting rank-up: the new rank, its coins and three new
  /// missions. Null when the missions aren't all done.
  RankUp? claimRankUp() {
    RankUp? reward;
    _update((p) {
      final r = p.rankUp(_generator);
      reward = r?.$2;
      return r?.$1;
    }, waitForLoad: false);
    return reward;
  }

  // ------------------------------------------------------------ trophies

  /// Unlocks [trophy] during a climb, which pays its coins. False when it
  /// was already unlocked (never paid twice) or the store isn't loaded.
  bool unlockTrophy(Trophy trophy) => _update(
    (p) => p.unlockTrophies([trophy], clock(), pay: false),
    waitForLoad: false,
  );

  /// Once, on the first menu after the update (and after an update that
  /// adds trophies): unlocks what past progress
  /// already earned (with [best], the best height) and pays it. Empty for
  /// a player who hasn't done the tutorial: there is nothing to backfill.
  List<Trophy> backfillTrophies({required int best}) {
    if (!_loaded || !_value.needsBackfill) return const [];
    final p = _value;
    final earned = p.tutorialDone
        ? trophiesMet(p, TrophyFacts.of(p, best: best))
        : const <Trophy>[];
    _update(
      (p) => (p.unlockTrophies(earned, clock(), pay: true) ?? p).copyWith(
        trophiesBackfilled: true,
        backfilledTrophies: kTrophyCount,
      ),
    );
    return earned;
  }

  /// TROPHIES was opened.
  void seeTrophies() => _update((p) => p.seeTrophies());

  // ------------------------------------------------------ weekly climb

  /// This week's climb as the clock sees it now.
  WeeklyView get weekly => _value.weekly.viewAt(clock());

  /// The weekly dialog was opened: the tile's dot goes.
  void seeWeekly() =>
      _update((p) => _weekly(p, p.weekly.see(WeekId.of(clock()))));

  /// Weekly goal [i] reached in a climb of [week]: true once a week, false
  /// after that or for a week older than one played.
  bool reachWeeklyGoal(WeekId week, int i) =>
      _update((p) => _weekly(p, p.weekly.reach(week, i)), waitForLoad: false);

  /// A weekly climb of [week] ended at [meters].
  void recordWeeklyClimb(WeekId week, int meters) => _update(
    (p) => _weekly(p, p.weekly.climbed(week, meters)),
    waitForLoad: false,
  );

  static Progress? _weekly(Progress p, WeeklyState? w) =>
      w == null ? null : p.copyWith(weekly: w);

  // ---------------------------------------------------------- the daily

  /// Today's daily reward, or null when it's claimed or not loaded yet.
  DailyOffer? get dailyOffer => _loaded ? _value.dailyOffer(clock()) : null;

  /// Claims today's reward [times] over. Returns the coins added, 0 when
  /// none.
  int claimDaily({int times = 1}) {
    final offer = dailyOffer;
    if (offer == null) return 0;
    return _update(
          (p) => p.claimDaily(clock(), times: times),
          waitForLoad: false,
        )
        ? offer.coins * times
        : 0;
  }

  // ------------------------------------------------- the Supporter Pack

  /// Grants the Supporter Pack (once loaded). Returns the coins it added:
  /// 0 when this install already got them or the store isn't loaded yet.
  int grantSupporter({required bool select}) {
    final before = _value.coins;
    _update((p) => p.grantSupporter(select: select));
    return _loaded ? _value.coins - before : 0;
  }

  // ----------------------------------------------------------- settings

  /// Changes the settings as they are now, so two quick toggles both stick.
  void updateSettings(GameSettings Function(GameSettings) change) =>
      _update((p) => p.copyWith(settings: change(p.settings)));

  void setPlayerName(String name) =>
      _update((p) => p.copyWith(playerName: name));

  /// One more meeting of [hazard] with its hint pill shown.
  void countHazardHint(ZoneHazard hazard) => _update(
    (p) => p.copyWith(
      hazardHints: {...p.hazardHints, hazard: (p.hazardHints[hazard] ?? 0) + 1},
    ),
  );

  void setTutorialDone(bool done) =>
      _update((p) => p.copyWith(tutorialDone: done));
}
