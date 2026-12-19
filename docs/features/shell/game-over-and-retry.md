---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Game over and retry

## Behavior

From death to running again takes **one tap**.

- The game-over screen shows, top to bottom: the cause ("Bonked by a flower pot"), the height, "NEW BEST!" or "Xm to your best", coins earned this run (run coins + close-call, zone and mission coins), the missions panel with this run's progress (see [[missions-and-rank]]), a big **PLAY AGAIN** button, then two round icon buttons: **Ranks** and **Home**.
- The score counts up (0.6 s), a progress-to-best bar fills alongside and turns gold on a new best (with confetti); coins count up, or "No coins this time".
- Taps are ignored for the first 0.45 s after the screen appears, so a swipe in progress can't hit PLAY AGAIN.
- No name field. The name is asked **once**, in a small dialog, the first time a run makes the on-phone top 10 and no name is stored. The default is the Game Center / Play Games alias when signed in, else empty ("Climber" if left empty). It can be changed in [[settings-and-sound]]; renaming updates past on-phone entries made under the old name.
- The run is saved when it ends (best, on-phone top 10, world leaderboard, coins), whatever the player taps next.
- A rank-up earned during the run shows as a popup over the game-over screen before PLAY AGAIN can be tapped (tap to dismiss).

## How to test

- Die: PLAY AGAIN is tappable within 1.2 s of impact; one tap starts a new run.
- First top-10 run on a fresh install asks the name once; later runs never ask.
- Close the app on the game-over screen, reopen: the best is kept.

---

## Context for agents

- Saving at run end already exists from [[smooth-play]]; this feature only removes the per-run name entry.
