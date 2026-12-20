import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:parkour_rush/services/ad_service.dart';
import 'package:parkour_rush/services/purchase_service.dart';

import 'package:parkour_rush/game/config.dart';
import 'package:parkour_rush/game/progress.dart';
import 'package:parkour_rush/services/feedback.dart';
import 'package:parkour_rush/services/progress_repository.dart';
import 'package:parkour_rush/services/score_repository.dart';

/// The app's in-memory [ScoreRepository], under the tests' name.
class FakeScoreRepository extends MemoryScoreRepository {
  FakeScoreRepository({super.best});
}

/// In-memory [ProgressRepository]: [saved] is what the store last wrote.
class FakeProgressRepository extends MemoryProgressRepository {
  FakeProgressRepository([super.saved, this.gate]);

  /// When set, the load waits for it: storage that is slow to open.
  final Completer<void>? gate;

  @override
  Future<Progress> load() async {
    await gate?.future;
    return super.load();
  }
}

/// Records every sound and haptic instead of playing it.
class FakeFeedback implements GameFeedback {
  final sounds = <Sfx>[];
  final haptics = <HapticLevel>[];
  int coins = 0;
  int wakes = 0;
  int countTicks = 0;

  /// Each loop as last asked for: on or off.
  final loops = <SfxLoop, bool>{};

  /// Each loop's pitch, volume and pan as last asked for while on.
  final loopSettings = <SfxLoop, ({double pitch, double volume, double pan})>{};

  /// Every sound played, with its pan, in order (as [sounds]).
  final pans = <double>[];

  /// Every music cue asked for, in order; null for a stop.
  final music = <Music?>[];
  bool muffled = false;
  int fanfares = 0;

  /// Every climb mix asked for, in order.
  final climbMixes = <ClimbMix>[];

  /// The rocket layer as last asked for.
  bool rocket = false;
  int falls = 0;
  int secondWinds = 0;
  int continues = 0;

  @override
  void play(
    Sfx sound, {
    double pitch = 1,
    double volume = 1,
    double pan = 0,
    bool spaced = true,
  }) {
    sounds.add(sound);
    pans.add(pan);
  }

  @override
  void haptic(HapticLevel level) => haptics.add(level);

  /// What [lengthOf] says each sound lasts; 0 for the others.
  final lengths = <Sfx, double>{};

  @override
  double lengthOf(Sfx sound) => lengths[sound] ?? 0;

  @override
  void coin() => coins++;

  @override
  void loop(
    SfxLoop loop, {
    required bool on,
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  }) {
    loops[loop] = on;
    if (on) loopSettings[loop] = (pitch: pitch, volume: volume, pan: pan);
  }

  @override
  void countTick(double progress) => countTicks++;

  @override
  void playMusic(Music music, {Duration fade = Duration.zero}) =>
      this.music.add(music);

  @override
  void stopMusic({Duration fade = Duration.zero}) => music.add(null);

  @override
  void muffleMusic(bool on) => muffled = on;

  @override
  void fanfare() => fanfares++;

  @override
  void climbMusic(ClimbMix mix) => climbMixes.add(mix);

  @override
  void rocketMusic(bool on) => rocket = on;

  @override
  void fallMusic() => falls++;

  @override
  void secondWindMusic() => secondWinds++;

  @override
  void continueMusic() => continues++;

  @override
  Future<void> preload() async {}

  @override
  Future<void> wake() async => wakes++;

  @override
  bool muted = false;

  @override
  bool inBackground = false;
}

/// One sound a [FakeSoundPlayer] played.
/// [at] is the time [FakeSoundPlayer.clock] gave when it started.
typedef PlayedSound = ({String file, AudioBus bus, double pitch, double at});

/// Records what a [FeedbackService] sends to the engine.
class FakeSoundPlayer implements SoundPlayer {
  FakeSoundPlayer({this.clock});

  /// Stamps each [played] sound; 0 without one.
  final double Function()? clock;

  final played = <PlayedSound>[];
  final busVolumes = <AudioBus, double>{};

  /// Every file lasts this long.
  double length = 0.1;

  /// The sound effect loops playing, with their pitch.
  final sfxLoops = <String, double>{};

