---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: needs-review
updated: 2026-12-19
---

# Climbing run

## Behavior

The core run: a free runner climbs the face of an infinite building, hand over hand up three columns of windows (sills, frames and ledges are the holds), the score is the height in meters, one hit ends the run.

**Controls.** Swipe left/right: leap to the next window column. Swipe up: jump (clears a bare-wall gap). Swipe down: duck (pigeons pass over). Keyboard on simulator: arrows / WASD, Space, P.

**Obstacles** (generation rules in `lib/game/spawner.dart`, tested): shutters, AC units and balconies block one column (never all three in a row); bare wall (a stretch of a column with no windows, nothing to hold: jump over it or switch column, replaces the old missing rungs, same timings and rules); a neighbour leans out, flashes a warning and drops a flower pot down that column; a pigeon glides in at the screen edge and hovers there with a warning, then crosses all three columns at head height.

**No ladders.** The building has no ladders: the climber holds the windows themselves. Only the look changes; lanes, timings, hit boxes, the spawner rules and every number in `config.dart` stay as they were (a "lane" in the code is a window column).

**Pickups.** Coins. The rocket charges from coins collected during the run (`coinsForBoost`, 25 at upgrade level 0). Helmet absorbs one hit. Magnet pulls nearby coins. Rocket: fast, invulnerable climbing that smashes obstacles. Durations and charge come from the upgrade levels (see [[shop]]).

**Difficulty.** Speed ramps over the first **2,000 m** (`kDifficultyMeters`, was 1,500), then creeps up slowly.

**Close calls and combo** (the risk/reward layer). A hazard that passes below the climber without hitting counts as a close call when the dodge was late:
- blocker or pot: the climber left that hazard's column at most **0.35 s** before it reached them;
- bare wall: the jump started at most **0.30 s** before the gap's top reached the climber's feet;
- pigeon: the duck started at most **0.30 s** before the pigeon crossed the climber.

Each close call within **4.0 s** of the previous one raises the combo (×1 … ×5, capped); after 4 s without one it resets to ×1. Each close call gives **2 × combo** coins (they also charge the rocket), a pop text above the climber ("CLOSE CALL!", then "×2", "×3"…), a light haptic and the `close_call` sound. The score stays height only. Close calls don't count during the tutorial or the rocket.

**Altitude zones** (`kZones` in config): STREET 0 m, DOWNTOWN 150 m, SKYLINE 400 m, SUNSET HEIGHTS 900 m, NIGHT TOWER 1,600 m, STRATOSPHERE 2,600 m. Crossing a zone start shows a 1.6 s banner ("SKYLINE · 400 m"), plays `zone`, a medium haptic, and awards **25 × zone index** coins. Every 100 m that isn't a zone start: a small floating "100 m", a light haptic and `milestone`. The best zone ever reached is saved in the stats.

**Every reward lands in the coin chip** (the player sees where the coins go). Coins picked up keep their sparkle and the chip's bump. Every other reward flies into the HUD coin chip with `CoinFly`, and the chip holds its old number until the coins land:
- **zone bonus:** from the zone banner's "+{n}" line, as the banner settles;
- **trophy and weekly goal:** from the toast's coin amount, when the toast is fully in;
- **close call:** a short flight of a few coins from the pop text above the climber;
- **tutorial reward:** from the "You're ready!" banner (as before).
Flights never take input, never cover the climber's next floors for long, and stop with the climb (pause, death, Second Wind): coins in the air land at once. Reduce motion: no flights, the chip counts up.

