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

/// Who keeps a voice when too many sounds play at once: movement and
/// ambience are dropped first (see [VoiceBudget]); danger and rewards
/// always play.
enum SfxPriority { danger, reward, movement, ambience }

/// Every sound effect, by its file in `assets/audio/` (made by
/// `tool/gen_sfx.dart`), its bus and its priority. A [varied] sound has
/// [kSfxVariants] files (`leap_0`, `leap_1`...): each play picks another
/// one, with a little random pitch and volume. Coins have their own path:
/// see [GameFeedback.coin].
enum Sfx {
  leap('leap', priority: SfxPriority.movement, varied: true),
  grab('grab', priority: SfxPriority.movement, varied: true),
  jump('jump', priority: SfxPriority.movement, varied: true),
  duck('duck', priority: SfxPriority.movement, varied: true),

  /// A hand on a sill, once per hand-over-hand cycle.
  climbTap('climb_tap', priority: SfxPriority.movement, varied: true),
  helmetGet('helmet_get'),
  helmetBreak('helmet_break', priority: SfxPriority.danger),
  magnet('magnet'),
  magnetEnd('magnet_end'),
  rocketStart('rocket_start'),
  rocketEnd('rocket_end'),

  /// A timed power-up ends in [kPowerUpWarnTime] s.
  powerUpEnding(
    'powerup_ending',
    priority: SfxPriority.danger,
    gap: kPowerUpWarnGap,
  ),
  closeCall('close_call'),
  pigeonWarn('pigeon_warn', priority: SfxPriority.danger),

  /// The pigeon's duck sign pops: duck now.
  duckNow('duck_now', priority: SfxPriority.danger),
  potWarn('pot_warn', priority: SfxPriority.danger),
  gust('gust', priority: SfxPriority.danger),

  /// The neon sign lighting: it is deadly now.
  buzz('buzz', priority: SfxPriority.danger),
  crackle('crackle', priority: SfxPriority.ambience),
  crash('crash', priority: SfxPriority.danger),

  /// The slide whistle over the fall's slow motion.
  fallWhistle('fall_whistle', priority: SfxPriority.danger),
  countdown('countdown'),
  go('go'),
  secondWindTick('second_wind_tick'),
  newBest('new_best', jingle: 0, ducks: true),
  zone('zone', jingle: 3),
  milestone('milestone', jingle: 6),
  mission('mission', jingle: 5, ducks: true),

  /// A perfect fourth above [mission].
  trophy('trophy', jingle: 4, ducks: true),
  rankUp('rank_up', bus: AudioBus.ui, jingle: 1, ducks: true),

  /// The grip drops below 20%.
  tired('tired', priority: SfxPriority.danger),

  /// Daily reward claimed, rank-up coins, the Supporter Pack.
  reward('reward', bus: AudioBus.ui, jingle: 2, ducks: true),
  buy('buy', bus: AudioBus.ui),
  cantAfford('cant_afford', bus: AudioBus.ui),

  /// Use [GameFeedback.countTick], which throttles it (each tick higher,
  /// so no minimum gap).
  countTick('count_tick', bus: AudioBus.ui, gap: 0),
  chaChing('cha_ching', bus: AudioBus.ui),

  /// Finger down on a button, toggle or row.
  uiPress('ui_press', bus: AudioBus.ui),

  /// Finger down on the main button of a screen.
  uiPrimary('ui_primary', bus: AudioBus.ui),

  /// Finger down on close, back or a scrim.
  uiBack('ui_back', bus: AudioBus.ui),
  sheetOpen('sheet_open', bus: AudioBus.ui),
  sheetClose('sheet_close', bus: AudioBus.ui);

  const Sfx(
    this.file, {
    this.bus = AudioBus.sfx,
    this.priority = SfxPriority.reward,
    this.varied = false,
    this.gap = kSameSoundGap,
    this.jingle,
    this.ducks = false,
  });

  final String file;
  final AudioBus bus;
  final SfxPriority priority;
  final bool varied;

