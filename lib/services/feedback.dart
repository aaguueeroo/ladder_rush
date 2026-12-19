import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../game/config.dart';
import '../game/progress.dart';

/// The mixer's groups, each with its own volume, into one master limiter.
enum AudioBus { music, sfx, ui }

/// Every sound effect, by its file in `assets/audio/` (made by
/// `tool/gen_sfx.dart`) and the bus it plays on. Coins have their own
/// path: see [GameFeedback.coin].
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
  buy('buy', AudioBus.ui),
  uiTap('ui_tap', AudioBus.ui),
  countdown('countdown'),
  gust('gust'),
  buzz('buzz'),
  crackle('crackle'),

  /// The mission sound 1.2 times higher.
  trophy('trophy');

  const Sfx(this.file, [this.bus = AudioBus.sfx]);

  final String file;
  final AudioBus bus;
}

/// The one coin file, pitched up the chain at play time.
const coinSoundFile = 'coin';

/// The playback speed that raises a sound by [semitones].
double semitonePitch(int semitones) => math.pow(2, semitones / 12).toDouble();

/// How long the music takes to fade when the Music toggle changes.
const kMusicToggleFade = Duration(milliseconds: 300);

/// Light: coin (throttled), swipe, milestone. Medium: power-up, zone,
/// mission. Heavy: crash, shield break.
enum HapticLevel { light, medium, heavy }

/// Every sound and haptic of the game goes through here, and obeys the
/// player's settings.
abstract class GameFeedback {
  /// [pitch] is the playback speed (1 as recorded, 2 an octave up),
  /// [volume] from 0 to 1, [pan] from -1 (left) to 1 (right).
  void play(Sfx sound, {double pitch = 1, double volume = 1, double pan = 0});

  void haptic(HapticLevel level);

  /// A coin picked up: the coin sound, one semitone higher for each coin
  /// within [kCoinChainGap] s of the last, and a light haptic at most every
  /// [kCoinHapticGap] s.
  void coin();

  /// Loops [file] (in `assets/audio/`) on the music bus, in place of what
  /// plays there, fading in over [fade]. Silent while Music is off.
  void playMusic(String file, {Duration fade = Duration.zero});

  /// Fades the music out over [fade] and stops it.
  void stopMusic({Duration fade = Duration.zero});

  /// Loads every sound. Called after the first frame; nothing waits on it.
  Future<void> preload();

  /// Brings sound back after something else held the audio: a rewarded
  /// video, the app in the background, a call.
  Future<void> wake();

  /// True while a rewarded video plays: the game's sounds stay silent.
  abstract bool muted;
}

/// The audio engine. [SoLoudSounds] in the app; tests use a fake.
abstract class SoundPlayer {
  /// Loads [files] (names in `assets/audio/`, without `.wav`). Never
  /// throws: a sound that didn't load stays silent.
  Future<void> load(List<String> files);

  void play(
    String file, {
    AudioBus bus = AudioBus.sfx,
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  });

  /// Loops [file] on the music bus, replacing what plays there.
  Future<void> playLoop(String file, {Duration fade = Duration.zero});

  void stopLoop({Duration fade = Duration.zero});

  void setBusVolume(
    AudioBus bus,
    double volume, {
    Duration fade = Duration.zero,
  });

  /// Activates the audio session again and restarts the output device if
  /// the system stopped it.
  Future<void> wake();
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
  /// [settingsChanged] fires when the player's settings change, so the
  /// music fades the moment Music is toggled.
  FeedbackService({
    required this.settings,
    Listenable? settingsChanged,
    SoundPlayer? sounds,
    double Function()? clock,
  }) : _sounds = sounds ?? SoLoudSounds(),
       _clock = clock ?? _monotonicSeconds {
    _syncMusic(fade: Duration.zero);
    settingsChanged?.addListener(_syncMusic);
  }

  /// The player's current settings.
  final GameSettings Function() settings;
  final SoundPlayer _sounds;
  final double Function() _clock;
  final _coinChain = CoinPitchChain();
  final _coinHaptic = Throttle(kCoinHapticGap);

  /// Whether the music bus was last set audible; null before the first
  /// time.
  bool? _musicAudible;

