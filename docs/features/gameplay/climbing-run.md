---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Climbing run

## Behavior

The core run: the climber goes up an infinite building on three ladders, the score is the height in meters, one hit ends the run.

**Controls.** Swipe left/right: change ladder. Swipe up: jump (clears missing rungs). Swipe down: duck (pigeons pass over). Keyboard on simulator: arrows / WASD, Space, P.

**Obstacles** (generation rules in `lib/game/spawner.dart`, tested): shutters, AC units and balconies block one ladder (never all three in a row); missing rungs; a neighbour leans out, flashes a warning and drops a flower pot down that ladder; a pigeon flashes a warning at the edge, then crosses all three ladders at head height.

**Pickups.** Coins. The rocket charges from coins collected during the run (`coinsForBoost`, 25 at upgrade level 0). Helmet absorbs one hit. Magnet pulls nearby coins. Rocket: fast, invulnerable climbing that smashes obstacles. Durations and charge come from the upgrade levels (see [[shop]]).

**Difficulty.** Speed ramps over the first **2,000 m** (`kDifficultyMeters`, was 1,500), then creeps up slowly.

**Close calls and combo** (the risk/reward layer). A hazard that passes below the climber without hitting counts as a close call when the dodge was late:
- blocker or pot: the climber left that hazard's ladder at most **0.35 s** before it reached them;
- missing rungs: the jump started at most **0.30 s** before the gap's top reached the climber's feet;
- pigeon: the duck started at most **0.30 s** before the pigeon crossed the climber.

Each close call within **4.0 s** of the previous one raises the combo (×1 … ×5, capped); after 4 s without one it resets to ×1. Each close call gives **2 × combo** coins (they also charge the rocket), a pop text above the climber ("CLOSE CALL!", then "×2", "×3"…), a light haptic and the `close_call` sound. The score stays height only. Close calls don't count during the tutorial or the rocket.

**Altitude zones** (`kZones` in config): STREET 0 m, DOWNTOWN 150 m, SKYLINE 400 m, SUNSET HEIGHTS 900 m, NIGHT TOWER 1,600 m, STRATOSPHERE 2,600 m. Crossing a zone start shows a 1.6 s banner ("SKYLINE · 400 m"), plays `zone`, a medium haptic, and awards **25 × zone index** coins. Every 100 m that isn't a zone start: a small floating "100 m", a light haptic and `milestone`. The best zone ever reached is saved in the stats.

**Second Wind** (revive, the future rewarded-ad hook). On death outside the tutorial, once per run and only when the run reached at least **50 m**, a "SECOND WIND?" dialog appears 0.7 s into the fall, with a **5 s** countdown ring, the height and "Xm to your best" when it applies, and "Continue · 200 coins" (disabled with "you have N" when banked + run coins < 200; the cost is taken from banked coins first, then the run's) and "No thanks". If the player can't afford it, the dialog is skipped. Accept: every hazard between 1 floor below and 3 floors above the climber is removed, **2.0 s** invulnerability, a 3-2-1 countdown (0.5 s per beat), then the run continues. Timeout or "No thanks": game over. In Part 2 a "Watch ad" option joins the coin button.

**Pause and resume.** Pause (button, P/Esc, or the app going to the background) freezes everything. Resume shows a 3-2-1 countdown (0.5 s per beat) before the climb continues.

**Death is staged:** 70 ms hit-stop, a 35% white flash (120 ms), the world at 0.35× for 450 ms, the climber falls with three stars around the head; game over (or Second Wind) follows at **0.9 s** (`kDeathDelay`, was 1.3 s). Reduce motion: no flash, no slow motion.

**Readable hazards (fairness at any speed):**
- The pot thrower times its throw by time-to-impact, not a fixed timer: it throws when the pot would reach the climber in **0.85 s** at the current speed, with a 0.5 s windup pose before. During the windup a red column (`#E53935` at 15%) marks the target ladder down to the bottom of the screen, with a pulsing landing ring at the climber's height.
- The pigeon's warning shows a dotted flight line at head height across the screen.
- Warnings pulse (scale 0.9–1.15, 2.5 Hz), never blink faster than 3 times a second.
- Shutters are drawn closed until they are 55% of the screen above the climber, then swing open (180 ms), telling you the ladder just got blocked.
- Missing rungs show a dark hole between the rails and a small "jump" ↑ sign one floor below.
- Hazards, pickups and the climber have the ink outline (`Palette.uiInk`); hazards also a soft drop shadow; decoration never does. Rungs and rails get an ink under-stroke so they read over lit windows. No decorative flower boxes on a floor where a hazard is in the same ladder. The climber is drawn 1.15× bigger (hit box unchanged).

**Game feel:** lane change leaves two dust puffs; jump squashes and stretches; a shield break throws the helmet off with a blue ring and "SAVED!"; the rocket shows speed lines and a slight zoom-out, and its flame flickers in the last 0.6 s; coins sparkle and the HUD coin chip bumps; "ROCKET!" banner when it fires. One banner at a time (queue), at 30% of the screen height.

**Building zones:** the facade colour changes with the altitude zone (brick up to 400 m, sandstone `#D8B48A` to 900 m, glass office `#3E6A8A` to 1,600 m, night concrete `#6E7487` to 2,600 m, dark scaffold `#2A2F4A` above), alongside the sky.

**Status bar:** hidden during a run, light style on menus.

## How to test

- Unit tests: `isCloseCall` for each hazard type, with timings just under and just over each threshold; combo increments within 4 s, resets after, caps at ×5; spawner fairness tests still pass.
- Start a run at 390 m (debug start meters) and see the SKYLINE banner fire once at 400 m with the coins.
- Dodge a blocker late: "CLOSE CALL!" pops and coins go up by 2; a second one within 4 s shows "×2".
- Die with 200+ coins: Second Wind appears, accept it, the countdown runs, the run continues with nothing on top of the climber; die again: game over directly.
- Pause and resume: 3-2-1 before moving.

---

## Context for agents

- Every tuning number lives in `lib/game/config.dart`; keep it that way.
- Close-call detection is a pure function (`lib/game/close_call.dart`) so its thresholds are testable; `Player` records `previousLane`, `lastLaneChangeAt`, `lastJumpAt`, `lastDuckAt` from `game.elapsed`.
- Score stays height only, so the leaderboards stay comparable; coins are the reward for skill.
- Feeds [[missions-and-rank]] (run stats and events) and [[settings-and-sound]] (every sound and haptic goes through the feedback service).
