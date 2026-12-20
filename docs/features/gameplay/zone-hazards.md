---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-19
---

# Zone hazards

## Behavior

Each altitude zone after STREET brings **one new hazard**, so climbing higher feels new, not just faster. A zone's hazard appears from its start height and keeps appearing higher up (mixed with the earlier ones). The first time a player meets one, a small hint pill names it (first 3 meetings only, like the tutorial coaching).

| Zone | From | Hazard | How it works | How to beat it |
|---|---|---|---|---|
| DOWNTOWN | 150 m | **Window-washer cradle** | a platform on two ropes, one column wide, sliding slowly sideways across the facade (90 u/s), reversing at the edges; blocks the ladder it's over | change column around it; it never moves faster than a lane change |
| SKYLINE | 400 m | **Gust** | leaves streak across one side of the screen for 0.9 s (warning), then the wind pushes the climber one column toward the other side, unless already at that edge | swipe against it during the warning: the climber leans in and holds; or use the push |
| SUNSET HEIGHTS | 900 m | **Neon sign** | a sign over two columns that flickers on and off (on 0.8 s, off 0.8 s); it hurts only when lit | pass it while it's dark, or change to the free ladder |
| NIGHT TOWER | 1,600 m | **Power line** | a cable across all three columns at hand height, with sparks | jump over it (like bare wall on all ladders, but shown as a cable) |
| STRATOSPHERE | 2,600 m | **Space junk** | a falling satellite part with a shadow ring on the target column 1.0 s before it arrives (time-to-impact, like the pot) | change column |

