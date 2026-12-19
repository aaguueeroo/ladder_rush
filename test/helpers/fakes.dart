import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ladder_rush/services/ad_service.dart';
import 'package:ladder_rush/services/purchase_service.dart';

import 'package:ladder_rush/game/progress.dart';
import 'package:ladder_rush/services/feedback.dart';
import 'package:ladder_rush/services/progress_repository.dart';
import 'package:ladder_rush/services/score_repository.dart';

/// In-memory [ScoreRepository] for game and flow tests.
class FakeScoreRepository implements ScoreRepository {
  FakeScoreRepository({this.best = 0});

  int best;
  final entries = <ScoreEntry>[];

  @override
  Future<int> bestScore() async => best;

  @override
  Future<List<ScoreEntry>> topScores({int limit = 10}) async =>
      (entries.toList()..sort((a, b) => b.meters.compareTo(a.meters)))
          .take(limit)
          .toList();

  @override
  Future<int?> submit(ScoreEntry entry) async {
    if (entry.meters > best) best = entry.meters;
    entries.add(entry);
    final ranked = await topScores(limit: entries.length);
    return ranked.indexOf(entry) + 1;
  }

  @override
  Future<void> rename(ScoreEntry entry, String name) async {
    final i = entries.indexWhere(entry.isSameRun);
    if (i >= 0) entries[i] = entry.withName(name);
  }
}

/// In-memory [ProgressRepository]: [saved] is what the store last wrote.
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository([this.saved, this.gate]);

  Progress? saved;

  /// When set, the load waits for it: storage that is slow to open.
  final Completer<void>? gate;

  @override
  Future<Progress> load() async {
    await gate?.future;
    return saved ?? const Progress();
  }

  @override
  Future<void> save(Progress progress) async => saved = progress;
}

/// Records every sound and haptic instead of playing it.
class FakeFeedback implements GameFeedback {
  final sounds = <Sfx>[];
  final haptics = <HapticLevel>[];
  int coins = 0;

  @override
  void play(Sfx sound) => sounds.add(sound);

  @override
  void haptic(HapticLevel level) => haptics.add(level);

  @override
  void coin() => coins++;

  @override
  Future<void> preload() async {}

  @override
  bool muted = false;
}

/// Records the files a [FeedbackService] plays.
class FakeSoundPlayer implements SoundPlayer {
  final played = <String>[];

  @override
  Future<void> load(List<String> files) async {}

  @override
  void play(String file) => played.add(file);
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

  @override
  ValueListenable<bool> get ready => _ready;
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
