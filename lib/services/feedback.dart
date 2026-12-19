import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../game/config.dart';
import '../game/progress.dart';

/// Every sound effect, by its file in `assets/audio/` (made by
/// `tool/gen_sfx.dart`). Coins have their own pitched files: see
/// [GameFeedback.coin].
enum Sfx {
  swipe('swipe'),
  jump('jump'),
  duck('duck'),
  helmetGet('helmet_get'),
  helmetBreak('helmet_break'),
  magnet('magnet'),
  rocketStart('rocket_start'),
  closeCall('close_call'),
  pigeonWarn('pigeon_warn'),

  /// The pigeon's duck sign pops: duck now.
  duckNow('duck_now'),
  potWarn('pot_warn'),
  crash('crash'),
  newBest('new_best'),
  zone('zone'),
  milestone('milestone'),
  mission('mission'),
  rankUp('rank_up'),
  buy('buy'),
  uiTap('ui_tap'),
  countdown('countdown'),
  gust('gust'),
  buzz('buzz'),
  crackle('crackle'),

  /// The mission sound 1.2 times higher.
  trophy('trophy'),

  /// The grip drops below 20%.
  tired('tired'),

  /// Agility ducks a pigeon by itself: a soft swipe.
  swipeSoft('swipe_soft');

  const Sfx(this.file);

  final String file;
}

/// The coin sound one [step] semitones up (0 to [kCoinPitchSteps]).
String coinSoundFile(int step) => 'coin_$step';

/// Light: coin (throttled), swipe, milestone. Medium: power-up, zone,
/// mission. Heavy: crash, shield break.
enum HapticLevel { light, medium, heavy }

/// Every sound and haptic of the game goes through here, and obeys the
/// player's settings.
abstract class GameFeedback {
  void play(Sfx sound);

  void haptic(HapticLevel level);

  /// A coin picked up: the coin sound, one semitone higher for each coin
  /// within [kCoinChainGap] s of the last, and a light haptic at most every
  /// [kCoinHapticGap] s.
  void coin();

  /// Loads every sound. Called after the first frame; nothing waits on it.
  Future<void> preload();

  /// True while a rewarded video plays: the game's sounds stay silent.
  abstract bool muted;
}

/// Plays sound files. The flame_audio implementation is [PooledSounds];
/// tests use a fake.
abstract class SoundPlayer {
  Future<void> load(List<String> files);
  void play(String file);
}

/// The coin pitch chain: each coin within [gap] s of the previous one is
/// one step higher, up to [maxStep], and stays there; a longer gap starts
/// again at 0.
class CoinPitchChain {
  CoinPitchChain({this.gap = kCoinChainGap, this.maxStep = kCoinPitchSteps});

  final double gap;
  final int maxStep;
  double? _last;
  int _step = 0;

  /// The step for a coin at [now] seconds.
  int next(double now) {
    final last = _last;
    _step = last != null && now - last <= gap
        ? (_step + 1).clamp(0, maxStep)
        : 0;
    _last = now;
    return _step;
  }
}

/// Lets something through at most once every [gap] seconds.
class Throttle {
  Throttle(this.gap);

  final double gap;
  double? _last;

  bool tryPass(double now) {
    final last = _last;
    if (last != null && now - last < gap) return false;
    _last = now;
    return true;
  }
}

class FeedbackService implements GameFeedback {
  FeedbackService({
    required this.settings,
    SoundPlayer? sounds,
    double Function()? clock,
  }) : _sounds = sounds ?? PooledSounds(),
       _clock = clock ?? _monotonicSeconds;

  /// The player's current settings.
  final GameSettings Function() settings;
  final SoundPlayer _sounds;
  final double Function() _clock;
  final _coinChain = CoinPitchChain();
  final _coinHaptic = Throttle(kCoinHapticGap);

  @override
  bool muted = false;

  bool get _soundOn => settings().sound && !muted;

  static final _stopwatch = Stopwatch()..start();
  static double _monotonicSeconds() =>
      _stopwatch.elapsedMicroseconds / Duration.microsecondsPerSecond;

  static List<String> get allFiles => [
    for (final s in Sfx.values) s.file,
    for (var i = 0; i <= kCoinPitchSteps; i++) coinSoundFile(i),
  ];

  @override
  Future<void> preload() => _sounds.load(allFiles);

  @override
  void play(Sfx sound) {
    if (_soundOn) _sounds.play(sound.file);
  }

  @override
  void haptic(HapticLevel level) {
    if (!settings().haptics) return;
    unawaited(switch (level) {
      HapticLevel.light => HapticFeedback.lightImpact(),
      HapticLevel.medium => HapticFeedback.mediumImpact(),
      HapticLevel.heavy => HapticFeedback.heavyImpact(),
    });
  }

  @override
  void coin() {
    final now = _clock();
    final step = _coinChain.next(now);
    if (_soundOn) _sounds.play(coinSoundFile(step));
    if (_coinHaptic.tryPass(now)) haptic(HapticLevel.light);
  }
}

/// flame_audio pools, one per sound, in an ambient audio session: the iOS
/// silent switch mutes them and other apps' music keeps playing.
class PooledSounds implements SoundPlayer {
  final _pools = <String, AudioPool>{};

  static final _context = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  @override
  Future<void> load(List<String> files) async {
    try {
      await AudioPlayer.global.setAudioContext(_context);
      for (final f in files) {
        _pools[f] = await FlameAudio.createPool(
          '$f.wav',
          maxPlayers: 3,
          audioContext: _context,
        );
      }
    } catch (e) {
      // No sound is better than a broken game.
      if (kDebugMode) debugPrint('Loading sounds failed: $e');
    }
  }

  @override
  void play(String file) {
    final pool = _pools[file];
    if (pool == null) return;
    unawaited(
      pool.start().then<void>(
        (_) {},
        onError: (Object e) {
          if (kDebugMode) debugPrint('Playing $file failed: $e');
        },
      ),
    );
  }
}