- Fairness rules from the spawner still hold: never all three columns blocked in a row, and every hazard is warned at least **0.85 s** ahead at top speed.
- A gust never pushes the climber into a hazard less than 1 floor away (it's skipped then).
- Nothing needs dodging during a gust's warning: no hazard row in the floors below a gust for its whole warning at top speed (plus a floor), and no flower pot in the row right after it, so holding into the wind never costs the climber a dodge.
- New hazards count as "dodges" for close calls and missions; new mission types: "Ride out 3 gusts", "Pass 5 neon signs while they're dark".
- Each hazard has its own fall cause and stats line.

## Design

Phone only, portrait. Sizes are in design units (the world is 400 units wide; lanes are the three window columns at x 88, 200, 312, each 64 wide (the window frame, [[climbing-run]] World art rules); a floor is 150, with one climbing window per column at its middle). The hazard art rules of [[climbing-run]] (World art rules) apply to every hazard below: an ink outline (each shape drawn first in `uiInk`, 2.5 wider), the hard drop shadow `#0000004D` offset (3, 5), static paints. Decoration around them (ropes, leaves, glow) never gets an outline or a shadow, which is how the dangerous part reads as the dangerous part.

### Fairness and comfort rules for every new hazard

- **Warned early enough on every phone.** On an iPhone SE only about 0.69 s of climb is visible above the climber at 760 u/s, so a hazard that relies on scrolling into view isn't enough. Every new hazard has a telegraph that starts **at least 1.0 s before impact at the current speed**, drawn at the top edge of the screen if the hazard itself isn't on screen yet.
- **No flashing faster than 3 times a second.** The neon sign's cycle is 0.625 Hz; sparks and warning pulses stay at or under 2.5 Hz.
- **One look per idea.** Yellow warning triangle with ink = "something is coming here"; the jump sign (`warning` rounded square with an ink ↑) = "jump"; a ring on a column = "something lands here". The new hazards reuse these instead of inventing new signs.
- **Reduce motion** (setting or system): what is the mechanic still moves (the cradle slides, the sign switches, the junk falls); what is decoration stops (no glow breathing, no travelling sparks, no tumbling, no motion lines).

**New palette entries** (`lib/game/palette.dart`):

| Token | Hex | Use |
|---|---|---|
| `cradleBody` | `#DDE2E5` (same as `acBody`) | the cradle's deck |
| `cradleStripe` | `#FF5A36` (same as `uiAccent`) | its safety stripe |
| `rope` | `#6D6D6D` (same as `bracket`) | the cradle's ropes |
| `windStreak` | `#FFF4E0` (same as `uiCream`) | gust streaks, at 55% |
| `leaf` | `#2E7D32` (same as `plantDark`) | gust leaves |
| `neonBoard` | `#2F4858` (same as `glassDark`) | the sign's backing board |
| `neonOn` | `#E86A92` (same as `curtainA`) | lit tube |
| `neonCore` | `#FFF4E0` (same as `signText`) | the lit tube's hot centre line |
| `neonOff` | `#5B4E66` | unlit tube (dull glass) |
| `cable` | `#1E2140` (same as `uiInk`) | power line |
| `cableGlow` | `#9BE7FF` | the glow along the cable, at 30% |
| `junkBody` | `#ECEFF1` (same as `rocket`) | space junk body |
| `junkPanel` | `#2F4858` (same as `glassDark`) | its solar panel, with `glassReflect` cell lines |

### Hint pill (first 3 meetings)

**Purpose:** name the new thing and the one move that beats it, at the moment it matters, without stopping the climb.

- **Where:** the mission toast's slot ([[missions-and-rank]]): centred, 60 under the HUD's top row. Hints and toasts share one queue there, and a hint always goes first (it is time-critical); a waiting toast shows after it.
- **Look:** an ink pill at 90%, radius 20, padding 10/16; a 28 `warning` circle with a 2 px ink border holding the hazard's glyph (a small version of its own art, ink); 8 gap; a Column: the hazard's name, 15 w900 cream, over the hint, 13 w700 cream 85%, 1 line (2 at large text).
- **When:** the moment the hazard's telegraph starts; it holds until the hazard has passed the climber (at most 2.5 s), then fades out (200 ms). In: slide down 16 and fade in, 200 ms `easeOut` (fade only with reduce motion). No sound (the telegraph already has one).
- **Which meetings:** the first 3 times each hazard appears, per install, counted in the progress store. Never during the tutorial or the rocket.
- **Accessibility:** a live region: it reads "{name}. {hint}" once.

### Window-washer cradle (DOWNTOWN, from 150 m)

**Look**
- **Deck:** 84 × 24, radius 4, `cradleBody`, hanging in front of the window it is over (a little wider than the 68 lintel and sill, so it plainly covers that window's holds), with a 6 tall `cradleStripe` band along its bottom; a front rail (two 3-wide `balconyRail` posts and a top bar, 18 above the deck). Ink outline and the hazard shadow on deck and rail.
- **On the deck (decoration, no outline):** a bucket (`magnetSteel`, 12 × 10) and a squeegee leaning on the rail.
- **Ropes:** two 2-wide `rope` lines from the deck's top corners straight up to the top of the screen, so the cradle is seen hanging before its deck scrolls in.
- **Direction:** two ink chevrons (›› or ‹‹, 8 tall) printed on the stripe show where it is sliding; they flip the moment it reverses.

**Motion:** it slides at 90 u/s and reverses at the outer columns (eases over 0.2 s at each end, so the turn is readable, not a snap). It crosses from one column of windows to the next in about 1.2 s, ten times slower than a lane change.

**Telegraph:** the ropes appear at the top edge 1.0 s or more before the deck reaches the climber, and the deck's chevrons show which way it's heading.

**Reduce motion:** unchanged (the slide is the mechanic). The bucket doesn't sway.

### Gust (SKYLINE, from 400 m)

**Telegraph, 0.9 s:**
- **Streaks:** 6 `windStreak` lines at 55% (3 wide, 40–90 long, round caps) blow in from the gust's side and cross the third of the screen on that side, at heights from 200 above to 100 below the climber, moving at 700 u/s, looping.
- **Leaves:** 5 `leaf` leaves (teardrops 8 × 5, no outline) tumble along with the streaks.
- **Edge marker:** at the climber's height, on the side the wind comes from, 12 in from the edge: the warning triangle ([[climbing-run]]: `warning` fill, ink border, pulsing at 2.5 Hz) with three ink chevrons beside it pointing the way the wind will push.
- **Sound and haptic:** a rising whoosh (`gust`) over the warning; no haptic until the push.

**The push** (after 0.9 s, unless held or at the far edge):
- the climber is moved one column downwind over 0.2 s (slower than a swipe, so it feels like the wind, not like the player), in the leap pose ([[climbing-run]], Climber poses), with the lane-change chalk puffs;
- the streaks speed up to 1,200 u/s for 0.3 s and the leaves fly past the climber;
- a medium haptic.

**Holding on (swiping into the wind during the warning):**
- the climber leans into the wind: the body rotates 14° toward the gust (100 ms `easeOut`) and squashes slightly (1.05, 0.95), holding until the gust ends; three short ink motion lines (40%) sit on its downwind side;
- the streaks part around the climber (they bend 20 units away from its hit box);
- a light haptic at the lean, and when the push would have come, the pop text "STEADY!" (20, cream, [[climbing-run]] PopText) and a light haptic;
- the lean eases back in 150 ms once the gust is over.
- A swipe into the wind during the warning never changes column; a swipe with the wind is a normal lane change.

**Already at the downwind edge:** the warning plays the same, and the climber leans against the window frame by itself at the push (no pop). Nothing moves.

**Skipped gusts** (the push would put the climber into a hazard less than 1 floor away) are never shown at all, so a warning is always followed by its push.

**Reduce motion:** the streaks and leaves still blow (they are the warning) but at half the count; the lean is a 6° tilt with no motion lines; no squash.

### Neon sign (SUNSET HEIGHTS, from 900 m)

**Look**
- **Board:** spans two neighbouring columns: from 32 left of one column's centre to 32 right of the other's (176 wide, from the outer edge of one window frame to the outer edge of the other), 60 tall, radius 8, `neonBoard`, mounted on two short `bracket` arms on the pillar between them, in front of both windows. Ink outline and the hazard shadow on the board.
- **Tube:** a single neon path inside the board, 16 in from its edges: a five-point star on the left, then a zigzag arrow pointing right. Drawn as a 6-wide stroke.
  - **Lit:** `neonOn` stroke with a 2-wide `neonCore` line down its centre, and a glow: the same path stroked 16 wide in `neonOn` at 30%. The board's border also glows (a 3-wide `neonOn` at 50% line just inside it).
  - **Dark:** the tube in `neonOff`, no core, no glow.
- The free column has nothing; the two covered columns are blocked only while lit.

**Rhythm:** lit 0.8 s, dark 0.8 s. The switch is a snap (it's a sign), with a short `buzz` sound when it lights.

**Telegraph:**
- **About to light:** over the last 0.3 s of the dark phase the tube brightens once from `neonOff` towards `neonOn` at 35% (a ramp, not a flash), so a player watching can time it.
- It enters the screen already cycling; with the free column always open, there is a safe option from the first moment it's seen.

**Passing it dark** counts for the mission (Copy), with no pop text of its own: the mission count is enough, and close calls already pop.

**Reduce motion:** no glow halo on the tube (the lit/dark colours alone carry the state), no board-glow; the switch stays a snap of colour.

**Not by colour alone:** lit has a glow halo and a bright core line; dark is a thin dull tube. The shapes differ, not just the hue.

### Power line (NIGHT TOWER, from 1,600 m)

**Look**
- **Cable:** across the whole width at hand height (26 above the climber's centre when it reaches them), sagging 18 in the middle (a quadratic curve), 6 wide in `cable`, with a 16-wide `cableGlow` at 30% under it so it reads on the dark facade. Ink is its own outline; it gets the hazard shadow.
- **Insulators:** at each wall edge a 12 × 18 `acBody` insulator stack with ink outline, where the cable is tied.
- **Sparks:** three 4-point stars (radius 6, `warning` with a `neonCore` centre) travel along the cable at 160 u/s and wrap around; every 0.5 s one of them bursts (scale 1→1.6→1, 150 ms). Never more than 2 bursts a second. Its sound (a `crackle` as it shows, then sparks crackling faster as it nears) is in [[settings-and-sound]] (Danger sounds).
- **Jump signs:** the jump sign ([[climbing-run]]: 22 rounded square, `warning`, ink ↑) one floor below the cable, on the wall 56 left of each of the three columns (on the pillars, and on the wall's left edge for the left column), as for bare wall. Same meaning, same place.

**Telegraph:** when the cable is 1.2 s from the climber and still above the screen, a warning triangle with an ink bolt (instead of "!") appears at the top edge, centred, and pulses at 2.5 Hz until the cable scrolls in.

**Jumping it:** the same arc and jump pose as over bare wall. Clearing it plays a short spark burst under the climber's feet (4 sparks, 200 ms).

**Reduce motion:** sparks sit still along the cable (no travel, no bursts); the glow stays.

### Space junk (STRATOSPHERE, from 2,600 m)

**Look**
- **Body:** a 30 × 26 `junkBody` box, radius 4, with one `junkPanel` solar wing (34 × 14, three `glassReflect` cell lines) broken off at an angle, and a bent `magnetSteel` antenna. Ink outline and the hazard shadow.
- **Fall:** it drops down the target column at the time-to-impact speed (like the pot), tumbling (rotating 180°/s), with a short `flame` trail above it (two flame triangles, flicker as the rocket's).

**Telegraph, 1.0 s before impact (time-to-impact, like the pot):**
- **Landing ring** on the target column at the climber's height: an ellipse 34 × 12 with a 3-wide `warning` stroke at 80% and a fill of `uiInk` at 25% (a shadow). It grows from 0.6 to 1.0 of its size over the second, as a shadow would while the junk gets closer.
- **Top-edge marker:** the warning triangle above the target column at the top edge of the screen, pulsing at 2.5 Hz, until the junk is on screen.
- **Column:** the pot's column, but in `warning` instead of red, from 20% to 35% over the second, down the target column to the bottom of the screen. Yellow here because the Stratosphere sky is dark and red at 15% disappears on it.

**Impact:** if it misses the climber it bursts into debris (2 colours: `junkBody` and ink) on the column below.

**Reduce motion:** no tumbling and no flame flicker; the ring still grows (it is the timer).

### Stats and missions

- **HOW YOU FELL** in [[settings-and-sound]] gains five rows (Copy), sorted with the others by count.
- **New mission types** use the moves category (tint `uiAccent`): gusts with `Icons.air_rounded`, neon signs with `Icons.lightbulb_outline_rounded` ([[missions-and-rank]], Mission row).

### Changes to existing screens

- **The mission toast slot** ([[missions-and-rank]]) now also shows hint pills, which go first.
- **Settings stats** ([[settings-and-sound]]): five new fall rows.
- **Missions** ([[missions-and-rank]]): two new mission types and their wording.
- **Game-over cause** ([[game-over-and-retry]]): five new cause lines.

## Copy

English only, final. Heights "612m". On screen, hazard names are capitals in the hint pill; the screen reader gets normal case.

### Hint pills

| Hazard | Name | Hint | Screen reader | Limit |
|:--|:--|:--|:--|:--|
| Cradle | WINDOW CRADLE | It slides. Leap around it | Window cradle. It slides. Leap around it. | name 16 · hint 36 |
| Gust | GUST | Swipe into the wind to hold on | Gust. Swipe into the wind to hold on. | 16 · 36 |
| Neon sign | NEON SIGN | It only hurts when it's lit | Neon sign. It only hurts when it's lit. | 16 · 36 |
| Power line | POWER LINE | Swipe ↑ to jump it | Power line. Swipe up to jump it. | 16 · 36 |
| Space junk | SPACE JUNK | Watch the ring and leap aside | Space junk. Watch the ring and leap aside. | 16 · 36 |

### Pop text

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Held a gust | swiped into the wind, the push didn't move you | STEADY! | 8 |

### Game-over cause

| Hazard | English | Limit |
|:--|:--|:--|
| Cradle | Scooped up by a window cradle | 36 |
| Gust | Blown off course | 36 |
| Neon sign | Zapped by a neon sign | 36 |
| Power line | Caught on a power line | 36 |
| Space junk | Clonked by space junk | 36 |

The gust can't hit by itself (it never pushes into a hazard), so "Blown off course" is the cause when any hit comes within 1.0 s after a push: the wind put the climber there. Otherwise the hazard's own cause is used.

### Stats: HOW YOU FELL

| Hazard | English | Limit |
|:--|:--|:--|
| Cradle | Window cradles | 18 |
| Gust | Gusts | 18 |
| Neon sign | Neon signs | 18 |
| Power line | Power lines | 18 |
| Space junk | Space junk | 18 |

Screen reader as in [[settings-and-sound]]: "{cause}, 1 fall / {cause}, {n} falls".

### Missions

| Type | In one climb | In total | Limit |
|:--|:--|:--|:--|
| Gusts | **Ride out {n} gusts in one climb** | Ride out {n} gusts in total | 40 |
| Neon signs | **Pass {n} dark neon signs in one climb** | Pass {n} dark neon signs in total | 40 |

**Singular:** Ride out 1 gust · Pass 1 dark neon sign. "Ride out" means getting through a gust without falling, held or pushed. "Dark" means passing the sign while it's off, as the hint teaches.

## Screens

![Window cradle on its ropes with its hint pill (DOWNTOWN)](screens/zone-hazards-01-cradle.png)

Window cradle on its ropes with its hint pill (DOWNTOWN). iPhone 18 Pro, iOS simulator.

![Neon sign lit, with its hint pill (SUNSET HEIGHTS)](screens/zone-hazards-02-neon-sign.png)

Neon sign lit, with its hint pill (SUNSET HEIGHTS). iPhone 18 Pro, iOS simulator.

![Gust warning from the right: marker, chevrons, streaks and hint pill (STRATOSPHERE start)](screens/zone-hazards-03-gust.png)

Gust warning from the right: marker, chevrons, streaks and hint pill (STRATOSPHERE start). iPhone 18 Pro, iOS simulator.

![Space junk falling toward its landing ring, with its hint pill (STRATOSPHERE)](screens/zone-hazards-04-space-junk.png)

Space junk falling toward its landing ring, with its hint pill (STRATOSPHERE). iPhone 18 Pro, iOS simulator.


## How to test

- Unit tests: the spawner only places a zone's hazard at or above the zone start; fairness tests with the new hazards; the gust never pushes into a hazard closer than 1 floor; space junk warning ≥ 0.85 s at 760 u/s.
- `START_METERS` at each zone start: the hazard appears, its hint shows, it can be beaten as described.
- Design: each hazard's telegraph starts at least 1.0 s before impact at 760 u/s on an iPhone SE (measure with `START_METERS` above 2,000 m). Nothing flashes faster than 3 times a second (the neon cycle is 0.8 s on, 0.8 s off).
- Design: the hint pill shows on the first 3 meetings of each hazard only, before any waiting toast, and never in the tutorial or the rocket.
- Design: gust: swiping into the wind during the warning leans the climber, shows STEADY! and doesn't change column; at the downwind edge the climber leans by itself.
- Design: lit and dark neon differ in shape (glow and core line), not only colour. With reduce motion, sparks and junk stop moving and the glow stays still, while the cradle, the sign and the fall still work.
- Design: the new fall causes on game over and the new rows in HOW YOU FELL.

---

## Context for agents

- Every hazard's sounds (notice, warning, now) are in [[settings-and-sound]] (Danger sounds, and its Context): a new hazard offers its warning to `game.danger` while it warns and plays its notice and now through `game.danger.say`, panned with `dangerPan`.
- New `SpawnKind`s and entities in `lib/game/components/obstacles.dart` (or one file per hazard if it grows), drawn with the ink-outline + shadow hazard style, static paints.
- **The 1.0 s telegraph rule** exists because an iPhone SE shows only about 0.69 s of climb above the climber at top speed; top-edge markers cover what isn't on screen yet. Don't drop them on the assumption that the hazard is visible.
- **Gust causes** are attributed by time (a hit within 1.0 s after a push) because the gust itself never hits.
- **Gust safety is two rules:** the spawner puts the next row three floors above a gust, and the game checks the downwind column when the warning starts (skipped then, never shown) and again at the push (if the climber moved into danger, they lean instead of being pushed).
- **Hint pills and toasts share one queue** (`lib/ui/slot_toasts.dart`): a hint goes first and cuts a toast on screen short. Meetings are counted in the progress store (`hazardHints`).
