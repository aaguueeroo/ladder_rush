import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;

import '../game/achievements.dart';
import '../game/components/entity.dart';
import '../game/buildings.dart';
import '../game/components/obstacles.dart';
import '../game/components/pickups.dart';
import '../game/config.dart';
import '../game/daily_reward.dart';
import '../game/parkour_rush_game.dart';
import '../game/missions.dart';
import '../game/palette.dart';
import '../game/progress.dart';
import '../game/weekly.dart';
import '../game/zone_hazards.dart';
import '../game/shop.dart';
import '../game/skills.dart';
import '../game/spawner.dart';
import 'city_map.dart';
import 'shop_screen.dart';
import 'skills_row.dart';
import 'widgets.dart';

/// Store screenshot mode (`--dart-define=SCREENSHOTS=true`, see
/// [kScreenshots]): the app starts from a seeded mid-game save, draws the
/// caption band and plays the six moments of the store-presence spec one
/// after the other. Before each capture it prints `SHOT <n> ready` and
/// holds still for [hold], so `tool/capture_screenshots.sh` can take it.
class ScreenshotDirector {
  ScreenshotDirector({this.hold = const Duration(seconds: 4)});

  final Duration hold;

  /// The caption on the band, or null between scenes.
  final caption = ValueNotifier<String?>(null);

  /// The Strength level the seed has before #2's buy, which raises it to
  /// the spec's 6.
  static const _strengthBeforeBuy = 5;

  /// The balance after #2's buy.
  static const _coinsAfterBuy = 1240;

  /// The Office Tower's best: 46% of its 375m roof.
  static const _officeTowerBest = 173;

  /// The mid-game save every screenshot starts from (store-presence spec,
  /// Seeds): Stage 2 · Autumn, the Office Tower current, the Rocket owned
  /// and new in the shop, the skills bought, today's reward claimed.
  static Progress seed(DateTime now) {
    final buildingIndex = 2;
    return Progress(
      tutorialDone: true,
      coachMarkSeen: true,
      coins:
          _coinsAfterBuy +
          skillPrice(_strengthBeforeBuy, buildingIndex, stage: 2)!,
      playerName: 'Alex',
      rank: 4,
      ownedClimbers: const {kDefaultClimberId, 'washer', 'firefighter'},
      selectedClimber: 'firefighter',
      stage: 2,
      stageRewardsClaimed: 1,
      stageDoubleClaimed: 1,
      earlierBests: {
        1: [for (final b in stageOf(1).buildings) b.roofMeters],
      },
      buildingsCleared: buildingIndex,
      mapClearsSeen: buildingIndex,
      mapStageSeen: 2,
      buildingBest: [
        for (final b in stageOf(2).buildings.take(buildingIndex)) b.roofMeters,
        _officeTowerBest,
      ],
      skills: const SkillLevels({
        Skill.stamina: 4,
        Skill.strength: _strengthBeforeBuy,
        Skill.agility: 2,
        Skill.income: 1,
      }),
      // The shop sees nothing new but the Rocket (the SHOP dot, NEW).
      shopSeenCoins: 99999,
      daily: DailyState(day: 3, lastClaimDay: DailyState.dayNumber(now)),
      // Every trophy already in: no popup or trophy toast in a scene.
      trophies: {for (final t in Trophy.values) t: now},
      trophiesBackfilled: true,
      // Every hazard already met: no hint pill over a scene.
      hazardHints: {for (final z in ZoneHazard.values) z: kHazardHintMeetings},
      // This week's dialog already opened: no dot on WEEKLY.
      weekly: WeeklyState(weekKey: WeekId.of(now).key, seen: true),
      missions: const [
        Mission(type: MissionType.climbs, goal: 25, progress: 14),
        Mission(type: MissionType.pots, goal: 12, progress: 7),
        Mission(type: MissionType.rockets, goal: 2, progress: 1),
      ],
    );
  }

  /// #1's moment: Stage 1, the Corner House, no gear yet; a best below
  /// the climber.
  static Progress _stage1(Progress seed) => seed.copyWith(
    stage: 1,
    stageRewardsClaimed: 0,
    stageDoubleClaimed: 0,
    earlierBests: const {},
    buildingsCleared: 0,
    mapClearsSeen: 0,
    mapStageSeen: 1,
    buildingBest: const [_cornerHouseBest],
    skills: SkillLevels.zero,
    selectedClimber: kDefaultClimberId,
  );

