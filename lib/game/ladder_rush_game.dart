import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart' hide Timer;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../services/feedback.dart';
import '../services/online_leaderboard.dart';
import '../services/progress_repository.dart';
import '../services/score_repository.dart';
import 'components/building.dart';
import 'components/entity.dart';
import 'components/height_markers.dart';
import 'components/obstacles.dart';
import 'components/particles.dart';
import 'components/pickups.dart';
import 'components/player.dart';
import 'components/sky.dart';
import 'config.dart';
import 'palette.dart';
import 'shop.dart';
import 'spawner.dart';

enum GameStatus { menu, playing, paused, dying, gameOver }

/// Snapshot of the finished run, for the game-over screen.
class RunResult {
  const RunResult({
    required this.meters,
    required this.coins,
    required this.cause,
    required this.previousBest,
  });

  final int meters;
  final int coins;
  final String cause;
  final int previousBest;

  bool get isNewBest => meters > previousBest;
}

class LadderRushGame extends FlameGame with KeyboardEvents {
  LadderRushGame({
    required this.scores,
    required this.progress,
    required this.feedback,
    OnlineLeaderboard? online,
    math.Random? random,
  }) : online = online ?? OfflineLeaderboard(),
       _rng = random ?? math.Random(),
       spawner = Spawner(random: random);

  static const overlayMenu = 'menu';
  static const overlayHud = 'hud';
  static const overlayPause = 'pause';
  static const overlayGameOver = 'gameOver';

  final ScoreRepository scores;
  final ProgressStore progress;
  final GameFeedback feedback;
  final OnlineLeaderboard online;
  final Spawner spawner;
  final math.Random _rng;

  /// The game's one source of randomness, for effects too.
  math.Random get random => _rng;

  // ---- State exposed to the Flutter UI ----
  // The HUD values are refreshed at most [kHudUpdatesPerSecond] times a
  // second; game logic reads the world state below, never these.
  final status = ValueNotifier(GameStatus.menu);
  final meters = ValueNotifier(0);
  final coins = ValueNotifier(0);
  final boostCharge = ValueNotifier(0.0);
  final hasShield = ValueNotifier(false);
  final magnetLeft = ValueNotifier(0.0);
  final boostLeft = ValueNotifier(0.0);
  final passedBest = ValueNotifier(false);
  RunResult? lastResult;

  /// What the upgrades give this run, read from the progress at
  /// [startRun]; nothing reads the progress store mid-run.
  RunTuning tuning = RunTuning.base;

  // ---- World state ----
  /// World height of the player (design units). Up is positive.
  double distance = 0;
  double speed = 0;
  double viewHeight = 800;
  double elapsed = 0;
  int best = 0;
  String deathCause = '';

  /// Device pixels per logical pixel, for art drawn into images.
  double devicePixelRatio = 1;

  late final Player player;
  late final HeightMarkers markers;
  double _dyingTimer = 0;
  double _invulnerable = 0;
  double _shake = 0;
  double _hudClock = 0;

  /// Coins collected outside a boost since the last one: [kCoinsForBoost]
  /// of them fire the next.
  int _coinsTowardBoost = 0;
  Timer? _idleTicker;

  /// The finished run as saved, so a name typed afterwards renames it.
  Future<ScoreEntry?>? _savedRun;

  double get playerScreenY => viewHeight * kPlayerScreenFraction;

  /// Converts a world height to a y coordinate in the camera's view.
  double screenY(double h) => playerScreenY - (h - distance);

  /// World height at the top edge of the screen.
  double get topHeight => distance + playerScreenY;

  /// World height at the bottom edge of the screen.
  double get bottomHeight => distance - (viewHeight - playerScreenY);

  /// Whole meters climbed so far in this run.
  int get climbedMeters => (distance / kUnitsPerMeter).floor();

  bool get isBoosting => player.boostTime > 0;
  bool get isPlaying => status.value == GameStatus.playing;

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
      ..register<Gap>();

