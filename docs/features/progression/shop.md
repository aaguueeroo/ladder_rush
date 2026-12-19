---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: in-progress
updated: 2026-12-19
---

# Shop

## Behavior

Coins earned in climbs are spent in the shop, opened with a **SHOP** button on the menu. Three tabs: **SKILLS** (this building only, see [[building-skills]]), **GEAR** (kept for ever, on every building) and **CLIMBERS**. The coin balance is always visible.

**Gear** (was Upgrades). Costs per level, for the levelled tracks: **300, 750, 1,500, 3,000, 6,000**.

| Gear | Available | Level 0 → 5 |
|---|---|---|
| Magnet time | from the start | 8, 10, 12, 14, 16, 18 s |
| Lucky finds (power-up spawns) | from the start | every >12, 11, 10, 9, 8, 7 rows; chance 25%, 28%, 31%, 34%, 37%, 40% |
| **Rocket** | unlocked by clearing Stage 1 | — (the unlock itself) |
| Rocket time | once the Rocket is unlocked | 3.2, 3.7, 4.2, 4.7, 5.2, 5.7 s |
| Rocket recharge (coins to charge; was Rocket fuel) | once the Rocket is unlocked | 25, 23, 21, 19, 17, 15 |
| **Spare helmet** | unlocked by clearing Stage 2 | — (start every climb with a helmet) |
| **Glider** | unlocked by clearing Stage 3 | level 1: one glide per climb; level 2 (6,000 coins): two |