  /// One file never starts twice within this many seconds.
  final double gap;

  /// A jingle's rank, 0 first: jingles arriving together are spaced
  /// [kJingleGap] apart in this order. Null: plays at once.
  final int? jingle;

  /// A fanfare-like reward: the music dips under it ([kDuckDb]).
  final bool ducks;

  /// Its files: one, or [kSfxVariants] for a [varied] sound.
  List<String> get files =>
      varied ? [for (var i = 0; i < kSfxVariants; i++) '${file}_$i'] : [file];
}

/// Sound effects that loop while something lasts, on the sfx bus.
enum SfxLoop {
  rocket('rocket_loop'),
  magnet('magnet_loop');

  const SfxLoop(this.file);

  final String file;
}

/// Every music cue, by its file in `assets/music/` (made by
/// `tool/gen_music.dart`). A cue that doesn't [loops] is a sting: it plays
/// once, and then [Music.menu] fades in.
enum Music {
  menu('menu_theme', loops: true),
  gameOver('sting_game_over'),

  /// The rooftop fanfare: a roof, a Weekly Climb's new best.
  rooftop('sting_rooftop');

  const Music(this.file, {this.loops = false});

  final String file;
  final bool loops;
}

/// Whether another app is playing audio (music, a podcast): then the
/// game's music stays silent.
abstract class OtherAudio {
  /// Never throws: false when it can't tell.
  Future<bool> playing();
}

/// iOS: the session's "secondary audio should be silenced" hint. Android:
/// `AudioManager.isMusicActive`, which counts the game's own sound too, so
/// it is only asked once, before the game's engine starts.
class PlatformOtherAudio implements OtherAudio {
  Future<bool>? _android;

  @override
  Future<bool> playing() async {
    try {
      if (Platform.isIOS) {
        return await AVAudioSession().secondaryAudioShouldBeSilencedHint;
      }
      if (Platform.isAndroid) {
        return await (_android ??= AndroidAudioManager().isMusicActive());
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Sound: asking for other audio failed: $e');
    }
    return false;
  }
}

/// The one coin file, pitched up the chain at play time.
const coinSoundFile = 'coin';

/// The playback speed that raises a sound by [semitones].
double semitonePitch(int semitones) => math.pow(2, semitones / 12).toDouble();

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

  /// Keeps [loop] playing while [on] is true, at [pitch]: call it every
  /// frame with the state; it only acts on a change.
  void loop(SfxLoop loop, {required bool on, double pitch = 1});

  /// One step of a coin count-up, [progress] from 0 to 1: a tick at most
  /// every [kCountTickGap] s, higher as it counts.
  void countTick(double progress);

  /// A coin picked up: the coin sound, one semitone higher for each coin
  /// within [kCoinChainGap] s of the last, and a light haptic at most every
  /// [kCoinHapticGap] s.
  void coin();

  /// Plays [music] on the music bus in place of what plays there. A loop
  /// fades in over [fade]; it carries on if it already plays, and waits
  /// for a sting that plays. A sting plays at once, then the menu theme
  /// fades in over [kMenuFadeIn]. Every cue starts unmuffled. Silent while
  /// Music is off, during a video, or while another app plays audio.
  void playMusic(Music music, {Duration fade = Duration.zero});

  /// Fades the music out over [fade] and stops it, and what was due.
  void stopMusic({Duration fade = Duration.zero});

  /// The pause: the music low-passed and quieter, or open again.
  void muffleMusic(bool on);

  /// The biggest celebration: the rooftop fanfare, or the new-best jingle
  /// where music can't be heard.
  void fanfare();

  /// Loads every sound. Called after the first frame; nothing waits on it.
  Future<void> preload();

  /// Brings sound back after something else held the audio: a rewarded
  /// video, the app in the background, a call.
  Future<void> wake();

  /// True while a rewarded video plays: the game's sounds stay silent.
  abstract bool muted;

  /// True while the app isn't in front: the music holds where it is, and
  /// carries on when it comes back (once other apps were asked).
  abstract bool inBackground;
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

