---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-21
---

# Building skills

## Behavior

On each building the climber trains from zero: four **skills**, bought with coins between climbs, make the roof reachable. They **reset to level 0 on each new building** (the coins spent are not returned). This is the short loop: climb, fall, upgrade, climb higher. Buildings and the roof are in [[buildings-and-stages]]; permanent upgrades that are kept for ever are the shop's gear ([[shop]]).

**The four skills** (levels 0–10; every number in `config.dart`):

| Skill | What it does | Level 0 → 10 |
|---|---|---|
| **Stamina** | the climber's grip: a bar that drains as they climb (per metre). Empty: the hands slip and the climb ends | capacity 55% of the building's height → 300%, linear |
| **Strength** | jump power: a jump carries the climber further up the wall, so it clears longer gaps | clears gaps of 1 floor (today) → 4 floors; long gaps need: 2 floors at level 3, 3 at level 6, 4 at level 10; every level also adds 3% to the jump's speed bonus (×1.30 → ×1.60), so no level is empty |
| **Agility** | quicker and safer moves | leap time 0.11 → 0.08 s; close-call windows +0 → +40%; a chance to dodge a pigeon by itself 0% → 50% |
| **Income** | more coins | every coin and climb bonus × 1.0 → × 2.0 |

**Stamina, the grip bar.**
- Full at the start of every climb. Drains by `1 / capacity` per metre climbed; never drains during the tutorial, the rocket, the 3-2-1 or Second Wind's invulnerability.
- Each coin picked up gives back the grip of 1 metre of climb (`kGripMetersPerCoin`, capped at full), so a good line of coins carries the climber further: skill still counts.
- Below 20%: the bar pulses, the climber's arms shake, a `tired` sound once. At 0: a 0.6 s slip (the climber hangs by one hand, the climb slows to a stop), then the fall: fall cause **Out of grip** ("Ran out of grip"), with its stats line.
- Second Wind after running out of grip gives back 30% of the bar.
- The roof check comes first: reaching the roof with an empty bar is a clear.

