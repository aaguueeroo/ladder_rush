# World leaderboard setup

The code for the world leaderboard is done: Game Center on iOS and Google
Play Games on Android. It stays switched off until the leaderboards exist in
App Store Connect and the Play Console and their IDs are in the app. Until
then the game uses the on-phone leaderboard only, and nothing breaks.

**Before you start: check the app IDs.** You can't change these once the
store listings exist:

| Platform | Current ID | Where it is set |
|---|---|---|
| iOS bundle ID | `es.aaguueeroo.parkourRush` | Xcode > Runner > Signing & Capabilities |
| Android package | `es.aaguueeroo.parkour_rush` | `android/app/build.gradle.kts` (`applicationId`) |

To use another ID (for example your company's domain), change it first.

---

## iOS: Game Center

1. **Apple Developer account.** In Xcode, open `ios/Runner.xcworkspace`,
   select **Runner > Signing & Capabilities** and choose your **Team**.
   Game Center is already in the project (`ios/Runner/Runner.entitlements`).
2. **App Store Connect > Apps > + > New App.** Use the bundle ID above.
3. In the app, go to **Features > Game Center** (or **Services > Game
   Center**) and click **+** next to **Leaderboards**. Choose **Classic
   Leaderboard**, then fill in:

   | Field | Value |
   |---|---|
   | Reference name | Highest climb |
   | Leaderboard ID | `parkour_rush.highest_climb` |
   | Score format type | Integer |
   | Score submission type | Best score |
   | Sort order | High to low |
   | Score range | 0 to 100000 |
   | Localization (English): display name | Highest climb |
   | Localization (English): score format | Integer, suffix ` m` |

4. Put the leaderboard ID in `lib/services/game_services_config.dart`:
   ```dart
   static const iosLeaderboardId = 'parkour_rush.highest_climb';
   ```
5. On the version page, under **Game Center**, add the leaderboard. Without
   this step it doesn't go live with the release.

**Testing:** build to a real iPhone signed in to Game Center (**Settings >
Game Center**). A development build uses Game Center's sandbox, so
leaderboards work before the app is released. The first launch shows the
Game Center sign-in banner.

---

## Android: Google Play Games

1. **Play Console > Create app.** Use the package name above.
2. Upload a first build to **Internal testing**. Play Games Services needs
   the app to exist with a build:
   ```bash
   flutter build appbundle
   ```
3. **Grow users > Play Games Services > Setup and management >
   Configuration.** Choose **No, my game doesn't use Google APIs** and
   create the Play Games Services project. Copy the **Project ID** (a long
   number) into `android/app/src/main/res/values/strings.xml`, replacing
   `000000000000`:
   ```xml
   <string name="game_services_project_id" translatable="false">123456789012</string>
   ```
4. **Credentials > Add credential > Android.** The console asks you to set
   up an OAuth consent screen in Google Cloud first; follow its link. Then
   add a credential for each signing key:
   - **Debug** (for `flutter run`): get the SHA-1 with
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android
     ```
   - **Release**: **Play Console > Test and release > App integrity > App
     signing**, copy the SHA-1 of the *app signing key*.
5. **Leaderboards > Add leaderboard:**

   | Field | Value |
   |---|---|
   | Name | Highest climb |
   | Score formatting | Numeric, 0 decimal places |
   | Ordering | Larger is better |
   | Limits | 0 to 100000 |

   Copy its ID (starts with `CgkI…`) into
   `lib/services/game_services_config.dart`:
   ```dart
   static const androidLeaderboardId = 'CgkI...';
   ```
6. **Testers:** add the Google accounts that will test. Until the Play
   Games Services configuration is published, only testers can sign in.
7. When you release, **publish** the Play Games Services configuration
   (**Setup and management > Publishing**).

**Testing:** on a real phone or an emulator image with Google Play, signed in
with a tester account. Play Games signs in automatically on launch.

---

## What the game does with it

- Signs in on launch. If the player declines, the World tab shows a
  **SIGN IN** button.
- Sends the height after every run. Both services keep only the player's
  best.
- **Leaderboard > World** shows the world top 10 and your own rank;
  **SEE ALL** opens the Game Center or Play Games screen.
- The top world scores above your best appear as lines on the building
  (`#3 Alex 840m`), so you see the next record coming.
