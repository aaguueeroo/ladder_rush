---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-19
---

# Smooth play

## Behavior

The game feels instant and never stutters:

- **Frame rate:** a locked 60 fps, and 120 fps on ProMotion iPhones, with no frame over budget during a run, including boosts, magnets, smashes and many entities on screen.
- **No per-frame garbage:** steady play allocates nothing per frame in `update`/`render` (no new Paint, Path, Vector2, Offset, List or Random), so there are no GC pauses.
- **Cheap drawing:** the building facade and window holds cost under ~80 draw calls per frame. The static part of a floor is cached as an image, the window holds are a tiled shader, the sky is drawn only where it is visible, and gradients are cached.
- **Idle costs nothing:** the engine stops on the game-over screen; the menu renders at a reduced rate or only what animates.
- **Instant start:** no awaits before `runApp`, no white flash. The launch screen is the sky blue `#4FA9E8`, and the native portrait lock is on both platforms. The Game Center / Play Games sign-in waits until the menu is idle.
- **Responsive input:** a swipe fires within ~22 px of finger travel wherever it starts, including on HUD buttons.
- **The HUD** rebuilds at most ~30 times a second during magnet and boost; each counter repaints on its own.

Correctness rules that come with it:

- The magnet pulls coins the same distance per second at 60 and 120 Hz.
- A finished run's best score and leaderboard entry are saved when the run ends, even if the player closes the app on the game-over screen or restarts with the keyboard. The entry uses the stored name, or "Climber", and is renamed if the player types another name on the game-over screen.
- The "YOUR BEST" line is up to date on the very next run.
- The game-over screen can't be stacked on top of a new run, and a failed save never blocks the buttons.
- When a rocket boost ends, the climber has 0.5 s of grace before obstacles hit.
- Quitting from pause still banks the run's coins.
- The rocket charges from 25 coins collected in total during the run (not in a row); the README says so.

Store basics that came with it: iOS declares no non-exempt encryption (`ITSAppUsesNonExemptEncryption` false) and full screen on iPad (`UIRequiresFullScreen`, needed for portrait-only); Android release builds are signed with the upload key from `android/key.properties` when it exists (steps in the README), otherwise with the debug key.

## How to test

- `flutter analyze` and `flutter test` are clean; tests cover the magnet at 60 vs 120 steps per second, the best score being kept after a run ends with no button tapped, the markers refreshing after a save, and the grace period after a boost.
- `flutter run --profile`: DevTools frame chart has no frame over budget during a 3-minute run; allocation tracing shows no Paint/Path/Vector2/Offset/Rect created per frame mid-run.
- Cold start shows sky blue, never white, then the menu.
- On game over, the frame chart shows 0 fps.
- A swipe starting on the pause button still changes lanes promptly.
- The game looks the same as before (compare screenshots of menu, run, game over).

---

## Context for agents

- The look must not change: caching is an implementation detail. Compare before/after screenshots.
- Use `world.children.register<T>()` once in `onLoad`, then `query<T>()`: allocation-free and maintained incrementally by ordered_set. Never `whereType().toList()` in update or render.
- A pan GestureDetector that loses the arena with `DragStartBehavior.start` throws away the 36 px pan slop; use a `Listener` or `DragStartBehavior.down`.
- The gameplay features of Part 1 (tutorial, missions, shop, zones, sound) come next on another branch and touch the same files: keep changes focused and the structure easy to extend.
