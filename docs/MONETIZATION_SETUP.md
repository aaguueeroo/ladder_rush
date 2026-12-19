# Monetization setup

What Julia does by hand, in the store and AdMob consoles, before the first release with videos and the Supporter Pack. The app is already built for it: until these steps are done it runs on Google's test IDs and a local StoreKit file, which are safe in every build. Nothing here is done by an agent; releases and store submissions stay by hand.

Order: 1 → 2 → 3 can be done in any order; 4 last, just before submitting.

## 1. AdMob (rewarded videos)

1. Create an AdMob account at https://admob.google.com with the Google account that owns the Play Console, and accept the AdMob terms. Fill in Payments (address, tax info) so earnings can be paid.
2. **Apps › Add app**, twice:
   - iOS: "Parkour Rush", link it to the App Store listing once it exists (it can be added unlinked first). Note the **App ID** (`ca-app-pub-…~…`).
   - Android: "Parkour Rush", package `es.aaguueeroo.parkour_rush`. Note its **App ID**.
3. In each app: **Ad units › Add ad unit › Rewarded**, name "Rewarded video". Reward: amount 1, item "reward" (the game ignores the value; it grants its own reward). Leave "server-side verification" off. Note each **ad unit ID** (`ca-app-pub-…/…`).
4. Paste the IDs (only these four places; never commit them anywhere else):

   | ID | File | Where |
   |:--|:--|:--|
   | iOS App ID | `ios/Runner/Info.plist` | the string under `GADApplicationIdentifier` |
   | Android App ID | `android/app/src/main/AndroidManifest.xml` | `android:value` of the `com.google.android.gms.ads.APPLICATION_ID` meta-data |
   | iOS rewarded unit | `lib/services/ads_config.dart` | `iosRewardedUnitId` |
   | Android rewarded unit | `lib/services/ads_config.dart` | `androidRewardedUnitId` |

   Then turn videos on: follow **Turning videos on** below. Until then the app ships with no videos at all (the Supporter Pack still gives free revives and double rewards).

   Until then, never click a live ad on your own phone. While testing with real IDs, add your phone as a test device in **AdMob › Settings › Test devices** (the device ID is printed in the Xcode / logcat log on the first ad request).
