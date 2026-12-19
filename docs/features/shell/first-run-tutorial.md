---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# First-run tutorial

## Behavior

The first run on a fresh install teaches the four moves inside the real game, without a separate screen.

- Runs when the tutorial isn't done yet, or after "Replay tutorial" in [[settings-and-sound]].
- The spawner first queues five fixed rows, **4 floors apart**, with the climber starting on the middle ladder:
  1. shutters on the middle ladder: "Swipe ← or → to change ladder"
  2. missing rungs on all three ladders: "Swipe ↑ to jump"
  3. a pigeon: "Swipe ↓ to duck"
  4. a pot thrower above the climber's current ladder: "Look up! Move away"
  5. a 9-coin arc: "Coins charge your rocket"
  Then normal generation continues from there.
- **Slow motion:** when a tutorial hazard is less than **1.3 floors** above the climber and the needed move hasn't happened, the game eases to **0.2×** speed over 0.15 s and the prompt pulses. After the right move it returns to 1× over 0.25 s.
- A **ghost hand** loops the needed swipe next to the climber, the prompt card sits in the top third with progress dots, and a correct move turns the card green ("Nice!") for 0.5 s; a wrong move shakes the card.
- **Skip** (top right) ends the tutorial and marks it done.
- **Hits don't kill** during the tutorial: the obstacle is smashed, a small shake, "Try again!" shows, and the run continues.
- The tutorial ends after row 5, "You're ready!" shows with +50 coins, and it's saved as done. Close calls, missions and Second Wind don't apply until then.
- Quitting during the tutorial doesn't mark it done.

## How to test

- Unit test: with the tutorial on, the spawner's first rows are exactly the five tutorial rows, then normal rows.
- Fresh install (or Replay tutorial): every prompt appears in order, the game slows down before each hazard, a wrong move or no move doesn't end the run, and the next launch starts a normal run.

---

## Context for agents

- Slow motion is one `timeScale` on the game that scales the gameplay `dt` (distance, falling pots, pigeons, timers), never the UI.
- Prompts come from a `ValueNotifier<String?>` on the game and render in `lib/ui/tutorial_overlay.dart`.