  /// The Corner House's best in #1: the climber at 48m has not passed it,
  /// so the HUD shows BEST (passed, it would say NEW BEST).
  static const _cornerHouseBest = 54;

  /// #5's moment: Stage 3 · Winter, nothing cleared yet (the Corner House
  /// current); the Spare helmet owned (and already told).
  static Progress _stage3(Progress seed) => seed.copyWith(
    stage: 3,
    stageRewardsClaimed: 2,
    stageDoubleClaimed: 2,
    buildingsCleared: 0,
    mapClearsSeen: 0,
    mapStageSeen: 3,
    buildingBest: const [],
    spareHelmetTold: true,
    gearSeen: 2,
  );

  /// The best on the endless building (the menu's BEST chip).
  static const seedBest = 1150;

  static const _captions = [
    'CLIMB TO THE ROOF',
    'LEVEL UP YOUR SKILLS',
    'JUMP FURTHER, LEAP FASTER',
    'FROM HOUSE TO SKYSCRAPER',
    'NEW STAGE, NEW SEASON',
    'UNLOCK THE ROCKET',
  ];

  /// Runs every scene once: the menu, the map and the shop first (they
  /// show the seeded save), then the three climbs.
  Future<void> run(BuildContext context, ParkourRushGame game) async {
    await game.progress.ready;
    // The first frames of a debug build are slow: let the menu settle.
    await _wait(3000);
    if (!context.mounted) return;
    await _shot(2, () => _skillBuy(context, game));
    if (!context.mounted) return;
    await _shot(4, () => _cityMap(context, game));
    if (!context.mounted) return;
    Navigator.of(context).pop();
    await _wait(800);
    if (!context.mounted) return;
    await _shot(6, () => _gear(context, game));
    if (!context.mounted) return;
    Navigator.of(context).pop();
    await _wait(600);
    final seeded = game.progress.value;
    game.progress.stageScene(_stage1(seeded));
    await _shot(1, () => _cornerHouseRoof(game));
    game.progress.stageScene(seeded);
    await _shot(3, () => _longGap(game));
    game.progress.stageScene(_stage3(seeded));
    await _shot(5, () => _winter(game));
    game.progress.stageScene(seeded);
    timeDilation = 1;
    debugPrint('SHOTS done');
  }

  Future<void> _shot(int n, Future<void> Function() scene) async {
    caption.value = _captions[n - 1];
    await scene();
    debugPrint('SHOT $n ready');
    await Future<void>.delayed(hold);
    timeDilation = 1;
    _holding?.cancel();
    _holding = null;
  }

  /// Keeps a moment on screen through the hold (the buy's flash).
  Timer? _holding;