  /// How long [file] plays at its recorded pitch, in seconds; 0 when it
  /// isn't loaded.
  double lengthOf(String file);

  /// Loops [file] on the sfx bus until [stopSfxLoop].
  void startSfxLoop(String file, {double pitch = 1});

  void setSfxLoopPitch(String file, double pitch);

  void stopSfxLoop(String file);

  /// Plays [file] (in `assets/music/`) on the music bus, once or looping,
  /// replacing what plays there. Completes with its length in seconds once
  /// it starts; 0 when it can't play or a newer call replaced it.
  Future<double> playMusic(
    String file, {
    required bool loop,
    Duration fade = Duration.zero,
  });

  void stopMusic({Duration fade = Duration.zero});

  /// Holds the music where it is (a video), or lets it go on.
  void pauseMusic(bool paused);

  /// The music bus's low-pass cutoff, gliding there over [fade]; at
  /// [kMusicOpenHz] it is open.
  void setMusicCutoff(double hz, {Duration fade = Duration.zero});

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

/// Picks one of [count] variants at random, never the same twice in a row.
class VariantPicker {
  VariantPicker(this.count, this._random);

  final int count;
  final math.Random _random;
  int _last = -1;

  int next() {
    if (count < 2) return 0;
    // One of the others: skip over the last one.
    var i = _random.nextInt(_last < 0 ? count : count - 1);
    if (_last >= 0 && i >= _last) i++;
    return _last = i;
  }
}

/// Counts the sound effects playing and says whether another one may:
/// ambience only while fewer than [ambience] play, movement while fewer
/// than [movement]; danger and rewards always, taking the place of the
/// voice that ends soonest when all [voices] are taken. Allocates nothing.
class VoiceBudget {
  VoiceBudget({
    this.voices = kSfxVoices,
    this.movement = kMovementVoices,
    this.ambience = kAmbienceVoices,
  }) : _endsAt = Float64List(voices)..fillRange(0, voices, -1);

  final int voices;
  final int movement;
  final int ambience;

  /// When each voice ends, in seconds; past ones are free.
  final Float64List _endsAt;

  /// Sounds playing at [now].
  int playing(double now) {
    var n = 0;
    for (var i = 0; i < voices; i++) {
      if (_endsAt[i] > now) n++;
    }
    return n;
  }

  /// Whether a sound of [priority], [length] seconds long, plays at [now];
  /// when it does, it holds a voice until it ends.
  bool admit(SfxPriority priority, double now, double length) {
    final busy = playing(now);
    final limit = switch (priority) {
      SfxPriority.ambience => ambience,
      SfxPriority.movement => movement,
      SfxPriority.danger || SfxPriority.reward => voices,
    };
    if (busy >= limit && limit < voices) return false;
    var slot = 0;
    for (var i = 1; i < voices; i++) {
      if (_endsAt[i] < _endsAt[slot]) slot = i;
    }
    _endsAt[slot] = now + length;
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
  /// With [otherAudio], the music stays silent while another app plays
  /// audio; nothing starts the engine before it first answers.
  FeedbackService({
    required this.settings,
    Listenable? settingsChanged,
    SoundPlayer? sounds,
    OtherAudio? otherAudio,
    double Function()? clock,
    math.Random? random,
    void Function(double seconds, void Function() run)? schedule,
  }) : _sounds = sounds ?? SoLoudSounds(),
       _otherAudio = otherAudio,
       _otherApp = otherAudio != null,
       _clock = clock ?? _monotonicSeconds,
       _random = random ?? math.Random(),
       _schedule = schedule ?? _timer {
    _variants = [
      for (final s in Sfx.values)
        s.varied ? VariantPicker(kSfxVariants, _random) : null,
    ];
    _sfxSetting = settings().sfx;
    _syncMusic(fade: Duration.zero);
    _otherAudioKnown = _checkOtherAudio();
    settingsChanged?.addListener(_onSettings);
  }

  /// The player's current settings.
  final GameSettings Function() settings;
  final SoundPlayer _sounds;
  final OtherAudio? _otherAudio;
  final double Function() _clock;
  final math.Random _random;

  /// Runs something [seconds] from now: a [Timer] in the app.
  final void Function(double seconds, void Function() run) _schedule;
  final _coinChain = CoinPitchChain();
  final _coinHaptic = Throttle(kCoinHapticGap);
  final _countTicks = Throttle(kCountTickGap);
  final _voices = VoiceBudget();

  /// Per [Sfx], by index: its picker when it is varied.
  late final List<VariantPicker?> _variants;

  /// Per [SfxLoop], by index: playing, and at what pitch.
  final _loopOn = List.filled(SfxLoop.values.length, false);
  final _loopPitch = List.filled(SfxLoop.values.length, 1.0);

  /// Per [Sfx], by index: its files, built once.
  static final _files = [for (final s in Sfx.values) s.files];

  /// When each file last started: [Sfx.index] times [kSfxVariants] plus
  /// the variant.
  final _startedAt = Float64List(Sfx.values.length * kSfxVariants)
    ..fillRange(0, Sfx.values.length * kSfxVariants, double.negativeInfinity);

  /// Jingles waiting their turn, and when the last one started.
  final _jingles = <({Sfx sound, double pitch, double volume, double pan})>[];
  bool _jingleDue = false;
  double _jingleAt = double.negativeInfinity;

  static void _timer(double seconds, void Function() run) => Timer(
    Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round()),
    run,
  );