  /// Calls to [load]: the engine starting.
  int loads = 0;

  @override
  Future<void> load(List<String> files) async => loads++;

  @override
  void play(
    String file, {
    AudioBus bus = AudioBus.sfx,
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  }) =>
      played.add((file: file, bus: bus, pitch: pitch, at: clock?.call() ?? 0));

  @override
  double lengthOf(String file) => length;

  @override
  void startSfxLoop(
    String file, {
    double pitch = 1,
    double volume = 1,
    double pan = 0,
  }) => sfxLoops[file] = pitch;

  @override
  void setSfxLoop(
    String file, {
    required double pitch,
    required double volume,
    required double pan,
  }) => sfxLoops[file] = pitch;

  @override
  void stopSfxLoop(String file) => sfxLoops.remove(file);

  /// Each music file started, with whether it loops and its fade; a stop
  /// adds null.
  final music = <({String file, bool loop, Duration fade})?>[];

  /// What [playMusic] says a music file lasts.
  double musicLength = 2.5;
  bool musicPaused = false;
  double musicCutoff = kMusicOpenHz;

  @override
  Future<double> playMusic(
    String file, {
    required bool loop,
    Duration fade = Duration.zero,
  }) async {
    music.add((file: file, loop: loop, fade: fade));
    return musicLength;
  }

  @override
  void stopMusic({Duration fade = Duration.zero}) => music.add(null);

  @override
  void pauseMusic(bool paused) => musicPaused = paused;

  @override
  void setMusicCutoff(double hz, {Duration fade = Duration.zero}) {
    musicCutoff = hz;
    musicCutoffs.add((hz: hz, fade: fade));
  }

  /// Every cutoff the music bus was sent.
  final musicCutoffs = <({double hz, Duration fade})>[];

  /// The stems' volumes while they play (by [Stem.index]); null otherwise.
  List<double>? stems;
  int stemStarts = 0;

  /// [playStems] fails while set: the engine couldn't.
  bool stemsFail = false;

  /// Where [stemsPosition] says the stems are while they play.
  double stemsAt = 0;
  bool stemsHeld = false;
  double drumsCutoff = kMusicOpenHz;
  final stemFades = <({Stem stem, double volume, Duration fade})>[];
  final drumsCutoffs = <({double hz, Duration fade})>[];

  /// Every speed the music bus was sent, and the last.
  final speeds = <({double speed, Duration fade})>[];
  double get speed => speeds.isEmpty ? 1 : speeds.last.speed;

  @override
  Future<bool> playStems(
    List<double> volumes, {
    required double drumsHz,
  }) async {
    stemStarts++;
    if (stemsFail) return false;
    stems = List.of(volumes);
    drumsCutoff = drumsHz;
    stemsHeld = false;
    return true;
  }

  @override
  void stopStems({Duration fade = Duration.zero}) => stems = null;

  @override
  double? stemsPosition() => stems == null ? null : stemsAt;

  @override
  void fadeStem(Stem stem, double volume, Duration fade) {
    stems?[stem.index] = volume;
    stemFades.add((stem: stem, volume: volume, fade: fade));
  }

  @override
  void setDrumsCutoff(double hz, {Duration fade = Duration.zero}) {
    drumsCutoff = hz;
    drumsCutoffs.add((hz: hz, fade: fade));
  }

  @override
  void holdStems(bool held) => stemsHeld = held;

  @override
  void setMusicSpeed(double speed, {Duration fade = Duration.zero}) =>
      speeds.add((speed: speed, fade: fade));

  @override
  void setBusVolume(
    AudioBus bus,
    double volume, {
    Duration fade = Duration.zero,
  }) {
    busVolumes[bus] = volume;
    busFades[bus] = fade;
  }

  /// The fade each bus's volume was last set with.
  final busFades = <AudioBus, Duration>{};

  @override
  Future<void> wake() async {}
}

/// Rewarded videos on demand: [ready] says whether one is loaded, [result]
/// is how every video ends, and [hold], when set, keeps the video "on
/// screen" until it completes.
class FakeRewardedAds implements RewardedAds {
  FakeRewardedAds({bool ready = true, this.result = VideoResult.earned})
    : _ready = ValueNotifier(ready);

