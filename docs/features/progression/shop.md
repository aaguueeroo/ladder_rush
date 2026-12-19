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

## How to test

- Unit tests: the cost table; spending refuses when coins are short and never goes negative; levels persist; the Astronaut unlocks on reaching STRATOSPHERE.
- Buy Magnet level 1, run, pick up a magnet: the HUD ring lasts 10 s.
- Buy and select a climber: the run uses its colours.

---

## Context for agents

- **Progress store:** `lib/services/progress_repository.dart`, one versioned JSON blob in SharedPreferences (`progress_v1`): coins (migrated once from the old `total_coins` key), upgrade levels, owned and selected climber, rank and missions, daily reward state, settings, tutorial done, player name, stats. Interface + SharedPreferences implementation + in-memory fake for tests.
- The game reads the upgrade levels and climber into fields at `startRun()`; nothing reads the store mid-run.
- Climber looks are data (a palette per climber) so the PNG art later replaces them without touching the game logic.
- Real-money items (Supporter Pack, premium climbers) are Part 2.
