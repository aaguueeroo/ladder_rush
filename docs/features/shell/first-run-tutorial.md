---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: in-progress
updated: 2026-12-19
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
- **The upgrade loop, taught once (coach mark).** The first game over after the tutorial, in a building climb, shows a one-time coach mark on the skills row: the suggested skill's tile pulses and a speech bubble above it says "Spend coins on skills to climb higher". It goes away on the first skill bought, on PLAY AGAIN or on leaving game over, and is saved as seen. If the player can't afford any skill yet, the bubble still shows and points at the suggested tile.
- If the player reaches the menu after the tutorial without having bought a skill and the coach mark wasn't seen yet, the menu shows the same bubble once above its skills row instead.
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

"No harm done" replaces the placeholder "Try again!": the hazard is smashed and the climb goes on, so there is nothing to try again, and the player learns that a hit is safe here.

## Screens

![First prompt: swipe to leap across](screens/first-run-tutorial-first-prompt.png)

First prompt with the progress dots and the Skip pill. iPhone 18 Pro, iOS simulator.


## How to test

- Unit test: with the tutorial on, the spawner's first rows are exactly the five tutorial rows, then normal rows.
- Fresh install (or Replay tutorial): every prompt appears in order, the game slows down before each hazard, a wrong move or no move doesn't end the run, and the next launch starts a normal run.
- Design: the card never covers the hazard or the climber on an iPhone SE. The ghost hand never covers the hazard. Skip is reachable at any step.
- Design: a wrong move shakes the card; with reduce motion its border flashes instead. VoiceOver reads each prompt as it appears.

---

## Context for agents

- Slow motion is one `timeScale` on the game that scales the gameplay `dt` (distance, falling pots, pigeons, timers), never the UI.
- Slow motion, hit-stop and the death slow motion combine in one `TimeWarp` (`lib/game/time_warp.dart`); real-time timers (death delay, countdown, banners) never slow down.
- The state machine is pure (`lib/game/tutorial.dart`). The prompt is a `ValueNotifier<TutorialPrompt?>` (`game.tutorialPrompt`: step and phase, not a string), so the copy stays in the UI (`lib/ui/tutorial_overlay.dart`) and the "Nice!" state is a phase. `game.tutorialMistakes` bumps on a wrong move or a hit (shake the card); `game.skipTutorial()` ends it; the end is a `TutorialFinished` event on `game.events`.
- The tutorial pot thrower follows the climber's column until it throws, so a move before the pot is in the air can't skip the lesson.
- Missions and close calls start counting when the tutorial ends, not during it.
