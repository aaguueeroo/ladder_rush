import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/feedback.dart';
import 'package:parkour_rush/ui/design.dart';
import 'package:parkour_rush/ui/widgets.dart';

import 'helpers/fakes.dart';
import 'helpers/game_harness.dart';

void main() {
  testWidgets('a magnet hums while it lasts, warns kPowerUpWarnTime before '
      'it ends, and ends with its own sound', (tester) async {
    final feedback = FakeFeedback();
    final game = await pumpGame(tester, feedback: feedback);
    // Endless, so no roof ends the climb before the magnet does.
    game.startRun(on: endless);
    await emptyWorld(tester, game);
    game.invulnerableFor = 60;
    game.giveMagnet();
    await advance(tester, game, 1 / 60);
    expect(feedback.loops[SfxLoop.magnet], isTrue);

    final quiet = game.player.magnetTime - kPowerUpWarnTime - 0.05;
    await advance(tester, game, quiet);
    expect(feedback.sounds, isNot(contains(Sfx.powerUpEnding)));
    await advance(tester, game, 0.1);
    expect(feedback.sounds.where((s) => s == Sfx.powerUpEnding), hasLength(1));

    // Paused, the hum stops with the world.
    game.pauseRun();
    expect(feedback.loops[SfxLoop.magnet], isFalse);
    game.resumeRun();
    await advance(tester, game, kCountdownBeats * kCountdownBeatTime + 0.05);
    expect(feedback.sounds, contains(Sfx.go));
    expect(feedback.loops[SfxLoop.magnet], isTrue);

    await advance(tester, game, kPowerUpWarnTime + 0.1);
    expect(feedback.sounds, contains(Sfx.magnetEnd));
    expect(feedback.loops[SfxLoop.magnet], isFalse);
    expect(feedback.sounds.where((s) => s == Sfx.powerUpEnding), hasLength(1));
  });

  testWidgets('a leap lands with a grab; a crash bonks, then whistles', (
    tester,
  ) async {
    final feedback = FakeFeedback();
    final game = await pumpGame(tester, feedback: feedback);
    game.startRun();
    await emptyWorld(tester, game);
    game.moveLeft();
    expect(feedback.sounds.last, Sfx.leap);
    await advance(tester, game, kLaneSwitchTime + 0.05);
    expect(feedback.sounds, contains(Sfx.grab));

    // A leap in the middle of a jump lands with the jump, once.
    feedback.sounds.clear();
    game.jump();
    await advance(tester, game, 0.1);
    game.moveRight();
    await advance(tester, game, kLaneSwitchTime + 0.05);
    expect(feedback.sounds, isNot(contains(Sfx.grab)));
    await advance(tester, game, kJumpTime);
    expect(feedback.sounds.where((s) => s == Sfx.grab), hasLength(1));

    feedback.sounds.clear();
    await blockClimber(tester, game);
    await advance(tester, game, 1 / 60);
    expect(game.status.value, GameStatus.dying);
    expect(feedback.sounds, [Sfx.crash]);
    await advance(tester, game, kHitStopTime + 0.05);
    expect(feedback.sounds, [Sfx.crash, Sfx.fallWhistle]);
  });

  testWidgets('the music follows the game: the menu theme on the menu, '
      'the climb music on CLIMB!, muffled in pause until GO, a tape stop '
      'and the game-over sting after a fall, the menu again on the way '
      'home; a building\'s milestones and last stretch move the climb '
      'music, and its roof gets the fanfare instead of the sting', (
    tester,
  ) async {
    final feedback = FakeFeedback();
    final progress = fakeProgress();
    final game = await pumpGame(tester, feedback: feedback, progress: progress);
    await progress.ready;
    expect(feedback.music, [Music.menu]);

    // The app sent away holds the music; back in front it carries on.
    game.lifecycleStateChange(AppLifecycleState.paused);
    expect(feedback.inBackground, isTrue);
    game.lifecycleStateChange(AppLifecycleState.resumed);
    expect(feedback.inBackground, isFalse);

    game.startRun(on: endless);
    await emptyWorld(tester, game);
    expect(feedback.climbMixes, [ClimbMix.zone(0)]);
    game.pauseRun();
    expect(feedback.muffled, isTrue);
    game.resumeRun();
    // Muffled through the 3-2-1; GO opens it.
    await advance(tester, game, (kCountdownBeats - 1) * kCountdownBeatTime);
    expect(feedback.muffled, isTrue);
    await advance(tester, game, kCountdownBeatTime + 0.05);
    expect(feedback.sounds, contains(Sfx.go));
    expect(feedback.muffled, isFalse);
    await crashAt(tester, game, 5);
    expect(feedback.falls, 1);
    expect(feedback.music.last, Music.gameOver);
    game.goToMenu();
    expect(feedback.music.last, Music.menu);

    // Corner House (60 m) from 50 m: past its 75% milestone, then its last
    // stretch, then the roof.
    feedback.climbMixes.clear();
    final cues = feedback.music.length;
    game.startRun(startMeters: 50);
    await emptyWorld(tester, game);
    expect(feedback.climbMixes, [ClimbMix.building(0, milestones: 3)]);
    await advanceUntil(
      tester,
      game,
      () => game.status.value == GameStatus.gameOver,
    );
    expect(
      feedback.climbMixes.last,
      ClimbMix.building(0, milestones: 3, lastStretch: true),
    );
    expect(feedback.climbMixes, hasLength(2));
    expect(feedback.fanfares, 1);
    expect(feedback.sounds, isNot(contains(Sfx.newBest)));
    expect(feedback.music.skip(cues), isNot(contains(Music.gameOver)));
  });

  testWidgets('a building climb tells the climb music each milestone, and '
      'the rocket its layer; a Second Wind gets its loop, and CONTINUE the '
      'climb music back', (tester) async {
    final feedback = FakeFeedback();
    // On Apartment Block (150 m), with a Second Wind to pay for.
    final progress = fakeProgress(
      const Progress(tutorialDone: true, coins: 300, buildingsCleared: 1),
    );
    await progress.ready;
    final game = await pumpGame(tester, feedback: feedback, progress: progress);
    game.startRun(startMeters: 30);
    await emptyWorld(tester, game);
    game.invulnerableFor = 600;
    expect(feedback.climbMixes, [ClimbMix.building(1, milestones: 0)]);
    for (final m in [40, 80]) {
      game.distance = m * kUnitsPerMeter;
      await advance(tester, game, 1 / 60);
    }
    expect(feedback.climbMixes, [
      for (var m = 0; m <= 2; m++) ClimbMix.building(1, milestones: m),
    ]);

    game.startBoost();
    expect(feedback.rocket, isTrue);
    // Its last moment, well before the roof.
    game.player.boostTime = 1 / 120;
    await advance(tester, game, 1 / 60);
    expect(feedback.rocket, isFalse);

    game.invulnerableFor = 0;
    await blockClimber(tester, game);
    await advanceUntil(
      tester,
      game,
      () => game.status.value == GameStatus.secondWind,
    );
    expect(feedback.falls, 1);
    expect(feedback.secondWinds, 1);
    expect(feedback.continues, 0);
    expect(game.acceptSecondWind(), isTrue);
    expect(feedback.continues, 1);
  });

  group('buttons click the moment a finger lands', () {
    Future<FakeFeedback> pump(
      WidgetTester tester,
      Widget child, {
      FakeFeedback? feedback,
    }) async {
      feedback ??= FakeFeedback();
      await tester.pumpWidget(
        MaterialApp(
          home: FeedbackScope(
            feedback: feedback,
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      );
      return feedback;
    }

    testWidgets('a button: the press on finger down, the action on lift', (
      tester,
    ) async {
      var pressed = 0;
      final feedback = await pump(
        tester,
        ChunkyButton(
          label: 'PLAY',
          sound: PressSound.primary,
          onPressed: () => pressed++,
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(ChunkyButton)),
      );
      await tester.pump();
      expect(feedback.sounds, [Sfx.uiPrimary]);
      expect(pressed, 0);
      await finger.up();
      await tester.pump();
      expect(pressed, 1);
      expect(feedback.sounds, [Sfx.uiPrimary]);
    });

    testWidgets('a busy button is silent', (tester) async {
      final done = Completer<void>();
      final feedback = await pump(
        tester,
        ChunkyButton(label: 'BUY', onPressedAsync: () => done.future),
      );
      await tester.tap(find.byType(ChunkyButton));
      await tester.pump();
      await tester.tap(find.byType(ChunkyButton));
      await tester.pump();
      expect(feedback.sounds, [Sfx.uiPress]);
      done.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('the game-over coins tick as they count up, then cha-ching', (
      tester,
    ) async {
      Widget chip(int coins) => CoinChip.plain(
        coins: coins,
        gainTime: const Duration(seconds: 1),
        countSound: true,
      );
      final feedback = await pump(tester, chip(0));
      await pump(tester, chip(50), feedback: feedback);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(feedback.countTicks, greaterThan(10));
      expect(feedback.sounds, [Sfx.chaChing]);
    });

    testWidgets('close falls; a disabled button is silent but can say why', (
      tester,
    ) async {
      var boops = 0;
      final feedback = await pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RoundIconButton(
              icon: Icons.close_rounded,
              semanticLabel: 'Close',
              sound: PressSound.back,
              onTap: () {},
            ),
            ChunkyButton(
              label: 'BUY',
              enabled: false,
              onDisabledTap: () => boops++,
            ),
          ],
        ),
      );
      await tester.tap(find.byType(RoundIconButton));
      await tester.tap(find.text('BUY'));
      await tester.pump();
      expect(feedback.sounds, [Sfx.uiBack]);
      expect(boops, 1);
    });
  });

  testWidgets('one screen swapped for another plays only the open whoosh; '
      'a plain close still whooshes', (tester) async {
    final feedback = FakeFeedback();
    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackScope(
          feedback: feedback,
          child: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    final home = tester.element(find.byType(Scaffold));
    Widget dialog(String text) => AppDialog(children: [Text(text)]);

    unawaited(showAppDialog<void>(home, builder: (_) => dialog('A')));
    await tester.pumpAndSettle();
    feedback.sounds.clear();

    Navigator.of(home).pop();
    unawaited(showAppDialog<void>(home, builder: (_) => dialog('B')));
    await tester.pumpAndSettle();
    expect(feedback.sounds, [Sfx.sheetOpen]);

    Navigator.of(home).pop();
    await tester.pumpAndSettle();
    expect(feedback.sounds, [Sfx.sheetOpen, Sfx.sheetClose]);
  });
}
