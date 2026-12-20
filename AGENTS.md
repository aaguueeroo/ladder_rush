# Parkour Rush

Instructions for any AI agent working in this repository. Keep it current: when a fact here changes, update it.

## The team

**If you are the main session** (the one the founder talks to, not a person given a task by it), **you are the team lead:** read the team lead's expertise (`agents/team-lead.md` in the Mos plugin).

This project has no Claude OS vault folder (founder's choice): the company facts below stand in for `company.md`, and there are no role briefs.

## The product

- **What:** Parkour Rush, a free-to-play endless vertical runner for iOS and Android. A free runner climbs the face of an infinite building, hand over hand up three columns of windows, dodging obstacles; the score is the height in meters. Player words: the climber "leaps" between columns, "jumps" a gap (a stretch of bare wall with no windows), "ducks" pigeons; never "ladder", "rung" or "lane".
- **Who:** casual mobile players, short sessions, one-handed portrait play.
- **Money:** optional rewarded ads (continue a run, double coins, daily ×2, a free skill level, stage reward ×2) and the Supporter Pack (ad-free); coins buy power (building skills and gear) and cosmetic climbers. No forced ads during a run.
- **Voice:** playful, short, upbeat, plain English. Exclamation marks only for celebrations. Never shame the player for failing.
- **Design:** chunky cartoon style; colours only from `lib/game/palette.dart`; UI pieces from `lib/ui/widgets.dart` (ChunkyButton, Panel, OutlinedText). Art spec for image generators: `docs/ASSETS.md`.
- **Project management:** no tool; tasks live in the run log's "Your action" items.

## Tech

- **Stack:** Flutter 3.44, Dart 3.12, Flame 1.38, audio via `flutter_soloud`. iOS and Android, portrait only. No backend; world leaderboard via Game Center / Google Play Games (`games_services`); rewarded videos via AdMob + UMP consent (`google_mobile_ads`), currently switched off; the Supporter Pack via `in_app_purchase`.
- **Architecture:** `lib/game/` the Flame game (`config.dart` holds every tuning number, `spawner.dart` the pure-Dart generation rules, `components/` the world); `lib/services/` storage and platform services behind interfaces; `lib/ui/` the Flutter overlays and screens. Game logic never imports `lib/ui/`.
- **Monetization IDs:** Google's test ad IDs and a local StoreKit file until Julia does `docs/MONETIZATION_SETUP.md`. Never put real ad IDs anywhere else than the four places it lists.
- **Setup:** `flutter pub get`
- **Run:** `flutter run`
- **Checks before pushing:** `flutter analyze` and `flutter test` (and `dart run tool/check_listing.dart` after a listing change)
- **Store assets:** icon `flutter test tool/gen_icon.dart` then `dart run flutter_launcher_icons` (restore `project.pbxproj` after it); screenshots `tool/capture_screenshots.sh ios <iPhone 17 or 18 Pro Max udid>` / `android <serial>` (screenshot mode: `--dart-define=SCREENSHOTS=true`).

## Testing

- **Build side effects:** `ios/Runner.xcodeproj/project.pbxproj` and `ios/Podfile.lock` can change on iOS builds; restore them unless a feature changed them on purpose.
- **iOS builds:** run with `export LANG=en_US.UTF-8` (CocoaPods fails without UTF-8) and need CMake (`brew install cmake`) for the `flutter_soloud` audio engine. Simulator builds are arm64 only (`ARCHS[sdk=iphonesimulator*] = arm64`). Minimum iOS 15.
- **Bundle / application id:** iOS `es.aaguueeroo.parkourRush`, Android `es.aaguueeroo.parkour_rush`.
- **Installing on a real iPhone:** `flutter build ios --release`, then `xcrun devicectl device install app --device <udid> build/ios/iphoneos/Runner.app`. Not `flutter install`: it uninstalls first, which deletes the player's progress.
- **Android:** `adb` and `emulator` are in `~/Library/Android/sdk/`.
- **Rewarded videos are off** (`AdsConfig.enabled` in `lib/services/ads_config.dart`) until the real AdMob IDs exist. `--dart-define=ADS=true` turns them on with Google's test videos, to test the video flows.
- **Consent testing:** `--dart-define=ADS=true --dart-define=CONSENT_EEA=true` shows the EEA consent form and "Privacy choices" anywhere (resets consent each launch).
- **Purchases on the simulator:** only when run from Xcode (the Runner scheme uses `ios/Runner/Products.storekit`); `flutter run` shows the pack as "Not available".
- **Simulator play:** tool round-trips are too slow to dodge obstacles by hand; use the keyboard (arrows, space, P) or widget/game tests for deep-run checks.
- **Autopilot (debug builds):** `--dart-define=AUTOPILOT=true` makes the climber play itself: it leaps round blockers and long gaps too far, jumps gaps it can clear, ducks pigeons (unless Agility is left to dodge them); hits other than pigeons and too-far gaps are forgiven, so grip falls, BIG JUMP!, DODGE! and roof clears can be watched.
- **Autopilot, jump everything:** `--dart-define=AUTOPILOT=jumpall` does the same but jumps every gap, to see a "Too far to jump" fall.
- **Web URL:** none.

Devices are in each computer's `~/.mos/machine.md`. There are no accounts or test data.

## Git

- **Main branch:** `main` (remote: github.com/aaguueeroo/parkour_rush, public)
- **Never push to:** release branches (none exist yet).
- **Releases:** always by hand, by Julia.

## Feature areas

Allowed areas for `docs/features/`:

- `gameplay`: climbing, controls, obstacles, pickups, difficulty, the run
- `progression`: coins, shop, characters, missions, daily rewards, unlocks
- `shell`: menus, HUD, settings, tutorial, sound, leaderboards, monetization flows
- `performance`: frame rate, startup, memory
