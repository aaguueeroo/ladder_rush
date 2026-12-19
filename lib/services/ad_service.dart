import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads_config.dart';
import 'progress_repository.dart';

/// How a rewarded video ended.
enum VideoResult {
  /// Watched to the end: give the reward.
  earned,

  /// The player closed it before the end: no reward, no message.
  closedEarly,

  /// No video, or it couldn't play: no reward, "No video right now".
  failed,
}

/// Optional rewarded videos, and the consent they need.
///
/// The game and the UI only know this interface; [GoogleRewardedAds] is the
/// one place that talks to google_mobile_ads.
abstract class RewardedAds {
  /// True while a video is loaded and can be shown at once.
  ValueListenable<bool> get ready;

  /// True while a video is on its way (from [start] until the first load
  /// answers, and during each load after it).
  ValueListenable<bool> get loading;

  /// Gathers consent (Google's form, where the law asks for it) and then
  /// loads a video in the background. Completes when consent is settled;
  /// call once, after the first frame.
  Future<void> start();

  /// Completes once [start] has settled consent: popups wait for it, so
  /// nothing opens over the consent form.
  Future<void> get consentSettled;

  /// Plays the loaded video full screen. A new one loads afterwards.
  Future<VideoResult> show();

  /// The player's region needs a "Privacy choices" entry in Settings.
  ValueListenable<bool> get privacyOptionsRequired;

  /// Opens Google's consent form again. False when it can't open.
  Future<bool> showPrivacyOptions();
}

/// No videos at all (videos switched off in [AdsConfig.enabled], tests,
/// screenshot mode).
class NoRewardedAds implements RewardedAds {
  @override
  final ValueListenable<bool> ready = ValueNotifier(false);
  @override
  final ValueListenable<bool> loading = ValueNotifier(false);
  @override
  final ValueListenable<bool> privacyOptionsRequired = ValueNotifier(false);
  @override
  Future<void> start() async {}
  @override
  Future<void> get consentSettled => Future.value();
  @override
  Future<VideoResult> show() async => VideoResult.failed;
  @override
  Future<bool> showPrivacyOptions() async => false;
}

/// AdMob rewarded videos with Google's consent SDK (UMP).
///
/// Nothing loads before consent is settled. Videos are requested as
/// non-personalized unless consent was obtained or isn't required (the
/// consent string then decides). No advertising ID is asked for on iOS.
/// Supporters (no videos for good) never start the SDK, the consent form
/// or a load; becoming one mid-session stops loading at once.
class GoogleRewardedAds implements RewardedAds {
  GoogleRewardedAds({required this._progress}) {
    _progress.addListener(_onProgress);
  }

  final ProgressStore _progress;
  final _ready = ValueNotifier(false);
  final _privacy = ValueNotifier(false);
  final _consent = Completer<void>();
  RewardedAd? _ad;
  bool _started = false;
  bool _initialized = false;
  final _loading = ValueNotifier(false);
  bool _personalized = false;
  int _failures = 0;
  Timer? _retry;

  @override
  ValueListenable<bool> get ready => _ready;

  @override
  ValueListenable<bool> get loading => _loading;

  @override
  ValueListenable<bool> get privacyOptionsRequired => _privacy;

  @override
  Future<void> get consentSettled => _consent.future;

  @override
  Future<void> start() async {
    if (_started) return _consent.future;
    _started = true;
    _loading.value = true;
    await _progress.ready;
    if (_adFree) {
      _loading.value = false;
      _consent.complete();
      return;
    }
    try {
      await _gatherConsent();
    } catch (e) {
      if (kDebugMode) debugPrint('Ad consent failed: $e');
    }
    if (!_consent.isCompleted) _consent.complete();
    if (!await _initializeIfAllowed()) _loading.value = false;
  }

  bool get _adFree => _progress.isLoaded && _progress.value.supporter;

  /// Starts the SDK and the first load once consent allows ads. True when
  /// a load is on its way.
  Future<bool> _initializeIfAllowed() async {
    if (_initialized) return true;
    try {
      if (_adFree || !await ConsentInformation.instance.canRequestAds()) {
        return false;
      }
      await MobileAds.instance.initialize();
      _initialized = true;
      _load(starting: true);
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Starting ads failed: $e');
      return false;
    }
  }