  /// The music bus's level as last set; null before the first time.
  double? _musicLevel;

  /// Another app plays audio: until the first answer, assumed so.
  bool _otherApp;

  /// The first answer about other apps' audio.
  late final Future<void> _otherAudioKnown;

  /// The loop playing, or due once the sting ends.
  Music? _loop;

  /// The loop due didn't start (the engine couldn't): asking for it
  /// again, or waking, tries again.
  bool _loopFailed = false;
  bool _stingOn = false;

  /// When the sting ends and the loop follows; while the music is held,
  /// [_stingLeft] keeps the time left instead.
  int _stingTimer = 0;
  double? _stingEndsAt;
  double? _stingLeft;

  /// Each cue change counts up: a late answer for an older one is dropped.
  int _cue = 0;
  bool _muffled = false;

  /// A reward jingle holds the music down until then.
  bool _ducked = false;
  double _duckUntil = double.negativeInfinity;
  int _duckTimer = 0;

  /// The Sound effects setting as last seen.
  late bool _sfxSetting;

  bool _muted = false;

  @override
  bool get muted => _muted;

  @override
  set muted(bool value) {
    if (value == _muted) return;
    _muted = value;
    _syncHold();
    _syncMusic(fade: Duration.zero);
    if (value) _stopLoops();
  }

  bool _inBackground = false;

  @override
  bool get inBackground => _inBackground;

  @override
  set inBackground(bool value) {
    if (value == _inBackground) return;
    _inBackground = value;
    if (value) {
      _syncHold();
      _syncMusic(fade: Duration.zero);
    } else {
      // Another app may have started playing meanwhile: ask before going on.
      unawaited(
        _checkOtherAudio().then((_) {
          _syncHold();
          _syncMusic();
        }),
      );
    }
  }

  /// Whether the music is held where it is, as last set.
  bool _held = false;

  /// A video or the background holds the music, and the time left of a
  /// sting with it.
  void _syncHold() {
    final hold = _muted || _inBackground;
    if (hold == _held) return;
    _held = hold;
    _sounds.pauseMusic(hold);
    if (hold) {
      if (_stingEndsAt case final end?) {
        _stingTimer++;
        _stingEndsAt = null;
        _stingLeft = math.max(0, end - _clock());
      }
    } else if (_stingLeft case final left?) {
      _stingLeft = null;
      _armStingEnd(left);
    }
  }

  bool get _sfxOn => settings().sfx && !_muted;

  void _onSettings() {
    _syncMusic();
    _syncSfxSetting();
  }

