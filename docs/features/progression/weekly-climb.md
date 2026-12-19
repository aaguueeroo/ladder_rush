---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Weekly climb

## Behavior

A reason to come back every week, without a server.

- **Every week (Monday 00:00 local time) a new Weekly Climb:** the same building for everyone that week (the spawner is seeded from the ISO year and week), plus one **twist** from a rotating list of 6:
  1. **Pigeon Parade:** twice the pigeons, pigeon close calls pay double.
  2. **Gold Rush:** 50% more coins.
  3. **Rocket Week:** the rocket charges with 15 coins.
  4. **Pot Luck:** more flower pots, a helmet every 300 m.
  5. **Night Shift:** the night sky from the start.
  6. **Windy Week:** gusts from 0 m (after zone hazards exist; otherwise skipped in the rotation).
- Entered from a **WEEKLY** card on the menu (name of the twist, days left, your weekly best). It plays like a normal climb and counts for missions, stats and the normal best.
- **Weekly goals:** reach 300 m → 300 coins, 600 m → 600 coins, 1,000 m → a weekly badge (collected in TROPHIES, one per week, e.g. "Week 52 · 2026"). Each paid once per week.
- **Weekly best** is shown on the card and on game over ("Weekly best: 412m"). If a second store leaderboard is configured (`weeklyLeaderboardId`), the weekly best is also submitted there with a weekly time scope; otherwise it stays on the phone.
- Changing the phone's clock: the week follows the clock (no server), but each week's rewards can only be claimed once, and going back to an old week pays nothing new.

## How to test

- Unit tests: week number and twist from an injected clock (including the year boundary); same seed → same first 50 rows; goals paid once per week; clock moved back pays nothing new.
- Simulator: start the Weekly Climb, see the twist applied (e.g. Rocket Week: rocket fires at 15 coins).

---

## Context for agents

- Pure `lib/game/weekly.dart` (week id, twist, goals); twists are parameters passed to the game and spawner at `startRun`, not special cases scattered in the code.
