# Ladder Rush

An endless vertical runner for iOS and Android, built with Flutter and Flame.
Climb an infinite building up three ladders, dodge whatever the neighbours
throw at you, and beat your best height.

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
| Swipe left / right | change ladder |
| Swipe up | jump: clears missing rungs |
| Swipe down | duck: pigeons fly over you |
| Arrow keys / WASD / Space / P | the same, on simulator or desktop |

## How it plays

- **Infinite climb:** the speed rises over the first 1,500 m, then keeps
  creeping up. The sky turns from day to sunset to night to space as you
  climb.
- **Obstacles:**
  - open shutters, AC units and balconies block a ladder, so change ladder;
  - missing rungs: jump;
  - a neighbour leans out, a warning flashes, then a flower pot drops down
    that ladder;
  - a pigeon flies across all three ladders at head height: duck.
- **Fair generation:** a row never blocks all three ladders, and rows are
  always far enough apart to cross two ladders (see `test/spawner_test.dart`).
- **Pickups:**
  - coins; 25 in a row fire a rocket boost;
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
  main.dart                    app, swipe input, overlays
  game/
    ladder_rush_game.dart      game loop, state, collisions, scoring
    config.dart                every tuning number
    spawner.dart               obstacle and pickup generation (pure Dart)
    palette.dart               every colour
    components/                building, sky, player, obstacles, pickups
  services/score_repository.dart   leaderboard (local; interface ready for online)
  ui/                          menu, HUD, pause, game over, leaderboard
docs/ASSETS.md                 image-generator prompts for replacement art
```

## Next steps

- World leaderboard: the code is done (Game Center + Google Play Games).
  Create the leaderboards in the stores and paste the IDs in; see
  `docs/LEADERBOARD_SETUP.md`.
- Sprites: the art is drawn in code for now; `docs/ASSETS.md` describes the
  images that would replace it.
- Sound effects and music.