  /// The music can be heard: Music on, no video, the app in front, no
  /// other app's audio.
  bool get _musicHeard =>
      settings().music && !_muted && !_inBackground && !_otherApp;

  /// Sets the music bus to what every reason asks of it together.
  void _syncMusic({Duration fade = kMusicToggleFade}) {
    final db =
        kMusicLevelDb +
        (_muffled ? kPauseMuffleDb : 0) +
        (_ducked ? kDuckDb : 0);
    final level = _musicHeard ? _decibels(db) : 0.0;
    if (level == _musicLevel) return;
    _musicLevel = level;
    _sounds.setBusVolume(AudioBus.music, level, fade: fade);
  }

  /// Asks whether another app plays audio (the platform answers in
  /// order, so the last answer is the newest).
  Future<void> _checkOtherAudio() async {
    final other = _otherAudio;
    if (other == null) return;
    _otherApp = await other.playing();
    _syncMusic();
  }

  /// Sound effects turned off stop the loops; turned on, the press is
  /// their preview (the toggle's own tap down was silent).
  void _syncSfxSetting() {
    final on = settings().sfx;
    if (on == _sfxSetting) return;
    _sfxSetting = on;
    if (on) {
      play(Sfx.uiPress);
    } else {
      _stopLoops();
    }
  }

  void _stopLoops() {
    for (final l in SfxLoop.values) {
      loop(l, on: false);
    }
  }

  static final _stopwatch = Stopwatch()..start();
  static double _monotonicSeconds() =>
      _stopwatch.elapsedMicroseconds / Duration.microsecondsPerSecond;

  static List<String> get allFiles => [
    for (final files in _files) ...files,
    for (final l in SfxLoop.values) l.file,
    coinSoundFile,
  ];

  @override
  Future<void> preload() async {
    await _otherAudioKnown;
    await _sounds.load(allFiles);
  }

  @override
  Future<void> wake() async {
    unawaited(_checkOtherAudio());
    await _sounds.wake();
    if (_loopFailed && !_stingOn) {
      if (_loop case final loop?) await _playLoop(loop, kMenuFadeIn);
    }
  }

  @override
  void play(Sfx sound, {double pitch = 1, double volume = 1, double pan = 0}) {
    if (!_sfxOn) return;
    if (sound.jingle == null) {
      _playNow(sound, pitch, volume, pan);
      return;
    }
    _jingles.add((sound: sound, pitch: pitch, volume: volume, pan: pan));
    if (_jingleDue) return;
    _jingleDue = true;
    // Even at once it waits for the rest of this frame's jingles, so the
    // most important one goes first.
    final wait = math.max(0.0, _jingleAt + kJingleGap - _clock());
    _schedule(wait, _nextJingle);
  }

  void _nextJingle() {
    _jingleDue = false;
    if (_jingles.isEmpty) return;
    var first = 0;
    for (var i = 1; i < _jingles.length; i++) {
      if (_jingles[i].sound.jingle! < _jingles[first].sound.jingle!) first = i;
    }
    final j = _jingles.removeAt(first);
    _jingleAt = _clock();
    _playNow(j.sound, j.pitch, j.volume, j.pan);
    if (_jingles.isEmpty) return;
    _jingleDue = true;
    _schedule(kJingleGap, _nextJingle);
  }

  void _playNow(Sfx sound, double pitch, double volume, double pan) {
    if (!_sfxOn) return;
    final files = _files[sound.index];
    var variant = 0;
    final picker = _variants[sound.index];
    if (picker != null) {
      variant = picker.next();
      pitch *= 1 + (_random.nextDouble() * 2 - 1) * kSfxPitchJitter;
      volume *= _decibels((_random.nextDouble() * 2 - 1) * kSfxVolumeJitterDb);
    }
    final file = files[variant];
    final now = _clock();
    final slot = sound.index * kSfxVariants + variant;
    if (now - _startedAt[slot] < sound.gap) return;
    final length = _sounds.lengthOf(file) / pitch;
    if (!_voices.admit(sound.priority, now, length)) return;
    _startedAt[slot] = now;
    _sounds.play(file, bus: sound.bus, pitch: pitch, volume: volume, pan: pan);
    if (sound.ducks) _duck(now + length);
  }

