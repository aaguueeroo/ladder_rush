import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/feedback.dart';

import 'helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('coins in quick succession rise in pitch, cap, and start low after '
      'a pause', () {
    final chain = CoinPitchChain();
    final steps = [for (var i = 0; i < 15; i++) chain.next(i * 0.5)];
    expect(steps.take(4), [0, 1, 2, 3]);
    expect(steps.last, kCoinPitchSteps);
    expect(chain.next(15 * 0.5 + kCoinChainGap + 0.01), 0);
  });

  test('sound and haptic settings are obeyed; coin haptics are throttled', () {
    var settings = const GameSettings();
    var now = 0.0;
    final sounds = FakeSoundPlayer();
    final haptics = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
          return null;
        });
    final feedback = FeedbackService(
      settings: () => settings,
      sounds: sounds,
      clock: () => now,
    );

    feedback.coin();
    now += kCoinHapticGap / 2;
    feedback.coin();
    expect(sounds.played, ['coin_0', 'coin_1']);
    expect(haptics, hasLength(1));

    settings = const GameSettings(sound: false, haptics: false);
    now += 1;
    feedback
      ..coin()
      ..play(Sfx.crash)
      ..haptic(HapticLevel.heavy);
    expect(sounds.played, hasLength(2));
    expect(haptics, hasLength(1));
  });

  test('every sound file exists', () {
    for (final f in FeedbackService.allFiles) {
      expect(File('assets/audio/$f.wav').existsSync(), isTrue, reason: f);
    }
  });
}