    world.addAll([
      Sky(),
      Building(),
      markers = HeightMarkers(),
      player = Player(),
    ]);
    // Records load in the background: the first frame doesn't wait.
    unawaited(_refreshRecords());
    // Sign-in finishes after launch; refresh the record lines when it does.
    online.status.addListener(_onOnlineStatus);
  }

  @override
  void onMount() {
    super.onMount();
    if (status.value == GameStatus.menu) _startIdle();
  }

  @override
  void onRemove() {
    online.status.removeListener(_onOnlineStatus);
    _stopIdle();
    super.onRemove();
  }

  void _onOnlineStatus() {
    if (online.status.value == OnlineStatus.signedIn && !isPlaying) {
      _loadMarkers();
    }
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
    final zoom = size.x / kDesignWidth;
    camera.viewfinder.zoom = zoom;
    viewHeight = size.y / zoom;
  }

  Future<void> _refreshRecords() async {
    best = await scores.bestScore();
    await _loadMarkers();
  }

  Future<void> _loadMarkers() async {
    final top = await scores.topScores(limit: 5);
    final world = await online.topScores(limit: 5);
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

  void startRun() {
    _clearWorld();
    tuning = progress.value.tuning;
    spawner
      ..reset()
      ..powerUpRows = tuning.powerUpRows
      ..powerUpChance = tuning.powerUpChance;
    distance = 0;
    speed = climbSpeedFor(0);
    elapsed = 0;
    _dyingTimer = 0;
    _invulnerable = 0;
    _coinsTowardBoost = 0;
    _savedRun = null;
    player.reset();
    _publishHud(force: true);
    coins.value = 0;
    boostCharge.value = 0;
    passedBest.value = false;

    overlays
      ..remove(overlayMenu)
      ..remove(overlayGameOver)
      ..remove(overlayPause)
      ..add(overlayHud);
    status.value = GameStatus.playing;
    _stopIdle();
    resumeEngine();
  }

  void pauseRun() {
    if (status.value != GameStatus.playing) return;
    status.value = GameStatus.paused;
    overlays.add(overlayPause);
    pauseEngine();
  }

  void resumeRun() {
    if (status.value != GameStatus.paused) return;
    overlays.remove(overlayPause);
    status.value = GameStatus.playing;
    resumeEngine();
  }

  /// Leaves a paused run for the menu. The coins collected still count.
  void quitRun() {
    if (status.value == GameStatus.paused) progress.addCoins(coins.value);
    goToMenu();
  }

  void goToMenu() {
    overlays
      ..remove(overlayHud)
      ..remove(overlayPause)
      ..remove(overlayGameOver);
    _clearWorld();
    distance = 0;
    player.reset();
    status.value = GameStatus.menu;
    overlays.add(overlayMenu);
    _startIdle();
    _loadMarkers();
  }

  void _clearWorld() {
    for (final e in world.children.query<Entity>()) {
      e.removeFromParent();
    }
    for (final d in world.children.whereType<Debris>()) {
      d.removeFromParent();
    }
  }

  /// Called by the game-over screen with the name the player typed. The run
  /// was already saved when it ended; this renames it if needed. Returns
  /// its rank on the on-phone leaderboard, or null.
  Future<int?> saveResult(String name) async {
    final saved = await _savedRun;
    progress.setPlayerName(name);
    if (saved == null) return null;
    if (saved.name != name) {
      await scores.rename(saved, name);
      _savedRun = Future.value(saved.withName(name));
      await _loadMarkers();
    }
    final top = await scores.topScores();
    final i = top.indexWhere(saved.withName(name).isSameRun);
    return i < 0 ? null : i + 1;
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
    if (state == AppLifecycleState.resumed) {
      if (status.value == GameStatus.menu) _startIdle();
    } else {
      pauseRun();
      _stopIdle();
    }
  }

  // --------------------------------------------------------------- input

  void moveLeft() => _shift(-1);
  void moveRight() => _shift(1);

  void jump() {
    if (!isPlaying || !player.jump()) return;
    feedback
      ..play(Sfx.jump)
      ..haptic(HapticLevel.light);
  }

  void duck() {
    if (!isPlaying) return;
    player.duck();
    feedback
      ..play(Sfx.duck)
      ..haptic(HapticLevel.light);
  }

  void _shift(int dir) {
    if (!isPlaying) return;
    // Against the building edge: a tiny shake, no haptic.
    if (!player.shiftLane(dir)) return;
    feedback
      ..play(Sfx.swipe)
      ..haptic(HapticLevel.light);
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
      if (status.value == GameStatus.menu ||
          status.value == GameStatus.gameOver) {
        startRun();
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
    elapsed += dt;

    switch (status.value) {
      case GameStatus.playing:
        _updatePlaying(dt);
      case GameStatus.dying:
        _dyingTimer += dt;
        if (_dyingTimer > 1.3) _finishRun();
      case GameStatus.menu:
      case GameStatus.paused:
      case GameStatus.gameOver:
        break;
    }

    _updateShake(dt);
    super.update(dt);
  }

  void _updatePlaying(double dt) {
    final m = distance / kUnitsPerMeter;
    var s = climbSpeedFor(m);
    if (player.isAirborne) s *= kJumpSpeedFactor;
    if (isBoosting) s *= kBoostSpeedFactor;
    // Smooth speed changes so boosts ease in and out.
    speed += (s - speed) * math.min(1, dt * 6);
    distance += speed * dt;
    if (_invulnerable > 0) _invulnerable -= dt;

    if (!passedBest.value && best > 0 && climbedMeters > best) {
      passedBest.value = true;
      feedback
        ..play(Sfx.newBest)
        ..haptic(HapticLevel.medium);
    }

    _spawnAhead();
    final wasBoosting = isBoosting;
    player.tick(dt);
    if (wasBoosting && !isBoosting) {
      _invulnerable = math.max(_invulnerable, kBoostGraceTime);
    }
    _hudClock += dt;
    _publishHud();
    _checkCollisions(dt);
  }

  /// Copies the run's state to the HUD, at most [kHudUpdatesPerSecond]
  /// times a second unless [force]d.
  void _publishHud({bool force = false}) {
    if (!force && _hudClock < 1 / kHudUpdatesPerSecond) return;
    _hudClock = 0;
    meters.value = climbedMeters;
    hasShield.value = player.hasShield;
    magnetLeft.value = player.magnetTime;
    boostLeft.value = player.boostTime;
  }

  void _spawnAhead() {
    final events = spawner.generateUpTo(topHeight + kFloorHeight * 2);
    for (var i = 0; i < events.length; i++) {
      world.add(_entityFor(events[i]));
    }
  }

  Entity _entityFor(SpawnEvent e) => switch (e.kind) {
    SpawnKind.shutters ||
    SpawnKind.acUnit ||
    SpawnKind.balcony => Blocker(e.kind, e.lane, e.height),
    SpawnKind.gap => Gap(e.lane, e.height),
    SpawnKind.potThrower => PotThrower(e.lane, e.height),
    SpawnKind.pigeon => Pigeon(e.height, fromLeft: e.fromLeft),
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
      if (!e.overlaps(left, top, right, bottom)) continue;

      if (e is Pickup) {
        e.collect(this);
        continue;
      }
      if (e is! Hazard) continue;
      final hazard = e;
      if (!hazard.hits(player)) continue;

      if (isBoosting || _invulnerable > 0) {
        if (isBoosting) _smash(e);
        continue;
      }
      if (player.hasShield) {
        player.hasShield = false;
        _invulnerable = kShieldGraceTime;
        _smash(e);
        feedback
          ..play(Sfx.helmetBreak)
          ..haptic(HapticLevel.heavy);
        continue;
      }
      _die(hazard.deathMessage);
      return;
    }
  }

  void _smash(Entity e) {
    final c = e.hitRect.center;
    world.add(Debris.burst(Vector2(c.dx, c.dy), e.debrisColor, _rng));
    _shake = 0.25;
    e.removeFromParent();
  }

  // ------------------------------------------------------------- pickups

  void collectCoin() {
    feedback.coin();
    coins.value++;
    if (isBoosting) return;
    _coinsTowardBoost++;
    boostCharge.value = _coinsTowardBoost / tuning.coinsForBoost;
    if (_coinsTowardBoost >= tuning.coinsForBoost) {
      _coinsTowardBoost = 0;
      boostCharge.value = 0;
      startBoost();
    }
  }

  void startBoost() {
    player.boostTime = tuning.boostTime;
    feedback
      ..play(Sfx.rocketStart)
      ..haptic(HapticLevel.medium);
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

  // --------------------------------------------------------------- death

  void _die(String cause) {
    deathCause = cause;
    status.value = GameStatus.dying;
    _dyingTimer = 0;
    _shake = 0.5;
    player.die();
    feedback
      ..play(Sfx.crash)
      ..haptic(HapticLevel.heavy);
  }

  void _finishRun() {
    final result = RunResult(
      meters: climbedMeters,
      coins: coins.value,
      cause: deathCause,
      previousBest: best,
    );
    lastResult = result;
    _publishHud(force: true);
    status.value = GameStatus.gameOver;
    overlays
      ..remove(overlayHud)
      ..add(overlayGameOver);
    // Nothing moves behind the game-over screen.
    pauseEngine();
    _savedRun = _saveRun(result);
  }

  /// Saves a finished run straight away, under the last name used, so it
  /// counts even if the player never taps a button on the game-over screen.
  Future<ScoreEntry?> _saveRun(RunResult result) async {
    unawaited(online.submit(result.meters));
    progress.addCoins(result.coins);
    try {
      await progress.ready;
      final name = progress.value.playerName ?? ScoreEntry.defaultName;
      final entry = ScoreEntry(
        name: name,
        meters: result.meters,
        date: DateTime.now(),
      );
      await scores.submit(entry);
      await _refreshRecords();
      return entry;
    } catch (e) {
      if (kDebugMode) debugPrint('Saving the run failed: $e');
      return null;
    }
  }

  // --------------------------------------------------------------- juice

  void _updateShake(double dt) {
    final position = camera.viewfinder.position;
    if (_shake > 0) {
      _shake = math.max(0, _shake - dt);
      final mag = _shake * 14;
      camera.viewfinder.position = position
        ..setValues(
          (_rng.nextDouble() - 0.5) * mag,
          (_rng.nextDouble() - 0.5) * mag,
        );
    } else if (!position.isZero()) {
      camera.viewfinder.position = position..setZero();
    }
  }

  void addShake(double amount) => _shake = math.max(_shake, amount);
}
