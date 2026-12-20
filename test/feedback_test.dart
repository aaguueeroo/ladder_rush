import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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
      ..play(Sfx.uiPress);
    expect(sounds.played, [
      (file: coinSoundFile, bus: AudioBus.sfx, pitch: 1.0, at: 0.0),
      (
        file: coinSoundFile,
        bus: AudioBus.sfx,
        pitch: semitonePitch(1),
        at: 0.0,
      ),
      (file: 'crash', bus: AudioBus.sfx, pitch: 1.0, at: 0.0),
      (file: 'ui_press', bus: AudioBus.ui, pitch: 1.0, at: 0.0),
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
    expect(sounds.busVolumes[AudioBus.music], musicLevel());

    // A video holds the music where it is, silent.
    feedback.muted = true;
    expect(sounds.busVolumes[AudioBus.music], 0);
    expect(sounds.musicPaused, isTrue);
    feedback.muted = false;
    expect(sounds.busVolumes[AudioBus.music], musicLevel());
    expect(sounds.musicPaused, isFalse);
    // Sound effects off leaves the music alone.
    settings.value = const GameSettings(sfx: false);
    expect(sounds.busVolumes[AudioBus.music], musicLevel());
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

  test('a varied sound never plays the same variant twice in a row, and '
      'its pitch and volume vary a little', () {
    final picker = VariantPicker(kSfxVariants, math.Random(3));
    final picks = [for (var i = 0; i < 300; i++) picker.next()];
    for (var i = 1; i < picks.length; i++) {
      expect(picks[i], isNot(picks[i - 1]));
    }
    expect(picks.toSet(), {for (var v = 0; v < kSfxVariants; v++) v});

    final sounds = FakeSoundPlayer();
    var now = 0.0;
    final feedback = FeedbackService(
      settings: () => const GameSettings(),
      sounds: sounds,
      clock: () => now,
      random: math.Random(5),
    );
    for (var i = 0; i < 40; i++) {
      feedback.play(Sfx.leap);
      now += 1;
    }
    final files = [for (final p in sounds.played) p.file];
    expect(files.toSet(), Sfx.leap.files.toSet());
    for (var i = 1; i < files.length; i++) {
      expect(files[i], isNot(files[i - 1]));
    }
    final pitches = [for (final p in sounds.played) p.pitch];
    expect(pitches.every((p) => (p - 1).abs() <= kSfxPitchJitter), isTrue);
    expect(pitches.toSet().length, greaterThan(1));
  });

  test('when voices run short, ambience and movement are dropped first; '
      'danger and rewards always play', () {
    final budget = VoiceBudget(voices: 4, movement: 3, ambience: 2);
    const long = 1.0;
    expect(budget.admit(SfxPriority.movement, 0, long), isTrue);
    expect(budget.admit(SfxPriority.movement, 0, long), isTrue);
    expect(budget.admit(SfxPriority.ambience, 0, long), isFalse);
    expect(budget.admit(SfxPriority.movement, 0, long), isTrue);
    expect(budget.admit(SfxPriority.movement, 0, long), isFalse);
    expect(budget.admit(SfxPriority.danger, 0, long), isTrue);
    // Full: danger and rewards still play, in the place of a voice.
    expect(budget.admit(SfxPriority.reward, 0, long), isTrue);
    expect(budget.playing(0), 4);
    // Once the voices end, movement plays again.
    expect(budget.admit(SfxPriority.movement, 2, long), isTrue);
  });

  test('the service drops movement sounds when the voices are busy', () {
    var now = 0.0;
    final sounds = FakeSoundPlayer()..length = 10;
    final feedback = FeedbackService(
      settings: () => const GameSettings(),
      sounds: sounds,
      clock: () => now,
    );
    for (var i = 0; i < kSfxVoices; i++) {
      feedback.play(Sfx.jump);
      now += 0.1;
    }
    feedback.play(Sfx.crash);
    final files = [for (final p in sounds.played) p.file];
    expect(
      files.where((f) => f.startsWith('jump_')),
      hasLength(kMovementVoices),
    );
    expect(files.last, 'crash');
  });

  test('count-ups tick at most every kCountTickGap, higher as they count', () {
    var now = 0.0;
    final sounds = FakeSoundPlayer();
    final feedback = FeedbackService(
      settings: () => const GameSettings(),
      sounds: sounds,
      clock: () => now,
    );
    // A 1 s count-up at 120 frames a second.
    for (var frame = 0; frame <= 120; frame++) {
      now = frame / 120;
      feedback.countTick(now);
    }
    final ticks = [
      for (final p in sounds.played)
        if (p.file == 'count_tick') p.pitch,
    ];
    expect(ticks.length, inInclusiveRange(25, 31));
    for (var i = 1; i < ticks.length; i++) {
      expect(ticks[i], greaterThan(ticks[i - 1]));
    }
    expect(ticks.last, closeTo(1 + kCountTickRise, 0.02));
  });

  test('loops start, follow their pitch, and stop with the setting or a '
      'video', () {
    var settings = const GameSettings();
    final changed = ValueNotifier(0);
    final sounds = FakeSoundPlayer();
    final feedback = FeedbackService(
      settings: () => settings,
      settingsChanged: changed,
      sounds: sounds,
    );
    feedback.loop(SfxLoop.rocket, on: true, pitch: 1);
    feedback.loop(SfxLoop.rocket, on: true, pitch: 1.1);
    expect(sounds.sfxLoops, {'rocket_loop': 1.1});

    feedback.muted = true;
    expect(sounds.sfxLoops, isEmpty);
    feedback.loop(SfxLoop.rocket, on: true);
    expect(sounds.sfxLoops, isEmpty);
    feedback.muted = false;
    expect(sounds.played, isEmpty, reason: 'the end of a video is silent');
    feedback.loop(SfxLoop.rocket, on: true);
    expect(sounds.sfxLoops, contains('rocket_loop'));

    settings = const GameSettings(sfx: false);
    changed.value++;
    expect(sounds.sfxLoops, isEmpty);

    // Turned on again: the press is its preview.
    sounds.played.clear();
    settings = const GameSettings();
    changed.value++;
    expect([for (final p in sounds.played) p.file], ['ui_press']);
  });

  test('every sound file exists', () {
    for (final f in FeedbackService.allFiles) {
      expect(File('assets/audio/$f.wav').existsSync(), isTrue, reason: f);
    }
    for (final m in Music.values) {
      expect(File('assets/music/${m.file}.ogg').existsSync(), isTrue);
    }
  });

  group('sounds that arrive together', () {
    late FakeTime time;
    late FakeSoundPlayer sounds;
    late FeedbackService feedback;

    setUp(() {
      time = FakeTime();
      sounds = FakeSoundPlayer(clock: () => time.now);
      feedback = FeedbackService(
        settings: () => const GameSettings(),
        sounds: sounds,
        clock: () => time.now,
        schedule: time.schedule,
      );
    });

    test('the same file never starts twice within kSameSoundGap', () {
      feedback.play(Sfx.crash);
      time.now = kSameSoundGap / 2;
      feedback.play(Sfx.crash);
      time.now = kSameSoundGap + 0.01;
      feedback.play(Sfx.crash);
      expect(sounds.played.map((p) => p.file), ['crash', 'crash']);
    });

    test('a power-up warning never plays twice within kPowerUpWarnGap', () {
      feedback.play(Sfx.powerUpEnding);
      time.now = 0.167;
      feedback.play(Sfx.powerUpEnding);
      time.now = kPowerUpWarnGap + 0.01;
      feedback.play(Sfx.powerUpEnding);
      expect(sounds.played, hasLength(2));
    });

    test('jingles of one moment play kJingleGap apart, the most important '
        'first, and coins stay on the beat', () {
      feedback.play(Sfx.milestone);
      feedback.play(Sfx.trophy);
      feedback.play(Sfx.trophy);
      feedback.play(Sfx.mission);
      feedback.coin();
      expect(sounds.played.map((p) => p.file), ['coin']);
      time.runDue();
      expect(sounds.played.map((p) => p.file), [
        'coin',
        'trophy',
        'trophy',
        'mission',
        'milestone',
      ]);
      final gaps = [
        for (var i = 2; i < sounds.played.length; i++)
          sounds.played[i].at - sounds.played[i - 1].at,
      ];
      expect(sounds.played[1].at, 0);
      for (final gap in gaps) {
        expect(gap, closeTo(kJingleGap, 1e-9));
      }

      // One that comes a little after still keeps the gap.
      time.now += 0.05;
      feedback.play(Sfx.zone);
      time.runDue();
      expect(sounds.played.last.file, 'zone');
      expect(sounds.played.last.at, closeTo(4 * kJingleGap, 1e-9));
    });
  });

  group('music', () {
    late FakeTime time;
    late FakeSoundPlayer sounds;
    late ValueNotifier<GameSettings> settings;
    late FakeOtherAudio other;
    late FeedbackService feedback;

    setUp(() {
      time = FakeTime();
      sounds = FakeSoundPlayer(clock: () => time.now);
      settings = ValueNotifier(const GameSettings());
      other = FakeOtherAudio();
      feedback = FeedbackService(
        settings: () => settings.value,
        settingsChanged: settings,
        sounds: sounds,
        otherAudio: other,
        clock: () => time.now,
        schedule: time.schedule,
      );
    });

    ({String file, bool loop, Duration fade}) menu(Duration fade) =>
        (file: Music.menu.file, loop: true, fade: fade);

    test('a sting plays once, then the menu theme fades in from its start; '
        'the menu asked for meanwhile waits, one already on carries on, '
        'and CLIMB! stops it all', () async {
      feedback.playMusic(Music.menu, fade: kMenuFadeIn);
      await pumpEventQueue();
      feedback.playMusic(Music.menu, fade: kQuitFadeIn);
      await pumpEventQueue();
      expect(sounds.music, [menu(kMenuFadeIn)]);

      feedback.stopMusic(fade: kClimbFadeOut);
      feedback.playMusic(Music.gameOver);
      await pumpEventQueue();
      // HOME during the sting: the theme still waits for its end.
      feedback.playMusic(Music.menu, fade: kQuitFadeIn);
      await pumpEventQueue();
      expect(sounds.music.skip(1), [
        null,
        (file: Music.gameOver.file, loop: false, fade: Duration.zero),
      ]);
      time.runDue(until: sounds.musicLength - 0.01);
      expect(sounds.music, hasLength(3));
      time.runDue();
      await pumpEventQueue();
      expect(sounds.music.last, menu(kMenuFadeIn));

      // PLAY AGAIN during a sting: nothing follows it.
      feedback.playMusic(Music.rooftop);
      await pumpEventQueue();
      feedback.stopMusic(fade: kClimbFadeOut);
      time.runDue();
      await pumpEventQueue();
      expect(sounds.music.last, isNull);
    });

    test(
      'in the background the music and a sting holds where they are; '
      'back in front, other apps are asked first, then it carries on',
      () async {
        feedback.playMusic(Music.gameOver);
        await pumpEventQueue();
        time.runDue(until: 1);
        feedback.inBackground = true;
        expect(sounds.musicPaused, isTrue);
        expect(sounds.busVolumes[AudioBus.music], 0);
        // The sting's end doesn't come while away.
        time.runDue(until: 100);
        expect(sounds.music, hasLength(1));

        final asked = other.asked;
        feedback.inBackground = false;
        expect(sounds.musicPaused, isTrue);
        await pumpEventQueue();
        expect(other.asked, asked + 1);
        expect(sounds.musicPaused, isFalse);
        expect(sounds.busVolumes[AudioBus.music], musicLevel());
        // The rest of the sting, then the menu theme.
        time.runDue(until: 100 + sounds.musicLength - 1 - 0.01);
        expect(sounds.music, hasLength(1));
        time.runDue();
        await pumpEventQueue();
        expect(sounds.music.last, menu(kMenuFadeIn));
      },
    );

    test('a menu theme that failed to start is tried again when asked for '
        'again and on wake', () async {
      sounds.musicLength = 0;
      feedback.playMusic(Music.menu, fade: kMenuFadeIn);
      await pumpEventQueue();
      sounds.musicLength = 40;
      feedback.playMusic(Music.menu, fade: kQuitFadeIn);
      await pumpEventQueue();
      expect(sounds.music, [menu(kMenuFadeIn), menu(kQuitFadeIn)]);
      // Started: asked again, it carries on.
      feedback.playMusic(Music.menu, fade: kQuitFadeIn);
      await pumpEventQueue();
      expect(sounds.music, hasLength(2));

      sounds.musicLength = 0;
      feedback
        ..stopMusic()
        ..playMusic(Music.menu, fade: kQuitFadeIn);
      await pumpEventQueue();
      sounds.musicLength = 40;
      await feedback.wake();
      await pumpEventQueue();
      expect(sounds.music.last, menu(kMenuFadeIn));
    });

    test('the pause muffles the music and resuming opens it; a new cue '
        'always starts open', () async {
      feedback.muffleMusic(true);
      expect(sounds.musicCutoff, kPauseMuffleHz);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kPauseMuffleDb), 1e-9),
      );
      feedback.muffleMusic(false);
      expect(sounds.musicCutoff, kMusicOpenHz);
      expect(sounds.busVolumes[AudioBus.music], musicLevel());

      // Quitting from the pause.
      feedback
        ..muffleMusic(true)
        ..playMusic(Music.menu, fade: kQuitFadeIn);
      expect(sounds.musicCutoff, kMusicOpenHz);
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
    });

    test('the duck lets go even when its timer fires early', () {
      final early = FeedbackService(
        settings: () => settings.value,
        sounds: sounds,
        clock: () => time.now,
        // Every timer fires at half its time.
        schedule: (seconds, run) => time.schedule(seconds / 2, run),
      );
      sounds.length = 1;
      early.play(Sfx.mission);
      time.runDue();
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
    });

    test('reward jingles duck the music until the last one ends; coins '
        'never do', () {
      sounds.length = 1;
      feedback.coin();
      expect(sounds.busVolumes[AudioBus.music], musicLevel());

      feedback.play(Sfx.reward);
      time.runDue(until: 0.5);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kDuckDb), 1e-9),
      );
      // A second one holds it down past the first's end.
      feedback.play(Sfx.trophy);
      time.runDue(until: 1.2);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kDuckDb), 1e-9),
      );
      time.runDue();
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
    });

    test('a falling whistle dips the music while it plays; a hum never '
        'does', () {
      feedback.loop(SfxLoop.cradleHum, on: true);
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
      feedback.loop(SfxLoop.potFall, on: true, pitch: 0.9, pan: -0.6);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kDangerDipDb), 1e-9),
      );
      feedback.loop(SfxLoop.potFall, on: false);
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
    });

    test("another app's audio keeps the music silent and the effects "
        'playing; nothing starts before the first answer; asked again at '
        'each cue and on resume', () async {
      final answer = Completer<void>();
      other = FakeOtherAudio(isPlaying: true, hold: answer);
      final sounds = FakeSoundPlayer();
      final feedback = FeedbackService(
        settings: () => settings.value,
        sounds: sounds,
        otherAudio: other,
        clock: () => time.now,
        schedule: time.schedule,
      );
      // Silent from the start; the engine waits for the answer.
      expect(sounds.busVolumes[AudioBus.music], 0);
      final preloaded = feedback.preload();
      feedback.playMusic(Music.menu, fade: kMenuFadeIn);
      await pumpEventQueue();
      expect(sounds.loads, 0);
      expect(sounds.music, isEmpty);
      answer.complete();
      await preloaded;
      await pumpEventQueue();
      expect(sounds.loads, 1);
      expect(sounds.music, [menu(kMenuFadeIn)]);
      expect(sounds.busVolumes[AudioBus.music], 0);
      feedback.play(Sfx.crash);
      expect(sounds.played.map((p) => p.file), ['crash']);
      // The fanfare falls back to the jingle.
      feedback.fanfare();
      time.runDue();
      expect(sounds.music.where((m) => m?.file == Music.rooftop.file), isEmpty);

      final asked = other.asked;
      other.isPlaying = false;
      feedback.stopMusic();
      feedback.playMusic(Music.menu, fade: kQuitFadeIn);
      await pumpEventQueue();
      expect(other.asked, asked + 1);
      expect(sounds.busVolumes[AudioBus.music], musicLevel());

      other.isPlaying = true;
      await feedback.wake();
      await pumpEventQueue();
      expect(other.asked, asked + 2);
      expect(sounds.busVolumes[AudioBus.music], 0);
    });

    test('hazard warnings dip the music, together with the reward duck; '
        'after a video it fades back', () {
      sounds.length = 1;
      feedback.play(Sfx.pigeonWarn);
      time.runDue(until: 0.5);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kDangerDipDb), 1e-9),
      );
      feedback.play(Sfx.reward);
      time.runDue(until: 0.6);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kDangerDipDb + kDuckDb), 1e-9),
      );
      // The warning ends first; the duck holds until the reward does.
      time.runDue(until: 1.05);
      expect(
        sounds.busVolumes[AudioBus.music],
        closeTo(musicLevel(kDuckDb), 1e-9),
      );
      time.runDue();
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
      expect(sounds.busFades[AudioBus.music], kDuckRelease);

      feedback.muted = true;
      expect(sounds.busVolumes[AudioBus.music], 0);
      expect(sounds.busFades[AudioBus.music], Duration.zero);
      feedback.muted = false;
      expect(sounds.busVolumes[AudioBus.music], musicLevel());
      expect(sounds.busFades[AudioBus.music], kVideoFadeBack);
    });

    test('the climb music grows with the milestones and zones, and never '
        'loses a layer on the way up', () {
      int layers(ClimbMix m) => Stem.values.where(m.hears).length;
      final building = [
        for (var m = 0; m <= 3; m++) ClimbMix.building(0, milestones: m),
        ClimbMix.building(0, milestones: 3, lastStretch: true),
      ];
      final zones = [for (var z = 0; z < kZones.length; z++) ClimbMix.zone(z)];
      for (final climb in [building, zones]) {
        for (var i = 1; i < climb.length; i++) {
          final before = climb[i - 1], after = climb[i];
          expect(layers(after), greaterThanOrEqualTo(layers(before)));
          expect(Stem.values.where(before.hears).every(after.hears), isTrue);
          expect(after.speed, greaterThanOrEqualTo(before.speed));
        }
        // From drums and bass to every layer.
        expect(layers(climb.first), 2);
        expect(layers(climb.last), 5);
      }
      expect(layers(ClimbMix.building(4, milestones: 9)), 5);
    });

    group('the climb', () {
      Duration secs(double s) =>
          Duration(microseconds: (s * Duration.microsecondsPerSecond).round());

      /// Starts the climb music at [mix] (after the menu's fade).
      Future<void> climb(ClimbMix mix) async {
        feedback.climbMusic(mix);
        time.runDue();
        await pumpEventQueue();
      }

      test('it starts once the menu has faded out, every stem at once at '
          'its mix and speed; a milestone joins on the next bar line over a '
          'bar, and a zone glides the speed from there', () async {
        feedback.playMusic(Music.menu, fade: kMenuFadeIn);
        await pumpEventQueue();
        feedback.climbMusic(ClimbMix.building(2, milestones: 0));
        expect(sounds.music.last, isNull);
        time.runDue(until: 0.39);
        await pumpEventQueue();
        expect(sounds.stems, isNull);
        time.runDue();
        await pumpEventQueue();
        expect(sounds.stems, [1, 1, 0, 0, 0, 0, 0, 0, 0, 0]);
        expect(sounds.drumsCutoff, kDrumsMuffledHz);
        final speed = sounds.speed;
        expect(speed, closeTo(1.1225, 1e-4));

        // Half way through bar 3: the next bar line is 1.5 s of music away.
        sounds.stemsAt = 4.5;
        final asked = time.now;
        final bar = secs(kClimbBarSeconds / speed);
        feedback
          ..climbMusic(ClimbMix.building(2, milestones: 1))
          // Asked again inside the bar: still one move, to the latest.
          ..climbMusic(ClimbMix.building(2, milestones: 2));
        time.runDue(until: asked + 1.5 / speed - 0.01);
        expect(sounds.stemFades, isEmpty);
        time.runDue(until: asked + 1.5 / speed + 0.01);
        expect(sounds.stemFades, [
          (stem: Stem.harmony, volume: 1.0, fade: bar),
          (stem: Stem.lead, volume: 1.0, fade: bar),
        ]);
        expect(sounds.drumsCutoffs, [(hz: kDrumsOpenHz, fade: bar)]);
        // A building climb keeps its speed.
        expect(sounds.speeds, hasLength(1));

        // A Weekly Climb's next zone: harmony and a glide, from the bar.
        feedback.stopMusic();
        sounds.speeds.clear();
        await climb(ClimbMix.zone(0));
        sounds.stemsAt = 31.0;
        feedback.climbMusic(ClimbMix.zone(1));
        time.runDue(until: time.now + 0.99);
        expect(sounds.speeds, isEmpty);
        time.runDue(until: time.now + 0.02);
        expect(sounds.speeds, [
          (speed: semitonePitch(1), fade: secs(kClimbBarSeconds)),
        ]);
        expect(sounds.stems![Stem.harmony.index], 1);
      });

      test(
        'the rocket layer comes in over a beat and goes over a bar; the '
        'last stretch lifts into the roof once, from the next beat',
        () async {
          await climb(ClimbMix.building(4, milestones: 3));
          final speed = sounds.speed;
          final beat = kClimbBarSeconds / 4 / speed;
          feedback.rocketMusic(true);
          expect(sounds.stemFades.last, (
            stem: Stem.rocket,
            volume: 1.0,
            fade: secs(beat),
          ));
          feedback.rocketMusic(false);
          expect(sounds.stemFades.last, (
            stem: Stem.rocket,
            volume: 0.0,
            fade: secs(kClimbBarSeconds / speed),
          ));

          // On beat 3 of bar 5 (from 1): beat 4 is 0.3 s of music away.
          sounds.stemFades.clear();
          sounds.stemsAt = 9.2;
          final asked = time.now;
          feedback.climbMusic(
            ClimbMix.building(4, milestones: 3, lastStretch: true),
          );
          final riserIn = asked + 0.3 / speed;
          time.runDue(until: riserIn - 0.01);
          expect(sounds.stemFades, isEmpty);
          time.runDue(until: riserIn + 0.01);
          // The wind from beat 4, and the rocket's bells swelling over a bar.
          expect(sounds.stemFades, [
            (stem: Stem.riserOnBeat4, volume: 1.0, fade: secs(beat / 8)),
            (
              stem: Stem.rocket,
              volume: 1.0,
              fade: secs(kClimbBarSeconds / speed),
            ),
          ]);
          // The drums open fully on the bar line.
          time.runDue(until: asked + 0.8 / speed + 0.01);
          expect(sounds.drumsCutoff, kMusicOpenHz);
          // The rocket ending meanwhile leaves the riser's bells.
          feedback.rocketMusic(false);
          expect(sounds.stems![Stem.rocket.index], 1);
          time.runDue(until: riserIn + 4 * beat - 0.01);
          expect(sounds.stems![Stem.riserOnBeat4.index], 1);
          time.runDue(until: riserIn + 4 * beat + 0.01);
          expect(sounds.stems![Stem.riserOnBeat4.index], 0);
          expect(sounds.stems![Stem.rocket.index], 0);
          // Once.
          final fades = sounds.stemFades.length;
          feedback.climbMusic(
            ClimbMix.building(4, milestones: 3, lastStretch: true),
          );
          time.runDue();
          expect(sounds.stemFades, hasLength(fades));
        },
      );

      test('a fall is a tape stop that holds the stems; Second Wind plays '
          'its loop at the climb\'s speed; CONTINUE goes on where they '
          'stopped, opening; giving up plays the sting', () async {
        await climb(ClimbMix.zone(3));
        final speed = sounds.speed;
        feedback.fallMusic();
        expect(sounds.speeds.last, (
          speed: speed * kTapeStopSpeed,
          fade: kTapeStopTime,
        ));
        expect(sounds.musicCutoffs.last, (
          hz: kTapeStopHz,
          fade: kTapeStopTime,
        ));
        final fell = time.now;
        time.runDue(until: fell + 0.39);
        expect(sounds.stemsHeld, isFalse);
        time.runDue(until: fell + 0.41);
        expect(sounds.stemsHeld, isTrue);
        expect(sounds.speed, speed);

        feedback.secondWindMusic();
        await pumpEventQueue();
        expect(sounds.music.last, (
          file: secondWindMusicFile,
          loop: true,
          fade: Duration.zero,
        ));
        expect(sounds.musicCutoff, kMusicOpenHz);
        expect(sounds.speed, speed);

        final cutoffs = sounds.musicCutoffs.length;
        feedback.continueMusic();
        expect(sounds.music.last, isNull);
        expect(sounds.stemsHeld, isFalse);
        expect(sounds.stems, isNotNull);
        expect(sounds.musicCutoffs.skip(cutoffs), [
          (hz: kTapeStopHz, fade: Duration.zero),
          (hz: kMusicOpenHz, fade: kContinueOpenTime),
        ]);

        // The next fall, and no thanks.
        feedback
          ..fallMusic()
          ..secondWindMusic()
          ..playMusic(Music.gameOver);
        await pumpEventQueue();
        expect(sounds.music.last?.file, Music.gameOver.file);
        expect(sounds.stems, isNull);
        expect(sounds.speed, 1);
        expect(sounds.musicCutoff, kMusicOpenHz);
      });

      test(
        'a move due at the bar line waits out a fall: CONTINUE makes it '
        'from the next bar line; the climb ending puts the speed back',
        () async {
          await climb(ClimbMix.zone(1));
          final speed = sounds.speed;
          sounds
            ..stemsAt = 1.0
            ..speeds.clear()
            ..stemFades.clear();
          feedback
            ..climbMusic(ClimbMix.zone(2))
            ..fallMusic();
          time.runDue(until: time.now + 0.6);
          // Only the tape stop and its end: nothing reversed it.
          expect(sounds.speeds, [
            (speed: speed * kTapeStopSpeed, fade: kTapeStopTime),
            (speed: speed, fade: Duration.zero),
          ]);
          expect(sounds.stemFades, isEmpty);

          sounds.stemsAt = 3.5;
          feedback.continueMusic();
          final asked = time.now;
          time.runDue(until: asked + 0.5 / speed - 0.01);
          expect(sounds.stemFades, isEmpty);
          time.runDue(until: asked + 0.5 / speed + 0.01);
          expect(sounds.stemFades.single.stem, Stem.lead);
          expect(sounds.speeds.last.speed, ClimbMix.zone(2).speed);

          // Ending inside a tape stop: the bus is back at 1.
          feedback.fallMusic();
          feedback.stopMusic();
          expect(sounds.speed, 1);
        },
      );

      test('a fall or a video drops a riser that is due or playing; it '
          'comes on the next beat after them', () async {
        final last = ClimbMix.building(0, milestones: 3, lastStretch: true);
        await climb(ClimbMix.building(0, milestones: 3));
        sounds.stemsAt = 9;
        feedback.climbMusic(last);
        // Due (beat 4, at 9.5 s), then a video: its timer is dropped.
        time.runDue(until: time.now + 0.2);
        feedback.muted = true;
        time.runDue(until: time.now + 20);
        expect(sounds.stems![Stem.riserOnBeat4.index], 0);
        // Queued again from where the stems are: beat 2, 0.4 s away.
        sounds.stemsAt = 14.1;
        feedback.muted = false;
        final back = time.now;
        time.runDue(until: back + 0.39);
        expect(sounds.stems![Stem.riserOnBeat2.index], 0);
        time.runDue(until: back + 0.41);
        expect(sounds.stems![Stem.riserOnBeat2.index], 1);

        // Playing, then a fall: silent at once, and waits for CONTINUE.
        feedback.fallMusic();
        expect(sounds.stems![Stem.riserOnBeat2.index], 0);
        expect(sounds.stems![Stem.rocket.index], 0);
        expect(sounds.stemFades.last.fade, Duration.zero);
        time.runDue(until: time.now + 20);
        expect(sounds.stems![Stem.riserOnBeat2.index], 0);
        sounds.stemsAt = 0;
        feedback.continueMusic();
        final on = time.now;
        time.runDue(until: on + 0.51);
        expect(sounds.stems![Stem.riserOnBeat2.index], 1);
      });

      test(
        'a roof with the music unheard still ends the climb music',
        () async {
          await climb(ClimbMix.building(0, milestones: 3));
          settings.value = const GameSettings(music: false);
          feedback.fanfare();
          time.runDue();
          expect(sounds.stems, isNull);
          expect(sounds.played.last.file, Sfx.newBest.file);
        },
      );

      test('a climb that falls before its music starts waits for CONTINUE; '
          'stems that failed to start are tried again on wake', () async {
        feedback
          ..climbMusic(ClimbMix.zone(0))
          ..fallMusic();
        time.runDue();
        await pumpEventQueue();
        expect(sounds.stems, isNull);
        feedback.continueMusic();
        await pumpEventQueue();
        expect(sounds.stems, isNotNull);

        feedback.stopMusic();
        sounds.stemsFail = true;
        await climb(ClimbMix.zone(0));
        expect(sounds.stems, isNull);
        sounds.stemsFail = false;
        await feedback.wake();
        expect(sounds.stems, isNotNull);
      });
    });

    test('the fanfare is music while Music is on, the new-best jingle while '
        'it is off', () async {
      await pumpEventQueue();
      feedback.fanfare();
      await pumpEventQueue();
      expect(sounds.music.single?.file, Music.rooftop.file);
      expect(sounds.played, isEmpty);

      settings.value = const GameSettings(music: false);
      expect(sounds.busVolumes[AudioBus.music], 0);
      feedback.fanfare();
      time.runDue();
      expect(sounds.played.map((p) => p.file), [Sfx.newBest.file]);
    });
  });
}

/// The music bus at its level, [db] from it.
double musicLevel([double db = 0]) =>
    math.pow(10, (kMusicLevelDb + db) / 20).toDouble();
