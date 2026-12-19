---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Menu

## Behavior

The home screen, over the idle building.

- **Top bar:** coin balance (left), settings gear (right).
- **Title:** LADDER RUSH, the best-height chip, "Rank N Climber", and "Next zone: SKYLINE · Xm above your best" (while a zone is left).
- **The climber stays visible** in the middle (with the selected climber's look); nothing covers it.
- **Bottom, in thumb reach:** CLIMB! (big), then three square icon buttons: **Shop**, **Missions**, **Ranks**. Missions shows a red dot when all 3 are done and a rank-up is waiting; Shop shows one when something new is affordable.
- The old "how to play" strip is gone (the tutorial teaches it).
- The daily reward popup shows over the menu once a day (see [[daily-reward]]), never before the tutorial is done.
- Starting a run animates the title up and the buttons down (250 ms) while the HUD slides in.

## How to test

- The climber is fully visible on the menu on the smallest and largest supported iPhones.
- Each button opens its screen; dots appear and clear as described.

---

## Context for agents

- Leaderboards: [[leaderboards]] (tabs WORLD and MY BEST; WORLD is hidden while the world leaderboard isn't configured; fixed-height list so switching tabs doesn't jump; skeleton rows while loading; highlighted row in gold).