  static Future<void> _wait(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// A climb of the current building at [meters] with only what the scene
  /// places in it.
  static void _climbAt(ParkourRushGame game, int meters, String look) {
    // A fresh HUD for this climb's building and gear.
    game.overlays.remove(ParkourRushGame.overlayHud);
    game.startRun(startMeters: meters);
    game.spawner.nextRowHeight = double.infinity;
    for (final e in game.world.children.query<Entity>()) {
      e.removeFromParent();
    }
    game.player.look = climberById(look).look;
  }

  /// #2: the menu with Strength caught in its buy: the level rolled to 6,
  /// the gold flash on, the balance at 1,240, no coin in the air (bought
  /// without the flight).
  Future<void> _skillBuy(BuildContext context, ParkourRushGame game) async {
    final row = _find<SkillsRowState>(context);
    game.progress.buySkill(Skill.strength);
    void flash() => row?.tileOf(Skill.strength).currentState?.pop();
    // The level's roll and the balance's count settle first, then the
    // border turns gold (a 60 ms tween).
    await _wait(400);
    flash();
    await _wait(120);
    // Frozen: each new pop restarts at scale 1 and keeps the flash on.
    timeDilation = 200;
    flash();
    _holding = Timer.periodic(const Duration(milliseconds: 200), (_) {
      flash();
    });
    await _wait(100);
  }

  /// #4: the city map, scrolled to the Office Tower as it opens.
  Future<void> _cityMap(BuildContext context, ParkourRushGame game) async {
    // The menu steps aside under it, as when MAP is tapped (and stays
    // away for the shop after it).
    game.overlays.remove(ParkourRushGame.overlayMenu);
    unawaited(showCityMap(context, game));
    await _wait(2000);
  }

  /// #6: the shop opens on GEAR, the Rocket new, its card scrolled to
  /// the top of the list with the gear below it.
  Future<void> _gear(BuildContext context, ParkourRushGame game) async {
    final routes = Navigator.of(context).context;
    unawaited(showShop(context, game));
    await _wait(1500);
    if (!routes.mounted) return;
    final rocket = _findText(routes, 'Rocket');
    if (rocket != null) {
      await Scrollable.ensureVisible(rocket, alignment: 0.06);
    }
    await _wait(500);
  }

  /// #1: the Corner House's last floors, its rooftop above; a leap to the
  /// right as the shutter swings open on the middle column, CLOSE CALL!.
  Future<void> _cornerHouseRoof(ParkourRushGame game) async {
    // At 48m the rooftop shows whole under the band; the 500 ms before
    // the leap climbs a little higher, as the spec allows.
    _climbAt(game, 48, kDefaultClimberId);
    final h = game.distance;
    for (var i = 0; i < 3; i++) {
      game.world.add(Coin(2, h + kFloorHeight * 0.9 + i * 45));
    }
    game.coins.value = 38;
    await _wait(500);
    game.world.add(
      Blocker(SpawnKind.shutters, 1, Spawner.rowCentre(game.distance + 40)),
    );
    game.moveRight();
    await _wait(90);
    game.pops.show('CLOSE CALL!', color: Palette.uiCream, sub: '+5');
    game.grip = 0.6;
    await _wait(60);
    game.pauseEngine();
  }

  /// #3: the Office Tower at 160m (a 2-floor gap can come from 150m;
  /// below its 173m best, so BEST stays), the climber taking off into a
  /// 2-floor gap: the whole gap above, its sign just below, BIG JUMP!
  /// risen clear of the climber.
  Future<void> _longGap(ParkourRushGame game) async {
    const meters = 160;
    const at = meters * kUnitsPerMeter;
    _climbAt(game, meters - 4, 'washer');
    game.coins.value = 96;
    // The climber, at the gap's bottom edge, sits between its lowest
    // floor and its sign a floor below it (the climber is drawn a little
    // under [ParkourRushGame.distance]).
    final gap = Gap(1, at + 0.6 * kFloorHeight, floors: 2);
    game.world.add(gap);
    // The pop shows first, so it has risen above the climber by the pause.
    const popRise = 0.4;
    while (game.distance < at - game.speed * popRise) {
      await _wait(5);
    }
    game.pops.show(
      'BIG JUMP!',
      color: Palette.uiGold,
      size: 26,
      sub: '+${kBigJumpCoinsPerFloor * gap.floors}',
    );
    while (game.distance < at) {
      await _wait(5);
    }
    game.jump();
    await _wait(20);
    game.pauseEngine();
  }

  /// #5: Stage 3 · Winter: the climber just landed on the Corner House
  /// (Stage 3's first building, #1's summer house): snow on its gable,
  /// ROOFTOP! popping, the snow falling. Where the season shows most at
  /// store size, and it reads against #1.
  Future<void> _winter(ParkourRushGame game) async {
    _climbAt(game, game.building!.roofMeters - 8, 'firefighter');
    game.coins.value = 38;
    for (var i = 0; i < 2000 && game.status.value != GameStatus.rooftop; i++) {
      await _wait(10);
    }
    // Landed, the camera settled on the roof, ROOFTOP! up and the roof
    // bonus landed in the chip; before the HUD fades for the cleared
    // screen.
    await _wait(((kRoofCameraTime + 0.9) * 1000).round());
    game.pauseEngine();
  }

  /// The element of the first `Text` saying [text], from [context] down.
  static BuildContext? _findText(BuildContext context, String text) {
    BuildContext? found;
    void visit(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w is Text && w.data == text) {
        found = e;
        return;
      }
      e.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  /// The first [T] state on screen, found from [context] down.
  static T? _find<T extends State>(BuildContext context) {
    T? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is T) {
        found = e.state as T;
        return;
      }
      e.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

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
