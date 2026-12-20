---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: needs-review
updated: 2026-12-19
---

# Game over and retry

## Behavior

From death to running again takes **one tap**.

- The game-over screen shows, top to bottom: the cause ("Bonked by a flower pot"), the height, "NEW BEST!" or "Xm to your best", coins earned this run (run coins + close-call, zone and mission coins), the missions panel with this run's progress (see [[missions-and-rank]]), a big **PLAY AGAIN** button, then two round icon buttons: **Scores** and **Home**.
- The score counts up (0.6 s), a progress-to-best bar fills alongside and turns gold on a new best (with confetti); coins count up, or "No coins this time".
- **The climb's coins go into the wallet, visibly.** The panel shows the coin balance (a `CoinChip`) as it was before the climb. After the coins row counts up, its coins fly into the balance, which counts up as they land; the ×2 (video or supporter) and a rank-up's coins fly in the same way. A tap on the score (skip) or reduce motion shows the final balance with a count-up and no flight. PLAY AGAIN works at any moment: a flight in progress never blocks it, and the coins are already saved.
- Taps are ignored for the first 0.3 s after the screen appears, so a swipe in progress can't hit PLAY AGAIN.
- No name field. The name is asked **once**, in a small dialog, the first time a run makes the on-phone top 10 and no name is stored, **never after the tutorial's climb** (it would cover a new player's first clear) **and never on the coach mark's game over** (asked at the next game over instead): in practice at the end of the first climb after the tutorial, on the game over or the cleared screen, once the screen has settled. It says "You made the top 10!" only when the on-phone board has at least 3 climbs; with fewer it shows only "Name your climber". The default is the Game Center / Play Games alias when signed in, else empty ("Climber" if left empty). It can be changed in [[settings-and-sound]]; renaming updates past on-phone entries made under the old name.
- The run is saved when it ends (best, on-phone top 10, coins, and the world leaderboard for a Weekly Climb), whatever the player taps next.
- A rank-up earned during the run shows as a popup over the game-over screen before PLAY AGAIN can be tapped (tap to dismiss).

## Design

- **Buildings and stages** ([[buildings-and-stages]]): in building climbs the bar goes to the roof and the status line says the share climbed; the building-cleared screen is a variant of this panel.
- **Building skills** ([[building-skills]]): in building climbs the missions well becomes the compact missions line, and the skills row, its hint and the arrow go under PLAY AGAIN; two new causes (Ran out of grip, A jump too far). Weekly climbs unchanged.
- **Weekly climb** ([[weekly-climb]]): the weekly strip after a weekly climb, the breakdown part "{n} from weekly goals", and PLAY AGAIN keeps the weekly mode.
- **Achievements** ([[achievements]]): the breakdown part "{n} from trophies"; trophy coins are never doubled.
- **Zone hazards** ([[zone-hazards]]): five more fall causes.

> Part 2 changes this screen: the ×2 coins button after the count-up, and supporters' automatic double with the gold badge, are designed in [[rewarded-ads]].

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

### Game-over screen

**Purpose:** see how far you got and what you gained in two seconds, watch it go into your coins, then climb again with one tap.

```
scrim #AA000000 (existing); a scrolling view, 24 padding
[Balance: CoinChip, straddling the panel's top edge at its right, 16 in from the panel's right edge:
   its vertical centre on the panel's border, so half of it sits in the scroll view's top padding and half in the panel's top padding]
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
[Breakdown: 13 w700 ink 60%, only the parts that aren't zero, up to 2 lines: "31 picked up, 10 close calls, 50 zones, 20 missions"]
   (Building skills: "{n} big jumps" after the close calls; in building climbs the missions well below becomes the compact missions line, and the skills row and its hint go under PLAY AGAIN, [[building-skills]])
   (Part 2: the "×2" ad button is added at the end of the coins row; nothing else moves)
16
[Missions well: creamDeep, radius 18, padding 12: 3 compact mission rows ([[missions-and-rank]])]
24
[PLAY AGAIN: ChunkyButton big, uiAccent, replay icon, full width]
16
[Row, centred, 32 gap: RoundIconButton 56 uiGold trophy, label "Scores" · RoundIconButton 56 uiInk home, label "Home"]
```