  final ValueNotifier<bool> _ready;
  VideoResult result;
  Completer<VideoResult>? hold;
  int shown = 0;

  /// Called as each video starts, to check what the game did meanwhile.
  void Function()? onShow;
  final privacy = ValueNotifier(false);
  int privacyOpened = 0;
  final consent = Completer<void>();

  set isReady(bool v) => _ready.value = v;

  /// A video on its way: set it, then [isReady], to load one late.
  final isLoading = ValueNotifier(false);

  @override
  ValueListenable<bool> get ready => _ready;
  @override
  ValueListenable<bool> get loading => isLoading;
  @override
  ValueListenable<bool> get privacyOptionsRequired => privacy;
  @override
  Future<void> start() async {
    if (!consent.isCompleted) consent.complete();
  }

  @override
  Future<void> get consentSettled => Future.value();
  @override
  Future<VideoResult> show() async {
    shown++;
    onShow?.call();
    return hold?.future ?? result;
  }

  @override
  Future<bool> showPrivacyOptions() async {
    privacyOpened++;
    return true;
  }
}

/// A store selling the Supporter Pack: [nextBuy] is how a BUY ends, and
/// [hold], when set, keeps the store's sheet up until it completes.
class FakePurchases implements Purchases {
  FakePurchases({
    PackListing listing = const PackListing(
      status: PackStatus.available,
      price: r'$3.99',
    ),
    this.nextBuy = BuyResult.purchased,
    this.owned = false,
  }) : _listing = ValueNotifier(listing);

  final ValueNotifier<PackListing> _listing;
  BuyResult nextBuy;
  Completer<BuyResult>? hold;

  /// The store has the pack on this account, for a restore.
  bool owned;
  bool restoreFails = false;
  void Function(PackGrant)? _onGrant;
  int refreshes = 0;

  set listingValue(PackListing v) => _listing.value = v;

  @override
  ValueListenable<PackListing> get listing => _listing;

  @override
  Future<void> start({required void Function(PackGrant) onGrant}) async =>
      _onGrant = onGrant;

  @override
  Future<void> refresh() async => refreshes++;

  @override
  Future<BuyResult> buy() async {
    final r = await (hold?.future ?? Future.value(nextBuy));
    if (r == BuyResult.purchased) {
      owned = true;
      _onGrant?.call(PackGrant.bought);
    }
    if (r == BuyResult.pending) {
      _listing.value = _listing.value.copyWith(pending: true);
    }
    return r;
  }

  /// The pending purchase went through (the player paid later).
  void completePending() {
    owned = true;
    _listing.value = _listing.value.copyWith(pending: false);
    _onGrant?.call(PackGrant.completedLater);
  }

  @override
  Future<RestoreResult> restore() async {
    if (restoreFails) return RestoreResult.failed;
    if (!owned) return RestoreResult.nothing;
    _onGrant?.call(PackGrant.restored);
    return RestoreResult.restored;
  }
}

/// A clock and a timer queue for a [FeedbackService]: time moves only when
/// what is due runs.
class FakeTime {
  double now = 0;
  final _due = <({double at, void Function() run})>[];

  void schedule(double seconds, void Function() run) =>
      _due.add((at: now + seconds, run: run));

  /// Runs what is due until [until] (everything without it), in order,
  /// moving the clock to each.
  void runDue({double until = double.infinity}) {
    while (true) {
      _due.sort((a, b) => a.at.compareTo(b.at));
      if (_due.isEmpty || _due.first.at > until) break;
      final next = _due.removeAt(0);
      now = next.at;
      next.run();
    }
    if (until.isFinite) now = until;
  }
}

/// Another app's audio, as [isPlaying] says; [asked] counts the questions.
/// While [hold] is set, answers wait for it.
class FakeOtherAudio implements OtherAudio {
  FakeOtherAudio({this.isPlaying = false, this.hold});

  bool isPlaying;
  int asked = 0;
  Completer<void>? hold;

  @override
  Future<bool> playing() async {
    asked++;
    await hold?.future;
    return isPlaying;
  }
}
