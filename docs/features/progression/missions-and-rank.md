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

## Design

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

### Mission row (shared)

There are two sizes, built from the same data.

- **Full** (missions panel):
  - a `creamDeep` well, radius 18, 12 padding, at least 72 tall;
  - an icon tile: a 44 circle, 2 px ink border, the category's tint, ink icon 24;
  - 12 gap;
  - a Column with the description (15 w800 ink, up to 2 lines; it says "in one run" or "in total"), then 6 gap, then a `ProgressBar` (12) with its "87 / 150" count.
- **Compact** (pause and game over):
  - 36 tall, no well of its own (it sits inside the screen's well);
  - an icon tile 24;
  - the description, 13 w800 ink, 1 line, ellipsized (2 lines at large text);
  - a compact `ProgressBar` 64 wide;
  - the count, 13 w900.
- **Done state, both sizes:**
  - the row's background is `successSoft`;
  - the icon tile is `success` with a check;
  - the bar is full in `success`;
  - the count is replaced by "Done!" (13 w900 ink).

**Category tints and icons**

| Category | Tint | Icon |
|---|---|---|
| height (one run or total) | `#4FA9E8` | flag / stairs |
| coins | `uiGold` | `CoinIcon` |
| moves (jumps, ducks, pots, close calls, combo) | `uiAccent` | north / south / warning / bolt / local_fire |
| power-ups (rocket, helmet) | `curtainC #8E7DD8` | rocket_launch / shield |
| zones | `curtainB #7BC6A4` | landscape |
| runs played | `ledge #EAD9BF` | replay |

### Missions panel (from the menu)

**Purpose:** "What do I have to do next, and what do I get?"

```
AppDialog
[Title, ink w900 26: "MISSIONS"]
4
[Row, centred: rank badge (a 28 uiGold circle, 2 px ink border, the number 15 w900) · "Rank 3 Climber" (17 w900)]
16
[3 full mission rows, 10 apart]
16
[Footer: 15 w800 ink 70%, centred: "Finish all 3 to reach Rank 4 · +400" with a CoinIcon 16]
16
[CLOSE: ChunkyButton, uiInk, full width]
```

When all 3 are done and a rank-up is waiting, the footer reads "All done!" and the button becomes RANK UP! (`uiAccent`, big, pulsing at 1.2 s). It opens the rank-up popup.

### In-run toast "Mission complete!"

- **Where:** its own slot, 60 under the HUD's top row, centred. It never covers the climber and never queues behind a banner.
- **Look:**
  - an ink pill at 90%, radius 20, padding 10/16;
  - a 24 `success` check tile;
  - 8 gap;
  - a Column with "Mission complete!" (15 w900 cream) over the description (13 w700 cream 80%, 1 line).
- **Motion:**
  - it slides down 16 and fades in (200 ms `easeOut`);
  - it holds for 1.6 s;
  - it fades out (200 ms);
  - `mission` and a medium haptic play.
- **Two missions at once:** they show one after the other.

### Rank-up popup

```
AppDialog (scrim; shows over game over or the menu)
[Rank badge: a 96 uiGold circle, 3 px ink border, the number as OutlinedText 48 white]
12
[OutlinedText 40 uiGold: "RANK UP!"]
8
[17 w800 ink: "You're now a Rank 4 Climber"]
12
[Coins row: CoinIcon 22 + "+400" (20 w900)]
4
[13 w700 ink 60%: "3 new missions"]
20
[NICE!: ChunkyButton big, uiAccent, full width]
```

- **Opening:**
  - the badge pops (scale 0→1, `elasticOut`, 500 ms);
  - confetti, the same as on game over;
  - `rank_up` and a medium haptic.
- **NICE!, or a tap on the scrim:**
  - `CoinFly` flies from the coins row to the visible coin chip (the game over coins row, or the menu chip);
  - the popup fades out (150 ms) as the coins land.
- **Reduce motion:** no pop, no confetti.
- **Accessibility:** it announces "Rank up. You're now Rank 4. 400 coins. 3 new missions."

## Screens

(QA adds the screens as built.)

## How to test

- Unit tests: the generator never gives duplicate types, scales and caps correctly; the tracker resets one-run progress and keeps total progress; all 3 done → rank up, coins, 3 new missions.
- Play: complete "Jump 10 missing rungs" across runs; the toast and the game-over bar show it.
- Design: the full and compact rows in progress and done, at 1.0× and 1.6× text. The toast never covers the climber and doesn't wait for a banner.
- Design: the rank-up popup's coins fly into a visible coin chip.

---

## Context for agents

- Pure Dart in `lib/game/missions.dart`: `MissionGenerator(Random)` and `MissionTracker` with `onEvent(type, amount)` (called from coin pickups, close calls, dodges, power-ups) and `onRunEnd(RunStats)`.
- `RunStats` lives on the game and resets in `startRun()`: jumps over gaps, pigeons ducked, pots dodged, close calls, max combo, boosts, helmets used, coins, meters, zone index.
- State persists in the progress store (see [[shop]]).