**Sequence** (Reduce motion: everything shows at its final value, with a 150 ms fade):

| Time | What happens |
|---|---|
| 0 | the HUD fades out (150 ms) and the panel comes in (the shared dialog motion) |
| 280 ms | the score counts up over 600 ms, with a light tick haptic every 50 m (at most 12). The bar fills at the same time |
| new best only | the bar reaches 100% and turns `uiGold`, the flag pops (scale 1.4→1, `elasticOut`, 400 ms), the NEW BEST! chip pops (`elasticOut`, 500 ms), the `new_best` sound plays, and confetti falls (24 rectangles 6 × 10 in accent, gold, success, `#4FA9E8` and cream, over the top of the panel, 1.2 s) |
| then | the coins count up (400 ms), then each mission bar animates its gain (400 ms, 100 ms apart). A mission finished in this run flashes `successSoft`, its check pops in, and `mission` plays |
| supporter only | right after the count-up, the automatic ×2: the row counts from +46 to +92 (600 ms) and the gold badge stamps in (as before) |
| 200 ms after the coins row has its value | **banking:** `CoinFly` flies the climb's coins (already doubled for a supporter) from the coins row's number into the balance chip, the tier by the amount ([[menu]]), on the usual upward curve, so the coins pass over the score. The balance counts up as they land. The coins row keeps showing "+46": it is the record of this climb. No gain tag (the amount is right there in the row). The mission bars go on at the same time |
| after the bank and the bars | the rank-up popup, if any. Its "Nice" flies the rank-up coins from the popup's reward into the balance chip; the coins row counts up by the same amount (400 ms, no flight) |
| ×2 video, whenever it is earned | the row counts up to the doubled amount (600 ms, as before), then 200 ms later the extra coins fly from the row into the balance |

