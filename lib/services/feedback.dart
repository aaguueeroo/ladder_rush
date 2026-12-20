import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../game/config.dart';
import '../game/progress.dart';
import 'climb_music.dart';

export 'climb_music.dart';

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

  /// The Glider's wing opening on a hit that would end the climb: the
  /// leap's whoosh, never dropped for the voices.
  glide('leap', priority: SfxPriority.danger, varied: true),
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
  pigeonWarn('pigeon_warn', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// The pigeon hovering: repeated faster as it nears its launch.
  wingFlap(
    'wing_flap',
    priority: SfxPriority.danger,
    varied: true,
    dip: MusicDip.danger,
  ),

  /// The pigeon's duck sign pops: duck now.
  duckNow('duck_now', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// A bare wall's jump sign: jump now. The twin of [duckNow].
  jumpNow('jump_now', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// A neighbour leans out with a flower pot.
  windowCreak(
    'window_creak',
    priority: SfxPriority.danger,
    dip: MusicDip.danger,
  ),

  /// A window-washer cradle scrolls in.
  cradleCreak(
    'cradle_creak',
    priority: SfxPriority.danger,
    dip: MusicDip.danger,
  ),

  /// A gust's warning: the wind rising.
  gust('gust', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// The gust pushes the climber a column; [gustHold]: they lean into it.
  gustPush('gust_push', priority: SfxPriority.danger, dip: MusicDip.danger),
  gustHold('gust_hold', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// The neon sign lighting: it is deadly now.
  buzz('buzz', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// A power line: its notice, then its sparks, faster as it nears.
  crackle('crackle', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// Space junk lands.
  junkLand('junk_land', priority: SfxPriority.danger, dip: MusicDip.danger),
  crash('crash', priority: SfxPriority.danger),

  /// The slide whistle over the fall's slow motion.
  fallWhistle('fall_whistle', priority: SfxPriority.danger),
  countdown('countdown'),
  go('go'),
  secondWindTick('second_wind_tick'),
  newBest('new_best', jingle: 0, dip: MusicDip.reward),
  zone('zone', jingle: 3),
  milestone('milestone', jingle: 6),
  mission('mission', jingle: 5, dip: MusicDip.reward),

  /// A perfect fourth above [mission].
  trophy('trophy', jingle: 4, dip: MusicDip.reward),
  rankUp('rank_up', bus: AudioBus.ui, jingle: 1, dip: MusicDip.reward),

  /// The grip drops below 20%.
  tired('tired', priority: SfxPriority.danger, dip: MusicDip.danger),

  /// Daily reward claimed, rank-up coins, the Supporter Pack.
  reward('reward', bus: AudioBus.ui, jingle: 2, dip: MusicDip.reward),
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
    this.dip,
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

  /// The music dips under it: a fanfare-like reward, a hazard warning.
  final MusicDip? dip;

  /// Its files: one, or [kSfxVariants] for a [varied] sound.
  List<String> get files =>
      varied ? [for (var i = 0; i < kSfxVariants; i++) '${file}_$i'] : [file];
}

/// Why the music dips under a sound effect, and by how much: in over
/// [kDuckAttack] as it starts, back up over [kDuckRelease] once it ends.
enum MusicDip {
  reward(kDuckDb),
  danger(kDangerDipDb);

  const MusicDip(this.db);

  final double db;
}

/// Sound effects that loop while something lasts, on the sfx bus. One
/// that [dip]s holds the music down while it plays.
enum SfxLoop {
  rocket('rocket_loop'),
  magnet('magnet_loop'),

  /// A falling pot's whistle, pitched down as it nears the climber.
  potFall('pot_fall', dip: MusicDip.danger),

  /// Space junk's whistle over its ring, pitched down as it lands.
  junkWhistle('junk_whistle', dip: MusicDip.danger),

  /// A window-washer cradle's winch while it's on screen.
  cradleHum('cradle_hum'),

  /// A neon sign's hum while it's on screen, louder while lit.
  neonHum('neon_hum');

  const SfxLoop(this.file, {this.dip});

  final String file;
  final MusicDip? dip;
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

/// Light: coin (throttled), swipe, milestone. Medium: power-up, zone,
/// mission. Heavy: crash, shield break.
enum HapticLevel { light, medium, heavy }

/// Every sound and haptic of the game goes through here, and obeys the
/// player's settings.
abstract class GameFeedback {
  /// [pitch] is the playback speed (1 as recorded, 2 an octave up),
  /// [volume] from 0 to 1, [pan] from -1 (left) to 1 (right). Not
  /// [spaced]: it plays even within its [Sfx.gap] of the last one (a
  /// danger sound from another hazard).
  void play(
    Sfx sound, {
    double pitch = 1,
    double volume = 1,
    double pan = 0,
    bool spaced = true,
  });

  void haptic(HapticLevel level);

  /// How long [sound] plays at its recorded pitch, in seconds (its first
  /// variant); 0 when it isn't loaded.
  double lengthOf(Sfx sound);

  /// Keeps [loop] playing while [on] is true, at [pitch], [volume] and
  /// [pan]: call it every frame with the state; it only acts on a change.
  void loop(
    SfxLoop loop, {
    required bool on,
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  });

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

  /// The climb music at [mix]. Not playing yet: it starts in place of what
  /// plays, once that has faded out over [kClimbFadeOut]. Playing: stems
  /// join, the drums open and the speed glides from the next bar line, over
  /// a bar; the last stretch's riser comes on the next beat. Any other
  /// cue ends it.
  void climbMusic(ClimbMix mix);

  /// The rocket boost: its layer fades in over a beat, out over a bar.
  void rocketMusic(bool on);

  /// The fall: the climb music's tape stop, then it holds where it is.
  void fallMusic();

  /// The Second Wind dialog: its tension loop, at the climb's speed.
  void secondWindMusic();

  /// CONTINUE after a fall: the climb music goes on where it stopped, its
  /// low-pass opening over [kContinueOpenTime].
  void continueMusic();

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
  void startSfxLoop(
    String file, {
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  });

  /// A loop's pitch, volume (eased, never a click) and pan.
  void setSfxLoop(
    String file, {
    required double pitch,
    required double volume,
    required double pan,
  });

  void stopSfxLoop(String file);

  /// Plays [file] (in `assets/music/`) on the music bus, once or looping,
  /// replacing the cue that plays there (not the stems). Completes with its
  /// length in seconds once it starts; 0 when it can't play or a newer call
  /// replaced it.
  Future<double> playMusic(
    String file, {
    required bool loop,
    Duration fade = Duration.zero,
  });

  /// Stops the cue [playMusic] started.
  void stopMusic({Duration fade = Duration.zero});

  /// Starts every [Stem] on the music bus at once, looping and locked to
  /// the same sample, at [volumes] (by [Stem.index]), the drums low-passed
  /// at [drumsHz], replacing the stems that play. True once they play.
  Future<bool> playStems(List<double> volumes, {required double drumsHz});

  void stopStems({Duration fade = Duration.zero});

  /// Where the stems are in their loop, in seconds of music (speed 1);
  /// null when they don't play.
  double? stemsPosition();

  void fadeStem(Stem stem, double volume, Duration fade);

  /// The drums' low-pass cutoff, as heard (whatever the speed).
  void setDrumsCutoff(double hz, {Duration fade = Duration.zero});

  /// Holds the stems where they are (the fall), or lets them go on.
  void holdStems(bool held);

  /// The music bus's playback speed (tempo and key), gliding there over
  /// [fade].
  void setMusicSpeed(double speed, {Duration fade = Duration.zero});

  /// Holds the music where it is (a video), or lets it go on.
  void pauseMusic(bool paused);

  /// The music bus's low-pass cutoff as heard (whatever the speed),
  /// gliding there over [fade]; at [kMusicOpenHz] it is open.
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

  /// Per [SfxLoop], by index: playing, and at what pitch, volume and pan.
  final _loopOn = List.filled(SfxLoop.values.length, false);
  final _loopPitch = List.filled(SfxLoop.values.length, 1.0);
  final _loopVolume = List.filled(SfxLoop.values.length, 1.0);
  final _loopPan = List.filled(SfxLoop.values.length, 0.0);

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

  /// Per [MusicDip], by index: whether it holds the music down, until
  /// when, and its timer (only the latest one lets the music up).
  final _dipped = List.filled(MusicDip.values.length, false);
  final _dipUntil = List.filled(
    MusicDip.values.length,
    double.negativeInfinity,
  );
  final _dipTimer = List.filled(MusicDip.values.length, 0);

  /// The music bus's low-pass as last set.
  double _cutoff = kMusicOpenHz;

  /// The climb music's mix while a climb's music plays or is due; null
  /// otherwise.
  ClimbMix? _climb;

  /// The stems play (they started), and they failed to start (waking
  /// tries again).
  bool _stemsOn = false;
  bool _stemsFailed = false;

  /// Per [Stem], by index: its volume as last set.
  final _stemVolume = List.filled(Stem.values.length, 0.0);
  double _drumsHz = kDrumsMuffledHz;

  /// The music bus's speed as last set (the climb's, outside a tape stop).
  double _speed = 1;
  bool _rocket = false;
  _Riser _riser = _Riser.waiting;

  /// The riser stem heard while [_riser] is playing.
  Stem? _riserStem;

  /// Matched by the climb's timers: a new climb drops the old one's, and
  /// a hold drops the riser's.
  int _climbTimer = 0;
  int _riserTimer = 0;

  /// Matched by the mix's bar-line move: the latest ask wins, and a fall
  /// drops it.
  int _mixTimer = 0;
  _Fall _fall = _Fall.none;

  /// The Second Wind loop plays.
  bool _secondWind = false;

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
    // Off at once for the video, back gently after it.
    _syncMusic(fade: value ? Duration.zero : kVideoFadeBack);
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
    // The riser's timers count wall time: it starts over after the hold.
    if (hold) {
      _cancelRiser();
    } else {
      _queueRiser();
    }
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
    var db = kMusicLevelDb + (_muffled ? kPauseMuffleDb : 0);
    for (final d in MusicDip.values) {
      if (_dipped[d.index] || _loopDips(d)) db += d.db;
    }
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
    if (_stemsFailed) await _startStems(_cue);
  }

  @override
  void play(
    Sfx sound, {
    double pitch = 1,
    double volume = 1,
    double pan = 0,
    bool spaced = true,
  }) {
    if (!_sfxOn) return;
    if (sound.jingle == null) {
      _playNow(sound, pitch, volume, pan, spaced: spaced);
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

  void _playNow(
    Sfx sound,
    double pitch,
    double volume,
    double pan, {
    bool spaced = true,
  }) {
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
    if (spaced && now - _startedAt[slot] < sound.gap) return;
    final length = _sounds.lengthOf(file) / pitch;
    if (!_voices.admit(sound.priority, now, length)) return;
    _startedAt[slot] = now;
    _sounds.play(file, bus: sound.bus, pitch: pitch, volume: volume, pan: pan);
    if (sound.dip case final dip?) _dip(dip, now + length);
  }

  /// The music dips for [dip] until [until], then comes back up. Only the
  /// timer of the sound that ends last lets it up, whenever it fires.
  void _dip(MusicDip dip, double until) {
    final i = dip.index;
    if (until <= _dipUntil[i]) return;
    _dipUntil[i] = until;
    if (!_dipped[i]) {
      _dipped[i] = true;
      _syncMusic(fade: kDuckAttack);
    }
    final timer = ++_dipTimer[i];
    _schedule(until - _clock(), () {
      if (timer != _dipTimer[i]) return;
      _dipped[i] = false;
      _syncMusic(fade: kDuckRelease);
    });
  }

  static double _decibels(double db) => math.pow(10, db / 20).toDouble();

  @override
  double lengthOf(Sfx sound) => _sounds.lengthOf(_files[sound.index].first);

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

  /// Pitch, volume and pan changes smaller than these aren't sent to the
  /// engine.
  static const _loopPitchStep = 0.005;
  static const _loopVolumeStep = 0.02;
  static const _loopPanStep = 0.02;

  @override
  void loop(
    SfxLoop loop, {
    required bool on,
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  }) {
    final i = loop.index;
    final want = on && _sfxOn;
    if (want != _loopOn[i]) {
      _loopOn[i] = want;
      _loopPitch[i] = pitch;
      _loopVolume[i] = volume;
      _loopPan[i] = pan;
      if (want) {
        _sounds.startSfxLoop(loop.file, pitch: pitch, volume: volume, pan: pan);
      } else {
        _sounds.stopSfxLoop(loop.file);
      }
      if (loop.dip != null) {
        _syncMusic(fade: want ? kDuckAttack : kDuckRelease);
      }
    } else if (want &&
        ((pitch - _loopPitch[i]).abs() >= _loopPitchStep ||
            (volume - _loopVolume[i]).abs() >= _loopVolumeStep ||
            (pan - _loopPan[i]).abs() >= _loopPanStep)) {
      _loopPitch[i] = pitch;
      _loopVolume[i] = volume;
      _loopPan[i] = pan;
      _sounds.setSfxLoop(loop.file, pitch: pitch, volume: volume, pan: pan);
    }
  }

  /// A loop that dips the music by [dip] plays.
  bool _loopDips(MusicDip dip) {
    for (final l in SfxLoop.values) {
      if (l.dip == dip && _loopOn[l.index]) return true;
    }
    return false;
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

  /// A cue change: every cue starts open, the climb's music ends, and
  /// other apps are asked again.
  int _newCue() {
    if (_muffled) muffleMusic(false);
    _endStingTimer();
    _endClimb();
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
    _endClimb(fade: fade);
    _loop = null;
    _loopFailed = false;
    _stingOn = false;
    _sounds.stopMusic(fade: fade);
  }

  @override
  void muffleMusic(bool on) {
    if (on == _muffled) return;
    _muffled = on;
    _syncCutoff(kPauseMuffleTime);
    _syncMusic(fade: kPauseMuffleTime);
  }

  /// Sets the music bus's low-pass to what every reason asks of it: the
  /// pause, or the fall's tape stop (until the Second Wind loop plays).
  void _syncCutoff(Duration fade) {
    final closed = _muffled || _fall != _Fall.none && !_secondWind;
    final hz = _muffled
        ? kPauseMuffleHz
        : closed
        ? kTapeStopHz
        : kMusicOpenHz;
    if (hz == _cutoff) return;
    _cutoff = hz;
    _sounds.setMusicCutoff(hz, fade: fade);
  }

  @override
  void fanfare() {
    if (_musicHeard) {
      playMusic(Music.rooftop);
    } else {
      // The climb is over, heard or not.
      _endClimb();
      play(Sfx.newBest);
    }
  }

  // ------------------------------------------------------ climb music

  /// A bar and a beat of the climb music at its speed, in seconds.
  double get _bar => kClimbBarSeconds / _speed;
  double get _beat => _bar / 4;

  static Duration _seconds(double s) =>
      Duration(microseconds: (s * Duration.microsecondsPerSecond).round());

  static double _inSeconds(Duration d) =>
      d.inMicroseconds / Duration.microsecondsPerSecond;

  @override
  void climbMusic(ClimbMix mix) {
    if (_climb != null) {
      if (mix == _climb) return;
      _climb = mix;
      if (!_stemsOn) return; // Starting: the start takes this mix.
      _moveAtNextBar();
      _queueRiser();
      return;
    }
    final cue = _newCue();
    _climb = mix;
    _loop = null;
    _loopFailed = false;
    _stingOn = false;
    _sounds.stopMusic(fade: kClimbFadeOut);
    _schedule(_inSeconds(kClimbFadeOut), () {
      if (cue == _cue) unawaited(_startStems(cue));
    });
  }

  /// Starts the stems at the mix asked for, unless a fall came first (then
  /// CONTINUE starts them).
  Future<void> _startStems(int cue) async {
    final mix = _climb;
    if (mix == null || _fall != _Fall.none) return;
    _stemsFailed = false;
    await _otherAudioKnown;
    if (cue != _cue) return;
    for (final s in Stem.values) {
      _stemVolume[s.index] = _heard(s, mix) ? 1 : 0;
    }
    _drumsHz = mix.drumsHz;
    _setSpeed(mix.speed);
    final ok = await _sounds.playStems(List.of(_stemVolume), drumsHz: _drumsHz);
    if (cue != _cue) return;
    _stemsOn = ok;
    _stemsFailed = !ok;
    if (!ok) return;
    // A fall while they started: they wait for CONTINUE.
    if (_fall != _Fall.none) _sounds.holdStems(true);
    // Moved on while they started.
    if (_climb != mix) _applyMix();
    _queueRiser();
  }

  /// Whether [stem] plays at full volume now: the mix's, the rocket (its
  /// bells are the riser's too) and the riser.
  bool _heard(Stem stem, ClimbMix mix) => switch (stem) {
    Stem.rocket => _rocket || _riser == _Riser.playing,
    _ when stem.riserBeat != null => stem == _riserStem,
    _ => mix.hears(stem),
  };

  void _setSpeed(double speed, {Duration fade = Duration.zero}) {
    if (speed == _speed) return;
    _speed = speed;
    _sounds.setMusicSpeed(speed, fade: fade);
  }

  void _fadeStem(Stem stem, double volume, double seconds) {
    if (_stemVolume[stem.index] == volume) return;
    _stemVolume[stem.index] = volume;
    _sounds.fadeStem(stem, volume, _seconds(seconds));
  }

  /// Runs [then] on the stems' next line every [every] seconds of music
  /// (a bar, a phrase), after [late] seconds more; at once when there is
  /// no position. Dropped if the climb ends meanwhile.
  void _atNext(double every, void Function() then, {double late = 0}) {
    final position = _sounds.stemsPosition();
    if (position == null) return then();
    final climb = _climbTimer;
    final wait = toNextLine(position, every) / _speed + late;
    _schedule(wait, () {
      if (climb == _climbTimer) then();
    });
  }

  /// Moves the stems to the mix asked for, from the next bar line.
  void _moveAtNextBar() {
    final timer = ++_mixTimer;
    _atNext(kClimbBarSeconds, () {
      if (timer == _mixTimer) _applyMix();
    });
  }

  /// Moves the stems to the mix asked for now, over a bar: whatever mix
  /// was asked for while waiting for the bar line. Not while falling:
  /// CONTINUE moves them on.
  void _applyMix() {
    final mix = _climb;
    if (mix == null || !_stemsOn || _fall != _Fall.none) return;
    final bar = _bar;
    for (final s in Stem.values) {
      if (s == Stem.rocket || s.riserBeat != null) continue;
      _fadeStem(s, mix.hears(s) ? 1 : 0, bar);
    }
    if (mix.drumsHz != _drumsHz) {
      _drumsHz = mix.drumsHz;
      _sounds.setDrumsCutoff(_drumsHz, fade: _seconds(bar));
    }
    _setSpeed(mix.speed, fade: _seconds(bar));
  }

  /// In the last stretch, the riser plays once, from the next beat: the
  /// riser stem that sweeps up from that beat, and the rocket's bells
  /// swelling over the bar. Not while the stems are held (a fall, a video,
  /// the background).
  void _queueRiser() {
    if (_climb?.lastStretch != true ||
        _riser != _Riser.waiting ||
        !_stemsOn ||
        _fall != _Fall.none ||
        _held) {
      return;
    }
    _riser = _Riser.due;
    final position = _sounds.stemsPosition() ?? 0;
    final stem = Stem.riserOn(nextBeatInBar(position));
    final timer = ++_riserTimer;
    _atNext(kClimbBeatSeconds, () {
      if (timer != _riserTimer) return;
      _riser = _Riser.playing;
      _riserStem = stem;
      // Its first moments are near silent: a quick fade hides how late
      // the timer may be.
      _fadeStem(stem, 1, _beat / 8);
      _fadeStem(Stem.rocket, 1, _bar);
      // The sweep ends a bar later (the stem then starts again, quietly).
      final climb = _climbTimer;
      _schedule(_bar, () {
        if (climb != _climbTimer || timer != _riserTimer) return;
        _riser = _Riser.played;
        _riserStem = null;
        _fadeStem(stem, 0, _beat / 8);
        _fadeStem(Stem.rocket, _rocket ? 1 : 0, _beat);
      });
    });
  }

  /// A riser due or playing waits for its beat again.
  void _cancelRiser() {
    if (_riser != _Riser.due && _riser != _Riser.playing) return;
    _riserTimer++;
    _riser = _Riser.waiting;
    if (_riserStem case final stem?) _fadeStem(stem, 0, 0);
    _riserStem = null;
    _fadeStem(Stem.rocket, _rocket ? 1 : 0, 0);
  }

  @override
  void rocketMusic(bool on) {
    if (on == _rocket) return;
    _rocket = on;
    if (!_stemsOn || _riser == _Riser.playing) return;
    _fadeStem(
      Stem.rocket,
      on ? 1 : 0,
      on ? _beat * kRocketMusicInBeats : _bar * kRocketMusicOutBars,
    );
  }

  @override
  void fallMusic() {
    if (_climb == null || _fall != _Fall.none) return;
    _fall = _Fall.slowing;
    if (!_stemsOn) return;
    _mixTimer++;
    _cancelRiser();
    _sounds.setMusicSpeed(_speed * kTapeStopSpeed, fade: kTapeStopTime);
    _syncCutoff(kTapeStopTime);
    final climb = _climbTimer;
    _schedule(_inSeconds(kTapeStopTime), () {
      if (climb == _climbTimer) _endTapeStop();
    });
  }

  /// The tape has stopped: the stems hold where they are, and the bus is
  /// back at the climb's speed for what plays next.
  void _endTapeStop() {
    if (_fall != _Fall.slowing) return;
    _fall = _Fall.stopped;
    if (!_stemsOn) return;
    _sounds
      ..holdStems(true)
      ..setMusicSpeed(_speed);
  }

  @override
  void secondWindMusic() {
    if (_climb == null || _fall == _Fall.none || _secondWind) return;
    _endTapeStop();
    _secondWind = true;
    _syncCutoff(Duration.zero);
    final cue = _cue;
    unawaited(() async {
      await _otherAudioKnown;
      if (cue != _cue || !_secondWind) return;
      await _sounds.playMusic(secondWindMusicFile, loop: true);
    }());
  }

  @override
  void continueMusic() {
    if (_climb == null || _fall == _Fall.none) return;
    _endTapeStop();
    if (_secondWind) {
      _secondWind = false;
      _sounds.stopMusic();
    }
    _fall = _Fall.none;
    if (!_stemsOn) {
      _syncCutoff(Duration.zero);
      unawaited(_startStems(_cue));
      return;
    }
    // From closed, where the tape stopped, opening as the stems go on.
    _sounds.setMusicCutoff(kTapeStopHz);
    _cutoff = kTapeStopHz;
    _sounds.holdStems(false);
    _syncCutoff(kContinueOpenTime);
    // What the climb asked for while falling, from the next bar line.
    _moveAtNextBar();
    _queueRiser();
  }

  /// The climb's music ends: its stems stop and the bus goes back to its
  /// speed and filter for the next cue.
  void _endClimb({Duration fade = Duration.zero}) {
    if (_climb == null) return;
    _climb = null;
    _climbTimer++;
    if (_stemsOn) _sounds.stopStems(fade: fade);
    if (_secondWind) _sounds.stopMusic(fade: fade);
    _stemsOn = _stemsFailed = _secondWind = _rocket = false;
    _riser = _Riser.waiting;
    _riserStem = null;
    _fall = _Fall.none;
    _stemVolume.fillRange(0, _stemVolume.length, 0);
    // Always sent: a tape stop may have left the bus slower than [_speed].
    _speed = 1;
    _sounds.setMusicSpeed(1);
    _syncCutoff(Duration.zero);
  }
}

/// The last stretch's riser: not yet, waiting for its beat, playing,
/// played.
enum _Riser { waiting, due, playing, played }

/// The fall's tape stop: none, slowing down, stopped (held).
enum _Fall { none, slowing, stopped }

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

  /// Voices the engine mixes at once: the buses, the music, the climb's
  /// stems, the loops and [kSfxVoices] effects, with room to spare.
  static const _maxVoices = 32;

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

  /// Each loop's volume as last set, so only a change fades it.
  final _sfxLoopVolumes = <String, double>{};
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

  /// The music's speed as heard now, and its glide (stepped, see
  /// [setMusicSpeed]).
  double _musicSpeed = 1;
  Timer? _speedGlide;

  /// The stems: their sources (kept, as the music's), their voices by
  /// [Stem.index] in one voice group, as set.
  final _stemSources = <Stem, AudioSource>{};
  List<SoundHandle>? _stems;
  SoundHandle? _stemGroup;
  final _stemVolumes = List.filled(Stem.values.length, 0.0);
  double _drumsCutoff = kMusicOpenHz;
  bool _drumsFilterOn = false;
  int _stemsRequest = 0;
  bool _stemsHeld = false;
  bool _stemsPaused = false;

  /// The stems' loop length, in seconds of music.
  double _stemsLength = 1;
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
  void startSfxLoop(
    String file, {
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  }) {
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
        pan: pan,
        paused: true,
      );
      _soloud
        ..setProtectVoice(handle, true)
        ..setRelativePlaySpeed(handle, pitch)
        ..setPause(handle, false)
        ..fadeVolume(handle, volume, _sfxLoopFade);
      _sfxLoops[file] = handle;
      _sfxLoopVolumes[file] = volume;
    } catch (e) {
      _log('looping $file', e);
      if (handle != null) unawaited(_soloud.stop(handle).catchError((_) {}));
    }
  }

  @override
  void setSfxLoop(
    String file, {
    required double pitch,
    required double volume,
    required double pan,
  }) {
    final handle = _sfxLoops[file];
    if (handle == null) return;
    try {
      _soloud
        ..setRelativePlaySpeed(handle, pitch)
        ..setPan(handle, pan);
      if (_sfxLoopVolumes[file] != volume) {
        // A fade replaces the one it started with; a set volume wouldn't.
        _soloud.fadeVolume(handle, volume, _sfxLoopFade);
        _sfxLoopVolumes[file] = volume;
      }
    } catch (e) {
      _log('setting $file', e);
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
        paused: true,
      );
      // At the music's speed (the Second Wind loop is at the climb's).
      _soloud
        ..setRelativePlaySpeed(handle, _musicSpeed)
        ..setPause(handle, _musicPaused);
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
    _syncStemsPause();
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
    _applyMusicCutoff(fade);
  }

  void _applyMusicCutoff(Duration fade) {
    if (!_musicFilterOn) return;
    try {
      final frequency = _buses[AudioBus.music]!.filters.biquadFilter
          .frequency();
      final value = _musicCutoff;
      if (fade == Duration.zero) {
        frequency.value = value;
      } else {
        frequency.fadeFilterParameter(to: value, time: fade);
      }
    } catch (e) {
      _log('filtering the music', e);
    }
  }

  /// The biquad's lowest cutoff.
  static const _minCutoff = 10.0;

  /// A voice's filter runs at its source's rate times its speed, so it is
  /// heard where it is set at any speed; but slowed down, a cutoff near the
  /// top would pass that rate's Nyquist (the filter blows up): the drums
  /// open to [kMusicOpenHz] times the speed at most.
  double get _drumsCutoffAtSpeed =>
      _drumsCutoff.clamp(_minCutoff, kMusicOpenHz * math.min(1, _musicSpeed));

  /// The music's speed (tempo and key) is each music voice's own: the
  /// stems' through their voice group, so every stem changes in the same
  /// mix step and they stay on one sample. A bus's speed doesn't pace its
  /// voices (it resamples them back), and SoLoud can't glide a voice
  /// group's speed (it would start the glide from 1), so a glide is set
  /// in small steps, every [_speedStep].
  @override
  void setMusicSpeed(double speed, {Duration fade = Duration.zero}) {
    _speedGlide?.cancel();
    _speedGlide = null;
    if (fade == Duration.zero) return _applySpeed(speed);
    final from = _musicSpeed;
    final start = _clock.elapsedMicroseconds;
    _speedGlide = Timer.periodic(_speedStep, (timer) {
      final k = ((_clock.elapsedMicroseconds - start) / fade.inMicroseconds)
          .clamp(0.0, 1.0);
      _applySpeed(from + (speed - from) * k);
      if (k == 1) {
        timer.cancel();
        if (_speedGlide == timer) _speedGlide = null;
      }
    });
  }

  static const _speedStep = Duration(milliseconds: 16);

  void _applySpeed(double speed) {
    final capped = _drumsCutoffAtSpeed;
    _musicSpeed = speed;
    try {
      if (_stemGroup case final group?) {
        _soloud.setRelativePlaySpeed(group, speed);
      }
      final cue = _playing?.handle;
      if (cue != null && _soloud.getIsValidVoiceHandle(cue)) {
        _soloud.setRelativePlaySpeed(cue, speed);
      }
    } catch (e) {
      _log('pacing the music', e);
    }
    // Only when the drums' cap moves: setting it cancels their own fade.
    if (_drumsCutoffAtSpeed != capped) _applyDrumsCutoff(Duration.zero);
  }

  // ------------------------------------------------------------ stems

  /// The stems start paused, in one voice group at the music's speed, and
  /// the group unpauses them in one step of the mixer: they stay on the
  /// same sample (see [setMusicSpeed]). A silent stem keeps playing
  /// (ticking) in step.
  @override
  Future<bool> playStems(
    List<double> volumes, {
    required double drumsHz,
  }) async {
    final request = ++_stemsRequest;
    _endStems(Duration.zero);
    if (!await _startup.run()) return false;
    try {
      for (final stem in Stem.values) {
        _stemSources[stem] ??= await _soloud.loadAsset(
          '$_musicDir/${stem.file}.ogg',
          mode: LoadMode.disk,
        );
      }
      final drums = _stemSources[Stem.drums]!;
      if (!_drumsFilterOn) {
        // A source's filter must be on before its voices start.
        drums.filters.biquadFilter.activate();
        _drumsFilterOn = true;
      }
      final busId = _buses[AudioBus.music]?.busId;
      if (request != _stemsRequest || busId == null) return false;
      final handles = <SoundHandle>[];
      for (final stem in Stem.values) {
        final handle = _soloud.play(
          _stemSources[stem]!,
          busId: busId,
          looping: true,
          volume: volumes[stem.index],
          paused: true,
        );
        handles.add(handle);
        _soloud
          ..setProtectVoice(handle, true)
          ..setInaudibleBehavior(handle, true, false);
      }
      final filter = drums.filters.biquadFilter;
      final drumsHandle = handles[Stem.drums.index];
      filter.type(soundHandle: drumsHandle).value = 0; // low-pass
      filter.resonance(soundHandle: drumsHandle).value = _musicFilterQ;
      final group = _soloud.createVoiceGroup();
      _soloud
        ..addVoicesToGroup(group, handles)
        ..setRelativePlaySpeed(group, _musicSpeed);
      _stems = handles;
      _stemGroup = group;
      _stemVolumes.setAll(0, volumes);
      _drumsCutoff = drumsHz;
      _applyDrumsCutoff(Duration.zero);
      _stemsLength =
          _soloud.getLength(drums).inMicroseconds /
          Duration.microsecondsPerSecond;
      _stemsHeld = false;
      _stemsPaused = true;
      _syncStemsPause();
      return true;
    } catch (e) {
      _log('playing the stems', e);
      _endStems(Duration.zero);
      return false;
    }
  }

  @override
  void stopStems({Duration fade = Duration.zero}) {
    _stemsRequest++;
    _endStems(fade);
  }

  void _endStems(Duration fade) {
    final stems = _stems;
    final group = _stemGroup;
    _stems = null;
    _stemGroup = null;
    if (stems == null || group == null) return;
    final time = fade < _musicCutFade ? _musicCutFade : fade;
    try {
      if (_stemsPaused) {
        // A paused voice would hold its fade: they end now instead.
        unawaited(_soloud.stop(group).catchError((_) {}));
      } else {
        _soloud
          ..fadeVolume(group, 0, time)
          ..scheduleStop(group, time);
      }
      _soloud.destroyVoiceGroup(group);
    } catch (e) {
      _log('stopping the stems', e);
    }
  }

  /// From the drums' own place, which their speed paces. SoLoud resets it
  /// when the loop's reader wraps, a mix block ahead of what is heard, and
  /// a resampled voice plays a little faster than its place says: it may
  /// be up to about 90 ms behind what is heard, never more, whatever the
  /// climb's length (tool-checked).
  @override
  double? stemsPosition() {
    final drums = _stems?[Stem.drums.index];
    if (drums == null) return null;
    try {
      return (_soloud.getPosition(drums).inMicroseconds /
              Duration.microsecondsPerSecond) %
          _stemsLength;
    } catch (e) {
      _log('placing the stems', e);
      return null;
    }
  }

  @override
  void fadeStem(Stem stem, double volume, Duration fade) {
    _stemVolumes[stem.index] = volume;
    final handle = _stems?[stem.index];
    if (handle == null) return;
    try {
      if (fade == Duration.zero) {
        _soloud.setVolume(handle, volume);
      } else {
        _soloud.fadeVolume(handle, volume, fade);
      }
    } catch (e) {
      _log('fading ${stem.file}', e);
    }
  }

  @override
  void setDrumsCutoff(double hz, {Duration fade = Duration.zero}) {
    _drumsCutoff = hz;
    _applyDrumsCutoff(fade);
  }

  void _applyDrumsCutoff(Duration fade) {
    final handle = _stems?[Stem.drums.index];
    final drums = _stemSources[Stem.drums];
    if (handle == null || drums == null) return;
    try {
      final frequency = drums.filters.biquadFilter.frequency(
        soundHandle: handle,
      );
      final value = _drumsCutoffAtSpeed;
      if (fade == Duration.zero) {
        frequency.value = value;
      } else {
        frequency.fadeFilterParameter(to: value, time: fade);
      }
    } catch (e) {
      _log('filtering the drums', e);
    }
  }

  @override
  void holdStems(bool held) {
    _stemsHeld = held;
    _syncStemsPause();
  }

  /// The stems pause while held (the fall) or while the music is (a
  /// video), all in one step; their place is kept across.
  void _syncStemsPause() {
    final group = _stemGroup;
    final paused = _stemsHeld || _musicPaused;
    if (group == null || paused == _stemsPaused) return;
    try {
      _soloud.setPause(group, paused);
      _stemsPaused = paused;
    } catch (e) {
      _log('pausing the stems', e);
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
    _speedGlide?.cancel();
    _speedGlide = null;
    final music = _playing;
    final stems = _stems != null;
    final held = _stemsHeld;
    _playing = null;
    _stems = null;
    _stemGroup = null;
    _stemSources.clear();
    _drumsFilterOn = false;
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
    // The climb goes on from its loop's start.
    if (stems &&
        await playStems(List.of(_stemVolumes), drumsHz: _drumsCutoff)) {
      holdStems(held);
    }
  }
}
