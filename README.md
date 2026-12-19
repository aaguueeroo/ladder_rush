# Parkour Rush

An endless vertical runner for iOS and Android, built with Flutter and Flame.
Climb an infinite building hand over hand, up three columns of windows,
dodge whatever the neighbours throw at you, and beat your best height.

> Built with 1 prompt using Claude Opus 5.5 in the Claude app.

## Run

```bash
flutter pub get
flutter run
```

On Xcode 27, building for the iOS Simulator with `flutter build ios
--simulator` fails on a `lipo` architecture check. `flutter run -d <device>`
works because it builds only the active architecture.

## Controls

| Input | Action |
|---|---|
| Swipe left / right | leap to the next window column |
| Swipe up | jump: clears a gap of bare wall |
| Swipe down | duck: pigeons fly over you |
| Arrow keys / WASD / Space / P | the same, on simulator or desktop |

## How it plays

- **Infinite climb:** the speed rises over the first 1,500 m, then keeps
  creeping up. The sky turns from day to sunset to night to space as you
  climb.
- **Obstacles:**
  - open shutters, AC units and balconies block a column, so leap across;
  - bare wall (no windows to hold): jump it, or leap across;
  - a neighbour leans out, a warning flashes, then a flower pot drops down
    that column;
  - a pigeon flies across all three columns at head height: duck.
- **Fair generation:** a row never blocks all three columns, and rows are
  always far enough apart to cross two columns (see `test/spawner_test.dart`).
- **Pickups:**
  - coins; every 25 collected outside a boost fire a rocket boost (the count
    carries across misses and resets each run);
  - helmet: absorbs one hit;
  - magnet: pulls in nearby coins;
  - rocket: 3 s of fast, invulnerable climbing that smashes obstacles.
- **Records:**
  - your best height shows as a gold line across the building;
  - other leaderboard entries show as named lines;
  - a "NEW BEST!" banner appears when you pass your record;
  - a top-10 leaderboard is stored on the device.

## Code map

```
lib/
  main.dart                    app, overlays
  game/
    parkour_rush_game.dart      game loop, state, collisions, scoring
    config.dart                every tuning number
    spawner.dart               obstacle and pickup generation (pure Dart)
    palette.dart               every colour
    components/                building (facade_art.dart: its cached
                               images), sky, player, obstacles, pickups
  services/score_repository.dart   leaderboard (local; interface ready for online)
  ui/                          menu, HUD, pause, game over, leaderboard,
                               swipe input
docs/ASSETS.md                 image-generator prompts for replacement art
```

## Release signing (Android)

Release builds are signed with the upload key named in `android/key.properties`.
Without that file they fall back to the debug key, which the Play Store rejects.
Neither the file nor the keystore is ever committed (both are gitignored).

1. Create the upload keystore once, and keep it and its passwords somewhere safe
   outside the repo (losing it means you can't publish updates):

   ```bash
   keytool -genkey -v -keystore ~/keys/parkour_rush_upload.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `android/key.properties`:

   ```properties
   storePassword=<keystore password>
   keyPassword=<key password>
   keyAlias=upload
   storeFile=/Users/<you>/keys/parkour_rush_upload.jks
   ```

3. `flutter build appbundle --release` now signs with it.

## Next steps

- World leaderboard: the code is done (Game Center + Google Play Games).
  Create the leaderboards in the stores and paste the IDs in; see
  `docs/LEADERBOARD_SETUP.md`.
- Sprites: the art is drawn in code for now; `docs/ASSETS.md` describes the
  images that would replace it.
- Sound effects and music.
