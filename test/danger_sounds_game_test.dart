import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/components/obstacles.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/feedback.dart';
import 'package:parkour_rush/services/progress_repository.dart';

import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

/// Each hazard's danger sounds as the climb meets it (settings-and-sound
/// spec, Danger sounds): notice, warning, now, panned to where it is.
const _danger = {
  Sfx.windowCreak,
  Sfx.pigeonWarn,
  Sfx.wingFlap,
  Sfx.duckNow,
  Sfx.jumpNow,
  Sfx.cradleCreak,
  Sfx.gust,
  Sfx.gustPush,
  Sfx.gustHold,
  Sfx.buzz,
  Sfx.crackle,
  Sfx.junkLand,
};

void main() {
  Future<(ParkourRushGame, FakeFeedback)> climb(
    WidgetTester tester, {
    ProgressStore? progress,
    int startMeters = 500,
  }) async {
    final feedback = FakeFeedback();
    final game = await pumpGame(tester, feedback: feedback, progress: progress);
    game.startRun(startMeters: startMeters, on: endless);
    await emptyWorld(tester, game);
    game.invulnerableFor = 600;
    return (game, feedback);
  }

  /// Frame by frame until [done] (at most [seconds]): the game time at
  /// which each [sound] started.
  Future<List<double>> timesOf(
    WidgetTester tester,
    ParkourRushGame game,
    FakeFeedback feedback,
    Sfx sound,
    bool Function() done, {
    double seconds = 5,
  }) async {
    final times = <double>[];
    for (var t = 0.0; t < seconds && !done(); t += 1 / 60) {
      final before = feedback.sounds.length;
      game.update(1 / 60);
      for (var i = before; i < feedback.sounds.length; i++) {
        if (feedback.sounds[i] == sound) times.add(game.elapsed);
      }
    }
    await tester.pump();
    return times;
  }

  List<double> gaps(List<double> times) => [
    for (var i = 1; i < times.length; i++) times[i] - times[i - 1],
  ];

  /// The danger sounds heard (the climb's others left out), and their pans.
  List<Sfx> heard(FakeFeedback f) => [
    for (final s in f.sounds)
      if (_danger.contains(s)) s,
  ];
  List<double> pansOf(FakeFeedback f) => [
    for (var i = 0; i < f.sounds.length; i++)
      if (_danger.contains(f.sounds[i])) f.pans[i],
  ];

  testWidgets('a flower pot: the shutter creaks from its column, then its '
      'whistle slides down until it reaches the climber', (tester) async {
    final (game, feedback) = await climb(tester);
    // Where the spawner puts a new row: past the top of the screen.
    final thrower = PotThrower(
      0,
      game.topHeight + kFloorHeight * kSpawnAheadFloors,
    );
    game.world.add(thrower);
    await tester.pump();
    await advanceUntil(tester, game, () => thrower.isWindingUp);
    expect(heard(feedback), [Sfx.windowCreak]);
    expect(pansOf(feedback), [-kDangerPan]);
    expect(feedback.loops[SfxLoop.potFall], isNot(isTrue));

    await advanceUntil(tester, game, () => thrower.pot != null);
    // Mounted on the next frame.
    await advance(tester, game, 1 / 60);
    final pitches = <double>[];
    for (var i = 0; i < 120 && thrower.pot!.timeToImpact > 0; i++) {
      await advance(tester, game, 1 / 60);
      if (feedback.loops[SfxLoop.potFall] ?? false) {
        pitches.add(feedback.loopSettings[SfxLoop.potFall]!.pitch);
      }
    }
    expect(pitches.length, greaterThan(30));
    expect(pitches.first, greaterThan(0.95));
    expect(pitches.last, lessThan(kWhistleLowPitch + 0.05));
    for (var i = 1; i < pitches.length; i++) {
      expect(pitches[i], lessThanOrEqualTo(pitches[i - 1]));
    }
    expect(feedback.loopSettings[SfxLoop.potFall]!.pan, -kDangerPan);
    await advance(tester, game, 1 / 60);
    expect(feedback.loops[SfxLoop.potFall], isFalse);
  });

  testWidgets('a pigeon: its coo from its side, wing flaps faster as it '
      'launches, then duck now', (tester) async {
    final (game, feedback) = await climb(tester);
    final pigeon = Pigeon(game.topHeight + 5, fromLeft: false);
    game.world.add(pigeon);
    await tester.pump();
    final flaps = await timesOf(
      tester,
      game,
      feedback,
      Sfx.wingFlap,
      () => heard(feedback).contains(Sfx.duckNow),
    );
    expect(heard(feedback).first, Sfx.pigeonWarn);
    expect(heard(feedback).last, Sfx.duckNow);
    expect(flaps.length, greaterThanOrEqualTo(2));
    expect(gaps(flaps).last, lessThan(0.35));
    // From the right.
    expect(pansOf(feedback).toSet(), {kDangerPan});
    // Launched: no more flaps.
    expect(pigeon.isWarning, isFalse);
    final flapped = heard(feedback).where((s) => s == Sfx.wingFlap).length;
    await advance(tester, game, 1);
    expect(heard(feedback).where((s) => s == Sfx.wingFlap), hasLength(flapped));
  });

  testWidgets('bare wall: jump now once, as its sign shows on the climber\'s '
      'column; a gap on another column is silent', (tester) async {
    final (game, feedback) = await climb(tester);
    final mine = Gap(1, game.topHeight + kFloorHeight * 2);
    final other = Gap(2, game.topHeight + kFloorHeight * 2);
    game.world
      ..add(mine)
      ..add(other);
    await tester.pump();
    await advanceUntil(tester, game, () => heard(feedback).isNotEmpty);
    expect(heard(feedback), [Sfx.jumpNow]);
    expect(pansOf(feedback), [0]);
    // The sign has just come in at the top; the gap is still far ahead.
    expect(mine.screenY + kFloorHeight, lessThan(30));
    expect(mine.reached, isFalse);
    await advanceUntil(tester, game, () => mine.reached);
    await advance(tester, game, 0.5);
    expect(heard(feedback), [Sfx.jumpNow]);

    // A long gap too far to jump (grey sign): going round it is the way.
    expect(game.skills.clears(2), isFalse);
    final tooFar = Gap(1, game.topHeight + kFloorHeight * 2, floors: 2);
    game.world.add(tooFar);
    await tester.pump();
    await advanceUntil(tester, game, () => tooFar.reached);
    expect(heard(feedback), [Sfx.jumpNow]);
  });

  testWidgets('a jump sign that shows in the rocket\'s last frames still '
      'gets its jump now, the frame the rocket ends', (tester) async {
    final (game, feedback) = await climb(tester);
    game.startBoost();
    final gap = Gap(game.player.lane, game.topHeight + kFloorHeight * 2);
    game.world.add(gap);
    await tester.pump();
    await advanceUntil(tester, game, () => gap.screenY + kFloorHeight > 0);
    await advance(tester, game, 0.05);
    expect(game.isBoosting, isTrue);
    expect(heard(feedback), isEmpty);
    expect(gap.reached, isFalse);

    game.player.boostTime = 1 / 120;
    await advance(tester, game, 1 / 60);
    expect(game.isBoosting, isFalse);
    expect(heard(feedback), [Sfx.jumpNow]);
  });

  testWidgets('a cradle: its rope creaks as it scrolls in, its winch hums '
      'panned with it until it is passed', (tester) async {
    final (game, feedback) = await climb(tester);
    final cradle = Cradle(0, game.topHeight + kFloorHeight, right: true);
    game.world.add(cradle);
    await tester.pump();
    await advanceUntil(tester, game, () => cradle.telegraphAt != null);
    expect(heard(feedback), [Sfx.cradleCreak]);
    // From the left column, where it is sliding away from.
    expect(pansOf(feedback).single, lessThan(-kDangerPan / 2));
    expect(feedback.loops[SfxLoop.cradleHum], isTrue);
    final pans = <double>{};
    await advanceUntil(tester, game, () {
      pans.add(feedback.loopSettings[SfxLoop.cradleHum]!.pan);
      return cradle.isPast;
    });
    expect(pans.length, greaterThan(3), reason: 'it follows the cradle');
    await advance(tester, game, 1 / 60);
    expect(feedback.loops[SfxLoop.cradleHum], isFalse);
  });

  testWidgets('a gust: the wind rising from its side, then a whoosh toward '
      'where it pushes; leaning into it, a hold', (tester) async {
    Future<void> meet(WidgetTester tester, {required bool hold}) async {
      final (game, feedback) = await climb(tester);
      final gust = Gust(game.distance + kFloorHeight * 6, fromLeft: true);
      game.world.add(gust);
      await tester.pump();
      await advanceUntil(tester, game, () => gust.phase == GustPhase.warning);
      expect(heard(feedback), [Sfx.gust]);
      expect(pansOf(feedback), [-kDangerPan]);
      if (hold) game.moveLeft();
      feedback.sounds.clear();
      feedback.pans.clear();
      await advanceUntil(tester, game, () => gust.phase == GustPhase.after);
      if (hold) {
        expect(heard(feedback), [Sfx.gustHold]);
      } else {
        expect(heard(feedback), [Sfx.gustPush]);
        expect(pansOf(feedback), [kDangerPan]);
      }
    }

    await meet(tester, hold: false);
    await meet(tester, hold: true);
  });

  testWidgets('a neon sign hums while on screen, louder while lit, and '
      'buzzes as it lights', (tester) async {
    final (game, feedback) = await climb(tester);
    // Over the left and middle columns, dark for its first 0.8 s.
    final sign = NeonSign(0, game.distance + 300, phase: kNeonOnTime);
    game.world.add(sign);
    await tester.pump();
    await advance(tester, game, 0.2);
    expect(feedback.loops[SfxLoop.neonHum], isTrue);
    expect(feedback.loopSettings[SfxLoop.neonHum]!.volume, kNeonHumDarkVolume);
    expect(feedback.loopSettings[SfxLoop.neonHum]!.pan, -kDangerPan / 2);
    await advanceUntil(tester, game, () => sign.isLit);
    expect(heard(feedback), [Sfx.buzz]);
    expect(pansOf(feedback).single, closeTo(-kDangerPan / 2, 1e-9));
    expect(feedback.loopSettings[SfxLoop.neonHum]!.volume, 1);
    await advanceUntil(tester, game, () => sign.isPast);
    await advance(tester, game, 1 / 60);
    expect(feedback.loops[SfxLoop.neonHum], isFalse);
  });

  testWidgets('a power line: a crackle as it shows, then sparks faster and '
      'faster until the climber is at it', (tester) async {
    final (game, feedback) = await climb(tester, startMeters: 1700);
    final line = PowerLine(game.topHeight + kFloorHeight * 2);
    game.world.add(line);
    await tester.pump();
    final crackles = await timesOf(
      tester,
      game,
      feedback,
      Sfx.crackle,
      () => line.reached,
    );
    expect(line.telegraphAt, isNotNull);
    expect(crackles.first, closeTo(line.telegraphAt!, 1e-9));
    final between = gaps(crackles);
    expect(between.length, greaterThanOrEqualTo(3));
    expect(between.first, closeTo(0.4, 1 / 30));
    expect(between.last, lessThan(0.3));
    await advance(tester, game, 0.5);
    expect(
      heard(feedback).where((s) => s == Sfx.crackle),
      hasLength(crackles.length),
    );
  });

  testWidgets('space junk: a whistle sliding down over its ring, then a '
      'clank where it lands', (tester) async {
    final (game, feedback) = await climb(tester, startMeters: 8000);
    final junk = SpaceJunk(2, game.topHeight + kFloorHeight * 2);
    game.world.add(junk);
    await tester.pump();
    await advanceUntil(tester, game, () => junk.isActive);
    await advance(tester, game, 0.1);
    expect(feedback.loops[SfxLoop.junkWhistle], isTrue);
    expect(feedback.loopSettings[SfxLoop.junkWhistle]!.pan, kDangerPan);
    final early = feedback.loopSettings[SfxLoop.junkWhistle]!.pitch;
    await advance(tester, game, 0.7);
    expect(feedback.loopSettings[SfxLoop.junkWhistle]!.pitch, lessThan(early));
    expect(heard(feedback), isEmpty);
    await advanceUntil(tester, game, () => heard(feedback).isNotEmpty);
    expect(heard(feedback), [Sfx.junkLand]);
    expect(pansOf(feedback), [kDangerPan]);
    expect(feedback.loops[SfxLoop.junkWhistle], isFalse);
  });

  group('every warning stops when the climb does', () {
    /// A pot whistling and a pigeon hovering, both warning.
    Future<(ParkourRushGame, FakeFeedback, Pigeon)> warned(
      WidgetTester tester, {
      ProgressStore? progress,
      int startMeters = 500,
    }) async {
      final (game, feedback) = await climb(
        tester,
        progress: progress,
        startMeters: startMeters,
      );
      final pigeon = Pigeon(game.topHeight + 5, fromLeft: true);
      game.world.add(pigeon);
      await tester.pump();
      await advance(tester, game, 0.5);
      game.world.add(Pot(2, game.distance + 250));
      await tester.pump();
      await advance(tester, game, 1 / 60);
      expect(feedback.loops[SfxLoop.potFall], isTrue);
      expect(heard(feedback), contains(Sfx.wingFlap));
      expect(pigeon.isWarning, isTrue);
      return (game, feedback, pigeon);
    }

    void expectSilentFor(
      ParkourRushGame game,
      FakeFeedback feedback,
      double seconds,
    ) {
      final before = feedback.sounds.length;
      for (var t = 0.0; t < seconds; t += 1 / 60) {
        game.update(1 / 60);
      }
      expect(feedback.loops[SfxLoop.potFall], isFalse);
      expect(feedback.sounds.skip(before), isNot(contains(Sfx.wingFlap)));
    }

    testWidgets('the pause', (tester) async {
      final (game, feedback, _) = await warned(tester);
      game.pauseRun();
      expect(feedback.loops[SfxLoop.potFall], isFalse);
      game.resumeRun();
      // Through the 3-2-1 the world holds still, and silent.
      expectSilentFor(game, feedback, 1);
    });

    testWidgets('the rocket', (tester) async {
      final (game, feedback, pigeon) = await warned(tester);
      game.startBoost();
      expectSilentFor(game, feedback, 0.3);
      expect(pigeon.isWarning, isTrue, reason: 'it would still flap');

      // No notice or now either: a new pigeon, a bare wall ahead.
      final before = heard(feedback).length;
      game.world
        ..add(Pigeon(game.topHeight + 5, fromLeft: false))
        ..add(Gap(game.player.lane, game.topHeight + kFloorHeight));
      await tester.pump();
      await advance(tester, game, 1);
      expect(game.isBoosting, isTrue);
      expect(heard(feedback).skip(before), isEmpty);
    });

    testWidgets('a fall and the Second Wind', (tester) async {
      final progress = fakeProgress(
        Progress(
          tutorialDone: true,
          coins: 300,
          trophies: allTrophies,
          trophiesBackfilled: true,
        ),
      );
      await progress.ready;
      final (game, feedback, _) = await warned(
        tester,
        progress: progress,
        startMeters: 600,
      );
      game.invulnerableFor = 0;
      await blockClimber(tester, game);
      await advance(tester, game, 1 / 60);
      expect(game.status.value, GameStatus.dying);
      expect(feedback.loops[SfxLoop.potFall], isFalse);
      expectSilentFor(game, feedback, kSecondWindDelay);
      expect(game.status.value, GameStatus.secondWind);
      expectSilentFor(game, feedback, 0.5);
    });
  });
}
