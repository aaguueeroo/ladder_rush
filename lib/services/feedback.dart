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
  trophy('trophy'),

  /// The grip drops below 20%.
  tired('tired');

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

/// Runs an attempt until it succeeds: calls while it runs share that run,
/// and after a failure (false or an error) the next call tries again.
class RetryUntilDone {
  RetryUntilDone(this._attempt);

  final Future<bool> Function() _attempt;
  Future<bool>? _running;
  bool _done = false;

  /// The last run succeeded.
  bool get done => _done;

  Future<bool> run() {
    if (_done) return Future.value(true);
    if (_running case final running?) return running;
    final running = _running = _runOnce();
    // Always after this call returns, so a quick failure isn't kept.
    unawaited(
      running.whenComplete(() {
        if (identical(_running, running)) _running = null;
      }),
    );
    return running;
  }

  Future<bool> _runOnce() async {
    try {
      return _done = await _attempt();
    } catch (_) {
      return _done = false;
    }
  }

  /// The next [run] runs again, even after a success.
  void reset() => _done = false;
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
/// game. A start that failed (a call, the app sent to the background) is
/// tried again on the next load, wake or play.
class SoLoudSounds implements SoundPlayer {
  static const _dir = 'assets/audio';

  /// The master limiter keeps peaks under this, with no drive.
  static const _ceilingDb = -1.0;

  /// How often a play may retry a start that failed.
  static const _playRetryGap = 1.0;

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
  late final _startup = RetryUntilDone(_init);
  final _sources = <String, AudioSource>{};
  final _music = <String, AudioSource>{};
  final _buses = <AudioBus, Bus>{};
  bool _limiterOn = false;

  /// Whether the buses were unpaused; sounds routed through a paused bus
  /// are silent.
  bool _busesRunning = false;

  /// What each bus should be at; applied when the buses are created.
  final _volumes = {for (final b in AudioBus.values) b: 1.0};
  List<String> _files = const [];
  Future<void>? _loading;
  ({String file, SoundHandle handle})? _loop;
  int _loopRequest = 0;
  final _clock = Stopwatch()..start();
  final _playRetry = Throttle(_playRetryGap);

  void _log(String what, Object e) {
    if (kDebugMode) debugPrint('Sound: $what failed: $e');
  }

  /// The engine runs with its buses created; each step is skipped once
  /// done, so a retry picks up where the last attempt stopped.
  Future<bool> _init() async {
    // A session that can't be activated now (a call) must not stop the
    // engine: SoLoud activates it again when it starts the device.
    try {
      await _activateSession();
    } catch (e) {
      _log('activating the session', e);
    }
    try {
      if (!_soloud.isInitialized) await _soloud.init();
      if (!_limiterOn) {
        final limiter = _soloud.filters.limiterFilter..activate();
        limiter.threshold.value = 0;
        limiter.outputCeiling.value = _ceilingDb;
        _limiterOn = true;
      }
      for (final b in AudioBus.values) {
        final bus = _buses[b] ??= _soloud.createMixingBus(name: b.name);
        final handle = bus.soundHandle;
        if (handle == null || !_soloud.getIsValidVoiceHandle(handle)) {
          _playBus(bus, b);
        }
      }
    } catch (e) {
      _log('starting', e);
      return false;
    }
    // A device that can't start yet doesn't fail the start: plays and
    // wakes unpause the buses again.
    _resumeBuses();
    return true;
  }

  /// The session is set on iOS only: on Android, activating it would
  /// request audio focus and pause other apps' music.
  Future<void> _activateSession() async {
    final session = await AudioSession.instance;
    await session.configure(_session);
    if (Platform.isIOS) await session.setActive(true);
  }

  /// Puts [bus] on the engine paused (no device needed yet), protected from
  /// voice stealing and kept ticking while silent.
  void _playBus(Bus bus, AudioBus which) {
    final handle = bus.playOnEngine(volume: _volumes[which]!, paused: true);
    _soloud
      ..setProtectVoice(handle, true)
      ..setInaudibleBehavior(handle, true, false);
    _busesRunning = false;
  }

