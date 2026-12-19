---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-19
---

# Menu

## Behavior

The home screen, over the idle building.

- **Top bar:** coin balance (left), settings gear (right).
- **Title:** PARKOUR RUSH, the best-height chip, "Rank N Climber", and the building button with its MAP tag (it replaced "Next zone: SKYLINE · Xm above your best", [[buildings-and-stages]]).
- **The climber stays visible** in the middle (with the selected climber's look); nothing covers it.
- **Bottom, in thumb reach:** the row of four skill buttons ([[building-skills]]), then CLIMB! (big). The square icon buttons **Weekly**, **Shop**, **Missions** and **Scores** stand on two side rails beside the climber. Missions shows a red dot when all 3 are done and a rank-up is waiting; Shop shows one when something new is affordable.
- The old "how to play" strip is gone (the tutorial teaches it).
- The daily reward popup shows over the menu once a day (see [[daily-reward]]), never before the tutorial is done.
- Starting a run animates the title up, the rails out to the sides and the bottom group down (250 ms) while the HUD slides in.

## Design

- **Buildings and stages** ([[buildings-and-stages]]): the next-zone pill becomes the building button with its MAP tag (it opens the city map); the world behind the menu is the current building's.
- **Weekly climb** ([[weekly-climb]]): the WEEKLY tile first in the square-button row, whose gap goes from 16 to 12.
- **Stages** ([[buildings-and-stages]], Menu, every stage): the building button has two lines (the stage over the building and its best); the world behind wears the stage's season; the idle climber wears the Spare helmet once it's unlocked; a new gear lights the SHOP dot.
- **Building skills** ([[building-skills]]): the skills row above CLIMB!; the WEEKLY · SHOP · MISSIONS · SCORES tiles move to two side rails beside the climber (left WEEKLY over SHOP, right MISSIONS over SCORES); the title becomes a one-line wordmark (OutlinedText 48, stroke 8); the layout there replaces the sketch below.
- **Achievements** ([[achievements]]): the SCORES dot can mean a new trophy; the trophies backfill popup comes after the consent form and before the daily reward, once.

> Part 2 changes this screen: the supporter star on the rank chip is designed in [[supporter-pack]]; the consent form comes before any popup ([[rewarded-ads]]).

Phone only, portrait (iOS and Android). Smallest supported screen: iPhone SE (375 × 667 pt); largest: Pro Max class (440 × 956 pt). All texts below are placeholders for the writer.

### Shared design system

Every Part 1 screen uses these. Other specs link here instead of repeating them.

**Colours.** Everything already in `lib/game/palette.dart`, plus these new entries:

| Token | Hex | Use |
|---|---|---|
| `success` | `#4CAF50` (same as `plant`) | done states, "on" toggles, success flashes. Labels on it are ink (5.9:1) |
| `successSoft` | `#DDEFD9` | background of a done mission row |
| `creamDeep` | `#F1E2C6` | wells, progress tracks, locked cards, disabled buttons, skeletons |
| `locked` | `#B8B2A7` | price chip of something you can't afford yet |
| `dangerText` | `#C62828` | red text on cream (5.2:1). `danger #E53935` stays for art and fills only, never for text on cream |
| `scrim` | `#99000000` | barrier behind every dialog |

**Type.** System font only (no bundled font in Part 1), weight w800–w900. Sizes, and nothing else:

| Size | Use |
|---|---|
| 72 | final score |
| 56 | countdown numbers in dialogs |
| 48 | big banners |
| 32 | dialog titles, screen titles in OutlinedText |
| 26 | panel titles in ink, big button labels |
| 20 | button labels, tutorial prompts, pop texts |
| 17 | list rows, names |
| 15 | body |
| 13 | captions. **This is the minimum: no text is smaller.** |

Large display text uses `OutlinedText`, with a stroke of about one seventh of the size (at least 3).

**Contrast.** White `ChunkyButton` labels on accent `#FF5A36` get a 3 px ink stroke, using OutlinedText's technique. Plain white on accent is only 3.1:1.

**Spacing:** 4, 8, 12, 16, 24, 32.
- Screen side margin: 24.
- Panel padding: 24 (16 for compact cards).

**Radii:**
- 12: chips, tabs, rows;
- 18: buttons, cards, wells;
- 24: panels and sheets.

**Borders and depth:**
- 3 px ink on panels, buttons and cards; 2 px on chips, bars and toggles.
- `ChunkyButton` depth: 5 (7 for big). Panel shadow: 8.

**Disabled ChunkyButton.**
- Look: `creamDeep` fill, ink label at 45%, no depth, no press animation.
- The screen reader still reads it, marked as dimmed.
- Add a `ChunkyButton.enabled` flag.

**Motion:**

| What | Duration and curve |
|---|---|
| button press | 60 ms (existing) |
| small state change (colour, toggle, tab) | 150 ms `easeOut` |
| dialog in | scale 0.85→1 plus fade, 280 ms `easeOutBack` |
| dialog out | fade, 150 ms |
| content stagger | 60 ms |
| banner | in 400 ms `elasticOut`, hold, out 250 ms (fade plus 40 pt up) |
| count-ups | 600 ms `easeOutCubic` |
| attention pulse | scale 1→1.05→1, 1.2 s `easeInOut`, looping |

**Reduce motion.** It applies when the setting is on or the system's `MediaQuery.disableAnimations` is on:
- every scale or slide becomes a 150 ms fade;
- no looping pulses, no confetti, no screen shake, no white flash.

**Text scale** (from [[settings-and-sound]]): the HUD and in-run overlays are clamped to 1.3×, menus and panels to 1.6×.

**Status bar:** light style on every menu screen, hidden during a run ([[climbing-run]]).

**New shared widgets.** They go in `lib/ui/widgets.dart`, built only from the tokens above.

- **`RoundIconButton`:** the current private `_RoundButton`, made public.
  - Sizes 44 and 56; fill colour as a parameter (cream by default); 3 px ink border; ink icon.
  - An optional label under it (13 w800).
  - An optional `NotificationDot`.
  - A Semantics label is required.
- **`SquareIconButton`:** a 72 × 72 chunky tile (radius 18, 3 px ink, depth 5, the same press as `ChunkyButton`).
  - A 30 pt icon over a 13 w900 label, scaled down to fit.
  - An optional `NotificationDot` and an optional footer (the missions pips).
- **`NotificationDot`:** a 14 pt circle, fill `danger`, 2 px cream ring, offset (-4, -4) from the top-right corner. It never stands alone: the button's Semantics label adds the reason, e.g. "Shop, something new".
- **`CoinChip`:** a `StatChip` with `CoinIcon` 20 and the count.
  - The count animates to its new value (`easeOutCubic`, 300 ms for spends, per landing coin for `CoinFly`).
  - While coins fly into it, it shows its value minus the coins still in the air; any other gain (a coin picked up in a run) still shows at once.
  - It bumps on each gain: scale 1→1.18→1, 140 ms (1→1.3→1, 220 ms on the last coin of a big or huge flight).
  - Its text scale is clamped to 1.3×.
  - It is used in the menu top bar, the shop, the HUD, the game-over panel and dialogs.
- **`ProgressBar`:**
  - height 12 (8 when compact), radius 6;
  - `creamDeep` track, 2 px ink border;
  - fill `uiGold`, or `success` when complete;
  - the fill animates from its old value to the new one, 400 ms `easeOutCubic`;
  - an optional trailing count ("87 / 150", 13 w900).
- **`ChunkyToggle`:**
  - a 56 × 32 pill with a 2 px ink border;
  - off: `creamDeep`; on: `success`;
  - a 24 pt cream knob with a 2 px ink border that slides in 150 ms;
  - a light haptic and `ui_tap` on change.
  - Semantics: toggled plus the row's label.
  - The whole settings row is the tap target, not just the pill.
- **`AppDialog`:**
  - `scrim` barrier;
  - a `Panel` at most 360 wide, 24 from the screen edges;
  - a title in ink w900 26 (or OutlinedText 32 for celebrations);
  - actions at the bottom: the main one first, full width, secondary ones under it;
  - the dialog in and out motion from the table above.
  - With the keyboard open, the dialog sits 16 above the keyboard.
- **`CoinFly`:** an overlay helper (`IgnorePointer`) that flies `CoinIcon`s from a source rectangle into a target `CoinChip` (found by `GlobalKey`), and out of a chip for a spend.
  - **The shower grows with the amount:**

    | Tier | Amount | Coins | Size | Apart | Each flight | Spread at the source | Whole flight |
    |---|---|---|---|---|---|---|---|
    | tiny | 1–10 | 3 | 16 | 40 ms | 350 ms | none | 430 ms |
    | small | 11–99 | 6 | 22 | 50 ms | 450 ms | ±8 pt | 700 ms |
    | medium | 100–499 | 10 | 22 | 45 ms | 450 ms | ±12 pt | 860 ms |
    | big | 500–1,499 | 14 | 24 | 40 ms | 500 ms | ±16 pt | 1,020 ms |
    | huge | 1,500 and more (the 2,000-coin Supporter Pack) | 20 | 24 | 35 ms | 550 ms | ±24 pt | 1,220 ms |

  - **Path:** a quadratic curve that bends 80 pt upward, `easeInCubic` (a calling spec may ask for another curve: close calls in [[climbing-run]]). "Spread" moves each coin's start point by a fixed offset per coin (the same every time, so tests and screenshots are stable), so the coins leave as a shower, not a single file.
  - **Landing:** each coin bumps the chip and adds its share of the amount; the last one lands on the exact total. A spend counts down by itself.
  - **Sound:** `coin` with the pitch chain on at most 8 landings, spread over the flight (tiny: one, on the last landing, unless the calling spec says none). Big: a light haptic on the last landing; huge: a medium haptic.
  - **Big and huge finish:** on the last landing the chip's bigger bump, and 6 `coinShine` sparkles (crosses, 6 long, 2 wide) fly out from the chip's coin icon over 250 ms, like the coin pickup in the run.
  - **Gain tag** (optional, on by default for gains): "+{n}" in `OutlinedText` 20, `uiGold`, stroke 4, beside the chip on its side toward the screen centre (left of a chip on the right half, right of a chip on the left half), vertically centred on it, 6 pt away. It fades in (100 ms) on the first landing with the whole amount, holds until the last, then rises 16 pt and fades out over 500 ms. Flights that overlap add their amounts to the same tag and restart its hold. Excluded from semantics. Used: in the run (zones, trophies, weekly goals, tutorial end), in the menu (daily reward, rank-up, trophies backfill, Supporter Pack). Not used: close calls and the game-over panel (the amount is already on screen next to it), spends.
  - **Stopping:** the caller can land every coin in the air at once (pause, death, a screen opening over it, leaving it): the chip shows the exact total with one bump and no sound, and the overlay goes away. Leaving the screen removes the coins in the air with it.
  - **Reduce motion:** no flight; the chip counts up over 400 ms; the gain tag fades in, holds 800 ms and fades out, without rising.
- **`Toast`:**
  - an ink pill at 90%, radius 20, padding 12/16, text 15 w800 cream;
  - 24 above the bottom safe area, unless a spec says otherwise;
  - shown for 1.6 s, fade 150 ms, one at a time, never takes input.
- **`SegmentedTabs`:** the leaderboard's private `_Tabs`, made public and generic (2 or more tabs, each with an icon and a label).
- **`BannerQueue`, `PopText`, `CountdownOverlay`:** defined in [[climbing-run]].

### Menu

**Purpose:** start a climb in one tap. Everything else (coins, rank, shop, missions, ranks) is one glance or one tap away.

```
SafeArea
[Top bar, 56 tall: CoinChip (left) ............ RoundIconButton 44, gear "Settings" (right)]
24
[OutlinedText "PARKOUR\nRUSH" 64, stroke 10, scaled down to fit]
12
[Row, centred, 8 gap: StatChip flag "BEST 312m"  ·  StatChip rank badge "Rank 7 Climber"]
8
[Next-zone pill: ink 60%, radius 12, 15 w800 cream: "Next zone: SKYLINE · 88m above your best"]
[Flexible empty space: the climber, idle, in the selected look]
[CLIMB! : ChunkyButton big, accent, play icon, width = screen − 48]
16
[Row, centred, 16 gap: SquareIconButton SHOP (cream) · MISSIONS (gold) · SCORES (cream)]
24 + bottom safe area
```

- **The climber is never covered.** On the menu the camera puts the player at `kMenuPlayerScreenFraction = 0.58` of the screen height (it is 0.74 in a run). On an iPhone SE this puts the climber's whole body between the next-zone pill and CLIMB!. The street stays visible at its feet.
- **Rank badge:** a gold circle, 20 pt, 2 px ink border, the rank number 13 w900 ink, followed by the text.
- **MISSIONS button footer:** three pips, 14 × 4, 3 gap, radius 2, under the label. A done mission is `success`; one not done is `creamDeep` with an ink 1 px border. This is how the menu shows mission progress at a glance; the panel opens on tap ([[missions-and-rank]]).
- **Dots:**
  - **MISSIONS:** a `NotificationDot` when all 3 are done and a rank-up is waiting.
  - **SHOP:** a dot when an upgrade or climber has become affordable since the shop was last opened. Opening the shop clears it.
- **Removed:** the "How high can you climb?" tagline, the `_HowToPlay` strip, and the wide LEADERBOARD button (now RANKS).

**States**
- **First launch:**
  - the coin chip shows 0;
  - the BEST chip is hidden while the best is 0;
  - the rank chip shows "Rank 1 Climber";
  - the next-zone pill shows the first zone with no "above your best" part (copy needed).
- **Every zone reached:** the next-zone pill is hidden, and the space closes up.
- **Loading:** none. The progress store is loaded before the first frame (`main` awaits it), so the menu reads its values synchronously. No `FutureBuilder`, so no "0" flashes before the real numbers.
- **Large text (1.6×):**
  - the title scales down to fit;
  - the chips row wraps to two centred lines;
  - the next-zone pill wraps to 2 lines;
  - the square-button labels scale down to fit.
  - The climber may then share the space with the pill on the SE; the buttons never move.
- **Daily reward:** shows over the menu ([[daily-reward]]).

**Interactions**
- **CLIMB!** starts a run, or the tutorial when it isn't done.
- **Gear:** opens the settings sheet ([[settings-and-sound]]).
- **SHOP:** opens [[shop]]. **MISSIONS:** opens the missions panel. **SCORES:** opens [[leaderboards]].
- **Start transition (250 ms):**
  - the title group moves 80 pt up and fades (`easeIn`);
  - the bottom group moves 120 pt down and fades;
  - the top bar fades;
  - the camera eases the climber from 0.58 to 0.74 (300 ms, `easeInOut`);
  - the HUD slides in from 40 pt above and fades in (200 ms `easeOut`, starting 100 ms in).
  - Reduce motion: a 150 ms cross-fade, and the camera jumps.
- **Returning to the menu:** the reverse, the same durations.

**Accessibility.** The reading order is top bar, wordmark, chips, building button, WEEKLY, SHOP, MISSIONS, SCORES, the four skills, CLIMB! ([[building-skills]]). Labels:
- "209 coins";
- "Settings";
- "Climb, start climbing";
- "Shop" (plus ", something new to buy" when it has a dot);
- "Missions, 2 of 3 done", or "Missions, rank up ready";
- "Scores".

### Changes to existing screens

The menu layout above replaces the old one:
- the coin and best chips moved, and the coin chip went into the top bar;
- the LEADERBOARD button became RANKS;
- the tagline and the how-to-play strip are gone;
- the gear is new.

## Copy

English only. Heights: "612m" (no space). Coins over 999 take a comma. `{n}` marks a number. The leaderboard button is **SCORES**, not RANKS: "Rank" already means the mission level ("Rank 7 Climber"), and one word can't mean two things.

### Menu

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always, except under 700 pt tall at more than 1.3× text | PARKOUR RUSH (one line) | |
| BEST chip | best above 0 | BEST {n}m | 12 |
| Rank chip | always | Rank {n} Climber | 16 |
| Building button | a best on the current building | {building} · best {n}% (Apartment Block · best 62%) | 44 |
| Building button | no best on the current building | {building} · roof at {n}m (Corner House · roof at 60m) | 44 |
| Building button | Stage 1 done | Sky Palace · Stage 1 cleared | 44 |
| Building button's tag | always | MAP | 7 |
| Main button | always | CLIMB! | 10 |
| Square button | always | SHOP | 7 |
| Square button | always | MISSIONS | 8 |
| Square button | always | SCORES | 7 |
| Toast | the Astronaut was unlocked by reaching STRATOSPHERE | Astronaut unlocked! | 30 |
| Screen reader: coin chip | 0 / 1 / many | 0 coins / 1 coin / {n} coins | |
| Screen reader: gear | | Settings | |
| Screen reader: BEST chip | | Best, {n} meters | |
| Screen reader: rank chip | | Rank {n} Climber | |
| Screen reader: building button | best / no best / Stage 1 done; then the map; then ", something new" with the dot | {building}, best {n} percent / {building}, roof at {n} meters / Sky Palace, Stage 1 cleared; then ". City map, Stage 1, {n} of 5 buildings cleared" | |
| Screen reader: CLIMB! | | Climb, start climbing | |
| Screen reader: SHOP | no dot / dot | Shop / Shop, something new to buy | |
| Screen reader: MISSIONS | in progress / rank-up waiting | Missions, {n} of 3 done / Missions, rank up ready | |
| Screen reader: SCORES | | Scores | |

The player-facing word for a run is **climb** everywhere (CLIMB!, "Leave this climb?", "in one climb", "No climbs yet"); "run" stays a team word.

## Screens

![Menu, rank 2 climber with best height](screens/menu-menu.png)

Menu, rank 2 climber with best height. iPhone 18 Pro, iOS simulator.


## How to test

- The climber is fully visible on the menu on the smallest and largest supported iPhones.
- Each button opens its screen; dots appear and clear as described.
- Design: on iPhone SE and a Pro Max, the climber's whole body is visible between the rails, with nothing over it; the skills row and CLIMB! sit in the bottom of the screen ([[building-skills]]).
- Design: at 1.6× system text nothing is cut or overflows. With reduce motion, starting a run is a plain cross-fade.
- Design: `CoinFly` tiers: claim a small daily reward (6 coins fly), then the Supporter Pack (20 coins, a wider shower, the bigger bump and sparkles on the chip); "+{n}" shows right of the menu chip and fades. Reduce motion: no flight, the chip counts up.
- Design: no white label on orange without its ink stroke. Every dot has a spoken reason. The menu never shows "0" coins before the real number.

---

## Context for agents

- Leaderboards: [[leaderboards]] (tabs WORLD and MY BEST; WORLD is hidden while the world leaderboard isn't configured; fixed-height list so switching tabs doesn't jump; skeleton rows while loading; highlighted row in gold).
- Design tokens and shared widgets live in this spec's Design section (Shared design system) and in `lib/ui/widgets.dart`. New screens use them; they don't invent colours, sizes or motion.
- `kMenuPlayerScreenFraction` (0.58) exists so the climber, the menu's hero, is never under the buttons. The 0.74 in-run value must not change: it sets how far ahead you see.
- The layouts leave room for Part 2's ad and purchase buttons (each new button stacks under an existing one), so adding them doesn't move anything else.
- No bundled display font until the art pass (the founder must approve font downloads). The system font is used at w800–w900.