**Taps.**
- Taps are ignored for the first 300 ms after the screen appears.
- The buttons never wait for the animations: PLAY AGAIN during a count-up starts the run at once.
- A tap on the score skips every count-up to its final value. Coins in the air land at once; if the bank hasn't started, it doesn't fly: the balance counts up to its final value (400 ms). A ×2 video or a rank-up after the skip still flies, since the player did something new.
- PLAY AGAIN or Home during a flight: the screen goes at once and the coins in the air go with it (they are already saved). Scores, TROPHIES or a dialog opening over the panel: the coins in the air land at once first. A flight that hasn't started yet (the bank, a ×2's extra) waits until the panel is uncovered again; the name dialog opens once the screen has settled (after the coins count, the mission bars and the rank-up's turn); coins still in the air land first.

**States**
- **New best:** as above.
- **Not a new best:** the status line shows the distance left.
- **First run ever (no best before):** the bar and flag are hidden, and the status line shows a "first climb" line (copy needed).
- **No coins:** the coins row becomes "No coins this time" (15 w800 ink 60%), with no breakdown. The balance chip still shows, still: the player sees what they have.
- **Balance chip:** from the first frame it shows the balance before this screen's coins (the saved balance minus everything that will fly in), so it never shows a number and then drops. A balance over 9,999 makes the chip wider toward the left; it never reaches the cause line, which sits 24 below the panel's top edge.
- **Rank up:** the rank-up popup ([[missions-and-rank]]) opens over this screen once the mission bars have finished, and PLAY AGAIN waits until it is closed.
- **Large text (1.6×):** the panel scrolls; PLAY AGAIN may scroll below the fold on an iPhone SE, which is acceptable at that size. The balance chip's text is clamped to 1.3×, so its inner half stays inside the panel's 24 top padding. If the balance chip isn't fully on screen when a flight would start (the player scrolled), there is no flight: the balance counts up.
- **Small phones (iPhone SE, iPhone 17e):** the balance chip takes no height of its own: it lives in the paddings that are already there, so the panel is exactly as tall as before and fits as before at the default text size.

**Accessibility.**
- The top of the panel is one Semantics summary: "Game over. 612 meters. 28 meters to your best. 46 coins. You now have 1,286 coins." (the balance after this screen's coins, the ×2 and a rank-up included once they are given).
- The balance chip and the flying coins are excluded from semantics: the summary says the final balance once, instead of a number that changes while it is read.
- The count-ups are excluded from semantics; it reads only the final values.
- The two round buttons read "Scores" and "Home" (the words they show).

### Name dialog

Shown once: on the first top-10 run with no name stored, never after the tutorial's climb nor on the coach mark's game over. It opens once the screen has settled: after the coins, the mission bars and the rank-up popup (if any), or at once after a tap that skips the sequence. Never over Scores or a video: if its turn comes while one is open, it opens when that closes, if the player is still on the screen and not leaving. Also from Settings, with a different title. The subtitle shows only with at least 3 climbs on the on-phone board (`kNameTopTenMinEntries`); without it, the title is followed by the field (16 apart).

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

- The balance `CoinChip` is new, straddling the panel's top-right edge; the climb's coins, the ×2 and the rank-up fly into it. The rank-up's coins fly into the balance, no longer into the coins row.
- The name field is gone from the game-over panel.
- CLIMB AGAIN is now PLAY AGAIN.
- The wide RANKS and MENU buttons became two round icon buttons.
- The "Your best: · to go" sentence became the progress bar.
- The cause text colour changed from `danger` to `dangerText` (contrast).

## Copy

English only. Heights: "612m". Coins over 999 take a comma. `{n}` marks a number. The cause line uses the death messages in [[climbing-run]] (Copy).

### Game-over screen

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Cause | always | (the death message, e.g. Bonked by a flower pot) | 36 |
| Score | always | {n}m | 7 |
| Best under the flag | a best existed before (Weekly Climb) | {n}m | 7 |
| Under the flag | a building climb (always) | Roof {n}m | 10 |
| Status chip | new best | NEW BEST! | 10 |
| Status line | not a new best (Weekly Climb) | {n}m to your best (1m to your best) | 24 |
| Status line | a building climb, not a new best on it | {p}% climbed · {n}m to go | 24 |
| Status line | first climb ever | First climb done! Now beat it. | 32 |
| Coins row | coins earned | +{n} | 6 |
| Breakdown part | picked-up coins above 0 | {n} picked up | |
| Breakdown part | close-call coins above 0 | {n} close calls | |
| Breakdown part | zone coins above 0 (Weekly Climb) | {n} zones | |
| Breakdown part | milestone coins above 0 (building climb) | {n} milestones | |
| Breakdown part | the roof bonus (building cleared) | {n} roof bonus | |
| Breakdown part | mission coins above 0 | {n} missions | |
| Breakdown | parts joined | the parts above, joined by ", " (e.g. 31 picked up, 10 close calls, 50 zones) | 2 lines |
| Coins row, none | 0 coins | No coins this time | 24 |
| Main button | always | PLAY AGAIN | 12 |
| Round button label | always | Scores | 8 |
| Round button label | always | Home | 8 |
| Screen reader: summary | not a new best (Weekly Climb) | Game over. {cause}. {n} meters. {n} meters to your best. {n} coins. | |
| Screen reader: summary | a building climb, not a new best | Game over. {cause}. {n} meters, {p} percent climbed. {m} meters to the roof. {coins} coins. | |
| Screen reader: summary | a building climb, new best | Game over. {cause}. {n} meters, {p} percent climbed. New best! {coins} coins. | |
| Screen reader: summary | new best | Game over. {cause}. {n} meters. New best! {n} coins. | |
| Screen reader: summary | first climb ever | Game over. {cause}. {n} meters. Your first climb. {n} coins. | |
| Screen reader: summary | no coins | (as above, ending with) No coins this time. | |
| Balance chip | always | {n} (with the coin icon) | 6 |
| Screen reader: summary, the balance | always, at the end of the coins part | You now have {n} coins. (1: You now have 1 coin.) | |
| Screen reader: coins, 1 | | 1 coin | |
| Screen reader: PLAY AGAIN | | Play again | |
| Screen reader: round buttons | | Scores / Home | |

The breakdown names the source in each part, so "50 zones" reads as "50 coins from zones" next to the coin icon. When only picked-up coins are above zero, the breakdown is hidden (it would repeat the coins row).

### Name dialog

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | first top-10 climb | Name your climber | 22 |
| Subtitle | first top-10 climb, 3 or more climbs on the board | You made the top 10! | 32 |
| Title | from Settings | Your name | 22 |
| Subtitle | from Settings | It shows in your top 10 on this phone. | 40 |
| Field hint | the field is empty | Climber | 14 |
| Main button | always | SAVE | 10 |
| Text button | always | Not now | 12 |
| Toast | after saving | Name saved | 30 |
| Screen reader: field | | Climber name, 14 characters at most | |

## Screens

![Game over after the first climb](screens/game-over-and-retry-gameover-first.png)

Game over after the first climb. iPhone 18 Pro, iOS simulator.

![Game over with a new best](screens/game-over-and-retry-gameover-new-best.png)

Game over with a new best. iPhone 18 Pro, iOS simulator.

![Second Wind offer](screens/game-over-and-retry-second-wind.png)

Second Wind offer with the ring at 5. iPhone 18 Pro, iOS simulator.


## How to test

- Die: PLAY AGAIN is tappable within 1.2 s of impact; one tap starts a new run.
- First top-10 run on a fresh install asks the name once; later runs never ask.
- Close the app on the game-over screen, reopen: the best is kept.
- Die with coins: the balance chip shows the old balance, the coins row counts up, then its coins fly into the balance, which ends on old balance + climb coins (+ the ×2 and rank-up coins). Home: the menu chip shows the same number.
- Tap PLAY AGAIN while coins are flying: the climb starts at once, and the next game over's balance chip starts from the right total.
- Design: the balance chip straddles the panel's top-right edge and doesn't push the panel down: compare with the screenshot of a new best, same layout below it. On an iPhone SE and an iPhone 17e at the default text size nothing new scrolls; at 1.6× the chip stays in the panel's top padding and never covers the cause line, also with a 5-digit balance.
- Design: the bank flies 200 ms after "+46" has its value, passes over the score, and ends on old balance + climb coins; a supporter's run flies once, with the doubled amount. A rank-up's "Nice" flies into the balance and the row counts up by the same. A ×2 video: the row doubles, then the extra flies.
- Design: a tap on the score before the bank: no flight, the balance counts up. Reduce motion: no flights anywhere, the balance counts up. VoiceOver reads "You now have {n} coins." once, with the final number.
- Design: a tap on the score skips the count-ups. A new best fills the bar gold, with the chip and confetti (no confetti with reduce motion).
- Design: the cause text is `#C62828`. The first run ever hides the bar. A run with no coins says so instead of "+0".
- Design: the name dialog on an iPhone SE with the keyboard open shows the field, SAVE and "Not now" without scrolling, and Return saves.

---

## Context for agents

- Saving at run end already exists from [[smooth-play]]; this feature only removes the per-run name entry.
- `game.lastResult` (`RunResult`) carries the breakdown (`coinsPicked`, `closeCallCoins`, `zoneCoins`, `missionCoins`, `totalCoins`), `cause` (a `FallCause`, whose `message` is the cause line), `isNewBest`, `isFirstClimb`, `rankUp` and the missions before and after the climb. The Second Wind cost is already taken out of `coins`.
- The balance chip straddles the panel's edge instead of getting its own row so the panel doesn't grow on small phones, and sits top right like the HUD's chip, so the wallet is in the same place during and after a climb.
- The coins row never counts down as its coins fly: it is the climb's result and the breakdown under it explains it.
- The balance chip's `CoinLedger` reserves the climb's and the rank-up's coins before the first build (they are already saved), so it never shows the new balance and then drops. A supporter's ×2 grows the bank before it flies; a video's ×2 is its own flight.
- Taps are ignored for 300 ms rather than 0.45 s: with `kDeathDelay` at 0.9 s, 0.45 s would break the "PLAY AGAIN tappable within 1.2 s of impact" test.