  /// The music dips until [until], then comes back up. Only the timer of
  /// the jingle that ends last lets it up, whenever it fires.
  void _duck(double until) {
    if (until <= _duckUntil) return;
    _duckUntil = until;
    if (!_ducked) {
      _ducked = true;
      _syncMusic(fade: kDuckAttack);
    }
    final timer = ++_duckTimer;
    _schedule(until - _clock(), () {
      if (timer != _duckTimer) return;
      _ducked = false;
      _syncMusic(fade: kDuckRelease);
    });
  }

  static double _decibels(double db) => math.pow(10, db / 20).toDouble();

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

  /// Pitch changes smaller than this aren't sent to the engine.
  static const _loopPitchStep = 0.005;

  @override
  void loop(SfxLoop loop, {required bool on, double pitch = 1}) {
    final i = loop.index;
    final want = on && _sfxOn;
    if (want != _loopOn[i]) {
      _loopOn[i] = want;
      _loopPitch[i] = pitch;
      if (want) {
        _sounds.startSfxLoop(loop.file, pitch: pitch);
      } else {
        _sounds.stopSfxLoop(loop.file);
      }
    } else if (want && (pitch - _loopPitch[i]).abs() >= _loopPitchStep) {
      _loopPitch[i] = pitch;
      _sounds.setSfxLoopPitch(loop.file, pitch);
    }
  }

  @override
  void countTick(double progress) {
    if (!_sfxOn || !_countTicks.tryPass(_clock())) return;
    play(Sfx.countTick, pitch: 1 + kCountTickRise * progress.clamp(0.0, 1.0));
  }

  @override
  void playMusic(Music music, {Duration fade = Duration.zero}) {
    if (!music.loops) {
      unawaited(_playSting(music));
    } else if (music != _loop || _loopFailed) {
      _loop = music;
      if (!_stingOn) unawaited(_playLoop(music, fade));
    }
  }

  Future<void> _playLoop(Music music, Duration fade) async {
    final cue = _newCue();
    _loopFailed = false;
    await _otherAudioKnown;
    if (cue != _cue) return;
    final length = await _sounds.playMusic(music.file, loop: true, fade: fade);
    if (cue == _cue) _loopFailed = length == 0;
  }

  /// The sting, then the loop due ([Music.menu] unless something else was
  /// asked for meanwhile).
  Future<void> _playSting(Music sting) async {
    final cue = _newCue();
    _stingOn = true;
    _loop = Music.menu;
    await _otherAudioKnown;
    if (cue != _cue) return;
    final length = await _sounds.playMusic(sting.file, loop: false);
    if (cue != _cue) return;
    if (_held) {
      _stingLeft = length;
    } else {
      _armStingEnd(length);
    }
  }

  void _armStingEnd(double seconds) {
    final timer = ++_stingTimer;
    _stingEndsAt = _clock() + seconds;
    _schedule(seconds, () {
      if (timer != _stingTimer) return;
      _stingEndsAt = null;
      _stingOn = false;
      if (_loop case final loop?) unawaited(_playLoop(loop, kMenuFadeIn));
    });
  }

  /// A cue change: every cue starts open, and other apps are asked again.
  int _newCue() {
    if (_muffled) muffleMusic(false);
    _endStingTimer();
    unawaited(_checkOtherAudio());
    return ++_cue;
  }

  void _endStingTimer() {
    _stingTimer++;
    _stingEndsAt = null;
    _stingLeft = null;
  }

  @override
  void stopMusic({Duration fade = Duration.zero}) {
    _cue++;
    _endStingTimer();
    _loop = null;
    _loopFailed = false;
    _stingOn = false;
    _sounds.stopMusic(fade: fade);
  }

