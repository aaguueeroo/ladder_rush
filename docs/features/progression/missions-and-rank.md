---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-22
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
  - Jump 10 × s gaps (stretches of bare wall) in total (only offered on a building that has bare wall: from 100 m, so not the Corner House)
  - Duck 5 × s pigeons in total (only offered on a building that has pigeons: from 160 m, so not the Corner House or the Apartment Block)
  - Dodge 4 × s flower pots in total
  - Get 5 × s close calls in one run
  - Reach a ×3 combo (ranks 1–5) or ×5 (rank 6 and up) in one run
  - Trigger 2 rocket boosts in one run (only offered once the Rocket is unlocked)
  - Use 2 helmets in total
  - Reach a zone you've never reached, in a Weekly Climb (only offered while one is left)
  - Clear {n} buildings in total, n = 1 × s rounded, capped at 5 (building climbs)
  - Reach 75% of your current building in one climb (only offered while it isn't cleared)
  - Play 3 runs in total
  - Climb 1,500 × s m in total
- Never two missions of the same type at once. Missions don't progress during the tutorial.
- **Only what the current building has.** A mission about a hazard is offered only when that hazard can come on the current building, below its calm floors (the spawner's own rule). Missions already held stay as they are. Weekly Climb missions (a new zone, gusts, dark neon signs) keep their own rule: offered by the best zone reached in a Weekly Climb.

## Design

- **Weekly climb** ([[weekly-climb]]): weekly goal toasts share the toast slot's queue.
- **Achievements** ([[achievements]]): trophy toasts share the mission toast slot's queue.
- **Zone hazards** ([[zone-hazards]]): the toast slot also shows hint pills, which go first; two more mission types (gusts, dark neon signs).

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
  - the description, 13 w800 ink, up to 2 lines (it wraps instead of being cut), across the row's width;
  - under it (4 gap), a compact `ProgressBar` 64 wide, then 8 gap and the count, 13 w900 (beside the description there is no room in the pause well).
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
| buildings (clear buildings, reach 75% of the building) | `curtainA #E86A92` | apartment (the TROPHIES Buildings group's) |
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
[Footer: 15 w800 ink 70%, centred: "Finish all 3 for Rank 4 and" CoinIcon 16 "400"]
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
  - a Column with "Mission complete!" (15 w900 cream) over the description (13 w700 cream 80%, up to 2 lines: "Reach 75% of the Apartment Block in one climb" takes 2 on an iPhone SE);
  - at most screen − 48 wide. Two lines make it 17 taller; it still ends far above the climber (74% of the screen).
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

## Copy

English only. Heights: "612m". Coins over 999 take a comma. `{n}` is the mission's number after scaling; `{zone}` a zone name; `{building}` a building's name, with "the" before it. The player-facing word for a run is **climb**: "in one climb", never "in one run". Each mission ends in "in one climb" or "in total", so the player knows whether progress resets.

### Mission descriptions

The pool's wording for each type is in **bold**. The other column is there in case a type's scope changes; "—" means it doesn't make sense.

| Type | In one climb | In total | Limit |
|:--|:--|:--|:--|
| Height | **Reach {n}m in one climb** | Climb {n}m in total | 40 |
| Coins | **Collect {n} coins in one climb** | Collect {n} coins in total | 40 |
| Gaps | Jump {n} gaps in one climb | **Jump {n} gaps in total** | 40 |
| Pigeons | Duck {n} pigeons in one climb | **Duck {n} pigeons in total** | 40 |
| Flower pots | Dodge {n} flower pots in one climb | **Dodge {n} flower pots in total** | 40 |
| Close calls | **Get {n} close calls in one climb** | Get {n} close calls in total | 40 |
| Combo | **Reach a ×{n} combo in one climb** | — | 40 |
| Rocket | **Launch the rocket {n} times in one climb** | Launch the rocket {n} times in total | 40 |
| Helmets | Get saved by a helmet {n} times in one climb | **Get saved by a helmet {n} times in total** | 44 |
| New zone | **Reach {zone} in a Weekly Climb** (the next zone not reached yet, e.g. Reach SKYLINE in a Weekly Climb; longest: Reach SUNSET HEIGHTS in a Weekly Climb, 38) | — | 40 |
| Climbs | — | **Play {n} climbs in total** | 40 |
| Total height | — | **Climb {n}m in total** | 40 |
| Buildings cleared | — | **Clear {n} buildings in total** | 40 |
| Three quarters of the building | **Reach 75% of the {building} in one climb** (the current building, e.g. Reach 75% of the Grand Hotel in one climb; longest: Reach 75% of the Apartment Block in one climb, 45) | — | 46 |

**Singular** (when `{n}` is 1): Jump 1 gap · Duck 1 pigeon · Dodge 1 flower pot · Get 1 close call · Launch the rocket once · Get saved by a helmet once · Play 1 climb · Collect 1 coin · Clear 1 building in total.

**Screen reader:** the 75% mission reads "Reach 75 percent of the {building} in one climb" (labels never contain "%", as in [[buildings-and-stages]]). Its building name is the current one when the mission is shown, so the text changes when the player moves on: the mission is only offered while the building isn't cleared, and reaching the roof also reaches 75%, so it is always done before that happens.

### Mission rows

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Count | in progress | {done} / {goal} (e.g. 87 / 150) | 11 |
| Count | done | Done! | 6 |
| Screen reader: row | in progress | {description}, {done} of {goal} | |
| Screen reader: row | done | {description}, done | |

For the new-zone and 75% missions the count is 0 / 1 until it's done. For the buildings mission it counts buildings cleared since it was offered (1 / 3).

### Missions panel

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | MISSIONS | 12 |
| Rank line | always | Rank {n} Climber | 18 |
| Footer | not all done | Finish all 3 for Rank {next} and (coin icon) {coins} | 40 |
| Footer | all 3 done, rank-up waiting | All done! | 12 |
| Button | not all done | CLOSE | 12 |
| Button | rank-up waiting | RANK UP! | 12 |
| Screen reader: footer | not all done | Finish all 3 for Rank {next} and {coins} coins | |
| Screen reader: rank badge | | (excluded: the rank line says it) | |

### In-run toast

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | a mission is completed mid-climb | Mission complete! | 20 |
| Line under it | | {description} | 1 line |
| Screen reader announcement | | Mission complete! {description} | |

### Rank-up popup

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Badge | always | {n} | 3 |
| Title | always | RANK UP! | 10 |
| Line | always | You're now a Rank {n} Climber | 30 |
| Coins row | always | +{coins} | 6 |
| Caption | always | 3 new missions | 20 |
| Button | always | NICE! | 10 |
| Screen reader announcement | the popup opens | Rank up! You're now a Rank {n} Climber. {coins} coins. 3 new missions. | |

## Screens

![Missions panel](screens/missions-and-rank-missions-panel.png)

Missions panel. iPhone 18 Pro, iOS simulator.

![Rank-up popup](screens/missions-and-rank-rank-up.png)

Rank-up popup. iPhone 18 Pro, iOS simulator.


## How to test

- Unit tests: the generator never gives duplicate types, scales and caps correctly; the tracker resets one-run progress and keeps total progress; all 3 done → rank up, coins, 3 new missions.
- Play: complete "Jump 10 gaps in total" across runs; the toast and the game-over bar show it.
- Design: the full and compact rows in progress and done, at 1.0× and 1.6× text. The toast never covers the climber and doesn't wait for a banner.
- Design: "Reach 75% of the Apartment Block in one climb" in the in-run toast on an iPhone SE (2 lines, nothing cut, above the climber) and in the compact row (2 lines); the buildings missions use the pink building tile.
- Design: the rank-up popup's coins fly into a visible coin chip.

---

## Context for agents

- **Hazard missions follow the building through `MissionGenerator.canMeet`**, which asks the building's `BuildingCourse` (`pigeonsAt`, `gapsAt` at its highest row, under `rowsEnd`), the same rules the spawner places by. Don't copy the heights into the missions: they would drift from the spawner. The new-zone mission isn't filtered by the building: it only counts in a Weekly Climb (building climbs keep the zone at 0).
- Pure Dart in `lib/game/missions.dart`: `MissionGenerator(Random)` and `MissionTracker` with `check(RunStats)` (the game calls it whenever a stat changes; returns the newly completed) and `onRunEnd(RunStats)`. Reading stats instead of separate events keeps one source of truth.
- Completions reach the UI as `MissionCompleted` on `game.events`; the text is `missionDescription()` in `lib/ui/mission_copy.dart`. The pause screen reads `game.missions` (this climb's progress).
- The rank-up is claimed and banked by the game at run end (`RunResult.rankUp`), so it can't be lost if the app closes on the game-over screen; `ProgressStore.claimRankUp()` exists for the menu path.
- `RunStats` lives on the game and resets in `startRun()`: jumps over gaps, pigeons ducked, pots dodged, close calls, max combo, boosts, helmets used, coins, meters, zone index.
- State persists in the progress store (see [[shop]]).
