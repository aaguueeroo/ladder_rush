import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;

import '../game/achievements.dart';
import '../game/components/entity.dart';
import '../game/components/obstacles.dart';
import '../game/components/pickups.dart';
import '../game/config.dart';
import '../game/course.dart';
import '../game/daily_reward.dart';
import '../game/parkour_rush_game.dart';
import '../game/missions.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../game/weekly.dart';
import '../game/zone_hazards.dart';
import '../game/shop.dart';
import '../game/spawner.dart';
import 'shop_screen.dart';
import 'widgets.dart';

/// Store screenshot mode (`--dart-define=SCREENSHOTS=true`, see
/// [kScreenshots]): the app starts from seeded progress, draws the caption
/// band and plays the six moments of the store-presence spec one after the
/// other. Before each capture it prints `SHOT <n> ready` and holds still
/// for [hold], so `tool/capture_screenshots.sh` can take it.
class ScreenshotDirector {
  ScreenshotDirector({this.hold = const Duration(seconds: 4)});

  final Duration hold;

  /// The caption on the band, or null between scenes.
  final caption = ValueNotifier<String?>(null);

  /// The progress the screenshots start from: three climbers owned, the
  /// Firefighter in use, 5,450 coins (the Night Owl affordable), today's
  /// reward already claimed.
  static Progress seed(DateTime now) => Progress(
    tutorialDone: true,
    coins: 5450,
    playerName: 'Alex',
    rank: 4,
    ownedClimbers: const {kDefaultClimberId, 'washer', 'firefighter'},
    selectedClimber: 'firefighter',
    shopSeenCoins: 5450,
    daily: DailyState(day: 3, lastClaimDay: DailyState.dayNumber(now)),
    // Every trophy already in: no popup or trophy toast in a scene.
    trophies: {for (final t in Trophy.values) t: now},
    trophiesBackfilled: true,
    // Every hazard already met: no hint pill over a scene.
    hazardHints: {for (final z in ZoneHazard.values) z: kHazardHintMeetings},
    // This week's dialog already opened: no dot on WEEKLY.
    weekly: WeeklyState(weekKey: WeekId.of(now).key, seen: true),
    // Counted when a climb ends: only the game-over climb ends, so the
    // panel shows it completing there and nowhere else.
    missions: const [
      Mission(type: MissionType.climbs, goal: 25, progress: 24),
      Mission(type: MissionType.pots, goal: 12, progress: 7),
      Mission(type: MissionType.rockets, goal: 2, progress: 1),
    ],
  );

  /// The best height before the game-over climb, so it ends on a new best.
  static const seedBest = 1150;

  static const _captions = [
    'ONE THUMB, ENDLESS CLIMB',
    'DODGE FALLING FLOWER POTS',
    'CLIMB TO THE STARS',
    'RIDE THE ROCKET',
    'PICK YOUR CLIMBER',
    'BEAT YOUR BEST',
  ];

  /// Runs every scene once. The shop goes first: it shows the seeded
  /// coins, which the climbs after it change.
  Future<void> run(BuildContext context, ParkourRushGame game) async {
    await game.progress.ready;
    // The first frames of a debug build are slow: let the menu settle.
    await _wait(3000);
    if (!context.mounted) return;
    await _shot(5, () => _shop(context, game));
    if (!context.mounted) return;
    Navigator.of(context).pop();
    await _wait(600);
    await _shot(1, () => _laneChange(game));
    await _shot(2, () => _closeCall(game));
    await _shot(3, () => _stratosphere(game));
    await _shot(4, () => _rocket(game));
    await _shot(6, () => _newBest(game));
    timeDilation = 1;
    debugPrint('SHOTS done');
  }

  Future<void> _shot(int n, Future<void> Function() scene) async {
    caption.value = _captions[n - 1];
    await scene();
    debugPrint('SHOT $n ready');
    await Future<void>.delayed(hold);
  }