**Strength and long gaps.**
- Bare-wall gaps can be **long**, by the height on the building: 2 floors from 150 m, 3 from 400 m, 4 from 900 m (in Stage 1: 2-floor gaps on the Office Tower, up to 3 on the Grand Hotel and the Sky Palace; 4-floor ones from Stage 2's Sky Palace), mixed with the usual 1-floor gaps and half as often as at first (a long-gap row on 5% of rows at difficulty 0, 8% at 1). A long gap only ever covers one or two of the three columns at the same height, so there is always a column to leap to: with low Strength the player goes round it. A long gap's sign shows its length ("↑ ×2") and is dimmed (with a padlock-free "too far" cross) when the current Strength can't clear it.
- A jump at a gap the climber can't clear is still a jump, but the climber lands on bare wall and falls (fall cause **Too far to jump**). A helmet doesn't save it (picked up or the Spare helmet, [[buildings-and-stages]]), nor does a glide: the gap is Strength's gate. The helmet stays on.
- Clearing a long gap: a **BIG JUMP!** pop and 3 × floors coins (counts as a close call for the combo when it was late).
- A jump at a long gap Strength clears holds at the top of its arc until the climber is past the gap's last floor, then comes down, so it clears any length at any speed; the spawner keeps the floor after a long gap free of hazards for the landing (1 floor).

**Agility.** Leap time and close-call windows as in the table. When a pigeon would hit a climber who isn't ducking, a roll against the dodge chance: on success the climber ducks by themselves at the last moment, a **DODGE!** pop, no close call coins. Never during the tutorial.

**Income.** Multiplies coins picked up, close calls, quarter-mark and roof bonuses. Not mission, trophy, daily or weekly coins. Income is coins only: the rocket still charges by a close call's coins before Income, as before.

**Prices.** Each level costs more, and each building costs more than the one before: price(level k → k+1, building b) = round to a nice number of `kSkillBaseCost × kSkillCostGrowth^k × (1 + kSkillBuildingStep × b)`. The numbers are tuned with a pacing simulation (`tool/pacing_sim.dart`, a dart script that plays average climbs: average coins per metre and fall chance per metre from the current game, the skills' effects, buying the cheapest useful skill after each climb) to these targets:
- The first roof (Corner House) on the 1st to 2nd climb.
- Each roof in about 2, 3, 4, 6 and 8 climbs after arriving on the building (Corner House to Sky Palace).
- Stage 1 in about 23 climbs: stages repeat endlessly, so the stage itself stays short.
The simulation's result table goes into this spec's Context.

**Where to buy.**
- **Menu:** a row of four skill buttons right above CLIMB! (icon, level, price; disabled when short; MAX at 10): one tap buys a level. This is the main place.
- **Game over:** the same row under PLAY AGAIN's area, so the player upgrades and retries in two taps; a small arrow points at the skill that would help most (Stamina, unless the fall was a long gap: Strength; a pigeon: Agility).
- **Shop:** a new first tab **SKILLS** with the four skills as cards (name, what the next level gives, price), beside GEAR (the old Upgrades, renamed; Phase 3 adds the rocket unlock) and CLIMBERS.
- No confirmation, as in the shop today; the buy feedback (count-down, dot pop, haptic, `buy` sound).

**Reset on a new building.** On the building-cleared screen, a line says the skills start again on the next building. The skill levels are saved per current building; clearing it sets all four to 0.

**Weekly Climb.** Skills don't apply in the Weekly Climb (it is the same for everyone that week): no grip bar, today's moves, 1-floor gaps only.

**Save.** The progress blob gains `skills` (four levels for the current building). Old saves: all 0.

## Copy

English only. Heights "612m", coins over 999 take a comma, as everywhere. `{n}` marks a number, `{now}` the current level's value, `{next}` the next level's, `{k}` a level number. Percentages are whole numbers, rounded down. On screen "→", "×" and "·" may be used; screen reader labels never contain "→", "×", "·", "/" or "%": they say "next", "times", "percent" and join parts with commas.

**Words.** The four are **skills** (never "upgrades", "stats" or "perks"); they are **bought**, one **level** at a time, and they **start again** on each new building (never "lost" or "wiped"). The old Upgrades are **gear**, kept for ever. Stamina's bar is the **grip**: Stamina is the skill, grip is what the player feels running out. A gap of more than one floor is a **long gap**; the climber **jumps** it, as every gap.

### The four skills

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name | menu row, game-over row, SKILLS card | Stamina | 8 |
| Description | SKILLS card, under the name | Keep your grip for longer. | 36 |
| Name | | Strength | 8 |
| Description | | Jump over longer gaps. | 36 |
| Name | | Agility | 8 |
| Description | | Leap quicker and dodge pigeons. | 36 |
| Name | | Income | 8 |
| Description | | Earn more coins as you climb. | 36 |

Agility's description carries what its one number can't: quicker leaps and wider close-call windows. Income's says "as you climb" because mission, trophy, daily and weekly coins aren't multiplied.

### Next-level lines (SKILLS card)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Stamina, next level | levels 0–9 | {now}% → {next}% of the roof (55% → 64% of the roof … 140% → 150% of the roof) | 24, 2 lines |
| Stamina, at max | level 10 | 150% of the roof | 24 |
| Strength, next level | the next level clears a longer gap (levels 2, 5, 9) | Jump {now} → {next} floors (Jump 1 → 2 floors) | 24 |
| Strength, next level | the next level doesn't change the gap length yet (levels 0, 1, 3, 4, 6, 7, 8) | {n} floors at level {k} (2 floors at level 3) | 24 |
| Strength, at max | level 10 | Jump 4 floors | 24 |
| Agility, next level | levels 0–9 | Dodge {now}% → {next}% (Dodge 0% → 5%) | 24 |
| Agility, at max | level 10 | Dodge 50% | 24 |
| Income, next level | levels 0–9 | ×{now} → ×{next} coins (×1 → ×1.1 coins … ×1.9 → ×2 coins) | 24 |
| Income, at max | level 10 | ×2 coins | 24 |

"Jump 1 floor" in the singular wherever the value is 1. Income drops a trailing ".0" ("×1", "×2"). Longest lines: "140% → 150% of the roof" (23) and "Jump 1 → 2 floors" (17).

### Skill buttons (menu row and game-over row) and SKILLS cards

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name label | always, under or on each button | {skill name} (Stamina, Strength, Agility, Income) | 8 |
| Level | always | Lv {n} (Lv 0 … Lv 10; at 10 the price strip says MAX) | 5 |
| Price | levels 0–9 | (coin icon) {price} (120, 1,250) | 7 |
| Price, can't afford | levels 0–9, coins short | (coin icon) {price}, dimmed | 7 |
| Max chip | level 10 | MAX | 4 |
| Caption, can't afford | SKILLS card only | Need {n} more | 18 |
| Hint under the game-over row | the grip ran out, and Stamina isn't maxed | Stamina keeps your grip longer | 32 |
| Hint | any other fall that wasn't a long gap or a pigeon (a balcony, a gap, a gust...), and Stamina isn't maxed | More Stamina, more climb | 32 |
| Hint | the fall was Too far to jump, and Strength isn't maxed | Strength clears longer gaps | 32 |
| Hint | the fall was a pigeon, and Agility isn't maxed | Agility dodges pigeons for you | 32 |
| Screen reader: skill button or card | can buy | {name}, level {n} of 10, next {value}, buy for {price} coins | |
| Screen reader: skill button or card | can't afford | {name}, level {n} of 10, next {value}, buy for {price} coins, dimmed, need {m} more | |
| Screen reader: skill button or card | level 10 | {name}, level 10 of 10, {value}, maxed out | |
| Screen reader: the pointed-at button | game over, the arrow's skill | {the label above}, suggested for this fall | |
| Screen reader: {value} per skill | | Stamina: {n} percent of the roof. Strength: jump {n} floors / {n} floors at level {k}. Agility: {n} percent chance to dodge pigeons. Income: times {n} coins | |
| Screen reader announcement: bought | | {name}, level {n} | |

Example: "Stamina, level 3 of 10, next 93 percent of the roof, buy for 120 coins" (level 4 is 55 + 4 × 9.5 = 93%). The hint is a caption, not a call to buy: it says what the skill does, and the arrow does the pointing. When the skill it would point at is maxed, there is no arrow and no hint.

### Grip bar (HUD, building climbs)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Bar label | always in a building climb | GRIP | 6 |
| Bar label, low | below 20% | GRIP LOW | 8 |
| Screen reader: grip bar | | Grip, {n} percent | |
| Screen reader announcement | the grip drops below 20%, once per climb (again after Second Wind) | Grip low | |

The low label is a warning, not a celebration: no exclamation mark. The bar isn't a live region; only the "Grip low" announcement speaks. No grip bar in the Weekly Climb, so none of these show there.

### Falls

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Game-over cause | the grip ran out | Ran out of grip | 36 |
| Game-over cause | the climber jumped a long gap they couldn't clear | A jump too far, for now | 36 |
| HOW YOU FELL row ([[settings-and-sound]]) | Out of grip | Out of grip | 18 |
| HOW YOU FELL row | Too far to jump | Too far to jump | 18 |
| Screen reader: fall row | 1 / many | Out of grip, 1 fall / Out of grip, {n} falls; Too far to jump, 1 fall / Too far to jump, {n} falls | |

"For now" says the gap is the problem and Strength is the way through, without blaming the player. The existing "Ran out of windows and slipped" stays for a 1-floor gap not jumped.

### Pops (above the climber)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Long gap cleared | the climber clears a gap of 2 or more floors | BIG JUMP! | 12 |
| Its coins | under the pop | +{n} | 4 |
| Auto-dodge | Agility ducks a pigeon by itself | DODGE! | 12 |

When a big jump is also a close call, BIG JUMP! shows and the combo chip rises; "CLOSE CALL!" doesn't show over it (one pop at a time). Pops announce nothing to the screen reader, as close calls.

### Long-gap sign (in the world)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Sign | a gap of 2, 3 or 4 floors | ↑ ×{n} (↑ ×2) | 4 |
| Screen reader: sign, can clear | if the world's signs are exposed | Long gap, {n} floors | |
| Screen reader: sign, too far | the current Strength can't clear it | Long gap, {n} floors, too far to jump. Go round it. | |

### Building-cleared screen

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Skills line | a next building exists, under the teaser | Skills start again on the next building. | 44 |
| Skills line | the Sky Palace is cleared (it stays the current building) | Skills start again on your next climb. | 44 |
| Screen reader: summary | | (the summary in [[buildings-and-stages]], then) Skills start again on the next building. / Skills start again on your next climb. | |

Coins and gear are never touched by the reset, so the line says only what changes. "Start again" and not "reset" or "lost": it's a fresh start on a new wall, not a penalty.

### Shop tabs

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Tab, first | always; the shop opens on it | SKILLS | 10 |
| Tab | always | GEAR (was UPGRADES) | 10 |
| Tab | always | CLIMBERS (unchanged) | 10 |
| Line on top of the SKILLS tab | always | For the {building}. They start again on the next one. | 2 lines |
| Line on top of the GEAR tab | always | Yours for good, on every building. | 40 |
| Screen reader: tabs | | Skills / Gear / Climbers | |

The two lines tell skills and gear apart where the player compares them. Longest: "For the Apartment Block. They start again on the next one." (58, 2 lines).

### Weekly Climb

Skills don't apply, so no grip bar, no skill row on its game over and no hint. If the menu's skill row stays on screen while the Weekly Climb is chosen, it needs no text of its own.

## Design

Phone only, portrait (iOS and Android), as every screen: iPhone SE (375 × 667 pt) to Pro Max class (440 × 956 pt). The shared tokens and widgets are in [[menu]] (Shared design system); the world art rules in [[climbing-run]] (World art rules). The texts are the Copy section's; where this section quotes one, the Copy wins.

**The user's goal, in one sentence:** "I just fell, I have a few coins: make me better at this building and let me try again, now." Buying a level is one tap from the menu and from game over, the price and the level are always in sight, and every buy feels like a small win.

### Skill colours and icons

Each skill has a tint (its tile and card colour) and an icon, the same everywhere (menu, game over, SKILLS cards). The tints are the shop's "colour at 25–35% on cream" technique, stored as tokens so they are exact:

| Skill | Tint token | Hex | Made from | Icon (ink) |
|---|---|---|---|---|
| Stamina | `skillStamina` | `#D2E3BC` | `success` 25% on `uiCream` | `Icons.back_hand_rounded` (the grip) |
| Strength | `skillStrength` | `#FFCEB6` | `uiAccent` 25% on `uiCream` | `Icons.keyboard_double_arrow_up_rounded` (the jump) |
| Agility | `skillAgility` | `#C1DAE3` | `skyDayTop` 35% on `uiCream` | `Icons.air_rounded` (quick) |
| Income | `skillIncome` | `#FFE5A7` | `uiGold` 35% on `uiCream` | a glyph: two `CoinIcon` 16, overlapping, offset (−4, 3) and (4, −3) |

Ink on every tint is above 10:1. The tints are identity, never status: affordability and max are told by the price foot and its icon (below).

### Skill button (`SkillButton`, new, `lib/ui/widgets.dart`) and the skills row (`SkillsRow`)

**Purpose:** see a skill's level and price at a glance and buy one level with one tap.

A chunky tile (the `SquareIconButton` surface: 3 px ink border, radius 18, depth 5, the same 60 ms press), filled with the skill's tint. 96 tall; its width is the row's share (four equal tiles, 6 apart, filling the row: 77 on an SE menu, 71 on an SE game over, 92 on a Pro Max menu).

```
┌──────────────┐
│      6       │
│   [icon 24]  │  ink
│      2       │
│   Stamina    │  name: 13 w900 ink, sentence case, one line
│    Lv 3      │  level: 13 w800 ink 70%
│      3       │
├──────────────┤  2 px ink line
│ (coin14) 120 │  price foot: 24 tall, uiGold, CoinIcon 14 · 4 · price 13 w900 ink
└──────────────┘
```

- **Names in sentence case** ("Strength"), not the square tiles' capitals: "STRENGTH" at 13 w900 is about 72 wide and the SE game-over tile has 57 inside; "Strength" is about 54. Every tile sizes its name as the longest name ("Strength"), as `SquareIconButton.sizedLike` does, so all four scale the same and never under 13.
- **Price foot:** the bottom 24 of the tile, inside the border (its lower corners follow the tile's radius), with a 2 px ink line on top. It is the "buy" part of the tile, in the shop's buy colour (`uiGold`, ink label).
- **Text scale** inside the tile is clamped to 1.3× (as `CoinChip`); the content scales down to fit the fixed 96 height.

**States** (none by colour alone):

| State | Tile | Price foot |
|---|---|---|
| Can buy | tint, depth 5, presses | `uiGold`, coin + price |
| Can't afford | tint, **flat** (depth 0, drawn pressed down, like the disabled `ChunkyButton`), icon, name and level at full contrast | `locked`, a padlock 12 + coin 14 + price, ink (the shop's "can't afford" price chip) |
| Level 10 | tint, flat, level "Lv 10" | `success`, "MAX" 13 w900 ink (the shop's MAX chip) |
| Loading | none: the progress store is loaded before the first frame | |

**Interactions**
- **Tap, can buy:** buys one level at once (no confirmation, as the shop):
  - a tiny reverse `CoinFly` (3 coins) from the screen's `CoinChip` into the tile's price foot, and the chip counts down (300 ms);
  - the tile pops: scale 1→1.1→1, `elasticOut` 300 ms, and its border flashes `uiGold` (300 ms, as a shop card);
  - the level rolls: "Lv 3" slides up 8 and fades out as "Lv 4" rises in (200 ms `easeOut`);
  - the price foot cross-fades to the next price (150 ms), or to MAX;
  - medium haptic, `buy`; the screen reader announces "{name}, level {n}".
  - **Rapid taps** each buy one more level while affordable; each restarts the pop. A coin flight already in the air is not doubled: the chip just counts down.
  - Every row (menu, game over, SKILLS cards) shows the new level and price at once: one store, no copies.
- **Tap, can't afford:** nothing is bought. The tile shakes sideways (±4 pt, two cycles, 200 ms), a light haptic, and a `Toast` "Need {n} more" (the SKILLS card caption's Copy) 12 above the row. The tile stays a button so this feedback can happen; it is read as dimmed.
- **Tap at level 10:** nothing (no shake, no sound).
- **Reduce motion:** no flight (the chip counts down), no pop, no shake, no roll: the level and price cross-fade (150 ms); haptics and sounds stay.

**Accessibility:** one Semantics button per tile with the Copy's labels ("Stamina, level 3 of 10, next 93 percent of the roof, buy for 120 coins"; dimmed and "need 40 more" when short; "maxed out" at 10). The coin flight is excluded. Reading order: Stamina, Strength, Agility, Income (left to right, the Behavior's order).

### Menu

**Purpose:** upgrade and climb. The skills row is the main upgrade place, right above CLIMB!, in the thumb's reach; everything else moves out of its way.

The bottom of the menu was already full on an SE (the square row and CLIMB! end 86 pt under the climber's feet), so a 96-tall row above CLIMB! cannot be added under the four square tiles without covering the climber. The four square tiles move to **two side rails beside the climber**, and the title becomes a one-line wordmark to give the rails room.

```
SafeArea
[Top bar, 56: CoinChip (left) .................. RoundIconButton 44 gear (right)]   (unchanged)
24
[Wordmark: OutlinedText "PARKOUR RUSH" 48, stroke 8, ONE line, scaled down to fit the width]   (was 64, two lines)
12
[Row: BEST chip · rank chip]   (unchanged)
8
[Building button with the MAP tag]   (unchanged)
[Flexible space]
[Rails, bottom-aligned 12 above the skills row:
   left, at the screen's 24 margin:   WEEKLY   12   SHOP
   right, at the 24 margin:           MISSIONS 12   SCORES
   the climber idles between them, on the street]
12
[Skills row: SkillButton ×4, 6 gap, width = screen − 48]
12
[CLIMB!: ChunkyButton big, uiAccent, play icon, full width]   (unchanged)
24 + bottom safe area
```

- **The rails** are the existing `SquareIconButton`s (72, WEEKLY's `WeeklyTile`, MISSIONS' pips and dots, every Semantics label unchanged), stacked two by two: left WEEKLY over SHOP, right MISSIONS over SCORES. The more frequent ones (SHOP, SCORES) are lower, closer to the thumb; MISSIONS stays on the right, the reachable side for most right hands.
- **Where things land on an iPhone SE** (default text): wordmark group ends about y 252; rails y 275–441 at x 24–96 and 279–351; the climber (head y 334, feet y 387, x about 160–215) between the rails, untouched; the street shows between its feet and the skills row (y 453–549); CLIMB! y 561–638; 24 under it. The climber's menu position (`kMenuPlayerScreenFraction` 0.58) does not change.
- **Pro Max:** the same layout; the rails stand lower (bottom-anchored), beside the climber and the street; the wordmark group has room to spare.
- **The title group's room** (`_fitAboveClimber`) now ends 12 above the rails' top, not at the climber's head.
- **Start transition:** the rails take part: left rail 80 pt left, right rail 80 pt right, fading, 250 ms `easeIn` (with the bottom group); the skills row goes down with CLIMB!. Reduce motion: the same 150 ms cross-fade. Returning: the reverse.
- **First menu after a building is cleared:** the four levels roll down to "Lv 0" once (each tile's level rolls as in a buy, in reverse, 60 ms apart, with `leap` once) and the prices cross-fade to the new building's. This shows the reset the cleared screen announced. Reduce motion: they are just 0.
- **First launch** (0 coins, tutorial not done): the row shows, every tile "Lv 0" and can't-afford: it shows the loop before the first climb. CLIMB! still starts the tutorial.
- **Weekly Climb** is chosen from the WEEKLY tile; the skills row stays (it is for the building) and says nothing about the weekly (Copy).
- **Large text (1.6×):** the tiles' text is clamped to 1.3× and scales to fit; the square tiles as today; the chips wrap and the building button wraps to 2 lines. **On screens under 700 pt tall at more than 1.3×, the wordmark is not shown** (the game's name is on the icon and the store page), so the chips and the building button keep their text at 13 or more instead of shrinking. CLIMB!, the skills row and the rails never move.
- **Accessibility, reading order:** top bar, wordmark, chips, building button, WEEKLY, SHOP, MISSIONS, SCORES, the four skills, CLIMB!.

### Game over in a building climb

**Purpose:** see what happened, see the skill that would help, buy it and climb again: PLAY AGAIN stays one tap and where the thumb is.

The [[game-over-and-retry]] panel with the [[buildings-and-stages]] roof bar, changed below the breakdown:

```
... [Cause] [Score] [Roof bar] [Status] [Coins row] [Breakdown]   (unchanged)
12
[Missions line: GoalPips · 8 · "2 of 3 missions done" 13 w800 ink 70%]   (the building-cleared screen's compact line, instead of the well)
16
[PLAY AGAIN: ChunkyButton big, uiAccent, replay icon, full width]   (unchanged)
12
[Skills row: SkillButton ×4, 6 gap; the row reaches 12 into the panel's side padding, so it is the panel's inner width + 24]
6
[Hint: 13 w800 ink 70%, centred, one line (Copy: "Stamina keeps your grip longer" after a grip fall, "More Stamina, more climb" after another fall)]   (hidden with no arrow; its line is kept)
16
[Row: Scores · Home]   (unchanged)
```

- **Order:** the main action first, the skills under it, as every screen's actions. A player who just wants to retry finds PLAY AGAIN exactly where it is on every game over; a player who upgrades taps a skill, then PLAY AGAIN just above it: two taps.
- **Missions line instead of the well** (building climbs only): the full rows would push PLAY AGAIN off an SE; the pips still fill and pop as on the cleared screen, and the rows are one tap away on the menu. The row and hint (about 114) take about the space the well gave back (about 114), so the panel is as tall as before and fits an SE at the default text size without scrolling.
- **The hint arrow:** a downward triangle, 18 wide × 12 tall, `uiAccent` with a 2 px ink border, centred over the suggested tile, its tip 2 pt into the tile's top border (it sits in the 12 gap under PLAY AGAIN). It bobs ±2 pt (1.2 s, `easeInOut`, looping). The suggested skill: Strength after "Too far to jump", Agility after a pigeon, Stamina after any other fall; when that skill is at level 10, no arrow and no hint (the Copy's rule).
  - It appears after the bank flight has landed (the balance is final, so the tiles' states are final): the arrow pops (scale 0→1, `elasticOut` 400 ms), the hint fades in (150 ms), and the tile does one attention pulse.
  - It stays when the suggested skill can't be afforded: the padlocked price is then the goal to save for.
  - It goes (fade 150 ms) when its skill reaches level 10.
  - Reduce motion: fade in, no bob, no pulse.
- **Tiles during the sequence:** they show the saved balance's states from the first frame (the climb's coins are already saved). A tap on a skill during the count-ups first skips them (as a tap on the score: coins land at once, the balance shows its final value), then buys.
- **Buying here:** the coins fly from the balance chip (top right of the panel) into the tile; everything else as in the skill button.
- **Taps are ignored for the first 300 ms,** as every button on the panel.
- **Large text (1.6×):** the panel scrolls, as today; the row's tiles clamp to 1.3×.
- **Weekly Climb:** unchanged (the missions well, no row, no hint, no arrow).
- **Accessibility:** after PLAY AGAIN the four tiles; the suggested one adds ", suggested for this fall" (Copy). The hint text is excluded (the label says it); the arrow is excluded.
- **Free skill level** ([[rewarded-ads]], Free skill level on game over): with a free level to offer (a video ready or a supporter, the suggested skill not maxed), the gap between PLAY AGAIN and the row is 44 instead of 12 from the first frame, and a green "+1" tab (gold "FREE" for supporters) stands in it on the suggested tile, in the arrow's place, until it goes; the tile itself is unchanged.
- **Coach mark** ([[first-run-tutorial]]): on the first building-climb game over after the tutorial, a gold speech bubble takes the hint line's place under the row and the suggested tile breathes in a gold ring; no free level on that game over.

### Shop: SKILLS tab

**Purpose:** "What does the next level of each skill give me?", and telling skills (this building) from gear (for good).

```
[Top bar: Back · "SHOP" · CoinChip]   (unchanged)
12
[SegmentedTabs: SKILLS (Icons.fitness_center_rounded) · GEAR (Icons.bolt_rounded, the old UPGRADES) · CLIMBERS (Icons.person_rounded)]
16
[Tab line: 15 w800 cream 80%, centred, up to 2 lines (Copy: "For the Apartment Block. They start again on the next one.")]
12
[Four skill cards, 12 apart, the Upgrades cards' shell]
```

- The shop opens on **SKILLS**. Three tabs share the width (about 109 each on an SE).
- **GEAR** is the Upgrades tab renamed, with its own tab line on top (Copy: "Yours for good, on every building."), same style; nothing else changes.
- **Skill card** (the upgrade card's layout: cream, 3 px ink, radius 18, padding 16):

```
[Icon tile: 52 circle, the skill's tint, 2 px ink, its icon 28]
12
[Column: name, 17 w900 ink
         2
         description, 13 w800 ink 70%, up to 2 lines ("Keep your grip for longer.")
         6
         level: compact ProgressBar (8 tall) of level/10, with its trailing count "3/10" (13 w900)
         6
         next level, 15 w800 ink, up to 2 lines ("55% → 64% of the roof")]
12
[Buy: ChunkyButton (normal), uiGold, ink label: CoinIcon 16 + price, 120 wide]
```

  - A bar instead of the upgrades' dots: ten 12 pt dots don't fit the card's text column (about 99 wide on an SE).
  - **Can't afford:** the disabled buy button and the "Need {n} more" caption, with the upgrades' rules (the caption's line kept on every card while any shows it; buttons 120 wide).
  - **Level 10:** the MAX chip; the bar full and `success`; the next-level line shows the max value.
  - **Buying:** the chip counts down (300 ms); the bar fills to its new level (400 ms `easeOutCubic`); the card's border flashes `uiGold` (300 ms); medium haptic, `buy`.
- **The SHOP dot** doesn't light for skills: the menu's row already shows what can be bought.
- **Large text:** the cards grow taller; names and prices scale down to fit.
- **Accessibility:** tabs "Skills", "Gear", "Climbers"; cards as the skill buttons (Copy).

### Grip bar (HUD, building climbs)

**Purpose:** "How much grip have I got left?" at a glance, without looking away from the climber.

**Where:** under the climber's feet. It is the one place on screen that is always next to where the player looks and never over the climber's path: the climber goes up, so everything under its feet is wall already climbed; hazards come from above and pigeons cross at body height. A bar in the top HUD corners would make the player look away from the hazards; one beside the body would cover the next column at climber height.

```
            (climber)
               10
   GRIP [██████████░░░░]          label 13 w900 cream OutlinedText (stroke 3) · 4 · bar 56 × 10
```

- **The bar:** 56 × 10, radius 5, 2 px ink border, `creamDeep` track, fill `success`; the fill goes down continuously with the metres (no 400 ms animation). The label sits left of it; the pair is centred on the climber's x, 10 pt under the feet. It follows the climber's x exactly, leaps included (it moves with the climber, it is part of it). Drawn by the game over the world and under the HUD (a component in the camera's viewport, `lib/game/components/`), `IgnorePointer`.
- **Coin refill:** each coin adds the grip of 1 m (Behavior); the fill's end brightens to `successSoft` for 100 ms.
- **Low (below 20%):**
  - the label becomes **GRIP LOW** in `warning` fill (OutlinedText, stroke 3), the fill turns `danger`, and the bar pulses (scale 1→1.08→1, 600 ms, looping): the word changes, so it doesn't rely on colour or motion;
  - the climber's hands shake (±1.5 units at 12 Hz) and `tired` plays once; the screen reader announces "Grip low" once.
- **Empty: the slip (0.6 s).** The bar's track flashes (the empty bar's border goes `danger` twice, 150 ms each); the climber takes a new **Hang** pose (one hand up on the hold (−10, −40), the other arm and both legs dangling (14, 4), (±6, 30), in `ClimberArt` units), swinging ±6° once; the climb speed eases to 0 (`easeOut`). Then the usual fall and game over, cause "Ran out of grip".
- **Frozen** (no drain: the rocket, the 3-2-1, Second Wind's invulnerability): the bar shows as it is; nothing else changes.
- **Second Wind after an empty grip:** during the 3-2-1 the fill grows from 0 to 30% (400 ms `easeOutCubic`); "Grip low" can be announced again.
- **Tutorial:** the bar shows but never drains; the coin row (row 5, [[first-run-tutorial]]) drops it to half so its coins fill it, with a gold glow ring round it while that row's prompt shows.
- **Roof:** the bar fades out (150 ms) with the arrival.
- **Reduce motion:** no pulse and no hand shake; GRIP LOW, the colours and the sound stay.
- **Text scale:** the label is clamped to 1.3× as the HUD.
- **Weekly Climb:** no bar.

### Long gaps (in the world)

**Purpose:** "That gap is longer: can I jump it, or must I go round?", read before the last floor.

- **The gap:** each bare floor of the column is drawn as today's bare wall (the missing window, the tape X, the cracks). **Between them the floor's cornice is broken in that column:** a 68-wide piece of the ledge is missing, the wall patch continues through it, and the two broken ends have a jagged edge (an ink 55% zigzag, 2 wide, 3 teeth). So the column shows one stretch of plain wall 2, 3 or 4 floors tall, with no hold anywhere in it. The tape X on every floor keeps saying "hazard".
- **The long-gap sign** replaces the jump sign one floor below the gap, in the same place (on the pillar left of the column; on the wall's left edge for the left column):
  - a rounded rectangle 44 × 26, radius 6, `warning` fill, 2 ink border, the hazard shadow; inside, the ink ↑ (3 wide, 12 tall) and "×2" in 15 w900 ink (Copy: "↑ ×{n}"). 44 wide fits exactly between the lintels and sills of the windows beside the pillar (122–166).
  - It is bigger than the 1-floor sign (22) because it carries a number to read at speed.
- **Too far (the current Strength can't clear it):** the sign's fill becomes `locked`, its arrow and number go to ink 60%, and a **cross badge** sits on its top-right corner: a 16 circle, `danger` fill, 2 ink border, a cream ✕ (2 wide), centred on the corner. Colour, contrast and the badge's shape all say it. The tape and the wall are unchanged: the gap is the same hazard either way. Skills don't change during a climb, so the state never flips while it is on screen.
- **Two columns with a long gap at the same height:** each has its own sign; the third column always has windows.
- **Jumping a gap that's too far:** the jump plays normally; the climber lands on the bare wall, scrapes (two chalk puffs at the hands), and falls (cause Copy "A jump too far, for now").
- **A long jump:** the Jump pose held longer, with a stretch (0.92, 1.1) at the top of the arc, and two chalk puffs at the take-off.

### BIG JUMP! and DODGE! pops

`PopText`s, anchored 40 above the climber as every pop (one at a time, rising 30 over 600 ms, fading the last 200 ms):
- **BIG JUMP!** on landing after a long gap: 26 `uiGold` with the 4 px ink stroke (the combo's size: it's the biggest pop), then "+{n}" (17, `uiGold`) under it; its coins fly as a close call's (tiny tier, 3 coins, from the "+{n}" to the chip, curving right). The `close_call` sound and a medium haptic. When it is also a close call, the combo chip rises and "CLOSE CALL!" does not show (Copy).
- **DODGE!** when Agility ducks a pigeon: 20 `uiCream` with the 4 px ink stroke; no coins. The climber takes the Duck pose by itself for the duck's time, the duck sign fades as when the player ducks, and `leap` plays at half volume. No haptic (the player did nothing; a buzz would feel like a hit).
- **Reduce motion:** the pops fade in and out in place (150 ms), as every pop.
- Pops announce nothing.

### Building-cleared screen: the skills line

Inside the teaser well, under its row, full width:

```
[Teaser well: miniature · UP NEXT / name / flavour]   (unchanged)
   8
   [Row: Icons.fitness_center_rounded 14 ink 60% · 6 · skills line 13 w800 ink 70%, up to 2 lines]
```

- Copy: "Skills start again on the next building." (or, on the Sky Palace, "Skills start again on your next climb.", under the two stage lines in the same well).
- It shows with the well (no animation of its own). The levels visibly roll to 0 on the next menu (Menu, above).
- The panel still fits an SE at the default text size: the line adds about 24; the gap above NEXT BUILDING goes from 24 to 16 to keep it within the screen.
- Accessibility: the summary ends with the line (Copy); the icon is excluded.

### Changes to existing screens

- **Menu** ([[menu]]): the skills row is new above CLIMB!; the WEEKLY · SHOP · MISSIONS · SCORES row moved to two side rails beside the climber; the title is a one-line wordmark 48 (was two lines at 64); the gap between the square tiles is gone; the reading order changed.
- **Game over** ([[game-over-and-retry]]), building climbs only: the missions well became the compact missions line; the skills row, its hint and the arrow are new under PLAY AGAIN.
- **Shop** ([[shop]]): a SKILLS tab first (the shop opens on it); UPGRADES renamed GEAR, with a line on top; three tabs.
- **HUD and world** ([[climbing-run]]): the grip bar under the climber; long gaps with the broken cornice and the long-gap sign; the BIG JUMP! and DODGE! pops; the Hang pose.
- **Building-cleared screen** ([[buildings-and-stages]]): the skills line in the teaser well; the gap above NEXT BUILDING is 16.

### New tokens and components

- `Palette.skillStamina #D2E3BC`, `skillStrength #FFCEB6`, `skillAgility #C1DAE3`, `skillIncome #FFE5A7` (table above).
- `SkillButton` (`lib/ui/widgets.dart`, from the `SquareIconButton` surface and the tokens above) and `SkillsRow` (`lib/ui/skills_row.dart`, the menu and game over; it owns buying, the shake, the toast and the coin flight). The skills' words are in `lib/ui/skill_copy.dart`.
- The grip bar component; the long-gap sign and the broken cornice in the bare-wall art; the **Hang** pose in `ClimberArt`.

## Screens

![Menu with the skills row, iPhone 17e](building-skills-screens/01-menu-17e.png)

Menu with the skills row, iPhone 17e. iOS simulator.

![Short of coins: Need 10 more](building-skills-screens/02-menu-need-more-promax.png)

Short of coins: Need 10 more. iOS simulator.

![Shop, SKILLS tab](building-skills-screens/03-shop-skills.png)

Shop, SKILLS tab. iOS simulator.

![GRIP LOW](building-skills-screens/04-grip-low.png)

GRIP LOW. iOS simulator.

![Game over: ran out of grip, Stamina suggested](building-skills-screens/05-ran-out-of-grip-gameover.png)

Game over: ran out of grip, Stamina suggested. iOS simulator.

![A long gap too far for this Strength](building-skills-screens/06-long-gap-sign-too-far.png)

A long gap too far for this Strength. iOS simulator.

![BIG JUMP!](building-skills-screens/07-big-jump.png)

BIG JUMP!. iOS simulator.

![Game over: a jump too far, Strength suggested](building-skills-screens/08-too-far-gameover-strength-arrow.png)

Game over: a jump too far, Strength suggested. iOS simulator.

![Cleared screen with the skills line](building-skills-screens/09-cleared-corner-house.png)

Cleared screen with the skills line. iOS simulator.

![All four skills at MAX](building-skills-screens/10-menu-all-max.png)

All four skills at MAX. iOS simulator.

## How to test

- Unit: price formula and table; capacity per level and building; drain and coin refill; slip and fall at 0 with cause Out of grip; roof before empty-check; Strength thresholds and the "can clear" check; long-gap generation (lengths by the height on the building, never three columns, landing floor clear); auto-dodge rate over many trials near the level's chance; Income multiplier applies only to the listed coins; reset on clearing a building; save migration.
- `dart run tool/pacing_sim.dart` prints the climbs-per-roof table within the targets.
- Climb the Corner House with Stamina 0: the bar empties around 33 m, the climber slips and falls; buy Stamina from game over in one tap, play again.
- Office Tower above 150 m: a 2-floor gap with Strength 0 shows the dimmed sign; jumping it falls; with Strength 3 it clears with BIG JUMP!.
- Agility 10: some pigeons are dodged by themselves (DODGE!).
- Menu skill row, game-over row and the SKILLS tab show the same levels and prices and buy correctly; disabled when short; MAX at 10.
- Weekly Climb has no grip bar and no long gaps.
- Design: the menu on an iPhone SE and a Pro Max at the default text size: the climber stands between the rails with nothing over it and the street visible under its feet; wordmark on one line; the skills row right above CLIMB!; every tile name at 13 or more ("Strength" the longest). At 1.6× on the SE: no wordmark, chips and building button readable, CLIMB!, row and rails in place.
- Design: skill tile states told apart in greyscale: can buy (raised, gold foot), can't afford (flat, padlock in the foot), MAX (flat, MAX); a buy (coins fly from the chip, pop, level rolls, haptic, `buy`); rapid taps buy one level each; a tap when short shakes the tile and shows "Need {n} more" above the row, buying nothing; reduce motion (cross-fades only).
- Design: game over after a grip fall, a long-gap fall and a pigeon fall: the arrow and hint on Stamina, Strength and Agility, appearing after the bank; no arrow when that skill is maxed; PLAY AGAIN in the same place; the panel fits an SE without scrolling at the default text size. Weekly Climb game over unchanged (missions well, no row).
- Design: the SKILLS tab first and opened by default, GEAR and CLIMBERS beside it, the two tab lines; the four cards at the longest next-level line ("275% → 300% of the roof") on an SE.
- Design: the grip bar 10 under the feet, following the climber's leaps; GRIP LOW with the red fill and the pulse under 20% (with reduce motion: no pulse, the word and colour still change); the slip's Hang pose; Second Wind refills to 30%; shown but frozen in the tutorial (half on the coin row, its gold ring); absent in the Weekly Climb.
- Design: a 2-, 3- and 4-floor gap: one stretch of plain wall with a tape X on every floor and the cornice broken between them; the "↑ ×n" sign one floor below on the pillar, never over a frame; with too little Strength the sign is grey with the red ✕ badge (check in greyscale: the badge shows it). BIG JUMP! with its coins; DODGE! without coins or haptic.
- Design: the building-cleared screen with the skills line fits an SE at the default text size (Apartment Block, 2-line title; Sky Palace with its stage lines); the next menu rolls the levels to 0 once.
- Regression: menu square tiles (dots, pips, WEEKLY's look) work in the rails; the shop's GEAR tab is the old Upgrades tab; the building-cleared screen otherwise unchanged.
- Accessibility: each skill button reads "Stamina, level 3 of 10, next 93 percent of the roof, buy for 120 coins".

## Context for agents

- **The square tiles moved to side rails on purpose:** on an iPhone SE the bottom group already ended 86 pt under the climber's feet, so a 96-tall skills row under the four tiles would cover the climber. The one-line wordmark is what makes room for two tiles per rail. Don't move the rails back under CLIMB! or the row above the climber.
- **The skills row sits above CLIMB! on the menu and under PLAY AGAIN on game over:** on the menu CLIMB! keeps the bottom, thumb-first spot; on game over PLAY AGAIN stays the first action after the result, so retrying is still one tap where it always was.
- **Tile names are sentence case** so "Strength" fits the SE game-over tile at 13; don't make them capitals.
- **The grip bar is under the climber's feet, not in the HUD corners:** the only place that is both in the player's eye line and over wall already climbed. Never move it above or beside the climber.
- **The too-far sign must never rely on colour:** the ✕ badge is what tells it apart.
- **A long gap's cornice is broken** because the cornice is a hold; a whole cornice across a long gap would read as somewhere to grab.
- **Pacing** (`dart run tool/pacing_sim.dart`, 400 simulated players, seed 2026), with `kSkillBaseCost` 5, `kSkillCostGrowth` 1.4, `kSkillBuildingStep` 15, Stamina 55% → 300%, 1 m of grip a coin:

  | Building | Level 0 → 9 price | Climbs | Target | Minutes |
  |---|---|---|---|---|
  | 1. Corner House | 5 → 100 | 2.1 | ≈ 2 | 1 |
  | 2. Apartment Block | 80 → 1650 | 3.6 | ≈ 3 | 3 |
  | 3. Office Tower | 160 → 3200 | 4.2 | ≈ 4 | 4 |
  | 4. Grand Hotel | 230 → 4750 | 5.7 | ≈ 6 | 6 |
  | 5. Sky Palace | 310 → 6300 | 8.1 | ≈ 8 | 10 |
  | Stage 1 | | 24 | ≈ 23 | 24 |

  The simulation's player: picks up half the coins the spawner lays, falls on a hazard row with a chance of 1.2% at difficulty 0 rising to 3.5% at 1 (pigeons less with Agility's dodge, leaps less with its quicker leap), gets 0.4 close calls a row (wider with Agility), buys the cheapest useful skill after each climb (Strength only where long gaps are, Agility only where pigeons are), and spends 25 s between climbs. It plays after the tutorial. These are guesses until real play data exists: retune from analytics, not from the table.
- **Why the prices changed with the grip:** with the endless pace the taller buildings fall less, and the grip alone (any share at 0 and at 10, any refill) couldn't give both a Corner House cleared on the 2nd climb and a Sky Palace on the 8th: the Corner House has the fewest coins a metre (nothing in its first 19 m). A cheaper first level (5) and a steeper building step (15) do it; each Stamina level gives a quarter of the height more (55% → 300%).
- **Stage 1 is short on purpose:** about 23 climbs, the sum of the per-building targets; stages repeat endlessly from Phase 3, so the long game comes from repeating, not from one long stage.
- **A coin gives the grip of 1 m, not 1% of the bar:** 1% grew with the building (the bar is a share of its height), and on the Grand Hotel and the Sky Palace the coins alone kept the grip full at Stamina 0. Keep the refill in metres.
- **The long jump is held, not physical:** the climb's speed and the jump's arc don't change with Strength beyond the speed bonus; the jump waits at the top of its arc until the gap is past (`_BigJump` in the game). A jump too far isn't held: it comes down on the gap's bare wall after its first floor.
- **The Weekly Climb's seeded layouts must not change:** long gaps draw nothing from the spawner's random numbers when the course allows 1 floor only, and skill rolls (Agility's dodge) use no random numbers at level 0. Don't add draws on the Weekly path.
- **BIG JUMP!'s coins are not multiplied by Income** (they aren't in Income's list); its close-call part is.
- **The tutorial climb never drains the grip** (it shows it, and only the coin row lowers it) and ends near 57 m: a new player's first climb almost reaches the Corner House roof (60 m) before any skill.
