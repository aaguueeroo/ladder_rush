---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Missions and rank

## Behavior

There are always **3 active missions**, shown with progress bars on the menu, the pause screen and the game-over screen.

- A mission completed mid-run shows a toast "Mission complete!" with the `mission` sound; its bar fills on game over.
- Completing all 3 gives **Rank +1** (start: Rank 1), **min(100 × new rank, 1,000)** coins, a rank-up popup, and 3 new missions.
- The menu shows "Rank 7 Climber".
- Missions are either "in one run" (progress resets each run) or "in total" (progress adds up across runs).
- Pool, with scale `s = 1 + 0.25 × (rank − 1)`, rounded to a nice number and capped at 4× the base:
  - Climb 200 × s m in one run
  - Collect 60 × s coins in one run
  - Jump 10 × s missing rungs in total
  - Duck 5 × s pigeons in total
  - Dodge 4 × s flower pots in total
  - Get 5 × s close calls in one run
  - Reach a ×3 combo (ranks 1–5) or ×5 (rank 6 and up) in one run
  - Trigger 2 rocket boosts in one run
  - Use 2 helmets in total
  - Reach a zone you've never reached (only offered while one is left)
  - Play 3 runs in total
  - Climb 1,500 × s m in total
- Never two missions of the same type at once. Missions don't progress during the tutorial.

## How to test

- Unit tests: the generator never gives duplicate types, scales and caps correctly; the tracker resets one-run progress and keeps total progress; all 3 done → rank up, coins, 3 new missions.
- Play: complete "Jump 10 missing rungs" across runs; the toast and the game-over bar show it.

---

## Context for agents

- Pure Dart in `lib/game/missions.dart`: `MissionGenerator(Random)` and `MissionTracker` with `onEvent(type, amount)` (called from coin pickups, close calls, dodges, power-ups) and `onRunEnd(RunStats)`.
- `RunStats` lives on the game and resets in `startRun()`: jumps over gaps, pigeons ducked, pots dodged, close calls, max combo, boosts, helmets used, coins, meters, zone index.
- State persists in the progress store (see [[shop]]).