  @override
  void muffleMusic(bool on) {
    if (on == _muffled) return;
    _muffled = on;
    _sounds.setMusicCutoff(
      on ? kPauseMuffleHz : kMusicOpenHz,
      fade: kPauseMuffleTime,
    );
    _syncMusic(fade: kPauseMuffleTime);
  }

  @override
  void fanfare() {
    if (_musicHeard) {
      playMusic(Music.rooftop);
    } else {
      play(Sfx.newBest);
    }
  }
}

/// flutter_soloud, with one bus per [AudioBus] into a master limiter, in an
/// ambient audio session: the iOS silent switch mutes the game and other
/// apps' music keeps playing. On Android no audio focus is ever requested.
/// Every failure is logged and swallowed: no sound is better than a broken
/// game. A start that failed (a call, the app sent to the background) is
/// tried again on the next load, wake or play.
class SoLoudSounds implements SoundPlayer {
  static const _dir = 'assets/audio';
  static const _musicDir = 'assets/music';

  /// Music never stops on a click: it fades out over at least this.
  static const _musicCutFade = Duration(milliseconds: 30);

  /// The music bus's low-pass: Butterworth, no resonant peak.
  static const _musicFilterQ = 0.707;

  /// The master limiter keeps peaks under this, with no drive.
  static const _ceilingDb = -1.0;

  /// How often a play may retry a start that failed.
  static const _playRetryGap = 1.0;

  /// Voices the engine mixes at once: the buses, the music, the loops and
  /// [kSfxVoices] effects, with room to spare.
  static const _maxVoices = 24;

  /// Sound effect loops fade in and out over this, so they never click.
  static const _sfxLoopFade = Duration(milliseconds: 60);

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
  final _lengths = <String, double>{};
  final _sfxLoops = <String, SoundHandle>{};
  final _music = <String, AudioSource>{};
  final _buses = <AudioBus, Bus>{};
  bool _limiterOn = false;
  bool _musicFilterOn = false;

  /// Whether the buses were unpaused; sounds routed through a paused bus
  /// are silent.
  bool _busesRunning = false;

