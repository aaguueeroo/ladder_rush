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

**Rows.** The existing `ScoreRow` (17 w800). Medal colours stay for ranks 1–3.

**MY BEST rows name the place:** under the name, the place in the secondary text colour (ink 60%): a building climb on two lines, the building name (13 w800) and under it "Stage 2" (12 w800), so a long name like "Apartment Block" is never cut; a weekly one on one line, "Weekly Climb" (13 w800). Each line ellipsizes only at large text. The height stays on the right, vertically centred on the lines. The row is 66 tall with a building (52 for a Weekly Climb) instead of 40 (padding 4 as today). A row saved before buildings existed has no place line and stays 40. WORLD rows are unchanged (one line). The skeleton rows stay 40 (they show only on WORLD).

```
[rank 28] 12 [Column: "Julia" 17 w800 ink
                     "Apartment Block" 13 w800 ink 60%
                     "Stage 10" 12 w800 ink 60%]                 ......   [612m 17 w900]
```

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
- **Large text:** the rows grow and the list scrolls; the dialog's height never changes. Each place line stays one line and ellipsizes (the screen reader says it in full).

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
- Phase 3: MY BEST rows get the place line ([[buildings-and-stages]]).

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
| Row, where | MY BEST, a building climb | {building} over Stage {stage} (Grand Hotel / Stage 2, two lines) | 15 per line |
| Row, where | MY BEST, a weekly climb | Weekly Climb | 26 |
| Row, where | MY BEST, a climb saved before buildings existed | (none: the row shows as before) | |
| Screen reader: row | | {rank}, {name}, {n} meters | |
| Screen reader: row, MY BEST | building / weekly | {rank}, {name}, {n} meters, {building}, Stage {stage} / {rank}, {name}, {n} meters, Weekly Climb | |
| Screen reader: your row | | {rank}, {name}, {n} meters, you (in MY BEST, ", you" goes after the place) | |
| Screen reader: "···" row | | (excluded) | |
| Screen reader: loading | skeleton rows | Loading scores | |
| Screen reader: tabs | | World, tab 1 of 2 / My best, tab 2 of 2 (the platform adds "tab" and the position) | |

Longest place: "Apartment Block" (15) over "Stage 10". "Weekly Climb" in full, as the mode is called everywhere else, not "Weekly". A height means little without its building (612m on the Sky Palace is 77%, the Corner House has no 612m), so the place is part of the row, not a detail.

### Platform leaderboards (Game Center, Play Games)

Set in App Store Connect and the Play Console (`docs/LEADERBOARD_SETUP.md`), not in the app. The world leaderboard keeps its name.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name, second leaderboard | its ID is set | Buildings Cleared | 32 |
| Score unit (Game Center formatter suffix; Play Games "Numeric", no unit) | | building / buildings | 16 |
| Description (Play Console) | | Every building you've cleared, across all stages. Stage 2's Corner House is your 6th. | 200 |

"Buildings Cleared" and not "Highest stage": the score is (stage − 1) × 5 + buildings cleared, so a player on Stage 2's Apartment Block shows 6, which under "Highest stage" reads as Stage 6. Under "Buildings Cleared", 6 is simply true. The code may keep calling it the highest-stage board.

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
- Design: MY BEST with building, weekly and old climbs mixed: building rows show "Grand Hotel · Stage 2" under the name (52 tall), weekly rows "Weekly Climb", old rows one line; "Apartment Block · Stage 10" fits an iPhone SE beside the height; at 1.6× it ellipsizes; your row stays gold on two lines.

---

## Context for agents

- Lives in `lib/services/online_leaderboard.dart` (interface + games_services implementation + offline fake) and `lib/ui/leaderboard_sheet.dart`.