- **Locked gear** shows as a card with a padlock and what unlocks it ("Clear Stage 1 to unlock"); the Rocket time and Rocket recharge cards stay hidden until the Rocket is unlocked.
- **While the Rocket is locked:** no boost meter in the HUD, coins don't charge it, the rocket missions aren't offered, and a rocket power-up turns up as a helmet instead (there is no rocket trophy).
- **Weekly Climb:** gear applies there too, except that the rocket always works in the Weekly Climb (at the player's levels, level 0 when still locked), so every twist, Rocket Week included, is the same for everyone.
- **Existing saves:** Rocket time and Rocket fuel levels already bought are kept and apply once the Rocket is unlocked (and in the Weekly Climb). Nobody starts with the Rocket unlocked.
- Each track shows its level dots, what the next level gives ("10 s → 12 s") and the price; the buy button is disabled when coins are short, and shows MAX at the top level. Buying takes effect on the next climb.

**Climbers** (cosmetic only, colour variants of the code-drawn climber):

| Climber | Price | Look |
|---|---|---|
| Builder | free (default) | orange shirt, blue overalls |
| Window Washer | 1,000 | teal shirt, grey overalls, cap |
| Firefighter | 2,500 | red jacket, yellow stripes, helmet look |
| Night Owl | 5,000 | dark purple hoodie, black pants |
| Astronaut | 10,000, or free once you reach STRATOSPHERE | white suit, gold visor |

Tap a locked climber to see it and its price; buy, then it's selected. Tap an owned one to select it. The selected climber is used in runs and shown on the menu.

**Economy target:** a typical early run (~300 m) earns roughly 100–150 coins including close calls, zones and missions, so the first upgrade is affordable around run 3. In debug builds the run end prints coins per meter.

## Design

- **Building skills** ([[building-skills]]): a SKILLS tab first, and the shop opens on it; UPGRADES is renamed GEAR, with a tab line on top; three tabs. Skills never light the SHOP dot.
- **Stages and gear** ([[buildings-and-stages]]): the GEAR tab gets the Rocket, Spare helmet and Glider (locked, unlocked and levelled cards), Rocket fuel is Rocket recharge, and a new gear lights the SHOP dot and opens the shop on GEAR once.

> Part 2 changes the Climbers tab: the Supporter Pack card and the Gold Climber card are designed in [[supporter-pack]].

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

**Purpose:** "I have 1,240 coins. What can I get, and how close am I to the next thing?"

The shop is a full-screen overlay. The game world shows behind it, under the `scrim`.

```
SafeArea
[Top bar, 56: RoundIconButton 44 back "Back" (left) · OutlinedText 32 "SHOP" (centre) · CoinChip (right)]
12
[SegmentedTabs on a cream container, width = screen − 48: SKILLS (fitness icon) · GEAR (bolt icon) · CLIMBERS (person icon)]
16
[The tab's content, scrolling, 24 side margins]
```

- The shop opens on SKILLS ([[building-skills]]); the store screenshots' showcase opens on CLIMBERS.
- The GEAR tab (below) was the Upgrades tab; it has the line "Yours for good, on every building." on top.
- Switching tabs cross-fades the content (150 ms).
- Opening and closing: the shop slides up 24 and fades (280 ms `easeOutCubic`); it closes with a 200 ms fade.

### GEAR tab

**Purpose:** "What makes every climb better for good, and what will clearing a stage give me?" The tab reads top to bottom as the order gear opens in: what can be bought now first, what's coming at the bottom.

```
[Tab line (building-skills): "Yours for good, on every building."]
12
[Gear cards, 12 apart, in this order:]
  Magnet time            levelled card
  Lucky finds            levelled card
  Rocket                 locked card → unlocked card
    Rocket time          levelled card (only once the Rocket is unlocked)
    Rocket recharge      levelled card (only once the Rocket is unlocked)
  Spare helmet           locked card → unlocked card
  Glider                 locked card → levelled card with 2 dots
24 + bottom safe area
```

Every card is the same shell: cream, 3 px ink border, radius 18, 16 padding; an icon tile on the left, a text column, and a 120-wide slot on the right (the buy button, MAX, OWNED or the locked chip), so the cards line up.

**Icon tiles** (52 circle, 2 px ink border, tinted fill, ink icon 28):

| Gear | Tint | Icon |
|---|---|---|
| Magnet time | `magnetRed` 25% on cream | the magnet (`MagnetIcon`) |
| Lucky finds | `success` 25% | `Icons.auto_awesome_rounded` |
| Rocket | `flame` 25% | `Icons.rocket_launch_rounded` |
| Rocket time | `flame` 25% | `Icons.timer_rounded` (was the rocket: the Rocket card has it now) |
| Rocket recharge | `uiGold` 35% | `Icons.battery_charging_full_rounded` (was the fuel pump: it charges, it isn't fuel) |
| Spare helmet | `helmet` 25% | `Icons.shield_rounded` (the HUD's helmet badge) |
| Glider | `skyDayTop` 25% | `Icons.paragliding_rounded` |

**Levelled card** (Magnet time, Lucky finds, Rocket time, Rocket recharge, Glider):

```
[Icon tile 52]
12
[Column: name, 17 w900 ink
         6
         level dots: one per level (5, or 2 for the Glider), 12 pt, 6 gap, 2 px ink border; owned levels uiGold, the rest creamDeep
         6
         next level, 15 w800 ink 70%: "10 s → 12 s" · "25 → 23 coins" · "25% → 28%" · "1 → 2 glides a climb"]
12
[Buy: ChunkyButton (normal), uiGold, ink label: CoinIcon 16 + "750", 120 wide]
```

- The Glider's card also has its line (13 w800 ink 70%, up to 2 lines) between the name and the dots: it is the only levelled gear whose name doesn't say what it does.

**Unlocked card** (Rocket, Spare helmet: no levels):

```
[Icon tile 52, with a 20 success check badge at its top-right (2 px ink), as a climber in use]
12
[Column: name 17 w900 ink · 4 · the line, 13 w800 ink 70%, up to 2 lines]
12
[OWNED chip: the MAX chip's look (success pill, 2 px ink, 15 w900 ink, no depth), 120 wide]
```

**Locked card** (Rocket, Spare helmet, Glider before their stage):

```
[Icon tile 52: creamDeep fill, the icon in ink at 30%; a 20 padlock badge (locked circle, 2 px ink, ink padlock 12) at its bottom-right]
12
[Column: name 17 w900 ink 60%
         4
         Row: padlock 14 ink · 4 · "Clear Stage 1 to unlock" 13 w900 ink
         4 (the next one to open only)
         compact ProgressBar 8, as wide as the column, of the stage's buildings cleared, with "3/5" (13 w900)
         4 (Rocket only)
         caption 13 w800 ink 60%: "Already yours in Weekly Climbs."]
12
[Locked chip: a 120-wide pill, locked fill, 2 px ink, no depth: padlock 14 + "STAGE 1" 13 w900 ink]
```

- The card's fill is `creamDeep` (not cream) and has no depth: it reads as "not yet" from across the screen. The state is told by the padlocks and the words, never by the fill alone.
- **Only the gear of the stage being climbed** shows the progress bar (the next thing to open); later ones show only their line, so the tab doesn't fill with bars that don't move.
- **Tap a locked card:** its padlock badge shakes (±8°, two cycles, 300 ms) and a light haptic; nothing else (the card already says what opens it).

**States**
- **Can't afford** (levelled cards): the disabled buy button and the "Need 120 more" caption under the card's text. The caption's line is kept on every levelled card while any of them shows it (and on none when all are affordable or maxed), so the levelled cards are the same size; the buy button (or MAX) is 120 wide, its price scaled down to fit.
- **At max** (level 5, the Glider's level 2): the MAX chip; the next-level line shows only the current value.
- **Buying** (no confirm, because coins are earned in play and the price is on the button): the coin chip counts down (300 ms); the new level dot pops (scale 1.4→1, `elasticOut`, 400 ms); the card's border flashes `uiGold` (300 ms); a medium haptic and `buy`.
- **New gear, not yet seen** (just unlocked by a stage clear): the SHOP dot lights on the menu (gear does light it; skills don't); the shop opens on **GEAR** this once (not SKILLS), scrolled so the new card is in view; the card has the "NEW" ribbon (as a new trophy: accent pill, 13 w900 white with ink stroke, overlapping the top edge by 10). For the Rocket, its two levelled cards slide in under it (fade and 12 up, 60 ms apart). Leaving the tab clears the dot and the ribbon. Reduce motion: no slide.
- **Existing saves** with Rocket time or recharge levels: their dots show those levels as soon as the cards appear.
- **Large text (1.6×):** the cards grow taller; names, prices and the chips' words scale down to fit; the locked line wraps to 2 lines.
- **First launch:** two levelled cards and three locked cards; the Rocket's has the progress bar at 0/5.

**Accessibility:** each card is one element with the Copy's label (levelled, unlocked or locked); the NEW ribbon is read first ("New."); the padlock and check badges are excluded (the label says them).

### Climbers tab

```
[Preview: height clamp(screen × 0.26, 150, 260), full width; a brick wall tile (facade colour, radius 24, 3 px ink border) with one climbing window (the run's window at the preview's scale: lit `glassLit` glass
   52 × 88 with its mullion cross, cream frame 64 × 100, lintel and sill 68 × 7, the 50% ink under-stroke; no curtains),
   centred, its centre 6 below the climber's, so the raised hand grips the frame's top bar; clipped by the tile when taller,
   and the focused climber drawn by the game's own climber painter at 2.2×, idling]
8
[Name: OutlinedText 26 cream]
4
[Only when there is one: 13 w800 cream on an ink 60% pill: "Or reach STRATOSPHERE in a Weekly Climb"]
16
[Grid: 3 columns, 12 gap; cards with a 0.8 aspect ratio, cream, 3 px ink border, radius 18:
   a thumbnail (the climber's top half, 1.2×) in a creamDeep circle 72
   6
   the name, 13 w900 ink, scaled down to fit
   4
   the status line]
[pinned bottom bar, 16 above the safe area: the action button, full width − 48]
```

**Card states.** None of them relies on colour alone: each has an icon or a word.

| State | Look |
|---|---|
| In use | a 4 px `uiGold` border instead of ink; a `success` check badge (24, 2 px ink border) at the top-right, offset (-6, -6); status "In use" (13 w800 ink 60%) |
| Owned | status "Owned" |
| Locked, affordable | full-colour thumbnail; status is a price chip (`uiGold` pill, 2 px ink border, `CoinIcon` 14 + "1,000", 13 w900 ink) |
| Locked, can't afford | thumbnail as an ink silhouette at 35%; price chip in `locked` with ink text and a padlock (12) |
| Focused (the one in the preview) | lifted 4 pt with an ink shadow (offset 0, 4) |

When the shop opens, the climber in use is the focused one.

**Bottom action.** It depends on the focused climber:

| Focused climber | Button |
|---|---|
| owned, not in use | SELECT (`uiAccent`) |
| in use | IN USE (disabled) |
| affordable | BUY · 1,000 (`uiGold`, ink label, `CoinIcon`) |
| not affordable | NEED 1,240 MORE (disabled) |

In Part 2 a "Get coins" button stacks under it, and the grid's bottom padding already leaves room for it.

**Interactions**
- **Tap a card:** focuses it. The preview cross-fades (200 ms) and the action button changes.
- **BUY:**
  - `CoinFly` runs in reverse, from the coin chip to the card;
  - the chip counts down;
  - the card plays an unlock burst (16 debris pieces in gold and cream, and a scale of 1→1.12→1, `elasticOut`, 400 ms);
  - the climber becomes the one in use, and the preview climber jumps (the run's squash and stretch);
  - a medium haptic and the `buy` sound.
- **SELECT:** the check badge moves to the new card (150 ms fade) and the preview climber jumps.
- **Astronaut unlocked by reaching STRATOSPHERE:**
  - a `Toast`, "Astronaut unlocked!", on the next menu;
  - the SHOP dot appears.

**States**
- **Large text:** the cards keep their aspect ratio, and the names and price chips scale down to fit.
- **Short screens:** the content scrolls under the pinned button.

**Accessibility**
- Card: "Firefighter, 2,500 coins, locked", or "Builder, in use".
- Gear card: "Magnet time, level 1 of 5, next 12 seconds, buy for 750 coins" (all labels in Copy).

## Copy

English only. Coins over 999 take a comma ("1,000"). `{n}` marks a number. Seconds are written "10 s" with a space, as the spec does; whole seconds drop the ".0".

### Top bar and tabs

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | SHOP | 10 |
| Screen reader: back | | Back | |
| Tab | always | SKILLS ([[building-skills]]) | 10 |
| Tab | always | GEAR (was UPGRADES) | 10 |
| Tab | always | CLIMBERS | 10 |

### GEAR tab

Was the Upgrades tab. The line on top of the tab is in [[building-skills]] ("Yours for good, on every building."). Card order: Magnet time, Lucky finds, Rocket, Rocket time, Rocket recharge, Spare helmet, Glider (the order they open in). Rocket time and Rocket recharge are hidden while the Rocket is locked.

**Levelled gear** (5 levels):

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name | | Magnet time | 16 |
| Description (not shown) | | Pull in coins for longer. | 36 |
| Next level | levels 0–4 | {now} s → {next} s (8 s → 10 s … 16 s → 18 s) | 16 |
| At max | level 5 | 18 s | 16 |
| Name | | Lucky finds | 16 |
| Description (not shown) | | Find power-ups more often. | 36 |
| Next level | levels 0–4 | {now}% → {next}% (25% → 28%) | 16 |
| At max | level 5 | 40% | 16 |
| Name | the Rocket is unlocked | Rocket time | 16 |
| Description (not shown) | | Fly the rocket for longer. | 36 |
| Next level | levels 0–4 | {now} s → {next} s (3.2 s → 3.7 s … 5.2 s → 5.7 s) | 16 |
| At max | level 5 | 5.7 s | 16 |
| Name | the Rocket is unlocked | Rocket recharge (was Rocket fuel) | 16 |
| Description (not shown) | | Fewer coins to charge the rocket. | 36 |
| Next level | levels 0–4 | {now} → {next} coins (25 → 23 coins) | 16 |
| At max | level 5 | 15 coins | 16 |

**Unlocked gear** (no levels, except the Glider's second):

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name | | Rocket | 16 |
| Line | unlocked | Coins charge it, then it blasts you up the wall. | 52, 2 lines |
| Name | | Spare helmet | 16 |
| Line | unlocked | Start every climb with a helmet on. | 52, 2 lines |
| Name | | Glider | 16 |
| Line | unlocked | Once a climb, a hit sends you gliding back to the wall. | 56, 2 lines |
| Next level | Glider level 1 | 1 → 2 glides a climb | 20 |
| At max | Glider level 2 | 2 glides a climb | 20 |
| Line | Glider level 2 (instead of the one above) | A hit sends you gliding back to the wall, twice a climb. | 56, 2 lines |
| Owned chip | Rocket, Spare helmet (in the buy button's place, the MAX chip's look) | OWNED | 6 |

**Locked gear:**

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Line | Rocket, locked (in the line's place, with the padlock) | Clear Stage 1 to unlock | 28 |
| Caption | Rocket, locked, under the line | Already yours in Weekly Climbs. | 36 |
| Line | Spare helmet, locked | Clear Stage 2 to unlock | 28 |
| Line | Glider, locked | Clear Stage 3 to unlock | 28 |

A locked card shows its name too: the player sees what's coming. The Rocket's caption is true because the rocket always works in the Weekly Climb, at level 0 until it's unlocked; without it, a player who has just flown a rocket in a Weekly Climb would read "locked" as a mistake.

**Every gear card:**

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Buy button | can level up | (coin icon) {price} | 7 |
| Caption | can't afford | Need {n} more | 18 |
| Max chip | levelled gear at level 5, Glider at level 2 | MAX | 4 |
| Screen reader: card | can buy | {name}, level {n} of {max}, next {value}, buy for {price} coins | |
| Screen reader: card | can't afford | {name}, level {n} of {max}, next {value}, buy for {price} coins, dimmed, need {n} more | |
| Screen reader: card | at max | {name}, level {max} of {max}, {value}, maxed out | |
| Screen reader: card | Rocket or Spare helmet, unlocked | {name}, owned. {line} | |
| Locked chip | locked gear | STAGE {n} | 8 |
| Screen reader: card | locked | {name}, locked. Clear Stage {n} to unlock. (the Rocket adds: Already yours in Weekly Climbs.) | |
| Screen reader: {value} per track | | Magnet time and Rocket time: {n} seconds; Rocket recharge: {n} coins to charge; Lucky finds: {n} percent chance of power-ups; Glider: {n} glides a climb (1 glide a climb) | |
| Screen reader announcement: bought | | {name}, level {n} | |

`{max}` is 5, or 2 for the Glider. Lucky finds shows only the chance in the card: it is the number players feel, and the row interval doesn't fit at 15 px. The description says what both do. "Rocket recharge" and not "Rocket fuel": the level lowers the coins it takes to charge, and "more fuel" read as a longer flight, which is Rocket time. Existing levels of Rocket fuel carry over to Rocket recharge as they are.

**Descriptions and flavour lines:** the flavour line goes in the Climbers preview as a 13 w800 cream line under the climber's name (the Astronaut pill, when shown, goes under it). Upgrade descriptions are not shown in Part 1: the next-level line says what the upgrade does.

### Climbers tab

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name | | Builder | 14 |
| Flavour line | | Built half this city. Now climbing it. | 40 |
| Name | | Window Washer | 14 |
| Flavour line | | Knows every window on the block. | 40 |
| Name | | Firefighter | 14 |
| Flavour line | | Runs toward trouble, then climbs past it. | 40 |
| Name | | Night Owl | 14 |
| Flavour line | | Does the best climbing after dark. | 40 |
| Name | | Astronaut | 14 |
| Flavour line | | Thinks the sky is only the warm-up. | 40 |
| Preview pill | Astronaut, locked | Or reach STRATOSPHERE in a Weekly Climb | 40 |
| Card status | in use | In use | 10 |
| Card status | owned | Owned | 10 |
| Price chip | locked | (coin icon) {price} | 7 |
| Bottom button | owned, not in use | SELECT | 16 |
| Bottom button | in use | IN USE | 16 |
| Bottom button | locked, affordable | BUY (coin icon) {price} | 16 |
| Bottom button | locked, can't afford | NEED {n} MORE | 16 |
| Toast | Astronaut unlocked by reaching STRATOSPHERE (on the next menu) | Astronaut unlocked! | 30 |
| Screen reader: card | in use / owned | {name}, in use / {name}, owned | |
| Screen reader: card | locked | {name}, {price} coins, locked | |
| Screen reader: Astronaut card | locked | Astronaut, 10,000 coins or reach Stratosphere in a Weekly Climb, locked | |
| Screen reader: BUY | | Buy {name} for {price} coins | |
| Screen reader: NEED MORE | | Need {n} more coins, dimmed | |
| Screen reader: SELECT | | Select {name} | |
| Screen reader announcement: bought or selected | | {name} in use | |

## Screens

![Upgrades tab, with coins short](screens/shop-shop-upgrades.png)

Upgrades tab, with coins short. iPhone 18 Pro, iOS simulator.

![Climbers tab](screens/shop-shop-climbers.png)

Climbers tab. iPhone 18 Pro, iOS simulator.


## How to test

- Unit tests: the cost table; spending refuses when coins are short and never goes negative; levels persist; the Astronaut unlocks on reaching STRATOSPHERE.
- Buy Magnet level 1, run, pick up a magnet: the HUD ring lasts 10 s.
- Buy and select a climber: the run uses its colours.
- Design: all four card states and all four bottom-button states, with 0, some and lots of coins. VoiceOver reads the price and state of each card.
- Design: on an iPhone SE the grid scrolls under the pinned button, and the preview is never shorter than 150 pt.
- Design, GEAR: on a new save, Magnet and Lucky levelled, then three locked cards (Rocket with "Clear Stage 1 to unlock", its 0/5 bar and the Weekly caption; Spare helmet and Glider with their line only); told apart from levelled cards in greyscale (padlocks, words, flat creamDeep fill). After `STAGE=2` (Rocket unlocked): the SHOP dot, the shop opens on GEAR with NEW on the Rocket and Rocket time and recharge sliding in; the Rocket's OWNED chip. Glider at 0, 1 and 2 levels (2 dots, MAX). Every card's right slot 120 wide; at 1.6× on an SE nothing is cut. Tap a locked card: the padlock shakes.

---

## Context for agents

- **Progress store:** `lib/services/progress_repository.dart`, one versioned JSON blob in SharedPreferences (`progress_v1`): coins (migrated once from the old `total_coins` key), upgrade levels, owned and selected climber, rank and missions, daily reward state, settings, tutorial done, player name, stats. Interface + SharedPreferences implementation + in-memory fake for tests.
- The game reads the upgrade levels and climber into fields at `startRun()` (`game.tuning`, `player.look`); nothing reads the store mid-run.
- The rules are pure on `Progress` (`lib/game/progress.dart`); the screens call `ProgressStore` (`buyUpgrade`, `buyClimber`, `selectClimber`, `markUnlocksSeen`) and listen to it (it is a `ValueListenable<Progress>`). A purchase before the store has loaded is refused rather than queued, so a stale balance can never buy.
- Climber looks are data (a palette per climber) so the PNG art later replaces them without touching the game logic.
- Real-money items (Supporter Pack, premium climbers) are Part 2.
- **Gear is derived, not stored:** `Progress.gear` comes from `stage` (cleared stages unlock it, `Gear.stage` in `lib/game/stage_rewards.dart`), so a save can never hold gear its stage doesn't allow; `stageRewardsClaimed` only guards the coins paid once. `RunTuning.forLevels(upgrades, gear:, weekly:)` is the one place that turns levels and gear into a climb's numbers.
- **The Glider is an `UpgradeTrack`** with one level to buy (`kGliderMaxLevel` 2 shown, level 1 owned with the gear): `maxGearLevel` counts it at its own top, so "Max out any gear" needs either a track at 5 or the Glider at level 2.
