---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: in-progress
updated: 2026-12-19
---

# Leaderboards

## Behavior

- **MY BEST:** the top 10 climbs on this phone, with names; a building climb's row also names its building and stage ("Grand Hotel · Stage 2"), a weekly one says Weekly.
- **World leaderboard:** the Weekly Climb's endless height, as since Phase 1. A second, optional platform leaderboard **Highest stage** (score = (stage − 1) × 5 + buildings cleared in it) is submitted on every clear when its ID is set in `lib/services/game_services_config.dart`; empty ID, nothing is sent.
- **WORLD:** Game Center (iOS) / Google Play Games (Android) top 10 plus the player's own rank, and SEE ALL for the platform screen. Signs in at launch once the menu is idle; a SIGN IN button when signed out. Setup steps: `docs/LEADERBOARD_SETUP.md`.
- The WORLD tab is hidden while the world leaderboard isn't configured (no store IDs yet).
- The list area has a fixed height, so switching tabs doesn't move anything; loading shows skeleton rows; the player's own row is highlighted in gold.
- Lines across the building mark your best ("YOUR BEST", gold, with a small waving flag) and the leaderboard heights.

## Design

- **Achievements** ([[achievements]]): a trophies row between the list area and the bottom buttons opens TROPHIES.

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
- **MY BEST, empty:** centred in the list area, a flag icon (40, ink 40%) over "No climbs yet. Your best climbs show up here." (15 w800).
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

## Copy

English only. Heights: "612m". `{n}` marks a number. The menu button that opens this dialog is **SCORES** ([[menu]]). The sign-in texts name the player's own platform: Game Center on iOS, Google Play Games on Android.

### Dialog

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | TOP CLIMBERS | 16 |
| Tab | WORLD configured | WORLD | 10 |
| Tab | always | MY BEST | 10 |
| Button | WORLD, signed in | SEE ALL | 10 |
| Button | always | CLOSE | 10 |
| Row | each entry | {rank} · {name} · {n}m (as the existing row lays them out) | name 14 |
| Screen reader: row | | {rank}, {name}, {n} meters | |
| Screen reader: your row | | {rank}, {name}, {n} meters, you | |
| Screen reader: "···" row | | (excluded) | |
| Screen reader: loading | skeleton rows | Loading scores | |
| Screen reader: tabs | | World, tab 1 of 2 / My best, tab 2 of 2 (the platform adds "tab" and the position) | |

### States

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| MY BEST, empty | no climbs on this phone | No climbs yet. Your best climbs show up here. | 2 lines |
| WORLD, signed out, iOS | | Sign in to Game Center to see the best Weekly Climbs in the world. | 3 lines |
| WORLD, signed out, Android | | Sign in to Google Play Games to see the best Weekly Climbs in the world. | 3 lines |
| Button | signed out | SIGN IN | 10 |
| WORLD, no connection | loading fails | Can't load world scores right now. Check your connection and try again. | 3 lines |
| WORLD, no scores | the list comes back empty | No world scores yet. Do a Weekly Climb and be the first. | 3 lines |
| Button | no connection or no scores | TRY AGAIN | 10 |

### Building markers

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Your best line | a best exists | YOUR BEST | 10 |
| Leaderboard line | each on-phone top-10 height | {name} (the existing pill) | 14 |

## Screens

![Top climbers (this phone)](screens/leaderboards-leaderboard.png)

Top climbers (this phone). iPhone 18 Pro, iOS simulator.


## How to test

- Without store IDs: only MY BEST shows.
- Switching tabs doesn't change the dialog's size.
- Design: skeleton rows instead of a spinner while loading. Your row is gold and VoiceOver says "you". The YOUR BEST line has its flag.

---

## Context for agents

- Lives in `lib/services/online_leaderboard.dart` (interface + games_services implementation + offline fake) and `lib/ui/leaderboard_sheet.dart`.