  bool _muted = false;

  @override
  bool get muted => _muted;

  @override
  set muted(bool value) {
    _muted = value;
    _syncMusic(fade: Duration.zero);
  }

  bool get _sfxOn => settings().sfx && !_muted;

  void _syncMusic({Duration fade = kMusicToggleFade}) {
    final audible = settings().music && !_muted;
    if (audible == _musicAudible) return;
    _musicAudible = audible;
    _sounds.setBusVolume(AudioBus.music, audible ? 1 : 0, fade: fade);
  }

  static final _stopwatch = Stopwatch()..start();
  static double _monotonicSeconds() =>
      _stopwatch.elapsedMicroseconds / Duration.microsecondsPerSecond;

  static List<String> get allFiles => [
    for (final s in Sfx.values) s.file,
    coinSoundFile,
  ];

  @override
  Future<void> preload() => _sounds.load(allFiles);

  @override
  Future<void> wake() => _sounds.wake();

  @override
  void play(Sfx sound, {double pitch = 1, double volume = 1, double pan = 0}) {
    if (!_sfxOn) return;
    _sounds.play(
      sound.file,
      bus: sound.bus,
      pitch: pitch,
      volume: volume,
      pan: pan,
    );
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
    if (_sfxOn) _sounds.play(coinSoundFile, pitch: semitonePitch(step));
    if (_coinHaptic.tryPass(now)) haptic(HapticLevel.light);
  }

  @override
  void playMusic(String file, {Duration fade = Duration.zero}) =>
      unawaited(_sounds.playLoop(file, fade: fade));

  @override
  void stopMusic({Duration fade = Duration.zero}) =>
      _sounds.stopLoop(fade: fade);
}

/// flutter_soloud, with one bus per [AudioBus] into a master limiter, in an
/// ambient audio session: the iOS silent switch mutes the game and other
/// apps' music keeps playing. On Android no audio focus is ever requested.
/// Every failure is logged and swallowed: no sound is better than a broken
/// game.
class SoLoudSounds implements SoundPlayer {
  static const _dir = 'assets/audio';

  /// The master limiter keeps peaks under this, with no drive.
  static const _ceilingDb = -1.0;

  static const _session = AudioSessionConfiguration(
    avAudioSessionCategory: AVAudioSessionCategory.ambient,
    avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.none,
    avAudioSessionMode: AVAudioSessionMode.defaultMode,
    androidAudioAttributes: AndroidAudioAttributes(
      contentType: AndroidAudioContentType.sonification,
      usage: AndroidAudioUsage.game,
    ),
  );

  SoLoud get _soloud => SoLoud.instance;
  final _sources = <String, AudioSource>{};
  final _buses = <AudioBus, Bus>{};

  /// What each bus should be at; applied when the buses are created.
  final _volumes = {for (final b in AudioBus.values) b: 1.0};
  List<String> _files = const [];
  Future<bool>? _starting;
  ({AudioSource source, SoundHandle handle})? _loop;
  int _loopRequest = 0;

  void _log(String what, Object e) {
    if (kDebugMode) debugPrint('Sound: $what failed: $e');
  }

  /// Starts the engine once; true when it runs.
  Future<bool> _start() => _starting ??= _init();

  Future<bool> _init() async {
    try {
      await _activateSession();
      await _soloud.init();
      final limiter = _soloud.filters.limiterFilter..activate();
      limiter.threshold.value = 0;
      limiter.outputCeiling.value = _ceilingDb;
      for (final b in AudioBus.values) {
        _playBus(_buses[b] = _soloud.createMixingBus(name: b.name), b);
      }
      return true;
    } catch (e) {
      _log('starting', e);
      return false;
    }
  }

  /// The session is set on iOS only: on Android, activating it would
  /// request audio focus and pause other apps' music.
  Future<void> _activateSession() async {
    final session = await AudioSession.instance;
    await session.configure(_session);
    if (Platform.isIOS) await session.setActive(true);
  }

  /// Puts [bus] on the engine, protected from voice stealing and kept
  /// ticking while silent.
  void _playBus(Bus bus, AudioBus which) {
    final handle = bus.playOnEngine(volume: _volumes[which]!);
    _soloud
      ..setProtectVoice(handle, true)
      ..setInaudibleBehavior(handle, true, false);
  }

