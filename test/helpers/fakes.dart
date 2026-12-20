import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:parkour_rush/services/ad_service.dart';
import 'package:parkour_rush/services/purchase_service.dart';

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

  @override
  void play(Sfx sound, {double pitch = 1, double volume = 1, double pan = 0}) =>
      sounds.add(sound);

  @override
  void haptic(HapticLevel level) => haptics.add(level);

  @override
  void coin() => coins++;

  @override
  void loop(SfxLoop loop, {required bool on, double pitch = 1}) =>
      loops[loop] = on;

  @override
  void countTick(double progress) => countTicks++;

  @override
  void playMusic(String file, {Duration fade = Duration.zero}) {}

  @override
  void stopMusic({Duration fade = Duration.zero}) {}

  @override
  Future<void> preload() async {}

  @override
  Future<void> wake() async => wakes++;

  @override
  bool muted = false;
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

  @override
  Future<void> load(List<String> files) async {}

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
  void startSfxLoop(String file, {double pitch = 1}) => sfxLoops[file] = pitch;

  @override
  void setSfxLoopPitch(String file, double pitch) => sfxLoops[file] = pitch;

  @override
  void stopSfxLoop(String file) => sfxLoops.remove(file);

  @override
  Future<void> playLoop(String file, {Duration fade = Duration.zero}) async {}

  @override
  void stopLoop({Duration fade = Duration.zero}) {}

  @override
  void setBusVolume(
    AudioBus bus,
    double volume, {
    Duration fade = Duration.zero,
  }) => busVolumes[bus] = volume;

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
