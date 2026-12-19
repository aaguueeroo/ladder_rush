import 'dart:io';

import 'package:flutter/foundation.dart';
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

  test('settings are obeyed, each sound plays on its bus, coins climb a '
      'semitone each and their haptics are throttled', () {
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
    feedback
      ..coin()
      ..play(Sfx.crash)
      ..play(Sfx.uiTap);
    expect(sounds.played, [
      (file: coinSoundFile, bus: AudioBus.sfx, pitch: 1.0),
      (file: coinSoundFile, bus: AudioBus.sfx, pitch: semitonePitch(1)),
      (file: 'crash', bus: AudioBus.sfx, pitch: 1.0),
      (file: 'ui_tap', bus: AudioBus.ui, pitch: 1.0),
    ]);
    expect(semitonePitch(12), closeTo(2, 1e-9));
    expect(haptics, hasLength(1));

    settings = const GameSettings(sfx: false, haptics: false);
    now += 1;
    feedback
      ..coin()
      ..play(Sfx.crash)
      ..haptic(HapticLevel.heavy);
    expect(sounds.played, hasLength(4));
    expect(haptics, hasLength(1));
  });

  test('the music bus follows the Music setting and goes silent during a '
      'video', () {
    final settings = ValueNotifier(const GameSettings(music: false));
    final sounds = FakeSoundPlayer();
    final feedback = FeedbackService(
      settings: () => settings.value,
      settingsChanged: settings,
      sounds: sounds,
    );
    expect(sounds.busVolumes[AudioBus.music], 0);

    settings.value = const GameSettings();
    expect(sounds.busVolumes[AudioBus.music], 1);

    feedback.muted = true;
    expect(sounds.busVolumes[AudioBus.music], 0);
    feedback.muted = false;
    expect(sounds.busVolumes[AudioBus.music], 1);
    // Sound effects off leaves the music alone.
    settings.value = const GameSettings(sfx: false);
    expect(sounds.busVolumes[AudioBus.music], 1);
  });

  test('a failed engine start is tried again on the next call, and calls '
      'during a start share it', () async {
    var attempts = 0;
    final start = RetryUntilDone(() async {
      attempts++;
      // The first start fails (a call holds the audio), with an error.
      if (attempts == 1) throw StateError('device busy');
      return true;
    });

    expect(await start.run(), isFalse);
    expect(start.done, isFalse);

    final both = await Future.wait([start.run(), start.run()]);
    expect(both, [true, true]);
    expect(attempts, 2);
    expect(await start.run(), isTrue);
    expect(attempts, 2, reason: 'a start that succeeded is kept');

    start.reset();
    expect(await start.run(), isTrue);
    expect(attempts, 3);
  });

  test('every sound file exists', () {
    for (final f in FeedbackService.allFiles) {
      expect(File('assets/audio/$f.wav').existsSync(), isTrue, reason: f);
    }
  });
}
