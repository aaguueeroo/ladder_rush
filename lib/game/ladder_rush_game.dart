import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../services/online_leaderboard.dart';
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
  final OnlineLeaderboard online;
  final Spawner spawner;
  final math.Random _rng;

  // ---- State exposed to the Flutter UI ----
  final status = ValueNotifier(GameStatus.menu);
  final meters = ValueNotifier(0);
  final coins = ValueNotifier(0);
  final boostCharge = ValueNotifier(0.0);
  final hasShield = ValueNotifier(false);
  final magnetLeft = ValueNotifier(0.0);
  final boostLeft = ValueNotifier(0.0);
  final passedBest = ValueNotifier(false);
  RunResult? lastResult;

  // ---- World state ----
  /// World height of the player (design units). Up is positive.
  double distance = 0;
  double speed = 0;
  double viewHeight = 800;
  double elapsed = 0;
  int best = 0;
  String deathCause = '';

  late final Player player;
  late final HeightMarkers markers;
  double _dyingTimer = 0;
  double _invulnerable = 0;
  double _shake = 0;
  int _coinStreakForBoost = 0;

  double get playerScreenY => viewHeight * kPlayerScreenFraction;

  /// Converts a world height to a y coordinate in the camera's view.
  double screenY(double h) => playerScreenY - (h - distance);

  /// World height at the top edge of the screen.
  double get topHeight => distance + playerScreenY;

  /// World height at the bottom edge of the screen.
  double get bottomHeight => distance - (viewHeight - playerScreenY);

  bool get isBoosting => player.boostTime > 0;
  bool get isPlaying => status.value == GameStatus.playing;

  @override
  Color backgroundColor() => const Color(0xFF4FA9E8);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    _fitCamera(size);

    world.addAll([
      Sky(),
      Building(),
      markers = HeightMarkers(),
      player = Player(),
    ]);
    best = await scores.bestScore();
    await _loadMarkers();
    // Sign-in finishes after launch; refresh the record lines when it does.
    online.status.addListener(() {
      if (online.status.value == OnlineStatus.signedIn && !isPlaying) {
        _loadMarkers();
      }
    });
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _fitCamera(size);
  }

  void _fitCamera(Vector2 size) {
    if (size.x <= 0) return;
    final zoom = size.x / kDesignWidth;
    camera.viewfinder.zoom = zoom;
    viewHeight = size.y / zoom;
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
    for (final e in world.children.whereType<Entity>().toList()) {
      e.removeFromParent();
    }
    for (final p in world.children.whereType<Debris>().toList()) {
      p.removeFromParent();
    }
    spawner.reset();
    distance = 0;
    speed = climbSpeedFor(0);
    elapsed = 0;
    _dyingTimer = 0;
    _invulnerable = 0;
    _coinStreakForBoost = 0;
    meters.value = 0;
    coins.value = 0;
    boostCharge.value = 0;
    hasShield.value = false;
    magnetLeft.value = 0;
    boostLeft.value = 0;
    passedBest.value = false;
    player.reset();

    overlays
      ..remove(overlayMenu)
      ..remove(overlayGameOver)
      ..remove(overlayPause)
      ..add(overlayHud);
    status.value = GameStatus.playing;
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

  void goToMenu() {
    overlays
      ..remove(overlayHud)
      ..remove(overlayPause)
      ..remove(overlayGameOver);
    for (final e in world.children.whereType<Entity>().toList()) {
      e.removeFromParent();
    }
    distance = 0;
    player.reset();
    status.value = GameStatus.menu;
    overlays.add(overlayMenu);
    resumeEngine();
    _loadMarkers();
  }

  /// Called by the game-over screen once the player has a name.
  Future<int?> saveResult(String name) async {
    final r = lastResult;
    if (r == null) return null;
    final rank = await scores.submit(
      ScoreEntry(name: name, meters: r.meters, date: DateTime.now()),
    );
    await scores.saveLastName(name);
    best = await scores.bestScore();
    return rank;
  }

  // --------------------------------------------------------------- input

  void moveLeft() => _input(() => player.shiftLane(-1));
  void moveRight() => _input(() => player.shiftLane(1));
  void jump() => _input(player.jump);
  void duck() => _input(player.duck);

  void _input(VoidCallback action) {
    if (!isPlaying) return;
    action();
    HapticFeedback.selectionClick();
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

    final newMeters = (distance / kUnitsPerMeter).floor();
    if (newMeters != meters.value) {
      meters.value = newMeters;
      if (!passedBest.value && best > 0 && newMeters > best) {
        passedBest.value = true;
        HapticFeedback.mediumImpact();
      }
    }

    _spawnAhead();
    player.tick(dt);
    hasShield.value = player.hasShield;
    magnetLeft.value = player.magnetTime;
    boostLeft.value = player.boostTime;
    _checkCollisions();
  }

  void _spawnAhead() {
    final ahead = topHeight + kFloorHeight * 2;
    for (final e in spawner.generateUpTo(ahead)) {
      world.add(_entityFor(e));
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

  void _checkCollisions() {
    final me = player.hitRect;
    for (final e in world.children.whereType<Entity>().toList()) {
      if (e.isRemoving || !e.isActive) continue;
      if (e is Coin && player.magnetTime > 0) e.attractTo(player);
      if (!e.hitRect.overlaps(me)) continue;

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
        _invulnerable = 1.2;
        _smash(e);
        HapticFeedback.heavyImpact();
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
    coins.value++;
    if (isBoosting) return;
    _coinStreakForBoost++;
    boostCharge.value = _coinStreakForBoost / kCoinsForBoost;
    if (_coinStreakForBoost >= kCoinsForBoost) {
      _coinStreakForBoost = 0;
      boostCharge.value = 0;
      startBoost();
    }
  }

  void startBoost() {
    player.boostTime = kBoostTime;
    HapticFeedback.mediumImpact();
  }

  void giveShield() => player.hasShield = true;
  void giveMagnet() => player.magnetTime = kMagnetTime;

  // --------------------------------------------------------------- death

  void _die(String cause) {
    deathCause = cause;
    status.value = GameStatus.dying;
    _dyingTimer = 0;
    _shake = 0.5;
    player.die();
    HapticFeedback.heavyImpact();
  }

  Future<void> _finishRun() async {
    status.value = GameStatus.gameOver;
    final previous = best;
    lastResult = RunResult(
      meters: meters.value,
      coins: coins.value,
      cause: deathCause,
      previousBest: previous,
    );
    await scores.addCoins(coins.value);
    unawaited(online.submit(meters.value));
    overlays
      ..remove(overlayHud)
      ..add(overlayGameOver);
  }

  // --------------------------------------------------------------- juice

  void _updateShake(double dt) {
    if (_shake > 0) {
      _shake = math.max(0, _shake - dt);
      final mag = _shake * 14;
      camera.viewfinder.position = Vector2(
        (_rng.nextDouble() - 0.5) * mag,
        (_rng.nextDouble() - 0.5) * mag,
      );
    } else if (camera.viewfinder.position != Vector2.zero()) {
      camera.viewfinder.position = Vector2.zero();
    }
  }

  void addShake(double amount) => _shake = math.max(_shake, amount);
}
