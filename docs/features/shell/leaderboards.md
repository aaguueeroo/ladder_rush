---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Leaderboards

## Behavior

- **MY BEST:** the top 10 runs on this phone, with names.
- **WORLD:** Game Center (iOS) / Google Play Games (Android) top 10 plus the player's own rank, and SEE ALL for the platform screen. Signs in at launch once the menu is idle; a SIGN IN button when signed out. Setup steps: `docs/LEADERBOARD_SETUP.md`.
- The WORLD tab is hidden while the world leaderboard isn't configured (no store IDs yet).
- The list area has a fixed height, so switching tabs doesn't move anything; loading shows skeleton rows; the player's own row is highlighted in gold.
- Lines across the building mark your best ("YOUR BEST", gold, with a small waving flag) and the leaderboard heights.

## How to test

- Without store IDs: only MY BEST shows.
- Switching tabs doesn't change the dialog's size.

---

## Context for agents

- Lives in `lib/services/online_leaderboard.dart` (interface + games_services implementation + offline fake) and `lib/ui/leaderboard_sheet.dart`.
