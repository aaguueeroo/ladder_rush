# Privacy answers for the stores

The answers for App Store Connect (App Privacy) and the Google Play Console (Data safety), from what the app does (see `privacy-policy.md`). Data stored only on the phone is not "collected" in either store's sense and is left out. Re-check these whenever an SDK is added or updated.

Privacy policy URL (both stores): https://github.com/aaguueeroo/parkour_rush/blob/main/docs/store/privacy-policy.md

## While ads are off (AdsConfig.enabled = false)

The current builds ship without rewarded videos. The Google Mobile Ads SDK is linked but never started: no consent form, no ad request, and its app measurement waits for a start that never comes (`GADDelayAppMeasurementInit` in Info.plist, `DELAY_APP_MEASUREMENT_INIT` in AndroidManifest.xml). So AdMob collects nothing, and the answers are:

- **App Store Connect › App Privacy:** "Do you or your third-party partners collect data from this app?" **No** (no developer-held data; Game Center and the App Store purchase are Apple's, not declared). The AdMob rows below don't apply.
- **Play Console › Data safety:** "Does your app collect or share any of the required user data types?" **No**. The AdMob rows below don't apply.
- **Play Console › App content › Ads:** "No, my app does not contain ads".
- **Play Console › App content › Advertising ID:** "No". The SDK would merge `com.google.android.gms.permission.AD_ID` into the Android manifest; `AndroidManifest.xml` removes it (`tools:node="remove"`) while videos are off, so the release has no AD_ID permission and Play accepts the "No". The SDK's Privacy Sandbox permissions (`ACCESS_ADSERVICES_*`) stay merged; Play doesn't ask about them.

- **If Play Console warns that an ads SDK is in a build declared "Ads: No":** the Google Mobile Ads SDK is linked but never started while `AdsConfig.enabled` is false, so the app shows no ads; say so in the declaration's notes. If Play still refuses, remove `google_mobile_ads` from `pubspec.yaml` until videos go on.

**When videos are turned on:** follow "Turning videos on" in `docs/MONETIZATION_SETUP.md`.

## App Store Connect: App Privacy

**Do you or your third-party partners collect data from this app?** Yes (Google AdMob).

| Data type | Collected | Linked to the user | Used for tracking | Purposes |
|:--|:--|:--|:--|:--|
| Identifiers › Device ID | Yes (AdMob: app-scoped identifier, IDFV) | No | No | Third-party advertising, Analytics |
| Usage Data › Advertising Data | Yes (AdMob: views and taps on videos) | No | No | Third-party advertising, Analytics |
| Location › Coarse Location | Yes (AdMob: derived from the IP address) | No | No | Third-party advertising |
| Diagnostics › Performance Data | Yes (AdMob SDK) | No | No | Analytics, App Functionality (ad delivery) |
| Purchases › Purchase History | No: Apple handles the purchase; the app only stores ownership on the phone | | | |
| Contact info, Health, Financial info, Contacts, User content, Browsing / Search history, Sensitive info | No | | | |

- **Tracking:** No. The app does not request App Tracking Transparency, so it never reads the IDFA, and nothing is combined with other companies' data for tracking. If this ever changes (ATT prompt added), Device ID and Advertising Data become "used for tracking".
- **Game Center:** scores sent to Game Center are handled by Apple and are not declared by the developer.
- **Privacy manifest:** the Google Mobile Ads and UMP SDKs ship their own `PrivacyInfo.xcprivacy`; the app uses `UserDefaults` (shared_preferences), declared by the Flutter plugin's manifest.

## Google Play Console: Data safety

**Does your app collect or share any of the required user data types?** Yes.
**Is all of the user data collected by your app encrypted in transit?** Yes (AdMob uses HTTPS).
**Do you provide a way for users to request that their data is deleted?** No developer-held data exists; answer "No" and point to Google's controls (the advertising ID can be reset or deleted in Android settings). Uninstalling the app deletes everything the app stores.

| Data type | Collected | Shared | Processed ephemerally | Required or optional | Purposes |
|:--|:--|:--|:--|:--|:--|
| Device or other IDs (advertising ID, app set ID) | Yes | Yes (Google AdMob) | No | Required while ads are on | Advertising or marketing, Analytics, Fraud prevention, security and compliance |
| App activity › App interactions (video views and taps) | Yes | Yes (Google AdMob) | No | Required while ads are on | Advertising or marketing, Analytics |
| Location › Approximate location (from the IP address) | Yes | Yes (Google AdMob) | No | Required while ads are on | Advertising or marketing, Fraud prevention |
| App info and performance › Diagnostics | Yes | Yes (Google AdMob) | No | Required while ads are on | Analytics |
| Financial info › Purchase history | No: Google Play handles the purchase | | | | |
| Personal info, Messages, Photos, Audio, Files, Calendar, Contacts, Health, Web browsing | No | | | | |

- **Play Games Services:** scores go to Google Play Games, handled by Google under its own policy; nothing extra to declare.
- **Advertising ID permission:** the Google Mobile Ads SDK adds `com.google.android.gms.permission.AD_ID` to the merged manifest; in Play Console › App content › Advertising ID, answer "Yes, uses advertising ID" for "Advertising or marketing" and "Analytics".
- **Ads declaration:** App content › Ads: "Yes, my app contains ads".
- **Target audience:** 13 and over (not designed for children; keeps the Families policy out of scope).
