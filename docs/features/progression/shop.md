---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Shop

## Behavior

Coins earned in runs are spent in the shop, opened with a **SHOP** button on the menu. Two tabs: **Upgrades** and **Climbers**. The coin balance is always visible.

**Upgrades**: four tracks, 5 levels each. Costs per level: **300, 750, 1,500, 3,000, 6,000**.

| Track | Level 0 → 5 |
|---|---|
| Magnet time | 8, 10, 12, 14, 16, 18 s |
| Rocket time | 3.2, 3.7, 4.2, 4.7, 5.2, 5.7 s |
| Rocket fuel (coins to charge) | 25, 23, 21, 19, 17, 15 |
| Lucky finds (power-up spawns) | every >12, 11, 10, 9, 8, 7 rows; chance 25%, 28%, 31%, 34%, 37%, 40% |

Each track shows its level dots, what the next level gives ("10 s → 12 s") and the price; the buy button is disabled when coins are short, and shows MAX at level 5. Buying takes effect on the next run.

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

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

**Purpose:** "I have 1,240 coins. What can I get, and how close am I to the next thing?"

The shop is a full-screen overlay. The game world shows behind it, under the `scrim`.

```
SafeArea
[Top bar, 56: RoundIconButton 44 back "Back" (left) · OutlinedText 32 "SHOP" (centre) · CoinChip (right)]
12
[SegmentedTabs on a cream container, width = screen − 48: UPGRADES (bolt icon) · CLIMBERS (person icon)]
16
[The tab's content, scrolling, 24 side margins]
```

- The shop opens on UPGRADES.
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
- **Can't afford:** the disabled buy button, with a 13 w800 ink 60% caption under the card's text: "Need 120 more".
- **Level 5:** the button becomes a "MAX" chip (a `success` pill, 2 px ink border, ink 15 w900, no depth), and the next-level line shows only the current value.
- **Buying** (no confirm, because coins are earned in play and the price is on the button):
  - the coin chip counts down (300 ms);
  - the new level dot pops (scale 1.4→1, `elasticOut`, 400 ms);
  - the card's border flashes `uiGold` (300 ms);
  - a medium haptic and the `mission` sound.

### Climbers tab

```
[Preview: height clamp(screen × 0.26, 150, 260), full width; a brick wall tile (facade colour, radius 24, 3 px ink border) with a short ladder (2 rails, 4 rungs)
   and the focused climber drawn by the game's own climber painter at 2.2×, idling]
8
[Name: OutlinedText 26 cream]
4
[Only when there is one: 13 w800 cream on an ink 60% pill: "Or reach STRATOSPHERE to get it free"]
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
  - a medium haptic and the `mission` sound.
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

## Screens

(QA adds the screens as built.)

## How to test

- Unit tests: the cost table; spending refuses when coins are short and never goes negative; levels persist; the Astronaut unlocks on reaching STRATOSPHERE.
- Buy Magnet level 1, run, pick up a magnet: the HUD ring lasts 10 s.
- Buy and select a climber: the run uses its colours.
- Design: all four card states and all four bottom-button states, with 0, some and lots of coins. VoiceOver reads the price and state of each card.
- Design: on an iPhone SE the grid scrolls under the pinned button, and the preview is never shorter than 150 pt.

---

## Context for agents

- **Progress store:** `lib/services/progress_repository.dart`, one versioned JSON blob in SharedPreferences (`progress_v1`): coins (migrated once from the old `total_coins` key), upgrade levels, owned and selected climber, rank and missions, daily reward state, settings, tutorial done, player name, stats. Interface + SharedPreferences implementation + in-memory fake for tests.
- The game reads the upgrade levels and climber into fields at `startRun()`; nothing reads the store mid-run.
- Climber looks are data (a palette per climber) so the PNG art later replaces them without touching the game logic.
- Real-money items (Supporter Pack, premium climbers) are Part 2.