5. **Privacy & messaging** (the consent form the app shows through Google's UMP SDK):
   - **GDPR › Create message**: select both apps, languages English (add others if wanted), "Consent" and "Do not consent" buttons plus "Manage options", privacy policy URL below. Leave the purposes and vendors at Google's defaults (Google certified CMP, IAB TCF v2.2). Publish.
   - **US state regulations › Create message** (optional, for US privacy laws): same apps, publish.
   - Do **not** create an IDFA explainer message: the game does not ask for App Tracking Transparency.
   - The app shows the form at first launch when it is required, and "Privacy choices" in Settings to change it. To see the EEA form from outside the EEA while testing: `flutter run --dart-define=ADS=true --dart-define=CONSENT_EEA=true` (it resets the stored choice every launch; never use it for a release build).
6. **Blocking controls** (recommended for a family-friendly casual game): Blocking controls › Sensitive categories: block gambling, dating, alcohol, politics. Content rating: max ad content rating "G" or "PG".
7. **app-ads.txt**: AdMob › Apps › View all apps › app-ads.txt shows a line like `google.com, pub-XXXXXXXXXXXXXXXX, DIRECT, f08c47fec0942fa0`. It must be served at the root of the developer website given in both store listings (`https://<your domain>/app-ads.txt`). GitHub repository pages can't serve it at a domain root; options: a GitHub Pages site on a custom domain, or any small static host. Without it ads still serve, but with lower fill. Then AdMob › app-ads.txt › Check for updates.

Privacy policy URL for both stores and the consent message: https://github.com/aaguueeroo/parkour_rush/blob/main/docs/store/privacy-policy.md. Before publishing, replace "[Developer name and contact email]" in `docs/store/privacy-policy.md` with the real name and a contact email.

## 2. App Store Connect (Supporter Pack, iOS)

1. **Agreements, Tax, and Banking**: accept the Paid Apps agreement and fill in banking and tax forms. In-app purchases can't be sold, or even fetched in TestFlight, until it is "Active".
2. **My Apps › Parkour Rush › Monetization › In-App Purchases › +**:
   - Type: **Non-Consumable**
   - Reference name: Supporter Pack
   - Product ID: `parkour_rush.supporter_pack` (exactly; it is `kSupporterPackId` in `lib/services/purchase_config.dart`; it can never be reused once created)
   - Price: the tier for **$3.99** (Apple fills the other countries)
   - Localization (English): display name "Supporter Pack", description "Free bonuses, 2,000 coins and the Gold Climber." (once videos are on: "No videos, 2,000 coins and the Gold Climber.")
   - Review screenshot: a screenshot of the Supporter Pack dialog (open it from the shop's Climbers tab), and the review note "Opens from Shop › Climbers › Supporter Pack card, or Settings › Supporter Pack."
   - Family Sharing: your choice (off by default; turning it on later is allowed, turning it off is not).
3. Submit the in-app purchase **with the app version** (the first IAP must go in the same review as a build).
4. Sandbox testers: **Users and Access › Sandbox › Test accounts**, create one, and sign in with it on a real iPhone under Settings › App Store › Sandbox account.

### Testing on the simulator without App Store Connect

`ios/Runner/Products.storekit` holds the same product at $3.99, and the Runner scheme uses it (Edit Scheme › Run › Options › StoreKit Configuration). It only applies when the app is **run from Xcode** (open `ios/Runner.xcworkspace`, pick a simulator, Run). `flutter run` launches the app without it, so there the pack shows "Not available". In Xcode, Debug › StoreKit › Manage Transactions lets you approve "Ask to Buy" (pending), refund or delete a purchase to test those paths.

## 3. Google Play Console (Supporter Pack, Android)

1. **Setup › Payments profile**: create or link a merchant account (needed to sell anything).
2. Upload a build that contains the billing library (any internal-testing build of this version) first: Play only allows creating products after an APK/AAB with the BILLING permission has been uploaded.
3. **Monetize › Products › In-app products › Create product**:
   - Product ID: `parkour_rush.supporter_pack` (exactly, permanent)
   - Name "Supporter Pack", description "Free bonuses, 2,000 coins and the Gold Climber." (once videos are on: "No videos, 2,000 coins and the Gold Climber.")
   - Default price **US$3.99**, then "Update exchange rates" for other countries. Activate.
   - Play has no separate "non-consumable" type: the game never consumes the purchase, so it stays owned.
4. **Setup › License testing**: add your Google account (and testers'), response "RESPOND_NORMALLY". Testers' purchases are free and can be tested with "slow test card" for the pending path.
5. Install from the internal-testing track (Play only returns products to apps installed from Play with the same signing key, so a `flutter run` debug build shows "Not available" unless the signing matches).

## 4. Before submitting

- Store listings: copy every text from `docs/store/listing.md` (run `dart run tool/check_listing.dart` first). Screenshots: `docs/store/screenshots/`. Play icon: `docs/store/play-icon-512.png`.
- App Privacy (App Store) and Data safety (Play): answer as in `docs/store/privacy-answers.md`.
- Videos on or off? `AdsConfig.enabled` in `lib/services/ads_config.dart`. Off: answer as in "While ads are off" in `docs/store/privacy-answers.md`. On: every item of **Turning videos on** below is done.
- With videos on: the four AdMob IDs in step 1.4 are the real ones (search the repo for `3940256099942544`: no result may remain). With videos off the test IDs can stay: nothing is ever requested with them.
- Version in `pubspec.yaml` (1.0.0+1 for the first release).

## Turning videos on

Videos are off (`AdsConfig.enabled = false`) until step 1 is done. Turning them on is this whole list, in one change and one release:

1. **Code**
   - `lib/services/ads_config.dart`: `enabled` becomes `bool.fromEnvironment('ADS', defaultValue: true)`.
   - `android/app/src/main/AndroidManifest.xml`: delete the `AD_ID` `tools:node="remove"` lines and their comment (the advertising ID permission comes back from the SDK). Keep `DELAY_APP_MEASUREMENT_INIT` and, in Info.plist, `GADDelayAppMeasurementInit`.
   - The four real AdMob IDs are in (step 1.4).
2. **Privacy policy** (`docs/store/privacy-policy.md`)
   - "In short": put back "The optional videos come from Google AdMob, which asks for your consent where the law requires it." in place of the "This version shows no videos…" sentence.
   - "Videos: Google AdMob": delete the italic note at its top.
   - "Your rights": put back "to withdraw consent at any time (Settings › Privacy choices)" in place of the sentence that says how to withdraw once videos are on.
   - "Last updated": the day of the change.
3. **Supporter Pack in-app purchase description**, in App Store Connect (step 2.2) and Play Console (step 3.3): "No videos, 2,000 coins and the Gold Climber."
4. **Store listing** (`docs/store/listing.md` and the store-presence spec's Copy): the two ads bullets back in the description (the note under it), and the age-rating "Ads" row: Yes. Run `dart run tool/check_listing.dart`, then paste the description in both stores.
5. **Store answers** (`docs/store/privacy-answers.md`): Play › App content › Ads: "Yes, my app contains ads"; Advertising ID: "Yes"; Play Data safety and App Store App Privacy as in the full sections (with the AdMob rows); then delete its "While ads are off" section.
6. **Docs that say videos are off**: the "Rewarded videos are off" line and "currently switched off" in `AGENTS.md`; the "Behind one switch, currently off" paragraph at the top of `docs/features/shell/rewarded-ads.md`'s Behavior; the "While videos are switched off" sentence in `docs/features/progression/supporter-pack.md`'s Behavior. Keep the videos-off rows in their Copy tables only if the switch stays.