**Second Wind** (revive, the future rewarded-ad hook). On death outside the tutorial, once per run and only when the run reached at least **50 m**, a "SECOND WIND?" dialog appears 0.7 s into the fall, with a **5 s** countdown ring, the height and "Xm to your best" when it applies, and "Continue · 200 coins" (disabled with "you have N" when banked + run coins < 200; the cost is taken from banked coins first, then the run's) and "No thanks". If the player can't afford it, the dialog is skipped. Accept: every hazard between 1 floor below and 3 floors above the climber is removed, **2.0 s** invulnerability, a 3-2-1 countdown (0.5 s per beat), then the run continues. Timeout or "No thanks": game over. In Part 2 a "Watch ad" option joins the coin button.

**Pause and resume.** Pause (button, P/Esc, or the app going to the background) freezes everything. Resume shows a 3-2-1 countdown (0.5 s per beat) before the climb continues.

**Going to the background banks the climb so far.** When the app leaves the foreground during a climb (playing, 3-2-1, paused, Second Wind or falling), what the climb earned until then is saved as a checkpoint: its coins (after any Second Wind cost already paid), its time played and its mission progress. If the app is then killed, nothing earned is lost; the climb doesn't count as a finished climb and makes no score. If the player comes back, the climb carries on, and at its end only what came after the checkpoint is banked: nothing counts twice. The Second Wind ring stops while the app is in the background and goes on when it returns.

**Death is staged:** 70 ms hit-stop, a 35% white flash (120 ms), the world at 0.35× for 450 ms, the climber falls with three stars around the head; game over (or Second Wind) follows at **0.9 s** (`kDeathDelay`, was 1.3 s). Reduce motion: no flash, no slow motion.

**Readable hazards (fairness at any speed):**
- The pot thrower times its throw by time-to-impact, not a fixed timer: it throws when the pot would reach the climber in **0.85 s** at the current speed, with a 0.5 s windup pose before. During the windup a red column (`#E53935` at 15%) marks the target ladder down to the bottom of the screen, with a pulsing landing ring at the climber's height.
- The pigeon is visible for its whole warning: it glides in at the edge of the screen, hovers flapping at head height for about 1 s with a warning sign above it, while a red band marks its flight line across the screen; then it flies across. A "duck" ↓ sign pops up beside the climber at the moment a duck would still cover the whole crossing. It reaches the near ladder about 1.25 s after it appears (middle 1.6 s, far 2.0 s), as before.
- Warnings pulse (scale 0.9–1.15, 2.5 Hz), never blink faster than 3 times a second.
- Shutters are drawn closed until they are 55% of the screen above the climber, then swing open (180 ms), telling you the column just got blocked.
- Bare wall reads at a glance: the column's windows stop, the wall there is plain (no sill, no frame, no flower box) with a few cracks, and a small "jump" ↑ sign sits one floor below.
- Hazards, pickups and the climber have the ink outline (`Palette.uiInk`); hazards also a soft drop shadow; decoration never does. The holds of the three climbing columns (sills and frames) get an ink under-stroke so they read at any speed and on every facade. No decorative flower boxes on a floor where a hazard is in the same column. The climber is drawn 1.15× bigger (hit box unchanged).

**Game feel:** lane change leaves two dust puffs; jump squashes and stretches; a shield break throws the helmet off with a blue ring and "SAVED!"; the rocket shows speed lines and a slight zoom-out, and its flame flickers in the last 0.6 s; coins sparkle and the HUD coin chip bumps; "ROCKET!" banner when it fires. One banner at a time (queue), at 30% of the screen height.

**Building zones:** the facade colour changes with the altitude zone (brick up to 400 m, sandstone `#D8B48A` to 900 m, glass office `#3E6A8A` to 1,600 m, night concrete `#6E7487` to 2,600 m, dark scaffold `#2A2F4A` above), alongside the sky.

**Status bar:** hidden during a run, light style on menus.

## Design

- **Weekly climb** ([[weekly-climb]]): in a weekly climb, the WEEKLY chip under BEST and the twist's start banner.

> Part 2 changes this screen: Second Wind's video row, the dialog when only a video is ready, and supporters' free continue are designed in [[rewarded-ads]].

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

### HUD

**Purpose:** height, coins and the boost at a glance, around the edges, never over the climber's path.

```
SafeArea (the status bar is hidden; the Dynamic Island inset is still respected), 16 side margins
Left column                                   Right column
[OutlinedText meters 44]                      [CoinChip] 8 [RoundIconButton 44 pause]
4                                             8
[StatChip "BEST 312m"]                        [Boost meter, as wide as the row above]
8                                             8
[Combo chip (only while the combo is 2 or more)] [Power-up badges row (existing _Badge)]
```

- **BEST chip.** Once the best is passed it turns gold (`uiGold` fill, ink text) and reads "NEW BEST".
- **Boost meter:**
  - 18 tall, radius 9, ink at 60% track, 2 px ink border;
  - fill `uiGold`, or `flame` while boosting;
  - a "ROCKET" label (13 w900, cream at 80%) inside the track, on the left;
  - the rocket icon (18) sits at its left.
  - Above 80% charge: the fill pulses (alpha 0.7↔1.0, 1.2 s) and the icon wiggles ±6°.
- **Combo chip:**
  - a `StatChip` holding "×3" (OutlinedText 26 in `uiGold`);
  - under it, a compact `ProgressBar` 56 wide that drains linearly over the 4 s combo window (fill `uiAccent`);
  - it pops (scale 1.3→1, 150 ms) when the combo rises, and fades out (200 ms) when it resets.
- **CoinChip:** bumps on each coin; the `CoinIcon` spins once every 10 coins (scaleX 1→0→1, 200 ms). It shows the climb's coins minus the coins still in the air (see Coin flights): a coin picked up during a flight adds 1 and bumps at once.
- **Gain tag:** the "+{n}" that `CoinFly` shows beside the chip when a reward lands ([[menu]], Shared design system). In the HUD it sits left of the chip, vertically centred on it, so it never enters the top safe area.
- **Text scale** is clamped to 1.3×.

### Pop texts, banners and toasts

- **`PopText`:** drawn in the world with `TextPainter`, like `HeightMarkers`, and anchored 40 units above the climber.
  - It rises 30 units over 600 ms and fades over the last 200 ms. A new pop replaces the current one.
  - Style: white fill with a 4 px ink stroke. Uses:
    - "CLOSE CALL!": 20, white; on combo, "×2", "×3"… at 26 in `uiGold`;
    - then "+4" (17, `uiGold`) just below it;
    - "SAVED!": 20, `#9BE7FF`;
    - "No harm done" in the tutorial: 20, cream `uiCream`;
    - "100 m": 17, cream.
- **`BannerQueue`:** a Flutter overlay centred at 30% of the screen height. `IgnorePointer`.
  - One banner at a time, first in first out, at most 3 waiting (when full, the oldest 100 m pop is dropped first).
  - Motion: in 400 ms `elasticOut` (scale 0→1), hold, out 250 ms (fade plus 40 pt up).
  - Reduce motion: 150 ms fades.
  - Banners:
    | Banner | Look | Total time |
    |---|---|---|
    | Zone | zone name OutlinedText 40 cream; under it "400 m · +50" (20, `uiGold`, with `CoinIcon` 20) | 1.6 s |
    | NEW BEST! | 48, `uiGold` (the existing banner moves into the queue) | 1.6 s |
    | ROCKET! | 40, `flame #FF9F1C` | 1.0 s |
    | Tutorial end | see [[first-run-tutorial]] | — |
- **Mission toast:** its own slot, so it never waits behind a banner. Specified in [[missions-and-rank]].

### Coin flights

**Purpose:** "I just got 50 coins for SKYLINE: I see them go into my coins without looking away from the ladder for more than a blink."

Every reward that isn't a picked-up coin flies into the HUD `CoinChip` with `CoinFly.toChip` ([[menu]], Shared design system). The size of the shower follows the amount (the tiers are defined there). The chip shows the old number until each coin lands.

| Reward | Flies from | Starts | Tier (usual amounts) | Gain tag |
|---|---|---|---|---|
| Zone bonus | the `CoinIcon` of the banner's "400 m · +50" line | 500 ms after the banner starts (once its `elasticOut` has settled); the banner keeps showing "+50" | small (25, 50) or medium (75–125) | yes |
| Trophy | the "+400" of the toast's second line | when the toast is fully in (200 ms) | medium or big | yes |
| Weekly goal | the "+300" of the toast's second line | when the toast is fully in (200 ms) | medium or big | yes |
| Close call | the "+4" pop under "CLOSE CALL!" (the world position turned into screen coordinates with the camera, at the moment it appears) | with the pop | tiny (always 3 coins, 2–10) | no: the pop already shows the amount |
| Tutorial end | the "You're ready!" banner, 30% of the screen height | 1,350 ms after the banner starts, as it fades | small or medium | yes |

**Close calls stay light.** They come often and right where the player is looking, so their flight is the tiny tier: 3 coins of 16, 40 ms apart, 350 ms each, on `easeOutCubic` (they leave the climber fast and slow down near the chip). The curve bends toward the right edge (control point: the chip's x, the pop's y minus 120), so the coins are clear of the climber's ladder in about 100 ms and the whole flight is over in 430 ms, before the pop fades. No haptic and no `coin` sound: the `close_call` sound and haptic already play. The combo chip and the rocket meter change at once; only the coin count waits for the coins.

**Several flights at once.** Each reward has its own flight; they never wait for each other. The chip always shows the climb's coins minus what is still in the air, so overlapping flights and picked-up coins add up and the last landing ends on the exact total. At most 24 coins are in the air: a new flight that would pass that lands the oldest flight at once (its coins go into the chip with one bump). The gain tag adds up overlapping flights ("+50" becomes "+450") and starts its hold again.

**When the climb stops,** every coin in the air lands at once: pause (button, P/Esc, background), the hit that ends the run (before the hit-stop), Second Wind, the 3-2-1 countdown. The chip jumps to the exact total with one bump and no sound. A reward earned while the climb is stopped gets no flight: its coins go into the chip at once, with the bump.

**Nothing covers the climber for long.** Flights are `IgnorePointer` and drawn over the world, under the pause button's hit area. Zone, trophy, weekly and tutorial flights start at or above 30% of the screen height, well above the climber (74%), and end in the top-right corner. Only close calls start near the climber, and they leave it within about 100 ms.

**Reduce motion:** no flights and no rise on the gain tag. The chip counts up over 400 ms from the moment the reward is given; the gain tag fades in, holds 800 ms and fades out.

**Accessibility:** flights and the gain tag are excluded from semantics. The zone banner's announcement already says the coins; trophy and weekly toasts already announce theirs. Close calls announce nothing (too frequent).

### Second Wind dialog

**Purpose:** "I just fell at 612 m, near my best. Let me keep going."

```
scrim; the world freezes the moment the dialog appears
AppDialog
[Title, ink w900 32: "SECOND WIND?"]
8
[CoinChip, centred: banked + run coins, e.g. 640]
16
[Countdown ring, 120 pt: track creamDeep 10 pt; fill uiAccent, draining clockwise, linear, 5 s;
  in the centre: seconds left, OutlinedText 56 white, 5…1]
16
[OutlinedText 32 uiAccent: "612m"]
4
[15 w800 ink: "28m to your best"  (only when it applies)]
24
[Main: ChunkyButton big, uiGold, ink label: "CONTINUE" CoinIcon "200"]
   (Part 2: the "Watch ad" button (success, ink label) goes right here, 12 below; the buttons are a Column, so adding it only pushes "No thanks" down)
12
[Text button, 44 tall, full width, 15 w800 ink 70%: "No thanks"]
```

**Countdown.** Each second the number punches (scale 1.2→1, 150 ms), with `countdown` and a light haptic.

**Disabled state** (only reachable in Part 2, because in Part 1 the dialog is skipped when you can't afford it):
- the disabled ChunkyButton;
- a 13 w800 ink caption under it: "You have 120".

**Interactions**
- **Taps** are ignored for the first 300 ms, so a swipe in progress can't hit a button.
- **CONTINUE:**
  - the coin chip counts down by 200 (300 ms), then the dialog fades out (150 ms);
  - the removed hazards burst into debris;
  - the climber reappears on its ladder and blinks at 2.5 Hz (alpha 1↔0.5) for the 2.0 s of invulnerability, with the shield ring drawn in cream;
  - then the `CountdownOverlay`.
- **No thanks, or the ring runs out:** the dialog fades out (150 ms), then game over.

**Accessibility**
- When the dialog opens, the screen reader announces it as "Second wind. Continue for 200 coins, or no thanks."
- When `MediaQuery.accessibleNavigation` is on (VoiceOver or TalkBack), the ring doesn't run out by itself (timing must be adjustable). The number then shows a pause icon instead of the seconds.

### CountdownOverlay (resume and Second Wind)

- The world stays frozen and the HUD stays visible.
- The digits are centred: OutlinedText 96 white, stroke 12.
- Each 0.5 s beat: the digit scales 1.4→1 (`easeOutBack`, 200 ms) while it fades in (100 ms), then fades out over the last 100 ms.
- Each beat plays `countdown` and a light haptic.
- Reduce motion: no scaling, fades only.

### Death

1. **70 ms hit-stop.**
2. **White flash:** a full-screen white layer at 35% that fades out over 120 ms (`easeOut`).
3. **Slow motion:** 0.35× for 450 ms, then back to 1× over 200 ms.
4. **The fall:** the climber falls and spins (existing). Three stars orbit the head: five-point stars, radius 6, `warning #FFD23F`, with a 1.5 ink outline, on an orbit of radius 16 at 2 turns per second.
5. **The HUD** fades out over 150 ms as game over appears.

Reduce motion: steps 2 and 3 are skipped.

### World art rules

These apply to the code-drawn art now and to the PNGs later (`docs/ASSETS.md`). Sizes are in design units.

**What gets an outline and a shadow**
- **Ink outline (`uiInk`):** each shape is drawn twice, first in ink with the stroke 2.5 wider (or the circle radius 1.5 larger), then in its colour. This applies to hazards, pickups (coins: 1.5) and the climber.
- **Hazards only:** a hard drop shadow, `#0000004D` offset (3, 5), no blur, drawn first.
- **Decoration** (windows, flower boxes, pipes, signs): never an outline or a shadow. That is how a hazard reads as a hazard.
- **Ladders:** rails and rungs get an ink under-stroke at 50% alpha, 2 wider than the line, so they read over lit windows.

**Hazards and their warnings**
- **Missing rungs:** the space between the rails is filled with `#00000045` (a hole). The yellow stripes are 5 wide with the ink outline. A "jump" sign sits one floor below, 44 to the left of the ladder: a rounded square 22, radius 5, `warning` fill, 2 ink border, with an ink ↑ (3 wide).
- **Shutters:**
  - drawn closed, flat over the window, until they are 55% of the screen above the climber;
  - then each one swings out from its hinge: scaleX 0.2→1, 180 ms `easeOutBack`.
- **AC:** three cream vapour puffs (radius 3→6, alpha 0.6→0, 800 ms loop) at the vent.
- **Balcony:** the ink outline, with the slab darkened to `#6E5446`.
- **Pot windup:**
  - a red column (`#E53935` at 15%, 40 wide, centred on the target ladder) from the window down to the screen bottom, fading in over 150 ms;
  - a landing ring at the climber's height: an ellipse 30 × 10, a 3 stroke in `#E53935` at 50%, scaling 0.6↔1.0 at 2.5 Hz.
- **Pigeon** (positions in screen x for a pigeon from the left; from the right, mirror them: x → 400 − x). Its tuning numbers move to `config.dart` (`kPigeonWarnTime`, `kPigeonFlySpeed`, …).
  - **The bird:** drawn at **1.25×** around its centre (hit box unchanged, 36 × 22), so the drawn body (about 38 × 21) is no longer smaller than the hit box. Body and head `pigeon #D5DBE8`, wing `pigeonWing #9AA4BA` (both values change), neck `pigeonNeck` and the `warning` beak kept, white eye ring (radius 2.5) kept. The ink outline and hazard shadow as every hazard, scaled with it (so the outline reads about 3 wide). Pale body with an ink outline: the body stands out on the dark facades (glass 4.2:1, concrete 3.4:1, scaffold 9.4:1), the outline on the light ones (sandstone 8:1, brick 4.2:1, lit windows).
  - **Warning, `kPigeonWarnTime` 1.1 s** (was 0.9; it starts as now, when the pigeon's row reaches the top of the screen, with `pigeon_warn`: a quick wing flutter, then a low "coo-coo", 0.5 s):
    1. 0–0.25 s, **glide in:** the centre moves from x −40 to x **18** (`easeOutCubic`), wings flapping.
    2. 0.25–0.95 s, **hover:** at x 18, flapping (the existing `sin(t × 22)`), bobbing with the head height as now. The beak tip (about x 52) stays left of the near ladder's left rail (x 56).
    3. 0.95–1.1 s, **wind-up:** it pulls back to x **10** (`easeIn`), the tell that it's about to go.
    4. At 1.1 s it **launches** from x 10 at **300 u/s**, as now. It reaches the near ladder 0.14 s later (1.24 s after it appeared; was 1.21), the middle 1.62 s (was 1.57), the far 1.99 s (was 1.97).
  - **Warning sign:** the warning triangle (pulsing as all warnings) above the bird, centred at (x 24, 46 above the flight line), during the warning only; it fades out over 100 ms at launch.
  - **Flight band** (the horizontal twin of the pot's red column; replaces the dotted line): the whole screen width, **30 tall**, centred on the flight line, `danger #E53935` at **15%**, with a 2-wide line along its top and bottom edges in `danger` at **50%**, so it reads on the dark facades too. It fades in over 150 ms when the warning starts, follows the head height with the bird, stays during the flight, and fades out over 150 ms once the bird's hit box has fully passed the climber's. Always drawn behind the climber (also after launch, when the bird itself goes over the climber).
  - **Duck sign** (the jump sign's twin: `warning` rounded square 22, radius 5, 2 ink border, an ink ↓ drawn like the jump sign's ↑ upside down, 3 wide): centred on the flight line, **48** from the climber's centre on the side away from the bird, following the climber when they change ladder. It appears when the bird's time to reach the climber's ladder (the remaining warning plus the flight to the overlap, recomputed every frame) is **≤ `kDuckTime` − (36 + 34) / 300 − 2 / 60 ≈ 0.38 s** (`kPigeonDuckSignTime`; the two 60 Hz frames absorb frame steps) **and** the climber's current duck, if any, won't last until the bird has fully crossed them (with the same 2 frames to spare): ducking right then always dodges it. Pop-in: scale 0.6→1, 120 ms `easeOutBack`. It plays `duck_now` as it pops (a short bright blip falling a fifth), once per sign. It fades out over 100 ms once a duck covers the crossing or the bird reaches them. Each pigeon can have its own sign, but only one shows at a time: the earliest-arriving pigeon that still needs a duck (on a tie, the first spawned). With two pigeons at once (Pigeon Parade), a duck at the first sign may end before the second bird has crossed: then the second sign shows, meaning "duck again" (a swipe down while ducking restarts the duck); when one duck covers both, only one sign shows.
  - **Reduce motion:** the wings stay raised (no flapping); the glide in, the wind-up and the flight still move (they are the mechanic); the duck sign fades in (100 ms) instead of popping. The band and the duck sign never pulse.
- **Warning triangles:** pulse (scale 0.9↔1.15 and alpha 0.7↔1.0, sine, 2.5 Hz) instead of blinking.

**The climber**
- Drawn at 1.15× (the hit box stays the same).
- A white highlight dot on the hair (radius 2 at (-3, -27)).
- Its colours come from the selected climber's palette ([[shop]]).

**Feedback effects**
- **Lane change:** two cream puffs at the old ladder (radius 4→10, alpha 0.6→0, 200 ms).
- **Jump:** squash (1.1, 0.9) for 80 ms at take-off, stretch (0.92, 1.1) at the top of the arc.
- **Duck:** three short horizontal motion lines (ink at 40%) beside the climber, 200 ms.
- **Shield break:**
  - the helmet bursts into 6 `helmet` debris pieces;
  - a ring (`#9BE7FF`, 4 stroke) grows from radius 30 to 90 and fades over 300 ms;
  - an 80 ms hit-stop and "SAVED!".
- **Rocket:**
  - 8 white speed lines (2 wide, 60–140 long, alpha 0.5) at random x, falling at 3× the scroll speed;
  - the camera zooms out to 0.96 (200 ms `easeOut`) and back (300 ms) at the end;
  - in the last 0.6 s the flame length swings 0.5↔1 at 6 Hz (its length changes, not its alpha).
- **Coins:** on pickup, 4 sparkles (`coinShine` crosses, 6 long, flying out over 250 ms).
- **Debris:** each burst uses 2 colours (the hazard's colour and ink) and mixes squares with triangles.

**Building zones.** New palette entries; each zone's shade is the facade lerped 12% toward black.

| Zone | Facade |
|---|---|
| up to 400 m | brick `#C9694C` (existing) |
| to 900 m | `facadeSandstone #D8B48A` |
| to 1,600 m | `facadeGlass #3E6A8A`; windows keep cream frames |
| to 2,600 m | `facadeConcrete #6E7487` |
| above | `facadeScaffold #2A2F4A` |

The facade cross-fades over one floor at each zone start.

## Copy

English only. Heights are written with no space before the unit ("612m"), as the HUD already does; coin amounts over 999 take a comma ("1,000"). `{n}` marks a number. Screen reader labels never contain the "·" or "×" symbols: they spell things out.

### HUD

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Height | always | {n}m | 7 |
| BEST chip | a best exists and isn't passed yet | BEST {n}m | 12 |
| BEST chip, passed | after passing the best in this climb | NEW BEST | 10 |
| Rocket meter label | always | ROCKET | 8 |
| Combo chip | combo 2 or more | ×{n} | 3 |
| Gain tag, beside the coin chip | a zone, trophy, weekly or tutorial reward lands | +{n} | 6 |
| Screen reader: height | | {n} meters | |
| Screen reader: BEST chip | | Best, {n} meters / New best | |
| Screen reader: coin chip | 0 / 1 / many | 0 coins / 1 coin / {n} coins | |
| Screen reader: pause button | | Pause | |
| Screen reader: rocket meter | charging / flying | Rocket, {n} percent charged / Rocket on | |
| Screen reader: combo chip | | Combo, times {n} | |
| Screen reader: power-up badges | while active | Magnet on / Helmet on | |

### Pop texts (above the climber)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Close call | first close call of a combo | CLOSE CALL! | 12 |
| Combo | each close call while the combo rises | ×2 / ×3 / ×4 / ×5 | 3 |
| Close-call coins | under the pop | +{n} | 4 |
| Helmet breaks | the helmet takes a hit | SAVED! | 8 |
| Every 100m | not a zone start | {n}m | 7 |
| Hit in the tutorial | see [[first-run-tutorial]] | No harm done | 14 |

### Banners

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Zone name | crossing 150m | DOWNTOWN | 14 |
| Zone name | crossing 400m | SKYLINE | 14 |
| Zone name | crossing 900m | SUNSET HEIGHTS | 14 |
| Zone name | crossing 1,600m | NIGHT TOWER | 14 |
| Zone name | crossing 2,600m | STRATOSPHERE | 14 |
| Zone name (never on a banner: the start zone, used in stats and missions) | | STREET | 14 |
| Zone line | under the zone name | {n}m · +{coins} (with the coin icon) | 16 |
| New best | passing the best | NEW BEST! | 10 |
| Rocket | the rocket fires | ROCKET! | 8 |
| Screen reader announcement: zone | | {Zone}, {n} meters, {coins} coins | |
| Screen reader announcement: new best | | New best! | |

Zone names are written in capitals on screen; a screen reader reads them in normal case ("Skyline"), so labels use normal case.

### Second Wind dialog

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | SECOND WIND? | 14 |
| Coin chip | always | {n} | |
| Countdown | 5 s | 5 / 4 / 3 / 2 / 1 | |
| Height | always | {n}m | 7 |
| Distance to best | below the best only | {n}m to your best (1m to your best) | 24 |
| Main button | always | CONTINUE (coin icon) 200 | 16 |
| Caption under the button | Part 2, can't afford | You have {n} | 20 |
| Text button | always | No thanks | 14 |
| Screen reader announcement | the dialog opens | Second wind. Continue for 200 coins, or choose No thanks. | |
| Screen reader: main button | | Continue for 200 coins | |
| Screen reader: main button, disabled | Part 2 | Continue for 200 coins, dimmed, you have {n} | |
| Screen reader: ring | normally / screen reader on | {n} seconds left / Timer paused | |

### CountdownOverlay

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Digits | each beat | 3 / 2 / 1 | 1 |
| Screen reader announcement | the countdown starts | Get ready | |

### Game-over cause (the existing death messages, kept)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Shutters | | Smacked by open shutters | 36 |
| AC unit | | Head-first into an air conditioner | 36 |
| Balcony | | Crashed into a balcony | 36 |
| Missing rungs | | Missed the rungs and slipped | 36 |
| Flower pot | | Bonked by a flower pot | 36 |
| Pigeon | | Ambushed by a pigeon | 36 |

The short names for the stats are in [[settings-and-sound]].

## Screens

![Run HUD: zone banner, coins, NEW BEST chip](screens/climbing-run-run-hud.png)

Run HUD: zone banner, coins, NEW BEST chip. iPhone 18 Pro, iOS simulator.

![Pigeon about to cross: red band, duck sign beside the climber](screens/climbing-run-pigeon-duck-sign.png)

Pigeon about to cross on brick: the red flight band and the ↓ duck sign beside the climber. iPhone 17 Pro Max, iOS simulator.

![Pigeon hovering at the edge on the night facade](screens/climbing-run-pigeon-night.png)

Pigeon hovering at the left edge on the night facade, with its warning sign and the red band. iPhone 17 Pro Max, iOS simulator.


## How to test

- No ladder is drawn anywhere: the run on every facade (debug start at 0, 400, 900, 1,600 and 2,600 m), the menu, the shop's climber previews, the tutorial, the icon and the store screenshots. The climber climbs hand over hand on the windows of three clear columns.
- Bare wall: swipe up before it, the climber leaps over it; stay in it, the run ends with the bare-wall message; switching column also dodges it. Its "jump" sign shows one floor below. The spawner's fairness tests still pass.
- Unit tests: `isCloseCall` for each hazard type, with timings just under and just over each threshold; combo increments within 4 s, resets after, caps at ×5; spawner fairness tests still pass.
- Start a run at 390 m (debug start meters) and see the SKYLINE banner fire once at 400 m with the coins.
- Dodge a blocker late: "CLOSE CALL!" pops, 3 small coins fly from its "+2" into the chip in under half a second and it goes up by 2; a second one within 4 s shows "×2" and "+4".
- Start at 390 m: at 400 m, once the banner has popped in, coins fly from its "+50" into the chip, which shows the old count until they land; "+50" rises beside the chip and fades. A trophy toast and a weekly goal do the same from their coin amount, with more coins for bigger amounts.
- Pick up coins while a reward is flying: each one still adds at once, and the chip ends on the exact total. Two close calls and a zone bonus in a row: the flights overlap and the total is exact.
- Pause or die while coins are flying: they land at once and the chip shows the exact total. Reduce motion: no flights, the chip counts up and the gain tag only fades.
- Design: no flight stays over the climber's column for more than about 100 ms; flights never block a swipe. At 1.3× text the gain tag doesn't overlap the height.
- Die with 200+ coins: Second Wind appears, accept it, the countdown runs, the run continues with nothing on top of the climber; die again: game over directly.
- Pause and resume: 3-2-1 before moving.
- Design: pigeons, from both sides, on every facade (debug start at 0, 400, 900, 1,600 and 2,600 m): the bird is plainly visible at the edge for its whole warning, the red band crosses the screen at head height, the duck sign pops beside the climber about 0.4 s before the bird reaches them, with the `duck_now` sound (the bird's arrival plays the flutter and coo-coo) and ducking right then always dodges; ducking at the first sight of the bird is too early (the duck ends before it arrives). The hovering bird never overlaps the near column or the climber on it. The tutorial's pigeon step still slows down, prompts and passes; the Pigeon Parade glyph still reads on its chip.
- Design: no warning blinks faster than 3 times a second. At top speed (debug start at 2,500 m) the pot's red column shows at least 0.85 s before impact.
- Design: hazards have an ink outline and a shadow; decoration has neither. The climbing columns and their holds stay readable on every facade, lit or dark.
- Design: two banners never overlap. The mission toast and a banner can show together without covering each other or the climber.
- Design: reduce motion gives no white flash, no slow motion and no shake. The HUD doesn't overflow at 1.3× text.
- Design: with VoiceOver on, the Second Wind ring doesn't run out by itself.

---

## Context for agents

- Every tuning number lives in `lib/game/config.dart`; keep it that way.
- Close-call detection is a pure function (`lib/game/close_call.dart`) so its thresholds are testable; `Player` records `previousLane`, `lastLaneChangeAt`, `lastJumpAt`, `lastDuckAt` from `game.elapsed`.
- Score stays height only, so the leaderboards stay comparable; coins are the reward for skill.
- For the UI: `game.events` (a broadcast stream of `GameEvent`: zones, new best, rocket, close calls, missions, tutorial end), and notifiers `combo`, `countdown` (3, 2, 1, 0), `coins`, `boostCharge`. Banners, the mission toast and the countdown are in `lib/ui/run_banners.dart`; the Second Wind dialog is `lib/ui/second_wind_overlay.dart` and calls `acceptSecondWind()` / `declineSecondWind()` and reads `secondWindOffer`.
- A close call is judged the first frame a hazard's lower edge passes the standing climber's head (a pigeon: when it overlaps them sideways); the dodge must have happened within the window before that.
- New rows spawn `kSpawnAheadFloors` (3) floors above the screen, so at top speed the pot column still shows 0.85 s before impact; its windup can be shorter than 0.5 s there.
- `GameStatus.isLive` (playing, paused, countdown, dying, Second Wind) decides the hidden status bar and when platform sign-in may show.
- Debug builds can start high: `flutter run --dart-define=START_METERS=390`.
- Feeds [[missions-and-rank]] (run stats and events) and [[settings-and-sound]] (every sound and haptic goes through the feedback service).
- Warnings pulse rather than blink because of photosensitivity (no more than 3 flashes a second).
- The pigeon's timing to each column is kept within 0.05 s of what it was, so close calls, the spawner's row spacing and the tutorial don't change: the bird is now visible during the warning instead of off screen, and the warning grew by the 0.2 s it spends gliding in. The duck sign comes late on purpose: a duck lasts 0.65 s and the crossing 0.23 s, so ducking earlier than 0.42 s before the bird arrives fails; the sign is the "now", the bird and the band are the "get ready".
- The mission toast has its own slot instead of using the `BannerQueue`, so a zone banner never delays it and it never covers the 30% banner line.
- The Second Wind ring doesn't time out with a screen reader on: timing must be adjustable for those players.
- Close-call flights use `easeOutCubic` and bend toward the right edge (other flights `easeInCubic` with an upward bend) so they leave the climber's next floors at once: the player is dodging there.
- The chip shows the total minus the coins in the air, not a frozen number: a frozen chip would swallow the coins picked up during a flight, and overlapping flights would land on wrong totals.
- Coins in the air land at once when the climb stops, so the Second Wind dialog's chip and game over start from the true total.
- The HUD keeps the coins in the air in a `CoinLedger` passed to its `CoinChip`. A reward's coins are reserved in the same turn the game adds them (game events reach listeners before the frame's build); reserved later, the chip would show them and then drop. Banners and toasts call back with the event when its coins may leave (`onCoins`).
