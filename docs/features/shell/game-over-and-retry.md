---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Game over and retry

## Behavior

From death to running again takes **one tap**.

- The game-over screen shows, top to bottom: the cause ("Bonked by a flower pot"), the height, "NEW BEST!" or "Xm to your best", coins earned this run (run coins + close-call, zone and mission coins), the missions panel with this run's progress (see [[missions-and-rank]]), a big **PLAY AGAIN** button, then two round icon buttons: **Ranks** and **Home**.
- The score counts up (0.6 s), a progress-to-best bar fills alongside and turns gold on a new best (with confetti); coins count up, or "No coins this time".
- Taps are ignored for the first 0.3 s after the screen appears, so a swipe in progress can't hit PLAY AGAIN.
- No name field. The name is asked **once**, in a small dialog, the first time a run makes the on-phone top 10 and no name is stored. The default is the Game Center / Play Games alias when signed in, else empty ("Climber" if left empty). It can be changed in [[settings-and-sound]]; renaming updates past on-phone entries made under the old name.
- The run is saved when it ends (best, on-phone top 10, world leaderboard, coins), whatever the player taps next.
- A rank-up earned during the run shows as a popup over the game-over screen before PLAY AGAIN can be tapped (tap to dismiss).

## Design

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

### Game-over screen

**Purpose:** see how far you got and what you gained in two seconds, then climb again with one tap.

```
scrim #AA000000 (existing); a scrolling view, 24 padding
Panel, at most 380 wide, 24 padding
[Cause: 15 w800 dangerText, centred, up to 2 lines: "Bonked by a flower pot"]
8
[Score: OutlinedText 72 uiAccent, counting up: "612m"]
12
[Progress-to-best: ProgressBar, height 16, full width; at its right end a gold flag (20) over "640m" (13 w900 ink)]
8
[Status: the "NEW BEST!" chip (the existing gold chip style) OR "28m to your best" (15 w800 ink)]
16
[Coins row, centred: CoinIcon 22 + "+46" (20 w900 ink, counting up)]
4
[Breakdown: 13 w700 ink 60%, only the parts that aren't zero: "31 picked up · 10 close calls · 5 zone"]
   (Part 2: the "×2" ad button is added at the end of the coins row; nothing else moves)
16
[Missions well: creamDeep, radius 18, padding 12: 3 compact mission rows ([[missions-and-rank]])]
24
[PLAY AGAIN: ChunkyButton big, uiAccent, replay icon, full width]
16
[Row, centred, 32 gap: RoundIconButton 56 uiGold trophy, label "Ranks" · RoundIconButton 56 uiInk home, label "Home"]
```

**Sequence** (Reduce motion: everything shows at its final value, with a 150 ms fade):

| Time | What happens |
|---|---|
| 0 | the HUD fades out (150 ms) and the panel comes in (the shared dialog motion) |
| 280 ms | the score counts up over 600 ms, with a light tick haptic every 50 m (at most 12). The bar fills at the same time |
| new best only | the bar reaches 100% and turns `uiGold`, the flag pops (scale 1.4→1, `elasticOut`, 400 ms), the NEW BEST! chip pops (`elasticOut`, 500 ms), the `new_best` sound plays, and confetti falls (24 rectangles 6 × 10 in accent, gold, success, `#4FA9E8` and cream, over the top of the panel, 1.2 s) |
| then | the coins count up (400 ms), then each mission bar animates its gain (400 ms, 100 ms apart). A mission finished in this run flashes `successSoft`, its check pops in, and `mission` plays |

**Taps.**
- Taps are ignored for the first 300 ms after the screen appears.
- The buttons never wait for the animations: PLAY AGAIN during a count-up starts the run at once.
- A tap on the score skips every count-up to its final value.

**States**
- **New best:** as above.
- **Not a new best:** the status line shows the distance left.
- **First run ever (no best before):** the bar and flag are hidden, and the status line shows a "first climb" line (copy needed).
- **No coins:** the coins row becomes "No coins this time" (15 w800 ink 60%), with no breakdown.
- **Rank up:** the rank-up popup ([[missions-and-rank]]) opens over this screen once the mission bars have finished, and PLAY AGAIN waits until it is closed.
- **Large text (1.6×):** the panel scrolls; PLAY AGAIN may scroll below the fold on an iPhone SE, which is acceptable at that size.

**Accessibility.**
- The top of the panel is one Semantics summary: "Game over. 612 meters. 28 meters to your best. 46 coins."
- The count-ups are excluded from semantics; it reads only the final values.
- The two round buttons read "Leaderboards" and "Home".

### Name dialog

Shown once: on the first top-10 run with no name stored. It opens 800 ms after the game-over screen appears, and also from Settings, with a different title.

```
AppDialog
[Title, ink w900 26: "Name your climber"]
4
[15 w800 ink 70%: "You made the top 10!"]
16
[Text field: white fill, radius 14, 3 px ink border (not Material's outline), 18 w800 ink, centred, 14 characters at most, autofocus; prefilled with the Game Center / Play Games alias]
16
[SAVE: ChunkyButton, uiAccent, full width]
8
[Text button, 44 tall, 15 w800 ink 70%: "Not now"]
```

- **Keyboard:** the Return key saves ("Done" action), so no bar is pinned above the keyboard. The dialog sits 16 above the keyboard. On an iPhone SE with the keyboard open, about 300 pt of the dialog fits, which is all of it.
- **"Not now" or an empty name:** saves "Climber".
- **Saving:** a `Toast`, "Name saved".

### Changes to existing screens

- The name field is gone from the game-over panel.
- CLIMB AGAIN is now PLAY AGAIN.
- The wide RANKS and MENU buttons became two round icon buttons.
- The "Your best: · to go" sentence became the progress bar.
- The cause text colour changed from `danger` to `dangerText` (contrast).

## Screens

(QA adds the screens as built.)

## How to test

- Die: PLAY AGAIN is tappable within 1.2 s of impact; one tap starts a new run.
- First top-10 run on a fresh install asks the name once; later runs never ask.
- Close the app on the game-over screen, reopen: the best is kept.
- Design: a tap on the score skips the count-ups. A new best fills the bar gold, with the chip and confetti (no confetti with reduce motion).
- Design: the cause text is `#C62828`. The first run ever hides the bar. A run with no coins says so instead of "+0".
- Design: the name dialog on an iPhone SE with the keyboard open shows the field, SAVE and "Not now" without scrolling, and Return saves.

---

## Context for agents

- Saving at run end already exists from [[smooth-play]]; this feature only removes the per-run name entry.
- Taps are ignored for 300 ms rather than 0.45 s: with `kDeathDelay` at 0.9 s, 0.45 s would break the "PLAY AGAIN tappable within 1.2 s of impact" test.