  /// What each bus should be at; applied when the buses are created.
  final _volumes = {for (final b in AudioBus.values) b: 1.0};
  List<String> _files = const [];
  Future<void>? _loading;
  ({String file, bool loop, SoundHandle handle})? _playing;
  int _musicRequest = 0;
  bool _musicPaused = false;
  double _musicCutoff = kMusicOpenHz;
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
      if (!_soloud.isInitialized) {
        await _soloud.init();
        _soloud.setMaxActiveVoiceCount(_maxVoices);
      }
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
      if (!_musicFilterOn) {
        final filter = _buses[AudioBus.music]!.filters.biquadFilter..activate();
        filter.type().value = 0; // low-pass
        filter.resonance().value = _musicFilterQ;
        filter.frequency().value = _musicCutoff;
        _musicFilterOn = true;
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
        final source = _sources[f] ??= await _soloud.loadAsset('$_dir/$f.wav');
        _lengths[f] =
            _soloud.getLength(source).inMicroseconds /
            Duration.microsecondsPerSecond;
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

  @override
  double lengthOf(String file) => _lengths[file] ?? 0;

  @override
  void startSfxLoop(String file, {double pitch = 1}) {
    stopSfxLoop(file);
    final source = _sources[file];
    final busId = _buses[AudioBus.sfx]?.busId;
    if (source == null || busId == null || !_busesRunning) {
      _retryFromPlay();
      return;
    }
    SoundHandle? handle;
    try {
      handle = _soloud.play(
        source,
        busId: busId,
        looping: true,
        volume: 0,
        paused: true,
      );
      _soloud
        ..setProtectVoice(handle, true)
        ..setRelativePlaySpeed(handle, pitch)
        ..setPause(handle, false)
        ..fadeVolume(handle, 1, _sfxLoopFade);
      _sfxLoops[file] = handle;
    } catch (e) {
      _log('looping $file', e);
      if (handle != null) unawaited(_soloud.stop(handle).catchError((_) {}));
    }
  }

  @override
  void setSfxLoopPitch(String file, double pitch) {
    final handle = _sfxLoops[file];
    if (handle == null) return;
    try {
      _soloud.setRelativePlaySpeed(handle, pitch);
    } catch (e) {
      _log('pitching $file', e);
    }
  }

  @override
  void stopSfxLoop(String file) {
    final handle = _sfxLoops.remove(file);
    if (handle == null) return;
    try {
      _soloud
        ..fadeVolume(handle, 0, _sfxLoopFade)
        ..scheduleStop(handle, _sfxLoopFade);
    } catch (e) {
      _log('stopping $file', e);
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

  /// Music streams from disk: an Ogg Vorbis stream loops without a gap
  /// (SoLoud seeks back to its start within the same mix block).
  @override
  Future<double> playMusic(
    String file, {
    required bool loop,
    Duration fade = Duration.zero,
  }) async {
    final request = ++_musicRequest;
    _endMusic(fade);
    if (!await _startup.run()) return 0;
    try {
      // Loading a file twice gives the same sound, and disposing it would
      // stop every voice of it: music sources are kept, never disposed.
      final source = _music[file] ??= await _soloud.loadAsset(
        '$_musicDir/$file.ogg',
        mode: LoadMode.disk,
      );
      final busId = _buses[AudioBus.music]?.busId;
      // A newer request (or a stop) came while this one loaded.
      if (request != _musicRequest || busId == null) return 0;
      final handle = _soloud.play(
        source,
        busId: busId,
        looping: loop,
        volume: fade == Duration.zero ? 1 : 0,
        paused: _musicPaused,
      );
      if (fade != Duration.zero) _soloud.fadeVolume(handle, 1, fade);
      _playing = (file: file, loop: loop, handle: handle);
      return _soloud.getLength(source).inMicroseconds /
          Duration.microsecondsPerSecond;
    } catch (e) {
      _log('playing $file', e);
      return 0;
    }
  }

  @override
  void stopMusic({Duration fade = Duration.zero}) {
    _musicRequest++;
    _endMusic(fade);
  }

  /// Stops this voice only: its source may be playing again.
  void _endMusic(Duration fade) {
    final playing = _playing;
    _playing = null;
    // A sting that ended has nothing to stop.
    if (playing == null || !_soloud.getIsValidVoiceHandle(playing.handle)) {
      return;
    }
    final time = fade < _musicCutFade ? _musicCutFade : fade;
    try {
      _soloud
        ..fadeVolume(playing.handle, 0, time)
        ..scheduleStop(playing.handle, time);
      // A paused voice would hold its fade: it ends now instead.
      if (_musicPaused) {
        unawaited(_soloud.stop(playing.handle).catchError((_) {}));
      }
    } catch (e) {
      _log('stopping the music', e);
    }
  }

  @override
  void pauseMusic(bool paused) {
    _musicPaused = paused;
    final handle = _playing?.handle;
    if (handle == null || !_soloud.getIsValidVoiceHandle(handle)) return;
    try {
      _soloud.setPause(handle, paused);
    } catch (e) {
      _log('pausing the music', e);
    }
  }

  @override
  void setMusicCutoff(double hz, {Duration fade = Duration.zero}) {
    _musicCutoff = hz;
    if (!_musicFilterOn) return;
    try {
      final frequency = _buses[AudioBus.music]!.filters.biquadFilter
          .frequency();
      if (fade == Duration.zero) {
        frequency.value = hz;
      } else {
        frequency.fadeFilterParameter(to: hz, time: fade);
      }
    } catch (e) {
      _log('filtering the music', e);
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
    final music = _playing;
    _playing = null;
    _sources.clear();
    _lengths.clear();
    _sfxLoops.clear();
    _music.clear();
    _buses.clear();
    _limiterOn = false;
    _musicFilterOn = false;
    _startup.reset();
    await load(_files);
    // A sting that was cut short isn't played again.
    if (music != null && music.loop) {
      await playMusic(music.file, loop: true);
    }
  }
}
