---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Daily reward

## Behavior

- The first time the menu opens on a new day (device date), a popup shows a **7-day streak calendar**: **50, 100, 150, 200, 300, 400, 750** coins, today's day highlighted, past days ticked. "Claim" adds the coins with a coin burst.
- Claiming on the day after the last claim moves the streak on; after day 7 it starts again at day 1. Missing a day or more resets the streak to day 1. Nothing already earned is ever taken away.
- A clock moved backwards counts as the same day (no reward, no reset).
- The popup shows once per day; it never interrupts a run. No notifications in Part 1.

## Design

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

**Purpose:** a free gift for coming back, claimed in one tap, with a visible reason to come back tomorrow.

**When:**
- 400 ms after the menu settles, on the first menu of a new day;
- only after the tutorial is done;
- never while another dialog is open.

```
AppDialog, 340 wide
[OutlinedText 32 uiGold, stroke 5: "DAILY REWARD"]
6
[15 w800 ink 70%: "Day 4 of 7"]
16
[Grid, 8 gap: row 1 = days 1–4; row 2 = days 5–6 plus day 7 spanning 2 columns]
   tile: 84 tall, radius 14, 2 px ink border, 6 padding:
     "Day 3" (13 w900) · a coin pile (CoinIcon 22: 1 coin for 50–100, 2 overlapping for 150–300, 3 for 400 and up) · "+150" (15 w900)
20
[CLAIM: ChunkyButton big, uiAccent, full width]
   (Part 2: "CLAIM ×2" (success, ink label) goes 12 below; the column just grows)
8
[13 w700 ink 60%, centred: "Tomorrow: +200 · miss a day and you start again at Day 1"]
```

**Tile states.** None relies on colour alone.

| State | Look |
|---|---|
| Claimed | `creamDeep` fill, content at 40%, a `success` check (28, 2 px ink border) over the centre |
| Today | `uiGold` fill, 3 px ink border; a "TODAY" ribbon (an accent pill, 13 w900 white with an ink stroke) overlapping the top edge by 10; the attention pulse (scale 1→1.06, 1.2 s, looping) |
| Coming | cream; the content in full colour; "Day N" in ink 60% |
| Day 7 | always a `uiGold` fill at 40% when it isn't today or claimed, and the 3-coin pile plus 4 `coinShine` sparkles |

**Claiming.** CLAIM, a tap on the scrim, and Android back all claim, so nothing is ever lost and there is no ✕.
1. At once: today's check pops (scale 0→1, `elasticOut`, 300 ms).
2. At 150 ms: the dialog and its scrim fade out (200 ms), so the menu's coin chip is fully visible.
3. `CoinFly` flies from today's tile (its position measured before the fade) to the menu `CoinChip`, which counts up.

Reduce motion: no pulse and no pop; the chip counts up.

**States**
- **Days 1–7.**
- **A new streak after a missed day:** it looks the same as day 1, and the subtitle says a new streak has started (copy needed).
- **Large text:** the tile labels scale down to fit, the 4 + 3 layout stays, and the dialog scrolls on short screens.

**Accessibility**
- It announces "Daily reward. Day 4 of 7. 200 coins."
- Each tile reads, for example, "Day 3, 150 coins, claimed".

## Screens

(QA adds the screens as built.)

## How to test

- Unit tests with an injected clock: same day (no popup), next day (streak +1), two days later (back to day 1), day 7 → day 1, clock backwards (no reward, no reset).
- Fresh install: the popup shows on the first menu; claim; reopen the app the same day: no popup.
- Design: each tile state (claimed, today, coming, day 7). A tap on the scrim claims. The coins land in the visible menu chip.

---

## Context for agents

- The date logic is pure and takes a clock, so it is tested without waiting for days.
- State (`dailyDay`, `dailyLastClaim`) lives in the progress store (see [[shop]]).
