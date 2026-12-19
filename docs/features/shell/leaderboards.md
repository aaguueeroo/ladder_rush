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

## Design

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

**Purpose:** "How do I compare?" Your own row is found at once.

```
AppDialog
[Title, ink w900 26: "TOP CLIMBERS"]
12
[SegmentedTabs: WORLD (globe) · MY BEST (flag)  (the row is hidden when WORLD is hidden)]
12
[List area: fixed height = min(420, screen height × 0.5), scrolls inside]
16
[Row: SEE ALL (uiGold, only on WORLD while signed in) · CLOSE (uiInk)]
```

**Rows.** The existing `_Row` (17 w800). Medal colours stay for ranks 1–3.

**Your own row:**
- `uiGold` at 35%, a 2 px ink border, radius 12;
- the rank circle in white with ink text.
- The gold fill is not the only signal: the screen reader appends ", you".

**States**
- **Loading:** 6 skeleton rows, 40 tall, 6 apart. Each is a `creamDeep` rounded bar (radius 12) with a 28 circle on the left. Together they pulse (alpha 0.6↔1, 1.2 s); with reduce motion they don't move. No spinner.
- **MY BEST, empty:** centred in the list area, a flag icon (40, ink 40%) over "No climbs yet. Be the first one up!" (15 w800).
- **WORLD, signed out:** a globe icon (40) over the sign-in message, then a SIGN IN button (`uiAccent`).
- **WORLD, no scores or no connection:** a cloud-off icon (40) over the message, then TRY AGAIN (`uiGold`).
- **You, below the top 10:** the existing "···" row, then your row, highlighted.
- **Large text:** the rows grow and the list scrolls; the dialog's height never changes.

**Interactions**
- Switching tabs cross-fades the list (150 ms). The dialog's size stays the same.
- The dialog uses the shared dialog motion.

**Markers on the building**
- **The label pills** get a 2 px ink outline.
- **The "YOUR BEST" line** ends at the right edge of the wall with a small flag:
  - an ink pole, 2 × 24;
  - a `uiGold` triangle, 14 × 10, with a 1.5 ink outline;
  - the flag waves (skewY ±2° at 1 Hz).

### Changes to existing screens

- The leaderboard dialog: a fixed list height, skeletons instead of the spinner, the gold "you" row, the tab renamed MY BEST, and the WORLD tab hidden while it isn't configured.
- The building markers: outlined pills and the waving flag on the YOUR BEST line.

## Screens

(QA adds the screens as built.)

## How to test

- Without store IDs: only MY BEST shows.
- Switching tabs doesn't change the dialog's size.
- Design: skeleton rows instead of a spinner while loading. Your row is gold and VoiceOver says "you". The YOUR BEST line has its flag.

---

## Context for agents

- Lives in `lib/services/online_leaderboard.dart` (interface + games_services implementation + offline fake) and `lib/ui/leaderboard_sheet.dart`.