  @override
  Future<void> load(List<String> files) async {
    _files = files;
    if (!await _start()) return;
    for (final f in files) {
      try {
        _sources[f] ??= await _soloud.loadAsset('$_dir/$f.wav');
      } catch (e) {
        _log('loading $f', e);
      }
    }
  }

  @override
  void play(
    String file, {
    AudioBus bus = AudioBus.sfx,
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  }) {
    final source = _sources[file];
    final busId = _buses[bus]?.busId;
    if (source == null || busId == null) return;
    SoundHandle? handle;
    try {
      // A pitched voice starts paused, so not one sample plays at the
      // wrong pitch.
      final pitched = pitch != 1;
      handle = _soloud.play(
        source,
        busId: busId,
        volume: volume,
        pan: pan,
        paused: pitched,
      );
      if (pitched) {
        _soloud
          ..setRelativePlaySpeed(handle, pitch)
          ..setPause(handle, false);
      }
    } catch (e) {
      _log('playing $file', e);
      // Never leave a paused voice holding a slot.
      if (handle != null) unawaited(_soloud.stop(handle).catchError((_) {}));
    }
  }

  /// [file] includes its extension; it streams from disk.
  @override
  Future<void> playLoop(String file, {Duration fade = Duration.zero}) async {
    final request = ++_loopRequest;
    _endLoop(fade);
    if (!await _start()) return;
    try {
      final source = await _soloud.loadAsset(
        '$_dir/$file',
        mode: LoadMode.disk,
      );
      final busId = _buses[AudioBus.music]?.busId;
      // A newer request (or a stop) came while this one loaded.
      if (request != _loopRequest || busId == null) {
        await _soloud.disposeSource(source);
        return;
      }
      final handle = _soloud.play(
        source,
        busId: busId,
        looping: true,
        volume: fade == Duration.zero ? 1 : 0,
      );
      if (fade != Duration.zero) _soloud.fadeVolume(handle, 1, fade);
      _loop = (source: source, handle: handle);
    } catch (e) {
      _log('playing $file', e);
    }
  }

  @override
  void stopLoop({Duration fade = Duration.zero}) {
    _loopRequest++;
    _endLoop(fade);
  }

  void _endLoop(Duration fade) {
    final loop = _loop;
    _loop = null;
    if (loop == null) return;
    try {
      if (fade != Duration.zero) _soloud.fadeVolume(loop.handle, 0, fade);
    } catch (e) {
      _log('fading the music', e);
    }
    Timer(fade, () async {
      try {
        await _soloud.disposeSource(loop.source);
      } catch (e) {
        _log('stopping the music', e);
      }
    });
  }

  @override
  void setBusVolume(
    AudioBus bus,
    double volume, {
    Duration fade = Duration.zero,
  }) {
    _volumes[bus] = volume;
    final handle = _buses[bus]?.soundHandle;
    if (handle == null) return;
    try {
      if (fade == Duration.zero) {
        _soloud.setVolume(handle, volume);
      } else {
        _soloud.fadeVolume(handle, volume, fade);
      }
    } catch (e) {
      _log('setting the ${bus.name} volume', e);
    }
  }

  @override
  Future<void> wake() async {
    final starting = _starting;
    if (starting == null || !await starting) return;
    try {
      await _activateSession();
      if (!_soloud.isInitialized) return await _restart();
      for (final e in _buses.entries) {
        final handle = e.value.soundHandle;
        if (handle == null || !_soloud.getIsValidVoiceHandle(handle)) {
          _playBus(e.value, e.key);
        } else {
          // Unpausing starts the output device if the system stopped it.
          _soloud.setPause(handle, false);
        }
      }
    } catch (e) {
      _log('waking', e);
      try {
        _soloud.changeDevice();
      } catch (e) {
        _log('restarting the device', e);
      }
    }
  }

  /// The engine was shut down under us: start again from nothing.
  Future<void> _restart() async {
    _starting = null;
    _sources.clear();
    _buses.clear();
    _loop = null;
    await load(_files);
  }
}