  /// The Supporter Pack arrived: drop the loaded video, load no more.
  void _onProgress() {
    if (!_adFree) return;
    _retry?.cancel();
    _ad?.dispose();
    _ad = null;
    _ready.value = false;
    _loading.value = false;
  }

  Future<void> _gatherConsent() async {
    final info = ConsentInformation.instance;
    if (AdsConfig.debugConsentEea) await info.reset();
    final done = Completer<void>();
    var formAsked = false;
    info.requestConsentInfoUpdate(
      ConsentRequestParameters(
        consentDebugSettings: AdsConfig.debugConsentEea
            ? ConsentDebugSettings(
                debugGeography: DebugGeography.debugGeographyEea,
              )
            : null,
      ),
      () {
        // The SDK can answer the update more than once: one form only.
        if (formAsked) return;
        formAsked = true;
        ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null && kDebugMode) {
            debugPrint('Consent form: ${error.message}');
          }
          if (!done.isCompleted) done.complete();
        });
      },
      (error) {
        if (kDebugMode) debugPrint('Consent info: ${error.message}');
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future;
    await _readConsent();
  }

  Future<void> _readConsent() async {
    final info = ConsentInformation.instance;
    _privacy.value =
        await info.getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    final status = await info.getConsentStatus();
    _personalized =
        status == ConsentStatus.obtained || status == ConsentStatus.notRequired;
  }

  void _load({bool starting = false}) {
    if (_adFree || (_loading.value && !starting) || _ad != null) return;
    _loading.value = true;
    _retry?.cancel();
    RewardedAd.load(
      adUnitId: AdsConfig.rewardedUnitId,
      request: AdRequest(nonPersonalizedAds: !_personalized),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (_adFree) {
            ad.dispose();
            _loading.value = false;
            return;
          }
          _failures = 0;
          _ad = ad;
          _ready.value = true;
          _loading.value = false;
        },
        onAdFailedToLoad: (error) {
          _loading.value = false;
          if (kDebugMode) debugPrint('Video failed to load: ${error.message}');
          // Offline or no fill: try again later, waiting longer each time.
          final wait = math.min(120, 5 << math.min(_failures, 5));
          _failures++;
          _retry = Timer(Duration(seconds: wait), _load);
        },
      ),
    );
  }

  @override
  Future<VideoResult> show() async {
    final ad = _ad;
    if (ad == null) return VideoResult.failed;
    _ad = null;
    _ready.value = false;
    final result = Completer<VideoResult>();
    var earned = false;
    void finish(RewardedAd ad, VideoResult r) {
      ad.dispose();
      if (!result.isCompleted) result.complete(r);
      _load();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) =>
          finish(ad, earned ? VideoResult.earned : VideoResult.closedEarly),
      onAdFailedToShowFullScreenContent: (ad, error) =>
          finish(ad, VideoResult.failed),
    );
    try {
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
    } catch (e) {
      finish(ad, VideoResult.failed);
    }
    return result.future;
  }

  @override
  Future<bool> showPrivacyOptions() async {
    final done = Completer<bool>();
    try {
      await ConsentForm.showPrivacyOptionsForm(
        (error) => done.complete(error == null),
      );
      final ok = await done.future;
      await _readConsent();
      // Consent just allowed ads: start them in this session.
      await _initializeIfAllowed();
      return ok;
    } catch (e) {
      if (kDebugMode) debugPrint('Privacy options failed: $e');
      return false;
    }
  }
}

extension WaitForVideo on RewardedAds {
  /// Completes once no video is on its way (one is ready, or none is
  /// coming), or after [max].
  Future<void> settledWithin(Duration max) {
    bool settled() => ready.value || !loading.value;
    if (settled()) return Future.value();
    final done = Completer<void>();
    late final Timer timer;
    late final VoidCallback check;
    void finish() {
      timer.cancel();
      ready.removeListener(check);
      loading.removeListener(check);
      if (!done.isCompleted) done.complete();
    }

    check = () {
      if (settled()) finish();
    };
    timer = Timer(max, finish);
    ready.addListener(check);
    loading.addListener(check);
    return done.future;
  }
}
