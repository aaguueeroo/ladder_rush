---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Daily reward

## Behavior

- The first time the menu opens on a new day (device date), a popup shows a **7-day streak calendar**: **50, 100, 150, 200, 300, 400, 750** coins, today's day highlighted, past days ticked. "Claim" adds the coins with a coin burst.
- Claiming on the day after the last claim moves the streak on; after day 7 it starts again at day 1. Missing a day or more resets the streak to day 1. Nothing already earned is ever taken away.
- A clock moved backwards counts as the same day (no reward, no reset).
- The popup shows once per day; it never interrupts a run. No notifications in Part 1.

## How to test

- Unit tests with an injected clock: same day (no popup), next day (streak +1), two days later (back to day 1), day 7 → day 1, clock backwards (no reward, no reset).
- Fresh install: the popup shows on the first menu; claim; reopen the app the same day: no popup.

---

## Context for agents

- The date logic is pure and takes a clock, so it is tested without waiting for days.
- State (`dailyDay`, `dailyLastClaim`) lives in the progress store (see [[shop]]).
