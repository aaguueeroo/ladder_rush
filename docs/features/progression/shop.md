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
- **While the Rocket is locked:** no boost meter in the HUD, coins don't charge it, the rocket missions aren't offered and the rocket trophy can only be earned in a Weekly Climb.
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
- The GEAR tab is what was the Upgrades tab below, with the line "Yours for good, on every building." on top.
- Switching tabs cross-fades the content (150 ms).
- Opening and closing: the shop slides up 24 and fades (280 ms `easeOutCubic`); it closes with a 200 ms fade.

### Upgrades tab

Four cards, 12 apart: Magnet time, Rocket time, Rocket fuel, Lucky finds. Each card is cream with a 3 px ink border, radius 18 and 16 padding.

```
[Icon tile: 52 circle, 2 px ink border, tinted fill (magnet: magnetRed 25% on cream; rocket time: flame 25%; fuel: uiGold 35%; lucky: success 25%), ink icon 28]
12
[Column: name, 17 w900 ink
         6
         level dots: 5 dots, 12 pt, 6 gap, 2 px ink border; owned levels uiGold, the rest creamDeep
         6
         next level, 15 w800 ink 70%: "10 s → 12 s"  ·  "25 → 23 coins"  ·  "25% → 28% chance"]
12
[Buy: ChunkyButton (normal size), uiGold, ink label: CoinIcon 16 + "750"]
```

**States**
- **Can't afford:** the disabled buy button, with a 13 w800 ink 60% caption under the card's text: "Need 120 more". The caption's line is kept on every card while any card shows it (and on none when all are affordable or maxed), and the buy button (or MAX) is 120 wide on every card, its price scaled down to fit, so all cards are the same size.
- **Level 5:** the button becomes a "MAX" chip (a `success` pill, 2 px ink border, ink 15 w900, no depth), and the next-level line shows only the current value.
- **Buying** (no confirm, because coins are earned in play and the price is on the button):
  - the coin chip counts down (300 ms);
  - the new level dot pops (scale 1.4→1, `elasticOut`, 400 ms);
  - the card's border flashes `uiGold` (300 ms);
  - a medium haptic and the `buy` sound.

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
- Upgrade card: "Magnet time, level 1 of 5, next 12 seconds, buy for 750 coins".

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

### Upgrades tab

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name | | Magnet time | 16 |
| Description (not shown in Part 1) | | Pull in coins for longer. | 36 |
| Next level | levels 0–4 | {now} s → {next} s (8 s → 10 s … 16 s → 18 s) | 16 |
| At max | level 5 | 18 s | 16 |
| Name | | Rocket time | 16 |
| Description | | Fly the rocket for longer. | 36 |
| Next level | levels 0–4 | {now} s → {next} s (3.2 s → 3.7 s … 5.2 s → 5.7 s) | 16 |
| At max | level 5 | 5.7 s | 16 |
| Name | | Rocket fuel | 16 |
| Description | | Fewer coins to charge the rocket. | 36 |
| Next level | levels 0–4 | {now} → {next} coins (25 → 23 coins) | 16 |
| At max | level 5 | 15 coins | 16 |
| Name | | Lucky finds | 16 |
| Description | | Find power-ups more often. | 36 |
| Next level | levels 0–4 | {now}% → {next}% (25% → 28%) | 16 |
| At max | level 5 | 40% | 16 |
| Buy button | levels 0–4 | (coin icon) {price} | 7 |
| Caption | can't afford | Need {n} more | 18 |
| Max chip | level 5 | MAX | 4 |
| Screen reader: card | can buy | {name}, level {n} of 5, next {value}, buy for {price} coins | |
| Screen reader: card | can't afford | {name}, level {n} of 5, next {value}, buy for {price} coins, dimmed, need {n} more | |
| Screen reader: card | level 5 | {name}, level 5 of 5, {value}, maxed out | |
| Screen reader: {value} per track | | Magnet and Rocket time: {n} seconds; Rocket fuel: {n} coins to charge; Lucky finds: {n} percent chance of power-ups | |
| Screen reader announcement: bought | | {name}, level {n} | |

Lucky finds shows only the chance in the card: it is the number players feel, and the row interval doesn't fit at 15 px. The description says what both do.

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

---

## Context for agents

- **Progress store:** `lib/services/progress_repository.dart`, one versioned JSON blob in SharedPreferences (`progress_v1`): coins (migrated once from the old `total_coins` key), upgrade levels, owned and selected climber, rank and missions, daily reward state, settings, tutorial done, player name, stats. Interface + SharedPreferences implementation + in-memory fake for tests.
- The game reads the upgrade levels and climber into fields at `startRun()` (`game.tuning`, `player.look`); nothing reads the store mid-run.
- The rules are pure on `Progress` (`lib/game/progress.dart`); the screens call `ProgressStore` (`buyUpgrade`, `buyClimber`, `selectClimber`, `markUnlocksSeen`) and listen to it (it is a `ValueListenable<Progress>`). A purchase before the store has loaded is refused rather than queued, so a stale balance can never buy.
- Climber looks are data (a palette per climber) so the PNG art later replaces them without touching the game logic.
- Real-money items (Supporter Pack, premium climbers) are Part 2.