  static Future<void> _wait(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// A climb at [meters] with only what the scene places in it, on the
  /// endless building: the store shots show its zones.
  static void _climbAt(ParkourRushGame game, int meters, String look) {
    game.startRun(startMeters: meters, on: const EndlessCourse());
    game.spawner.nextRowHeight = double.infinity;
    for (final e in game.world.children.query<Entity>()) {
      e.removeFromParent();
    }
    game.player.look = climberById(look).look;
  }

  /// The menu steps aside under the shop, as when SHOP is tapped.
  Future<void> _shop(BuildContext context, ParkourRushGame game) async {
    game.overlays.remove(ParkourRushGame.overlayMenu);
    unawaited(showShop(context, game, showcase: true));
    await _wait(2000);
  }

  Future<void> _laneChange(ParkourRushGame game) async {
    _climbAt(game, 231, kDefaultClimberId);
    final h = game.distance;
    for (var i = 0; i < 5; i++) {
      game.world.add(Coin(2, h + kFloorHeight * 0.9 + i * 45));
    }
    game.world.add(
      Blocker(SpawnKind.shutters, 1, Spawner.rowCentre(h + kFloorHeight * 2.4)),
    );
    game.coins.value = 48;
    await _wait(500);
    game.moveRight();
    await _wait(90);
    game.pauseEngine();
  }

  /// The neighbour winds up far above the screen (the red column is the
  /// warning on screen); for the picture the window is brought down into
  /// view as the climber steps out of the column.
  Future<void> _closeCall(ParkourRushGame game) async {
    _climbAt(game, 520, kDefaultClimberId);
    game.coins.value = 112;
    final thrower = PotThrower(1, game.distance + kFloorHeight * 14);
    game.world.add(thrower);
    for (var i = 0; i < 200 && !thrower.isWindingUp; i++) {
      await _wait(20);
    }
    await _wait(250);
    thrower.h = Spawner.rowCentre(game.distance + kFloorHeight * 2.5);
    game.moveLeft();
    game.combo.value = 3;
    game.pops.show('CLOSE CALL!', sub: '×3');
    await _wait(80);
    game.pauseEngine();
  }

  Future<void> _stratosphere(ParkourRushGame game) async {
    _climbAt(game, 2594, 'astronaut');
    // Already above the best: the zone banner is the moment, not the
    // NEW BEST! pop.
    game.passedBest.value = true;
    game.coins.value = 640;
    for (var i = 0; i < 100 && game.climbedMeters < 2600; i++) {
      await _wait(30);
    }
    // The zone's own hazard on the next column: space junk half-way down,
    // its ring growing where it will land.
    // Timed in the game's own clock, so the banner and the junk meet the
    // same way on every device.
    final junk = SpaceJunk(
      2,
      game.distance + kPlayerHeight / 2 + game.speed * (kJunkWarnTime + 0.25),
    );
    game.world.add(junk);
    for (var i = 0; i < 200 && junk.screenY < game.playerScreenY * 0.45; i++) {
      await _wait(10);
    }
    game.pauseEngine();
  }

  Future<void> _rocket(ParkourRushGame game) async {
    _climbAt(game, 1050, 'firefighter');
    game.coins.value = 205;
    game.startBoost();
    // Rows again from just ahead, for the rocket to smash and collect.
    game.spawner.nextRowHeight = game.distance + kFloorHeight;
    await _wait(700);
    game.pauseEngine();
  }

  /// Starts above the seeded best and falls a few meters higher. The coins
  /// are spent first, so no Second Wind is offered (and no video is ever
  /// ready in this mode, so there is no ×2 either).
  Future<void> _newBest(ParkourRushGame game) async {
    game.progress.spend(game.progress.value.coins);
    _climbAt(game, 1270, kDefaultClimberId);
    for (var i = 0; i < 200 && game.climbedMeters < 1284; i++) {
      await _wait(30);
    }
    game.coins.value = 186;
    game.world.add(
      Blocker(SpawnKind.balcony, game.player.lane, game.distance + 10),
    );
    for (var i = 0; i < 200 && game.status.value != GameStatus.gameOver; i++) {
      await _wait(30);
    }
    // The panel's animations all but stop just after the mission turns
    // done, with the NEW BEST confetti fallen past the chip.
    await _wait(_confettiMidFall);
    timeDilation = 200;
  }

  /// From the game-over screen opening: the score counts up (280 + 600 ms),
  /// the confetti starts as it passes the best (about 600 ms) and falls for
  /// 1,200 ms, the first mission turns done at about 1,300 ms. At 1,550 ms
  /// every piece is below the NEW BEST! chip, still well visible.
  static const _confettiMidFall = 1550;

  /// The caption band over [child], which lays out below it.
  Widget frame(Widget child) => ValueListenableBuilder(
    valueListenable: caption,
    child: child,
    builder: (context, text, child) =>
        _CaptionFrame(caption: text, child: child!),
  );
}

class _CaptionFrame extends StatelessWidget {
  const _CaptionFrame({required this.caption, required this.child});

  /// The band's own height under the top inset.
  static const _band = 128.0;
  static const _line = 4.0;

  final String? caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inset = media.padding.top;
    final height = inset + _band;
    final text = caption;
    return Stack(
      children: [
        MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(top: height),
            viewPadding: media.viewPadding.copyWith(top: height),
          ),
          child: child,
        ),
        if (text != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height,
            // Above the navigator: Material gives the text its style.
            child: Material(
              color: Palette.uiAccent,
              shape: const Border(
                bottom: BorderSide(color: Palette.uiInk, width: _line),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, inset, 24, _line),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: media.size.width - 48,
                      ),
                      child: _Caption(text),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// White, outlined, upper case, at most two lines.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: OutlinedText(text.toUpperCase(), size: 40, stroke: 6),
  );
}
