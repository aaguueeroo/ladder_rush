import 'dart:io' show Platform;

/// AdMob IDs. Until the real ones exist these are Google's official test
/// IDs, which always serve test videos and are safe in every build.
///
/// To go live, replace the two ad unit IDs here and the app IDs in
/// `ios/Runner/Info.plist` (GADApplicationIdentifier) and
/// `android/app/src/main/AndroidManifest.xml`
/// (com.google.android.gms.ads.APPLICATION_ID). Steps: docs/MONETIZATION_SETUP.md.
abstract final class AdsConfig {
  /// The rewarded-videos switch. Off until the real AdMob IDs are in
  /// (docs/MONETIZATION_SETUP.md); while off, the Google Mobile Ads SDK is
  /// never started, the consent form never shows and no video is offered
  /// anywhere (supporters still get their free rewards). To turn videos on
  /// for good, set `defaultValue: true`.
  ///
  /// Testing only: `--dart-define=ADS=true` turns them on with the test IDs.
  static const enabled = bool.fromEnvironment('ADS', defaultValue: false);

  /// AdMob > Apps > Parkour Rush (Android) > Ad units > the rewarded unit.
  static const androidRewardedUnitId = 'ca-app-pub-3940256099942544/5224354917';

  /// AdMob > Apps > Parkour Rush (iOS) > Ad units > the rewarded unit.
  static const iosRewardedUnitId = 'ca-app-pub-3940256099942544/1712485313';

  static String get rewardedUnitId =>
      Platform.isIOS ? iosRewardedUnitId : androidRewardedUnitId;

  /// Testing only: `--dart-define=CONSENT_EEA=true` makes Google's consent
  /// SDK treat the device as being in the EEA, so the consent form and
  /// "Privacy choices" show. It also resets the stored consent each launch.
  static const debugConsentEea = bool.fromEnvironment('CONSENT_EEA');
}
