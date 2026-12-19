---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: in-progress
updated: 2026-12-19
---

# Achievements

## Behavior

Long-term goals that last beyond missions, shown in a **TROPHIES** screen (from the menu's Scores dialog and from Settings → Stats) and mirrored to Game Center / Play Games achievements when they are configured.

- **32 achievements** in 5 groups, each with a coin reward (paid once, when unlocked):
  - **Height:** reach 100 m (50), 250 m (100), 500 m (200), 1,000 m (400), 2,000 m (800), 3,000 m (1,500).
  - **Buildings:** clear the Corner House (50), Apartment Block (100), Office Tower (200), Grand Hotel (400), Sky Palace (800), in any stage; clear Stage 1 (1,000), Stage 2 (2,000), Stage 3 (3,000).
  - **Zones** (Weekly Climb): reach DOWNTOWN (50), SKYLINE (100), SUNSET HEIGHTS (200), NIGHT TOWER (400), STRATOSPHERE (800).
  - **Skill:** 10 close calls in one climb (200), a ×5 combo (300), 500 m without a helmet (300), 1,000 m without picking up a power-up (500), duck 100 pigeons in total (200), jump 250 gaps in total (200).
  - **Dedication:** 10 climbs (50), 100 climbs (300), a 7-day daily streak (300), Rank 10 (500), own every coin climber (1,000), collect 10,000 coins in total (500), max an upgrade (300).
- Unlocking mid-climb: a small toast like the mission toast ("Trophy unlocked! After Dark · +400"), and the coins go to the climb's breakdown under "Trophies".
- The TROPHIES screen: a grid of badges, locked ones as silhouettes with their goal and progress bar, unlocked ones in colour with the date.
- Achievements already earned by past progress (best height, rank, stats) unlock on first launch after the update, with one summary popup ("You already earned 6 trophies!") and their coins.
- Platform achievements: IDs in `lib/services/game_services_config.dart`; reported when signed in, with progress for the "in total" ones; empty IDs skip reporting.

## Design

Phone only, portrait. The shared tokens and widgets are in [[menu]] (Shared design system). Weekly badges, which live in the same screen, are designed in [[weekly-climb]].

### The trophy medallion (shared)

One drawing, used in the toast (24), the grid (56), the detail (96) and the backfill popup (44).

- A circle with a 3 px ink border (2 px under 40), filled with its **group tint**, a white highlight arc in its top-left quarter (`uiCream` at 45%, 3/10 of the radius wide), and the group's icon in ink at half the diameter.
- **Locked:** `creamDeep` fill, no highlight, the icon in ink at 30% (a silhouette), and a 16 padlock badge (`locked` circle, ink padlock) at the bottom-right, from 56 up.

| Group | Tint | Icon |
|---|---|---|
| Height | `#4FA9E8` (`skyDayTop`) | `Icons.flag_rounded` |
| Buildings | `curtainA #E86A92` | `Icons.apartment_rounded`; the three stage trophies wear their season's icon instead (`Icons.wb_sunny_rounded`, `Icons.eco_rounded`, `Icons.ac_unit_rounded`: [[buildings-and-stages]], Season identity) |
| Zones | `curtainB #7BC6A4` | `Icons.landscape_rounded` |
| Skill | `uiAccent #FF5A36` | `Icons.bolt_rounded` |
| Dedication | `curtainC #8E7DD8` | `Icons.favorite_rounded` |

The same tints as the mission categories ([[missions-and-rank]]), so "blue flag = height" means the same thing in both places (the buildings missions use the Buildings tint and icon). Ink on `curtainA` is 5.1:1. The star stays reserved for the Supporter Pack ([[supporter-pack]]).

### Trophy toast (mid-climb)

**Purpose:** "I just earned something", without taking the eyes off the wall.

- **Where and motion:** the mission toast's slot and motion ([[missions-and-rank]]): 60 under the HUD's top row, slide down 16 and fade in 200 ms, hold 1.6 s, fade out 200 ms. It shares that slot's queue (hint pills from [[zone-hazards]] first, then toasts in order).
- **Look:** the same ink pill, with the 24 medallion in colour instead of the check tile; then "Trophy unlocked!" (15 w900 cream) over "{name} · +{coins}" (13 w700 cream 85%, with a `CoinIcon` 13).
- **Sound and haptic:** `mission` at a higher pitch (1.2×) and a medium haptic.
- **Coins:** added to the climb's coins at once; the game-over breakdown shows them as "{n} from trophies".
- **Unlocked outside a climb** (a rank-up on game over, the daily streak, a purchase in the shop): the same pill as a `Toast` at the bottom, 24 above the safe area, over whatever is on screen; coins go straight to the balance with the coin chip's bump.

### Where TROPHIES is entered

| Where | Entry |
|---|---|
| **Scores** dialog ([[leaderboards]]) | a trophies row between the list area and the bottom buttons, 16 above them |
| **Settings → Stats** ([[settings-and-sound]]) | a row at the end of the STATS well, after HOW YOU FELL |
| **Backfill popup** | its "See trophies" text button |

- **The trophies row** (both places): 56 tall, full width, cream, 3 px ink border, radius 18, `ChunkyButton` press (depth 4): the 32 medallion of the latest unlocked trophy (or a locked one if none) · 12 · "Trophies" 17 w900 ink · spacer · "8 / 24" 15 w900 ink 70% · chevron 20.
- **A new trophy not yet seen** adds a `NotificationDot` to that row and to the menu's SCORES button ([[menu]]); opening TROPHIES clears it. Screen reader: "Scores, new trophy".

### TROPHIES screen

**Purpose:** "What have I earned, and what's the next one I can get?"

A full-screen overlay like the shop ([[shop]]): the game world under the `scrim`, the same open and close motion.

```
SafeArea
[Top bar, 56: RoundIconButton 44 back "Back" · OutlinedText 32 "TROPHIES" · StatChip: trophy icon 18 + "8 / 24"]
12
[Scrolling content, 24 side margins:]
  [Group header: "HEIGHT" 15 w900 cream, letter spacing 1.5 · spacer · "3 / 6" 13 w900 cream 70%]
  8
  [Grid, 2 columns, 12 gap: trophy cards]
  24
  [... BUILDINGS, ZONES, SKILL, DEDICATION, then WEEKLY BADGES ([[weekly-climb]]), then STAGE BADGES ...]
  24 + bottom safe area
```

- **Order inside a group:** unlocked first, newest first; then locked, closest to done first (highest progress share), then in the list's order. So the top of each group is what you have, and right after it is what's next.
- **Group order:** HEIGHT, BUILDINGS, ZONES, SKILL, DEDICATION, WEEKLY BADGES, STAGE BADGES (the last only once a stage badge exists). BUILDINGS comes second because it is the main climb's group now; ZONES is the Weekly Climb's.

**Trophy card** (2 columns: (screen − 48 − 12) / 2 wide, at least 156 on an iPhone SE; height from content; cream, 3 px ink border, radius 18, 12 padding; content centred):

```
[Medallion 56]
8
[Name: 15 w900 ink, up to 2 lines, centred]
4
[Goal: 13 w700 ink 70%, up to 3 lines, centred]
8
[Footer, one of:]
   unlocked:  13 w800 ink 60%: "12 Dec 2026"
   locked, measurable: compact ProgressBar (8) full width + "612 / 1,000m" 13 w900
   locked, one-climb skill goal: reward chip only
[Reward chip, locked only: uiGold pill, 2 px ink border, CoinIcon 14 + "400", 13 w900 ink]
```

**Card states.** None relies on colour alone.

| State | Look |
|---|---|
| Unlocked | medallion in colour; name in ink; footer is the date |
| New (unlocked since TROPHIES was last opened) | as Unlocked, plus a "NEW" ribbon (accent pill, 13 w900 white with ink stroke) overlapping the top edge by 10, like the daily "TODAY" ribbon; it pops in once (scale 0→1, `elasticOut`, 300 ms, after the stagger) |
| Locked | locked medallion; name in ink 60%; goal in full ink 70% (it's the thing to read); progress bar where there is one; reward chip |

- **Measurable goals** (they get a bar): heights (from the best climb), buildings (0 / 1), stages (the buildings cleared in it, n / 5), zones (0 / 1), 100 pigeons, 250 gaps, climbs, the 7-day streak (current streak / 7), Rank 10 (rank / 10), every coin climber (owned / 5, the free Builder included), 10,000 coins (coins earned in total), max an upgrade (the highest upgrade level / 5).
- **One-climb skill goals** (10 close calls, ×5 combo, 500 m without a helmet, 1,000 m without a power-up) have no bar: they reset every climb, and a bar of "best ever" would read as progress that isn't kept.
- **Content stagger:** cards fade in 60 ms apart per row on open (none with reduce motion).
- **Tap a card:** the trophy detail dialog.

**Trophy detail** (an `AppDialog`, small):
```
[Medallion 96 (locked or unlocked)]
12
[Name: ink w900 26, centred]
4
[Goal: 15 w800 ink 70%, centred]
16
[Unlocked: "Unlocked 12 Dec 2026" 15 w800 ink + coins row "CoinIcon +400 earned" 15 w900]
[Locked: ProgressBar 12 with count (when measurable) + reward row "CoinIcon 400 when unlocked"]
20
[CLOSE: ChunkyButton, uiInk, full width]
```
It exists so the grid can stay short while anyone can read every detail at large text.

**States of the screen**
- **None unlocked yet:** every card locked; the top bar chip reads "0 / 24". No empty-state message: the locked grid is itself the list of things to do.
- **Everything unlocked:** the top bar chip turns `uiGold` with ink text.
- **Large text (1.6×):** the cards grow; names wrap to 2 lines and goals to 3, then ellipsize; the detail dialog shows the rest.
- **Loading:** none (the progress store is in memory).

**Accessibility**
- Each card is one control: "{name}. {goal}. Unlocked {date}." or "{name}. {goal}. Locked, {progress}. {coins} coins." (Copy).
- Group headers are headings, with their count.
- The NEW ribbon is read as "New" at the start of the card's label.

### Stage badges in TROPHIES

The last group, "STAGE BADGES", after WEEKLY BADGES, shown from the first stage badge (Stage 4); not counted in the top bar's total, as weekly badges.

- **Badge:** a shield, 56 wide and 64 tall (flat top with 8 radius corners, sides curving to a point at the bottom), 3 px ink border, filled with the stage's season **badge colour** ([[buildings-and-stages]], Season identity: autumn `leafOrange`, winter `snowBlue`, rainy night `rainIndigo`), the medallion's white highlight on its top-left, the stage number in OutlinedText 26 white (stroke 4), and the season's icon 14 ink in a 22 cream circle (2 px ink) overlapping its bottom point. A shield and not the weekly hexagon, so the two kinds never mix up, even in greyscale.
- **Card:** the weekly badges' 3-column grid card: the shield, then the badge name (13 w900 ink, 1 line, scaled down to fit), then the date (13 w700 ink 60%).
- **The next one, not earned yet:** always the first card: the shield in `creamDeep` with an ink 30% number and no highlight, the goal (Copy) in place of the date, and a compact `ProgressBar` 8 of the stage's buildings cleared with "2/5". So the group always shows what's next.
- **Order:** the next one first, then earned badges newest first.
- **The 88 shield** on the stage reward card ([[buildings-and-stages]]) is the same drawing.
- **Accessibility:** each card is one element (Copy); the icon circle is excluded.

### Backfill popup (first launch after the update)

**Purpose:** "Oh nice, I already have some", and the coins, in one tap.

**When:** once, on the first menu after the update, after the consent form ([[rewarded-ads]]) and before the daily reward ([[daily-reward]]); only if at least 1 trophy was unlocked from past progress. Never before the tutorial is done (a new player has none to backfill anyway).

```
AppDialog, celebration
confetti (the game-over confetti), 1.2 s
[OutlinedText 32 uiGold, stroke 5: "TROPHIES ARE HERE!" (scaled down to fit, 2 lines at most)]
4
[15 w800 ink 70%: "You already earned 6 trophies!"]
16
[Row of medallions 44, 8 gap, centred, at most 5; with more, the 5th is an ink circle "+3" (15 w900 cream)]
16
[Coins row, centred: CoinIcon 22 + "+1,150" (20 w900 ink)]
20
[COLLECT: ChunkyButton big, uiAccent, full width]
8
[Text button 44: "See trophies"]
```

- **Opening:** the medallions pop in one after the other (scale 0→1, `elasticOut`, 300 ms, 80 ms apart) with the `mission` sound per medallion at a rising pitch; reduce motion: they fade in together.
- **COLLECT** (or the scrim, or Android back: nothing is ever lost): `CoinFly` from the coins row to the menu's `CoinChip`, and the popup fades out (150 ms) as the coins land, as the rank-up popup does.
- **See trophies:** the coins are collected the same way first, then TROPHIES opens.
- **Accessibility:** it announces "Trophies are here! You already earned 6 trophies. 1,150 coins."

### Platform achievements

Game Center and Play Games show their own banners when an achievement is reported. Nothing to design; ours shows first, and the platform's follows when it does.

### Changes to existing screens

- **Scores dialog** ([[leaderboards]]): the trophies row above the bottom buttons; the list area's fixed height stays.
- **Settings stats** ([[settings-and-sound]]): the trophies row at the end.
- **Menu** ([[menu]]): the SCORES dot can mean "new trophy".
- **Game over** ([[game-over-and-retry]]): the breakdown part "{n} from trophies".
- **Mission toast slot** ([[missions-and-rank]]): trophy toasts share its queue.
- **Phase 3:** the BUILDINGS group (second) and the STAGE BADGES group (last) in TROPHIES.

## Copy

English only, final. Heights "612m". Coins over 999 take a comma. Trophy names are title case (they are names); goals are sentences without a full stop. Dates are day, short month, year ("12 Dec 2026"); the screen reader gets the full month ("12 December 2026").

### The 32 trophies

| Group | Name | Goal (shown on the card) | Coins |
|:--|:--|:--|:--|
| Height | First Steps | Reach 100m in one climb | 50 |
| Height | Getting Somewhere | Reach 250m in one climb | 100 |
| Height | High Five Hundred | Reach 500m in one climb | 200 |
| Height | Kilometre Club | Reach 1,000m in one climb | 400 |
| Height | Cloud Hopper | Reach 2,000m in one climb | 800 |
| Height | Sky's No Limit | Reach 3,000m in one climb | 1,500 |
| Buildings | Housewarming | Clear the Corner House | 50 |
| Buildings | Block Party | Clear the Apartment Block | 100 |
| Buildings | Promoted to the Roof | Clear the Office Tower | 200 |
| Buildings | Penthouse Suite | Clear the Grand Hotel | 400 |
| Buildings | Top of the City | Clear the Sky Palace | 800 |
| Buildings | Summer in the City | Clear Stage 1 | 1,000 |
| Buildings | Sweater Weather | Clear Stage 2 | 2,000 |
| Buildings | Snow Problem | Clear Stage 3 | 3,000 |
| Zones | City Slicker | Reach DOWNTOWN in a Weekly Climb | 50 |
| Zones | Skyline Spotter | Reach SKYLINE in a Weekly Climb | 100 |
| Zones | Golden Hour | Reach SUNSET HEIGHTS in a Weekly Climb | 200 |
| Zones | After Dark | Reach NIGHT TOWER in a Weekly Climb | 400 |
| Zones | Space Cadet | Reach the STRATOSPHERE in a Weekly Climb | 800 |
| Skill | Living Dangerously | Get 10 close calls in one climb | 200 |
| Skill | On Fire | Reach a ×5 combo | 300 |
| Skill | Helmet? What Helmet? | Reach 500m in one climb without picking up a helmet | 300 |
| Skill | Bare Hands | Reach 1,000m in one climb without picking up a power-up | 500 |
| Skill | Pigeon Whisperer | Duck 100 pigeons in total | 200 |
| Skill | Mind the Gap | Jump 250 gaps in total | 200 |
| Dedication | Warming Up | Play 10 climbs | 50 |
| Dedication | Wall Regular | Play 100 climbs | 300 |
| Dedication | Every Single Day | Claim the daily reward 7 days in a row | 300 |
| Dedication | Seasoned Climber | Reach Rank 10 | 500 |
| Dedication | Full Crew | Own every climber you can buy with coins | 1,000 |
| Dedication | Coin Collector | Collect 10,000 coins in total | 500 |
| Dedication | Maxed Out | Max out any gear | 300 |

Limits: name 22, goal 60 (3 lines on the card). "After Dark", not "Night Owl", because Night Owl is already a climber. "Own every climber you can buy with coins" leaves out the Gold Climber, which coins can't buy. "Max out any gear" (was "any upgrade"): the shop's Upgrades are now GEAR ([[shop]]); skills don't count, they start again on each building.

**Buildings group.** The building goals don't say "in any stage": a clear on any stage counts, and "Clear the Corner House" is already true of every one. Each name plays on its building (a house, a block, an office, a hotel's top suite, the city's top) or its stage's season (summer, autumn sweaters, winter snow). "Summer in the City" also tells the player that Stage 1 has a season, before they see Autumn. None of the names says "ladder", "level" or "fall". Measurable: a building is 0 / 1; a stage is the buildings cleared in it, {n} / 5 (the stage being climbed; 5 / 5 once past it).

### Stage badges

Stage 4 and later give a badge instead of a trophy ([[buildings-and-stages]]). They sit in their own group after WEEKLY BADGES and, like weekly badges, aren't counted in the trophies total.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Group header | at least one stage badge | STAGE BADGES | 16 |
| Badge name | | Stage {n} (Stage 5) | 12 |
| Badge goal | | Clear Stage {n} | 20 |
| Badge progress (next badge only) | | {n}/5 | 4 |
| Card footer | | {d} {Mon} {yyyy} | 12 |
| Screen reader: badge | | Stage {n} badge. Clear Stage {n}. Unlocked {d} {Month} {yyyy}. | |

### Toast and entry rows

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Toast, line 1 | a trophy unlocks | Trophy unlocked! | 20 |
| Toast, line 2 | | {name} · +{coins} | 36 |
| Breakdown part (game over) | trophy coins above 0 | {n} from trophies | |
| Entry row | Scores dialog, Settings | Trophies | 14 |
| Entry row count | | {unlocked} / 32 (weekly and stage badges aren't counted: there is no total) | 7 |
| Screen reader: toast | | Trophy unlocked! {name}, {coins} coins | |
| Screen reader: entry row | no dot / dot | Trophies, {n} of 32 / Trophies, {n} of 32, new trophy | |
| Screen reader: SCORES on the menu, dot | | Scores, new trophy | |

### TROPHIES screen

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | TROPHIES | 12 |
| Top bar chip | always | {n} / 32 | 7 |
| Group header | | HEIGHT / BUILDINGS / ZONES / SKILL / DEDICATION / WEEKLY BADGES / STAGE BADGES | 16 |
| Group count | | {n} / {total} | 7 |
| Card footer | unlocked | {d} {Mon} {yyyy} (12 Dec 2026) | 12 |
| Card footer | locked, height | {best} / {goal}m (612 / 1,000m) | 14 |
| Card footer | locked, other counts | {n} / {goal} (37 / 100) | 14 |
| Ribbon | new | NEW | 4 |
| Screen reader: back | | Back | |
| Screen reader: top bar chip | | {n} of 32 trophies | |
| Screen reader: group header | | {Group}, {n} of {total} | |
| Screen reader: card | unlocked | {name}. {goal}. Unlocked {d} {Month} {yyyy}. | |
| Screen reader: card | new | New. {name}. {goal}. Unlocked {d} {Month} {yyyy}. | |
| Screen reader: card | locked, measurable | {name}. {goal}. Locked, {n} of {goal}. {coins} coins. | |
| Screen reader: card | locked, one-climb goal | {name}. {goal}. Locked. {coins} coins. | |

Screen readers read "×5" as "times 5": the goal "Reach a ×5 combo" is spoken as "Reach a times 5 combo".

### Trophy detail

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Unlocked line | unlocked | Unlocked {d} {Mon} {yyyy} | 24 |
| Coins line | unlocked | +{coins} earned (coin icon) | 16 |
| Coins line | locked | {coins} when unlocked (coin icon) | 22 |
| Button | always | CLOSE | 12 |

### Backfill popup

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | once, after the update | TROPHIES ARE HERE! | 20 |
| Body | 1 / many | You already earned 1 trophy! / You already earned {n} trophies! | 36 |
| More chip | more than 5 | +{n} | 3 |
| Coins row | | +{coins} | 7 |
| Main button | | COLLECT | 12 |
| Text button | | See trophies | 14 |
| Screen reader announcement | | Trophies are here! You already earned {n} trophies. {coins} coins. | |

## Screens

![TROPHIES, HEIGHT group with NEW ribbons and a locked card](screens/achievements-01-trophies.png)

TROPHIES, HEIGHT group with NEW ribbons and a locked card. iPhone 18 Pro, iOS simulator.

![Trophy detail of a locked trophy](screens/achievements-02-detail.png)

Trophy detail of a locked trophy. iPhone 18 Pro, iOS simulator.

![Backfill popup on the first launch after the update](screens/achievements-03-backfill.png)

Backfill popup on the first launch after the update. iPhone 18 Pro, iOS simulator.

![Trophy toast mid-climb](screens/achievements-04-toast.png)

Trophy toast mid-climb. iPhone 18 Pro, iOS simulator.


## How to test

- Unit tests: each achievement's condition from RunStats / progress; paid once; backfill on update; platform report skipped without IDs.
- Simulator: `START_METERS=990` → cross 1,000 m → toast and coins; TROPHIES shows it unlocked with the date.
- Design: the trophy toast shares the mission toast slot and waits behind a hint pill; out of a climb it shows as a bottom toast.
- Design: TROPHIES: groups in order, unlocked first (newest first), then locked by progress; NEW ribbons once; locked cards show the goal, progress where measurable, and the reward. The detail dialog opens on tap.
- Design: at 1.6× text on an iPhone SE nothing is cut; names and goals ellipsize and the detail shows them in full. VoiceOver reads each card as one sentence.
- Design: the backfill popup shows once, after the consent form and before the daily reward, and COLLECT flies the coins to the menu chip. No popup when nothing was backfilled.
- Design: the trophies row in the Scores dialog and in Settings → Stats; the dot on SCORES for a new trophy clears when TROPHIES opens.
- Design, Phase 3: BUILDINGS is the second group, pink with the building icon and the season icons on the three stage trophies; a stage trophy's bar counts the stage's buildings (n / 5). After `STAGE=5` (Stage 4 cleared) STAGE BADGES shows last: the next badge first, locked with its 2/5 bar, then the earned shields; shields and weekly hexagons told apart in greyscale; the top bar total stays "/ 32".

---

## Context for agents

- Pure Dart `lib/game/achievements.dart` (definitions + evaluator over `Progress` and `RunStats`); state in the progress store.
- **One-climb skill goals have no progress bar** on purpose: a "best ever" bar would look like kept progress.
- **Backfill once per new trophy set:** `backfilledTrophies` stores how many trophies existed at the last backfill (saves before stages read as 24); the menu backfills again while it is below `kTrophyCount`, so trophies added later unlock from past progress too. Raise nothing by hand: adding a `Trophy` value is enough.
- The medallion tints match the mission categories; the star is reserved for the Supporter Pack.
- **Trophy coins are never doubled:** the game-over ×2 doubles `RunResult.doubleableCoins` (the climb's coins without its trophies).
- **Lifetime pigeons and gaps** are counted from this version on (`PlayStats`); the backfill can't know older ones. A climb banked mid-way (the app going to the background) adds only what it hadn't banked yet.
- **Who pays:** an unlock inside a climb goes through the game (toast, coins in the climb); any other change to the progress store is checked by the store itself after the backfill, paid to the balance and sent on `trophiesUnlocked` for the bottom toast.
