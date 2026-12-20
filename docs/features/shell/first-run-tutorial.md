---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-20
---

# First-run tutorial

## Behavior

The first run on a fresh install teaches the four moves inside the real game, without a separate screen.

- Runs when the tutorial isn't done yet, or after "Replay tutorial" in [[settings-and-sound]].
- The spawner first queues five fixed rows, **3 floors apart, the first 1 floor up** (so the whole tutorial fits under the Corner House's 60m roof, [[buildings-and-stages]]), with the climber starting on the middle column:
  1. shutters on the middle column: "Swipe ← or → to leap across"
  2. bare wall on all three columns: "No windows? Swipe ↑ to jump"
  3. a pigeon: "Swipe ↓ to duck"
  4. a pot thrower above the climber's current column: "Look up! Move away"
  5. a 9-coin arc: "Grab coins to fill your grip" (the Rocket is locked on Stage 1, so the row teaches the grip: the grip bar shows through the tutorial without draining, and this row drops it to half so its coins visibly fill it)
  Then normal generation continues from there.
- **Slow motion:** when a tutorial hazard is less than **1.3 floors** above the climber and the needed move hasn't happened, the game eases to **0.2×** speed over 0.15 s and the prompt pulses. After the right move it returns to 1× over 0.25 s.
- A **ghost hand** loops the needed swipe next to the climber, the prompt card sits in the top third with progress dots, and a correct move turns the card green ("Nice!") for 0.5 s; a wrong move shakes the card.
- **Skip** (top right) ends the tutorial and marks it done.
- **Hits don't kill** during the tutorial: the obstacle is smashed, a small shake, "No harm done" shows, and the run continues.
- The tutorial ends after row 5, "You're ready!" shows with +50 coins, and it's saved as done. Close calls, missions and Second Wind don't apply until then.
- Quitting during the tutorial doesn't mark it done.
- **The upgrade loop, taught once (coach mark).** The first game over after the tutorial, in a building climb, shows a one-time coach mark on the skills row: the suggested skill's tile pulses and a speech bubble above it says "Spend coins on skills to climb higher". It goes away on any tap on a skill tile (bought or not), a tap on the bubble, PLAY AGAIN, leaving game over or the app going to the background, and is saved as seen. If the player can't afford any skill yet, the bubble still shows and points at the suggested tile. That game over shows no free-level offer ([[rewarded-ads]]).
- If the player reaches the menu after the tutorial without having bought a skill and the coach mark wasn't seen yet, the menu shows the same bubble once above its skills row instead, pointing at Stamina.
- Never in the Weekly Climb, never twice, and "Replay tutorial" doesn't bring it back.

## Design

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

**Purpose:** "I just installed this and want to play right now." You learn each move by doing it once, at a speed where you can't fail.

The tutorial draws over the normal HUD ([[climbing-run]]), in `lib/ui/tutorial_overlay.dart`:

```
[HUD as usual]
[Skip pill: right-aligned, 16 under the HUD's right column]
[Prompt card: centred, top edge at 22% of the screen height, width min(screen − 48, 340)]
8
[Progress dots, centred under the card]
[the world: climber, hazard, ghost hand next to the climber]
```

**Prompt card**
- **Look:** a compact `Panel` (16 padding, radius 24).
- **Content:** a Row with:
  - a 48 circle in `creamDeep` holding the move's icon (32, ink): swap_horiz, north, south, warning, or a `CoinIcon`;
  - 12 gap;
  - the prompt (20 w900 ink, up to 2 lines; 3 at large text).
- **When it shows:** only while its row is coming (3 floors above the climber or closer). It slides down 24 and fades in over 200 ms `easeOut`. Between rows, it is hidden.
- **While the game is in slow motion:** it pulses (scale 1↔1.04, 0.8 s loop).
- **Correct move:**
  - the fill tweens to `success` (150 ms);
  - the icon becomes a check and the text "Nice!";
  - a light haptic;
  - after 0.5 s it fades out (150 ms).
- **Wrong move or hit:** the card shakes (±6 pt, 3 cycles, 250 ms).
  - Reduce motion: the border flashes `dangerText` for 300 ms instead.
- **Row 5 (coins):**
  - the card shows the coin icon and no ghost hand, and there is no slow motion;
  - while it shows, the grip bar under the climber pulses (a `uiGold` glow ring 4 outside the bar, 3 wide, the 1.2 s pulse; with reduce motion the ring stays still).

**Progress dots:** 5 dots, 10 pt, 8 gap, each with a 2 px ink border.
- the current step: `uiAccent`;
- done steps: `success`;
- steps to come: `creamDeep`.

**Ghost hand**
- **Look:** a cream circle, 44 pt, 3 px ink border, 85% alpha, with an ink fingertip dot (radius 4).
- **Where:**
  - left or right: it starts 80 pt below the climber's centre and moves sideways;
  - up: it starts 60 below the climber and moves up;
  - down: it starts 70 to the right of the climber and moves down.
  - It never covers the hazard.
- **Loop:**
  - it fades in (100 ms);
  - it moves 90 pt in the swipe's direction (500 ms `easeInOut`), leaving a trail of cream dots (6 pt, every 12 pt, fading out over 300 ms);
  - it holds for 150 ms, fades out (150 ms), waits 300 ms and repeats.
- **Rows 1 and 4** (either side works): it alternates left and right, aiming at a column that is free.
- **Reduce motion:** the hand still moves, because it is the instruction, but without a trail.

**Skip pill**
- an ink pill at 60%, 44 tall, padding 16;
- "Skip" (15 w800 cream) with a chevron icon (18);
- tapping it ends the tutorial at once: the card, dots and hand go with it.

**Hit during the tutorial:**
- the obstacle bursts into debris;
- a small shake (0.15; none with reduce motion);
- the pop text "No harm done" ([[climbing-run]]);
- the card shakes.

**End:**
- the dots all turn `success`, then fade;
- the banner "You're ready!" (48, `uiGold`) plays through the `BannerQueue`;
- as it fades, `CoinFly` flies 50 coins from the banner's centre to the HUD coin chip.

**States:** each step can be waiting (card hidden), coming (card shown), slow motion (card pulsing, hand looping), correct, wrong, or hit. The tutorial as a whole can be skipped or done.

**Accessibility**
- The prompt card is a live region, so the screen reader reads each prompt when it appears.
- The Skip pill reads "Skip tutorial".
- The ghost hand is excluded from semantics.
- The text scale of the whole overlay is clamped to 1.3× like the HUD.

### Coach mark on the skills row

**Purpose:** "I fell and have a few coins. What are they for?" Once, right where the answer is: the skill that would have helped, with one line that says coins buy skills and skills take you higher.

It shows on the first building-climb game over after the tutorial ([[building-skills]], Game over in a building climb), or, if that never happened, once on the menu above its skills row. It is a hint, not a step: nothing is blocked, there is no scrim, every button on the screen keeps working.

**The bubble** (new: `CoachBubble`, `lib/ui/widgets.dart`, from existing tokens)
- **Shape:** a rounded rectangle, radius 16, `uiGold` fill, 3 px `uiInk` border, the panel shadow; padding 12 top and bottom, 16 at the sides; at most 220 wide (narrower if the text is shorter).
- **Text:** the Copy's line, 15 w800 ink, centred, line height 1.25; 2 lines at the default size (37 characters at 188 inside), 3 at large text; text clamped to 1.3× (as the tiles). Ink on `uiGold` is 11:1. No icon, no close cross (a tap on it closes it, below).
- **Tail:** an isosceles triangle 20 wide × 10 tall, the bubble's fill, its two slanted sides bordered in 3 px ink and no line where it joins the bubble (one shape). It points at the centre of the suggested tile; its tip goes 2 pt into the tile's border. Along the bubble's edge it sits at the tile's centre, at least 20 from the bubble's corners.
- **Colour:** gold is the colour of the tiles' price feet (spending), and it stands out both on the cream game-over panel and over the menu's street; it has no depth, so it never reads as a button.
- **Horizontal place:** centred on the suggested tile, clamped to the row's outer edges.

**On game over: under the row, in the layout**

PLAY AGAIN is right above the row and is the main action, so the bubble never goes above it. It takes the hint line's place under the row, in the layout (it covers nothing):

```
[PLAY AGAIN]
12
[Hint arrow over the suggested tile] [Skills row: the suggested tile pulses]
8   (tail 10, its tip 2 into the tile's bottom edge, the depth band included)
[Coach bubble: "Spend coins on skills to climb higher", tail up]
16
[Scores · Home]
```

- The hint line isn't shown while the bubble is (the bubble says more); its slot becomes the bubble's: 8 + the bubble (62 at 2 lines) instead of 6 + the 16 hint line, so the panel is 48 taller on this one game over. The slot is laid out from the first frame (the panel knows when it opens that this is the coach-mark game over), so nothing moves when the bubble comes in.
- No free skill level is offered on this game over ([[rewarded-ads]], Free skill level): one idea at a time.
- **On an iPhone SE** at the default text size, PLAY AGAIN, the row and the bubble are on screen; Scores and Home may need a short scroll (the panel scrolls).
- **When:** with the hint arrow, after the bank flight (the tiles' states are final): the bubble pops from its tail tip (scale 0.6→1 and fade, `elasticOut` 400 ms) and the tile's pulse starts.
- **Going away** (below): the bubble fades (150 ms), then its slot closes back to the hint line's (200 ms `easeOut`) and the hint fades in (150 ms). Scores and Home move up with it; nothing above the row moves.

**On the menu: above the row, over the world**

```
[... rails, the climber on the street ...]
[Coach bubble over the street, tail down]   bottom 8 above the row, at most 220 wide from the left margin
[Skills row: Stamina pulses]
12
[CLIMB!]
```

- **The tile:** Stamina (the suggestion for any fall but a long gap or a pigeon, and the skill that fails first on the Corner House).
- **Place:** the tail's tip 2 pt into Stamina's top border, the bubble's left edge at the screen's 24 margin (Stamina's left edge). On an iPhone SE it spans about x 24–244, y 383–445: it overlaps the lower part of the SHOP rail tile and the street at the climber's feet, never the row, CLIMB!, the top bar or the right rail. Covering SHOP for this moment is accepted: the bubble goes at the first tap on it or on anything else.
- **When:** once the menu has settled and no dialog is open or queued (consent, daily reward, name, popups wait their turn as in [[daily-reward]]), 600 ms after the last one closes; same pop and pulse as on game over.
- **Start transition:** if CLIMB! is tapped, the bubble goes with the bottom group (fades in the same 250 ms).

**The tile's pulse** (while the bubble shows)
- The suggested tile breathes on the 1.2 s `Motion.pulse` loop: scale 1→1.06→1 (`easeInOut`), the existing attention pulse, repeated.
- A `uiGold` ring 2 outside the tile's ink border, 3 wide, follows the tile's shape (radius 18 + 2) and the same loop, opacity 30% ↔ 100%: the tutorial's grip-bar ring, on a tile. 2 + 3 stays inside the 6 gap, so it never touches the next tile. The ring is drawn under the hint arrow.
- A buy, shake or level roll on that tile plays over the pulse (the pulse pauses for it).
- **Reduce motion:** no scale; the ring stays at full opacity, still. The bubble fades in (150 ms) instead of popping.
- When the bubble goes, the pulse finishes its current beat and stops, and the ring fades out (150 ms).

**How it goes away** (and is saved as seen)
- a tap on any skill tile: it does what it always does (buys, with the pop; or, short, the shake and "Need {n} more"), and the bubble goes at the same time. A short tap counts too: the player has found the row, and the toast would otherwise sit near the bubble;
- a tap on the bubble itself: it only closes the bubble;
- leaving the screen: PLAY AGAIN, Scores, Home or Android back on game over; CLIMB!, a rail tile, the map or settings on the menu: it goes with the screen;
- the app going to the background also saves it as seen, so it never shows twice. There is no timeout.

**Taps through it**
- The bubble covers nothing of the suggested tile: only the tail's tip touches its border, and the tail ignores taps (it is outside the bubble's hit area), so the whole tile, edge included, stays the tile's target.
- The bubble's body takes the taps on itself (to close), and nothing else: no scrim, every other control on the screen works as usual while it shows. On the menu the part of SHOP under the bubble answers only after the bubble is gone.

**Accessibility**
- When it appears, the announcement (Copy), queued after the game over's summary.
- Reading order follows the screen. Game over: PLAY AGAIN, the four tiles (the suggested one with ", suggested for this fall"), the bubble, Scores, Home. Menu: the rails, the bubble, the four tiles, CLIMB!.
- The bubble is one element: its text as the label, a button whose action closes it (it also answers the screen reader's dismiss gesture). The tail, the ring and the pulse are excluded.
- With large text the bubble wraps to 3 lines and grows; on game over the slot grows with it, on the menu it grows upward.

## Copy

English only. The arrows on screen are shorter than words; the screen reader gets the words instead (it would read "←" as "left arrow").

### Prompt card (in order)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Row 1 prompt | shutters coming | Swipe ← or → to leap across | 40 |
| Row 2 prompt | bare wall on all three columns | No windows? Swipe ↑ to jump | 40 |
| Row 3 prompt | pigeon coming | Swipe ↓ to duck the pigeon | 40 |
| Row 4 prompt | pot thrower above | A flower pot is coming. Leap aside | 40 |
| Row 5 prompt | coin arc | Grab coins to fill your grip | 40 |
| Correct move | 0.5 s after the right move | Nice! | 10 |
| Screen reader: row 1 | live region | Swipe left or right to leap across | |
| Screen reader: row 2 | live region | No windows? Swipe up to jump | |
| Screen reader: row 3 | live region | Swipe down to duck the pigeon | |
| Screen reader: row 4 | live region | A flower pot is coming. Leap aside | |
| Screen reader: row 5 | live region | Grab coins to fill your grip | |
| Screen reader: correct move | live region | Nice! | |
| Screen reader: progress dots | | Step {n} of 5 | |

### Skip, hits and the end

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Skip pill | always | Skip | 8 |
| Screen reader: Skip pill | | Skip tutorial | |
| Pop text | a hit during the tutorial | No harm done | 14 |
| End banner | after row 5 | You're ready! | 14 |
| Screen reader announcement: end | | You're ready! 50 coins. | |

### Coach mark (first game over in a building climb, or the menu)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Speech bubble | once, over the skills row, pointing at the suggested skill | Spend coins on skills to climb higher | 40, 2 lines |
| Screen reader announcement | when the bubble appears | Tip: spend coins on skills to climb higher. | |

The same text on game over and on the menu. It holds when the player can't afford a skill yet: it says what coins are for, not "buy now". "Skills" is the player's word for the four ([[building-skills]]). Longest line at the bubble's width: the text is 37 characters, so it may take 2 lines on an iPhone SE.

"No harm done" replaces the placeholder "Try again!": the hazard is smashed and the climb goes on, so there is nothing to try again, and the player learns that a hit is safe here.

## Screens

![Coach mark on the menu, pointing at Stamina](first-run-tutorial-screens/01-coach-mark-menu-17e.png)

Coach mark on the menu, pointing at Stamina. iPhone 17e, iOS simulator.

![Coach mark on the menu](first-run-tutorial-screens/02-coach-mark-menu-pro-max.png)

Coach mark on the menu. iPhone 17 Pro Max, iOS simulator.

![Coach mark on the first game over](first-run-tutorial-screens/03-coach-mark-game-over-17e-fresh-install.png)

Coach mark on the first game over. iPhone 17e, iOS simulator.

![First prompt: swipe to leap across](screens/first-run-tutorial-first-prompt.png)

First prompt with the progress dots and the Skip pill. iPhone 18 Pro, iOS simulator.


## How to test

- Unit test: with the tutorial on, the spawner's first rows are exactly the five tutorial rows, then normal rows.
- Fresh install (or Replay tutorial): every prompt appears in order, the game slows down before each hazard, a wrong move or no move doesn't end the run, and the next launch starts a normal run.
- Design: the card never covers the hazard or the climber on an iPhone SE. The ghost hand never covers the hazard. Skip is reachable at any step.
- Design: a wrong move shakes the card; with reduce motion its border flashes instead. VoiceOver reads each prompt as it appears.
- Design, coach mark on game over (first building-climb game over after the tutorial, on 375 × 667 and a Pro Max): the gold bubble sits under the row in the hint's place, its tail tip on the suggested tile's bottom edge, nothing above the row covered; it pops in with the arrow after the bank flight; the tile pulses with the gold ring, which never touches the next tile; no free-level tab on this game over. PLAY AGAIN, the row and the bubble are on screen on the SE at the default text size.
- Design, coach mark on the menu (reach the menu after the tutorial without that game over, no skill bought): the bubble above Stamina, left edge at the 24 margin, never over the row, CLIMB! or the top bar; it waits for any dialog (daily reward) to close.
- Design: it goes away, and never comes back (relaunch, Replay tutorial), on a buy, on a short tap (shake and toast still shown), on a tap on the bubble, on leaving the screen. A tap on the tile's very top or bottom edge, where the tail touches, still buys. Reduce motion: no scale, the ring still, the bubble fades. VoiceOver: the announcement once, then the bubble in the reading order after the tiles (game over) or before them (menu); activating it closes it.

---

## Context for agents

- Slow motion is one `timeScale` on the game that scales the gameplay `dt` (distance, falling pots, pigeons, timers), never the UI.
- Slow motion, hit-stop and the death slow motion combine in one `TimeWarp` (`lib/game/time_warp.dart`); real-time timers (death delay, countdown, banners) never slow down.
- The state machine is pure (`lib/game/tutorial.dart`). The prompt is a `ValueNotifier<TutorialPrompt?>` (`game.tutorialPrompt`: step and phase, not a string), so the copy stays in the UI (`lib/ui/tutorial_overlay.dart`) and the "Nice!" state is a phase. `game.tutorialMistakes` bumps on a wrong move or a hit (shake the card); `game.skipTutorial()` ends it; the end is a `TutorialFinished` event on `game.events`.
- The tutorial pot thrower follows the climber's column until it throws, so a move before the pot is in the air can't skip the lesson.
- Missions and close calls start counting when the tutorial ends, not during it.