  /// Unpauses the buses, which starts the output device if it stopped.
  /// False when the device can't start yet.
  bool _resumeBuses() {
    try {
      for (final bus in _buses.values) {
        _soloud.setPause(bus.soundHandle!, false);
      }
      return _busesRunning = true;
    } catch (e) {
      _log('starting the device', e);
      return _busesRunning = false;
    }
  }

  @override
  Future<void> load(List<String> files) {
    _files = files;
    if (_loading case final loading?) return loading;
    final loading = _loading = _load();
    unawaited(
      loading.whenComplete(() {
        if (identical(_loading, loading)) _loading = null;
      }),
    );
    return loading;
  }

  Future<void> _load() async {
    final files = _files;
    if (!await _startup.run()) return;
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
    if (source == null || busId == null || !_busesRunning) {
      _retryFromPlay();
      if (source == null || busId == null || !_busesRunning) return;
    }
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

  /// Something is missing: try again, at most every [_playRetryGap] s.
  void _retryFromPlay() {
    if (_files.isEmpty ||
        !_playRetry.tryPass(_clock.elapsedMilliseconds / 1000)) {
      return;
    }
    if (_startup.done && !_busesRunning) {
      _resumeBuses();
    } else {
      unawaited(load(_files));
    }
  }

  /// [file] includes its extension; it streams from disk.
  @override
  Future<void> playLoop(String file, {Duration fade = Duration.zero}) async {
    final request = ++_loopRequest;
    _endLoop(fade);
    if (!await _startup.run()) return;
    try {
      // Loading a file twice gives the same sound, and disposing it would
      // stop every voice of it: music sources are kept, never disposed.
      final source = _music[file] ??= await _soloud.loadAsset(
        '$_dir/$file',
        mode: LoadMode.disk,
      );
      final busId = _buses[AudioBus.music]?.busId;
      // A newer request (or a stop) came while this one loaded.
      if (request != _loopRequest || busId == null) return;
      final handle = _soloud.play(
        source,
        busId: busId,
        looping: true,
        volume: fade == Duration.zero ? 1 : 0,
      );
      if (fade != Duration.zero) _soloud.fadeVolume(handle, 1, fade);
      _loop = (file: file, handle: handle);
    } catch (e) {
      _log('playing $file', e);
    }
  }

  @override
  void stopLoop({Duration fade = Duration.zero}) {
    _loopRequest++;
    _endLoop(fade);
  }

  /// Stops this loop's voice only: the source may be playing again.
  void _endLoop(Duration fade) {
    final loop = _loop;
    _loop = null;
    if (loop == null) return;
    try {
      if (fade == Duration.zero) {
        unawaited(_soloud.stop(loop.handle).catchError((_) {}));
      } else {
        _soloud
          ..fadeVolume(loop.handle, 0, fade)
          ..scheduleStop(loop.handle, fade);
      }
    } catch (e) {
      _log('stopping the music', e);
    }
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
    // Nothing to wake before the first load starts the engine.
    if (_files.isEmpty) return;
    if (_startup.done && !_soloud.isInitialized) return _restart();
    // Starting again activates the session, puts back buses whose voices
    // died, unpauses them, and loads any sound that didn't load.
    _startup.reset();
    await load(_files);
    if (!_startup.done || _busesRunning) return;
    try {
      _soloud.changeDevice();
      _resumeBuses();
    } catch (e) {
      _log('restarting the device', e);
    }
  }

  /// The engine was shut down under us: start again from nothing, with the
  /// music that was playing.
  Future<void> _restart() async {
    final music = _loop?.file;
    _loop = null;
    _sources.clear();
    _music.clear();
    _buses.clear();
    _limiterOn = false;
    _startup.reset();
    await load(_files);
    if (music != null) await playLoop(music);
  }
}
