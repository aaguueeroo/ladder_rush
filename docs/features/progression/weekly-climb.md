---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Weekly climb

## Behavior

A reason to come back every week, without a server.

- **Every week (Monday 00:00 local time) a new Weekly Climb:** the same building for everyone that week (the spawner is seeded from the ISO year and week), plus one **twist** from a rotating list of 6:
  1. **Pigeon Parade:** twice the pigeons, pigeon close calls pay double.
  2. **Gold Rush:** 50% more coins.
  3. **Rocket Week:** the rocket charges with 15 coins.
  4. **Pot Luck:** more flower pots, a helmet every 300 m.
  5. **Night Shift:** the night sky from the start.
  6. **Windy Week:** gusts from 0 m (after zone hazards exist; otherwise skipped in the rotation).
- Entered from a **WEEKLY** tile on the menu (the twist's colour and icon, and the weekly goals done), which opens the weekly dialog (name of the twist, days left, your weekly best, the goals) with CLIMB WEEKLY. PLAY AGAIN after a weekly climb starts another one. It plays like a normal climb and counts for missions, stats and the normal best.
- **Weekly goals:** reach 300 m → 300 coins, 600 m → 600 coins, 1,000 m → a weekly badge (collected in TROPHIES, one per week, e.g. "Week 52 · 2026"). Each paid once per week.
- **Weekly best** is shown on the card and on game over ("Weekly best: 412m"). If a second store leaderboard is configured (`weeklyLeaderboardId`), the weekly best is also submitted there with a weekly time scope; otherwise it stays on the phone.
- Changing the phone's clock: the week follows the clock (no server), but each week's rewards can only be claimed once, and going back to an old week pays nothing new.

## Design

Phone only, portrait. The shared tokens and widgets are in [[menu]] (Shared design system); trophies and their screen are in [[achievements]].

### Twists: icon and colour

Each twist has one icon and one tint, used on the menu tile, the weekly dialog, the HUD chip, the start banner and its weekly badge, so the week has a face.

| Twist | Tint | Icon (ink unless noted) |
|---|---|---|
| Pigeon Parade | `pigeon #8D96A8` | the game's pigeon, drawn by its own painter at small size |
| Gold Rush | `uiGold #FFC83D` | `CoinIcon` |
| Rocket Week | `flame #FF9F1C` | `Icons.rocket_launch_rounded` |
| Pot Luck | `pot #D9734E` | the game's flower pot, by its own painter |
| Night Shift | `skyNight[1] #2A2F6B` | `Icons.nightlight_round`, in `uiCream` (ink on this navy would fail contrast) |
| Windy Week | `skyDay[1] #BEE6FF` | `Icons.air_rounded` |

### Menu: the WEEKLY tile

**Purpose:** one glance says "there's a weekly climb, and how far I've got in it"; one tap tells me more and starts it.

**It joins the menu's row of square buttons instead of adding a card.** The bottom group (CLIMB! and the square buttons) can't grow: on an iPhone SE the climber's feet are only about 60 pt above CLIMB!, and any card there would cover it. So the row becomes four tiles:

```
[CLIMB! : ChunkyButton big, unchanged]
16
[Row, centred, 12 gap: SquareIconButton WEEKLY · SHOP · MISSIONS · SCORES]
24 + bottom safe area
```

- **Gap:** 12 instead of 16 (4 × 72 + 3 × 12 = 324, inside the 327 of an iPhone SE). Nothing moves vertically, so the climber stays fully visible.
- **WEEKLY first:** it's the one that changes every week; SHOP, MISSIONS and SCORES keep their order.
- **The tile:** `SquareIconButton` filled with this week's twist tint; the twist icon (30); the label "WEEKLY" (13 w900, ink, or cream on Night Shift); and a footer of **3 goal pips** exactly like the MISSIONS tile's (14 × 4, 3 gap: done `success`, not done `creamDeep` with an ink 1 px border), one per weekly goal.
- **Dot:** a `NotificationDot` when a new week has started and its dialog hasn't been opened yet. Opening it clears the dot.
- The twist's name, the days left and the weekly best are in the dialog: they don't fit a 72 tile, and the pips already show progress at a glance.

**Accessibility:** "Weekly climb, {twist}, {n} of 3 goals, {days} days left" (plus ", new week" with the dot).

### Weekly dialog (the twist intro)

**Purpose:** "What's different this week, what can I win, how long do I have?", then climb.

```
AppDialog
[Title, ink w900 26: "WEEKLY CLIMB"]
2
[13 w800 ink 60%: "Week 52 · 3 days left"]
16
[Twist well: tint at 30% on cream, 2 px ink border, radius 18, padding 16:
   Row: a 52 circle in the full tint, 2 px ink border, the twist icon 28 · 12 · Column:
        twist name 20 w900 ink
        one-liner 15 w800 ink 75%, up to 2 lines]
16
[Weekly best row, 15 w800 ink: flag icon 18 · "Weekly best" ............ "412m" 20 w900   (or "No weekly climb yet" 15 w800 ink 60%)]
12
[Goals well: creamDeep, radius 18, padding 12; 3 goal rows, 40 tall:
   goal icon tile 28 (height tint #4FA9E8, flag) · "Reach 300m" 15 w800 · spacer · reward: CoinIcon 16 "300" 15 w900 / the weekly badge 24 for 1,000m
   done: successSoft row, check tile in success, the reward replaced by "Done!" 13 w900]
20
[CLIMB WEEKLY: ChunkyButton big, uiAccent, play icon, full width]
8
[Text button 44: "Not now"]
```

- Fits an iPhone SE at the default text size (about 540 pt); at large text it scrolls.
- **CLIMB WEEKLY:** the dialog fades out (150 ms) and the menu's normal start transition plays, into a weekly climb.
- **Not now, the scrim, Android back:** close.
- **Last day:** the subtitle reads "Last day" instead of the count, in the same ink as the rest. Urgency by words only, never red: there's nothing to lose but a badge.
- **All 3 goals done:** the goals well's rows are all done, and the weekly best still invites a better height.

**Accessibility:** it announces "Weekly climb. {twist}. {one-liner}. {days} days left." Each goal row reads "Reach 300 meters, 300 coins, done" / "…, not done yet".

### In the climb

- **Start banner** (the twist intro in play): after the start transition, through the `BannerQueue` ([[climbing-run]]): the twist name in OutlinedText 40 in its tint (cream for Night Shift and Windy Week, whose tints are too dark or too light to read over the sky), and under it the short rule (20, cream). 1.8 s. Reduce motion: the banners' fade.
- **HUD chip:** in the left column, under the BEST chip, 8 gap: a `StatChip` with the twist icon 18 and "WEEKLY" (13 w900). The combo chip moves under it while the combo shows. It reminds the player which climb this is, and that its height counts for the weekly best.
- **Weekly goal reached mid-climb:** a toast in the mission toast slot (shared queue: hints, then toasts): the ink pill with a 24 flag tile in `#4FA9E8` (or the weekly badge for 1,000m), "Weekly goal!" (15 w900 cream) over "{n}m · +{coins}" or "{n}m · badge earned" (13 w700 cream 85%). `mission` and a medium haptic. Coins go to the climb's coins; the breakdown shows them as "{n} from weekly goals".
- **Everything else** (missions, stats, normal best, Second Wind, ads) works as in a normal climb.

### Game over after a weekly climb

**Purpose:** "How did this weekly climb go, and what's left this week?"

A **weekly strip** sits between the breakdown and the missions well of [[game-over-and-retry]], 16 above and below:

```
[Weekly strip: twist tint at 25% on cream, 2 px ink border, radius 18, padding 12:
   Row 1: twist icon 20 · "Weekly best" 15 w800 ink · spacer · "412m" 17 w900 ink   (or the gold "NEW WEEKLY BEST!" chip in its place)
   8
   Row 2: three goal chips, centred, 8 gap: flag 14 + "300m" / "600m" / badge 14 + "1,000m" (13 w900 ink, 28 tall pills, 2 px ink border):
          done before: success fill + check; done in this climb: success fill + check, popping (scale 1.4→1, elasticOut, 400 ms) with mission; not done: creamDeep]
```

- **New weekly best:** the chip pops after the main score count-up (and after the NEW BEST! of the normal best, if both happen; the normal one first).
- **PLAY AGAIN** after a weekly climb starts **another weekly climb** (the player stays in the mode they chose); Home goes back to the menu, where CLIMB! is the normal climb.
- **The weekly badge** earned in this climb: the 1,000m chip pops in place (the toast already announced it); the badge itself shows in TROPHIES.
- **Large text:** the strip grows; the chips wrap to 2 rows if they have to.
- **Accessibility:** the panel's summary adds "Weekly best, {n} meters" (or "New weekly best!") and "{n} of 3 weekly goals".

### Weekly badges in TROPHIES

The last group of the TROPHIES screen ([[achievements]]): "WEEKLY BADGES", with the count of badges earned.

- **Badge:** a hexagon, 64 wide, flat top, 3 px ink border, filled with that week's twist tint, a white highlight on its top-left edge (as the medallion), the week number in OutlinedText 26 white (stroke 4), and under the hexagon "2026" 13 w900 ink 60%.
- **Card:** a 3-column grid (badges are small and many over a year): the hexagon, then the twist name (13 w900 ink, 1 line, scaled down to fit), then "Week 52 · 2026" (13 w700 ink 60%).
- **This week's badge, not earned yet:** always the first card: the hexagon in `creamDeep` with an ink 30% number, and the goal "Reach 1,000m this week" (13 w700 ink 70%) in place of the date; days left under it.
- **Order:** this week first, then earned badges newest first. Weeks missed are not shown (no gaps, no shame).
- **Empty** (no badge earned yet): only this week's card, and under the grid a 13 w700 cream 70% line: "One badge a week. Reach 1,000m in the Weekly Climb to earn it."

### Changes to existing screens

- **Menu** ([[menu]]): the WEEKLY tile first in the square-button row, and the row's gap from 16 to 12.
- **HUD** ([[climbing-run]]): the WEEKLY chip in a weekly climb; the start banner.
- **Game over** ([[game-over-and-retry]]): the weekly strip; PLAY AGAIN keeps the weekly mode; the breakdown part "{n} from weekly goals".
- **Mission toast slot** ([[missions-and-rank]]): weekly goal toasts share its queue.
- **TROPHIES** ([[achievements]]): the WEEKLY BADGES group.

## Copy

English only, final. Heights "612m". Coins over 999 take a comma. Twist names are title case on screen in the dialog and capitals on banners.

### Twists

| # | Name | One-liner (dialog) | Short rule (banner) | Limits |
|:--|:--|:--|:--|:--|
| 1 | Pigeon Parade | Twice the pigeons, and pigeon close calls pay double. | Double pigeons | name 16 · one-liner 60 · rule 24 |
| 2 | Gold Rush | Every coin counts for more: 50% more coins. | 50% more coins | |
| 3 | Rocket Week | The rocket charges with just 15 coins. | Rocket at 15 coins | |
| 4 | Pot Luck | More flower pots, and a free helmet every 300m. | Helmets every 300m | |
| 5 | Night Shift | The night sky from the very first rung. | Night from the start | |
| 6 | Windy Week | Gusts blow from the very first meter. | Gusts from 0m | |

Banner: the name in capitals ("POT LUCK") over the short rule.

### Menu tile

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Label | always | WEEKLY | 8 |
| Screen reader | | Weekly climb, {twist}, {n} of 3 goals, {days} days left | |
| Screen reader | last day | Weekly climb, {twist}, {n} of 3 goals, last day | |
| Screen reader, with dot | new week | (as above), new week | |

### Weekly dialog

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | WEEKLY CLIMB | 14 |
| Subtitle | 2–7 days left | Week {n} · {days} days left | 28 |
| Subtitle | the last day | Week {n} · Last day | 28 |
| Weekly best label | always | Weekly best | 14 |
| Weekly best value | a weekly climb this week | {n}m | 7 |
| No weekly best | none yet this week | No weekly climb yet | 24 |
| Goal | always | Reach 300m / Reach 600m / Reach 1,000m | 16 |
| Goal reward | | (coin icon) 300 / (coin icon) 600 / (badge) Badge | 8 |
| Goal done | | Done! | 6 |
| Main button | always | CLIMB WEEKLY | 14 |
| Text button | always | Not now | 12 |
| Screen reader announcement | opens | Weekly climb. {twist}. {one-liner}. {days} days left. | |
| Screen reader: goal row | | Reach {n} meters, {coins} coins, done / not done yet; Reach 1,000 meters, weekly badge, done / not done yet | |
| Screen reader: main button | | Climb weekly | |

"Days left" counts the days including today until Sunday: on Monday it's "7 days left", on Sunday "Last day".

### In the climb

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| HUD chip | weekly climb | WEEKLY | 8 |
| Toast, line 1 | a weekly goal reached | Weekly goal! | 20 |
| Toast, line 2 | 300m / 600m | {n}m · +{coins} | 24 |
| Toast, line 2 | 1,000m | 1,000m · badge earned | 24 |
| Screen reader: HUD chip | | Weekly climb, {twist} | |
| Screen reader: toast | | Weekly goal! {n} meters, {coins} coins / Weekly goal! 1,000 meters, badge earned | |
| Screen reader announcement: banner | | {Twist}. {short rule} | |

### Game over

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Strip label | after a weekly climb | Weekly best | 14 |
| New weekly best chip | beaten this climb | NEW WEEKLY BEST! | 18 |
| Goal chips | | 300m / 600m / 1,000m | 7 |
| Breakdown part | weekly goal coins above 0 | {n} from weekly goals | |
| Screen reader: summary addition | | Weekly best, {n} meters. / New weekly best! — then: {n} of 3 weekly goals. | |

### Weekly badges (TROPHIES)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Group header | always | WEEKLY BADGES | 16 |
| Badge card line | earned | Week {n} · {yyyy} | 14 |
| This week, goal | not earned yet | Reach 1,000m this week | 24 |
| This week, days | not earned yet | {days} days left / Last day | 14 |
| Empty line | no badge yet | One badge a week. Reach 1,000m in the Weekly Climb to earn it. | 2 lines |
| Screen reader: badge | earned | Weekly badge, week {n}, {yyyy}, {twist} | |
| Screen reader: this week | not earned | This week's badge, reach 1,000 meters in the weekly climb, {days} days left | |

## Screens

![Weekly dialog, Gold Rush week](screens/weekly-01-dialog.png)

Weekly dialog, Gold Rush week. iPhone 18 Pro, iOS simulator.

![Menu with the four-tile row, WEEKLY first](screens/weekly-02-menu.png)

Menu with the four-tile row, WEEKLY first. iPhone 18 Pro, iOS simulator.

![Start banner and WEEKLY HUD chip](screens/weekly-05-hud-banner.png)

Start banner and WEEKLY HUD chip. iPhone 18 Pro, iOS simulator.

![Game over with the weekly strip, all goals done](screens/weekly-03-gameover.png)

Game over with the weekly strip, all goals done. iPhone 18 Pro, iOS simulator.

![TROPHIES, WEEKLY BADGES with an earned badge](screens/weekly-04-badges.png)

TROPHIES, WEEKLY BADGES with an earned badge. iPhone 18 Pro, iOS simulator.


## How to test

- Unit tests: week number and twist from an injected clock (including the year boundary); same seed → same first 50 rows; goals paid once per week; clock moved back pays nothing new.
- Simulator: start the Weekly Climb, see the twist applied (e.g. Rocket Week: rocket fires at 15 coins).
- Design: the menu's four square buttons (WEEKLY, SHOP, MISSIONS, SCORES) fit on an iPhone SE with 12 gaps, and the climber is still fully visible between the next-zone pill and CLIMB!. The WEEKLY tile shows the twist's tint and icon and 3 goal pips; the dot shows on a new week.
- Design: the weekly dialog shows the twist, days left (Last day on Sunday), weekly best and goals; CLIMB WEEKLY starts a weekly climb with the twist banner and the WEEKLY HUD chip.
- Design: game over after a weekly climb shows the weekly strip with goal chips popping when reached; PLAY AGAIN starts another weekly climb.
- Design: TROPHIES ends with WEEKLY BADGES: this week's locked badge first, then earned ones; missed weeks never show.
- Design: each twist's tint and icon match on tile, dialog, banner, HUD chip and badge; Night Shift uses cream icons and labels.

---

## Context for agents

- Pure `lib/game/weekly.dart` (week id, twist, goals); twists are parameters passed to the game and spawner at `startRun`, not special cases scattered in the code.
- **WEEKLY is a square tile, not a card,** because the menu's bottom group can't grow without covering the climber on an iPhone SE; the twist, days left and best live in the weekly dialog, which is also the twist intro.
- **PLAY AGAIN keeps the mode** (weekly stays weekly), so retrying a weekly climb stays one tap.
- **Same building for everyone:** the layout comes only from the week's seed (`WeekId.seed`); power-ups are drawn from a second seeded source, so Lucky Finds levels change which rows become power-ups but never the rest of the building.
- **Only the latest week is stored** (`WeeklyState`): a clock moved back to an older week can climb it but earns nothing, and never touches the newer week's goals or best.
- **Weekly goal coins are never doubled** by the game-over ×2, like trophy coins.
- The weekly leaderboard IDs (`iosWeeklyLeaderboardId`, `androidWeeklyLeaderboardId` in `game_services_config.dart`) are empty: the weekly best stays on the phone until they're set.
