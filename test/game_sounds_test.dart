import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/parkour_rush_game.dart';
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
    game.startRun();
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

    feedback.sounds.clear();
    await blockClimber(tester, game);
    await advance(tester, game, 1 / 60);
    expect(game.status.value, GameStatus.dying);
    expect(feedback.sounds, [Sfx.crash]);
    await advance(tester, game, kHitStopTime + 0.05);
    expect(feedback.sounds, [Sfx.crash, Sfx.fallWhistle]);
  });

  group('buttons click the moment a finger lands', () {
    Future<FakeFeedback> pump(WidgetTester tester, Widget child) async {
      final feedback = FakeFeedback();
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
}
