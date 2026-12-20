---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-20
---

# Rewarded ads

## Behavior

**Behind one switch, currently off.** `AdsConfig.enabled` (`lib/services/ads_config.dart`) turns rewarded videos on or off for the whole app. It is **off** until the real AdMob IDs exist: the Google Mobile Ads SDK is never started, no consent form shows, "Privacy choices" is not in Settings, and no Video button appears in any placement below. Supporter Pack owners still get every Free reward (free Second Wind, automatic ×2 on game over, CLAIM ×2). Everything below describes the app with the switch on; turning it on needs only the real IDs and the steps in `docs/MONETIZATION_SETUP.md`.

Ads are **always optional**: the player taps a button that says it plays a video, and gets a reward for watching it. There are no forced ads: no interstitials, no banners, nothing during a climb.

**Five placements:**

| Placement | Where | Reward | Limit |
|---|---|---|---|
| Free Second Wind | Second Wind dialog, a green "Watch video" button under the coin button | the revive, without spending coins | once per climb (Second Wind itself stays once per climb) |
| Double coins | game over, in the coins row | the climb's coins again (×2 total) | once per climb, only when the climb earned at least 10 coins |
| Daily ×2 | daily reward popup, under CLAIM | today's reward ×2 | once per day |
| Free skill level | game over after a building climb, a green Video button on the suggested skill's tile (the one the hint arrow points at, [[building-skills]]) | one level of that skill, free | once per climb; only when that skill isn't maxed and the hint arrow shows |
| Stage reward ×2 | the stage reward card ([[buildings-and-stages]]), a compact Video button in the coins row beside the amount (COLLECT stays the last thing) | the stage reward's coins again (×2 total) | once per stage clear; only for a reward with coins |

- With an ad placement, the Second Wind dialog also shows when the player can't afford 200 coins (only the video button is active).
- While the video is open the Second Wind ring pauses; if the video fails or is closed early, no reward, a toast "No video right now" (or nothing if closed early), and the ring goes on from where it was.
- A button only shows when an ad is loaded and ready; it is hidden (never disabled) otherwise, and the layouts already leave room for it. Ads load in the background after the menu settles and after each one is shown.
- Sound: the game mutes its own sounds while a video plays.
- **Ad-free players** (see [[supporter-pack]]): every video button becomes a gold "Free" button that gives the reward at once, with no video. Where the free reward is strictly better than the other option, it replaces that option: in Second Wind the coin button is not shown, in the daily popup CLAIM ×2 replaces CLAIM, and on game over the coins are doubled automatically (same 10-coin minimum). The free skill level becomes a gold "Free" tag on the suggested tile (once per climb), and the stage reward's coins are doubled automatically on the reward card.
- **Free skill level and Stage reward ×2** follow the same rules as the other placements: decided when the screen opens, hidden while `AdsConfig.enabled` is off (supporters still get the Free versions), no reward if the video fails or is closed early. A free level goes through the same path as a bought one (same pop, same save) and costs no coins; the price strip then shows the next level's price, exactly as after a buy. The supporter's free level is a tap on the tile with the FREE tab (not automatic), so the player sees which skill got it. No free-level offer on the game over that shows the tutorial's coach mark ([[first-run-tutorial]]): it starts from the next game over. The stage reward itself is saved at the roof; the ×2 is saved the moment it's earned, with a per-stage flag (`stageDoubleClaimed`), so it can never be paid twice, even if the app is killed on the card.

**Consent and privacy**
- Google's consent form (UMP) shows at first launch where the law requires it (EEA, UK, Switzerland), before any ad loads. "Privacy choices" in Settings opens it again.
- No App Tracking Transparency prompt on iOS in v1: ads are served without the advertising ID (non-tracked). Info.plist still carries the SKAdNetwork IDs AdMob needs.
- Ads are requested as non-personalized until consent allows personalization. No child-directed treatment (the game is rated for everyone but not designed for children).

**Test mode:** until real ad unit IDs exist, the app uses Google's official test app and ad unit IDs, in every build. Real IDs go in `lib/services/ads_config.dart` and the native app IDs (Info.plist `GADApplicationIdentifier`, AndroidManifest `com.google.android.gms.ads.APPLICATION_ID`); setup steps in `docs/MONETIZATION_SETUP.md`.

## Design

Phone only, portrait (iOS and Android), iPhone SE (375 × 667 pt) to Pro Max class (440 × 956 pt). The shared tokens and widgets are in [[menu]] (Shared design system): nothing here adds a colour, a size or a motion outside them, except the two button variants below.

### The two reward buttons

Every placement uses one of two variants of `ChunkyButton`. Same height, same shape, same place: only the fill, the icon and the label change.

| Variant | Who sees it | Fill | Icon (leading, 22) | Label |
|---|---|---|---|---|
| **Video** | everyone without the [[supporter-pack]] | `success` | `Icons.smart_display_rounded`, ink | ink, 20 w900, the reward ("CONTINUE", "×2", "CLAIM ×2") |
| **Free** | Supporter Pack owners | `uiGold` | `Icons.star_rounded`, ink | ink, 20 w900, the reward plus FREE where the reward alone would be unclear |

- The pattern is **icon + reward**: the green fill and the video icon (the convention players know from other games) say "watch a video"; the label says what they get. It never says "ad".
- Labels are ink, never white, so they need no stroke (ink on `success` 5.9:1, on `uiGold` 11:1).
- **Free replaces what it beats.** A free reward that is strictly better than the other option isn't offered next to it: the supporter gets the better one directly (decided per placement below).

**States of a Video button**

| State | Look and behaviour |
|---|---|
| **No ad loaded** | not built at all (never disabled, never a placeholder). The layout around it is a Column, so it closes up. |
| **Ready** | as in the table above. Whether it shows is decided **once, when its screen or dialog opens**: an ad that finishes loading later doesn't pop a button in under the player's thumb. |
| **Opening** (tap → the video covers the screen, usually under a second) | the label and icon cross-fade (150 ms) to three ink dots pulsing in turn (8 pt, 4 gap, 600 ms loop; static dots with reduce motion). Every button and the scrim of that screen ignore taps until the video opens or fails. |
| **Playing** | the video is the network's own full-screen player. The game is paused (Flame engine and timers), its sounds muted, the Second Wind ring frozen. |
| **Earned** | the player is back: the button's icon becomes a check (`Icons.check_rounded`) for 300 ms, a medium haptic, then the placement's reward sequence (below). |
| **Failed** (no fill, network error) | a `Toast`, "No video right now". The button fades out (150 ms) and its space closes (200 ms `easeOut`), because that ad is gone. Everything else stays as it was. |
| **Closed early** | no reward and no toast (the player chose it). The button fades out and closes up as for Failed. |

**States of a Free button:** Ready only. A tap gives the reward at once, with the same check, haptic and reward sequence as Earned.

### Second Wind dialog

**Purpose:** "I just fell at 612 m. Let me keep going, without spending my coins if I can avoid it."

The dialog is [[climbing-run]]'s (Second Wind dialog); this adds the video row in the slot it left.

**Everyone without the pack**, can afford 200 coins, a video is ready:
```
AppDialog
[Title "SECOND WIND?"] · 8 · [CoinChip] · 16 · [Countdown ring 120] · 16 · [Height "612m"] · 4 · ["28m to your best"]
24
[ChunkyButton big, uiGold: "CONTINUE" CoinIcon "200"]           main, as in Part 1
12
[Video button, normal size, full width: ▶ "CONTINUE"]               new
12
[Text button 44: "No thanks"]
```

**Can't afford 200 coins, a video is ready** (the dialog now shows instead of being skipped):
- the coin button is the disabled `ChunkyButton` (big, `creamDeep`, no depth) with the 13 w800 caption "You have 120" under it, as [[climbing-run]] already defines;
- the Video button sits 12 under the caption and is the only active button, so it reads as the main action without moving anything.

**Can't afford, no video ready:** the dialog is skipped, as in Part 1.

**Supporter Pack owners:**
```
[... the top of the dialog unchanged ...]
24
[Free button, big, full width: ★ "CONTINUE FREE"]
12
[Text button 44: "No thanks"]
```
- The coin button is not shown: paying 200 coins for what is free would only be a trap. Whether or not they can afford it, supporters always get the dialog (once per climb, from 50 m, as Part 1).

**Interactions**
- The 300 ms tap guard of Part 1 covers the new buttons too.
- **Video:** the ring freezes on tap (its number stays, the fill stops). Earned: the coin chip doesn't change; the dialog fades out (150 ms) and the revive runs exactly as for CONTINUE (debris, blink, `CountdownOverlay`). Failed or closed early: the ring goes on from where it froze, with the seconds it had left.
- **Free:** the revive at once, as above.
- **No thanks / ring runs out:** game over, as Part 1. The ring can't run out while the video is opening or playing.

**Height on an iPhone SE:** with the caption and the Video button the dialog is about 575 pt tall, inside the 619 pt between the 24 pt margins. At 1.3× text (the in-run clamp) the panel scrolls; the buttons stay in one column.

**Accessibility:** the announcement names every option on screen (Copy); the Video button reads "Continue with a video", and "Loading video" while opening.

### Double coins on game over

**Purpose:** "I earned 46 coins; I'd like 92."

It lives at the end of [[game-over-and-retry]]'s coins row, in the slot left there. Nothing else on the panel moves.

```
[Coins row, centred, 12 gap: CoinIcon 22 + "+46" (20 w900 ink) · Video button, compact: ▶ "×2"]
4
[Breakdown: "31 picked up, 10 close calls, 5 zones"]
```

- **Compact Video button:** `ChunkyButton` at 44 tall (the minimum touch target), horizontal padding 14, depth 4, radius 18, label 20 w900. About 84 wide, so the row stays centred on an iPhone SE at 1.6× text (it wraps the button under the count if it ever has to; the panel already scrolls at that size).
- **When:** only when the climb earned at least 10 coins and a video is ready when the panel opens. It fades in (150 ms) at the end of the coins count-up, as one more step of the sequence; a tap on the score (skip) shows it at once.
- **Earned:**
  - the button collapses (150 ms) into a static badge in the same place: a `success` pill, 2 px ink border, 28 tall, ink check 16 + "×2" 15 w900;
  - the count goes from +46 to +92 (600 ms `easeOutCubic`), with the `coin` pitch chain and a medium haptic;
  - the breakdown gains a last part, "46 doubled".
- **Failed or closed early:** toast, the button closes up, "+46" re-centres (200 ms).

**Supporter Pack owners: no button, it's automatic.** Doubling has no downside, so asking for a tap would just be a chore:
- at the end of the coins count-up, a gold badge stamps in where the button would be: `uiGold` pill, 2 px ink border, 28 tall, ink star 16 + "×2" 15 w900; it scales 1.4→1 (`elasticOut`, 400 ms), then the count doubles as above;
- the breakdown ends with "46 supporter bonus";
- the same 10-coin minimum and once per climb.
- Reduce motion: the badge fades in, the count shows its final value.

**Accessibility:** the summary reads the final coins, with "doubled" (Copy). The compact button reads "Double your coins with a video".

### Daily reward ×2

**Purpose:** "Today's gift, twice, for a short video."

It goes in the slot [[daily-reward]] left, 12 under CLAIM:

```
[CLAIM: ChunkyButton big, uiAccent, full width]
12
[Video button, normal size, full width: ▶ "CLAIM ×2"]
8
[Tomorrow line]
```

- **Video, earned:** today's tile amount pops to the doubled value ("+150" → "+300", scale 1.3→1, `elasticOut`, 300 ms), then the normal claim sequence runs with the doubled amount (check pop, dialog fades, `CoinFly` to the menu chip).
- **Failed or closed early:** toast, the button closes up; CLAIM is still there.
- **CLAIM, the scrim and Android back** still claim the single amount (nothing is ever lost), except while the video is opening, when they are ignored.

**Supporter Pack owners:**
```
[Free button, big, full width: ★ "CLAIM ×2"]
8
[Tomorrow line]
```
- The plain CLAIM is gone: the free ×2 replaces it. The scrim and Android back claim ×2 as well. The tiles keep showing the normal amounts; today's pops to ×2 when claimed.

**Accessibility:** the Video button reads "Claim 300 coins with a video". The supporter's button reads "Claim 300 coins".

### Free skill level on game over

**Purpose:** "I fell for lack of grip and I'm short of coins: give me that Stamina level for a short video, then let me climb again."

It lives on [[building-skills]]' game over (Game over in a building climb): on the suggested tile, the one the hint arrow points at. The tiles (71 wide on an iPhone SE, 92 on a Pro Max) have no free room inside: the icon, name and level fill the top and the price foot is the buy part. So the button is a **tab standing on the tile's top edge**, in the space above it, and it takes the arrow's place: its tail is the pointer.

```
[PLAY AGAIN]
44                                   (12 without a free level)
          ┌──────────┐
          │ ▶  +1    │  tab, 32 tall incl. depth, the tile's width
          └────▽─────┘  tail: its tip 2 into the tile's top border (no arrow)
[Stamina][Strength][Agility][Income]  the skills row, unchanged
6
[Hint line]                          (unchanged)
```

**The tab** (a new size of the reward buttons, `RewardButton` with a `tab` size; Video or Free variant as in The two reward buttons):
- `ChunkySurface`: 32 tall including a 3 pt depth, radius 12, 3 px ink border, as wide as the tile (71 on an SE, at most 92), centred over it.
- Content, centred: the variant's icon at 18 · 4 · the label in ink, 17 w900 (Video: "+1"; Free: "FREE", 15 w900). Text clamped to 1.3× and scaled down to fit the tab's width minus 8 each side: it never wraps and the tab never grows.
- **Tail:** a downward triangle 12 wide × 10 tall at the tab's bottom centre, the tab's fill with the same 3 px ink border (no line where it joins the tab). Its tip goes 2 pt into the tile's top border, exactly where the arrow's tip goes. The tab doesn't bob (a moving button is hard to hit).
- **Touch target:** the whole gap above the tile, the tab's width × 44 (from 2 under PLAY AGAIN to 2 into the tile's border, under the tail). Nothing of the tile is covered: its icon, name, level and price foot stay whole, and the tile buys with coins exactly as before.
- **Space:** when the panel opens with a free level to offer (a video ready, or a supporter; the suggested skill not maxed; a building climb), the gap between PLAY AGAIN and the row is 44 from the first frame, so nothing moves when the tab comes in. Without the offer it stays 12.

**States** (on top of the Video button's states above)

| State | What the player sees |
|---|---|
| Waiting for the bank flight | the 44 gap is empty (the arrow isn't drawn either). |
| Ready | when the arrow would appear (after the bank flight), the tab pops in instead (scale 0→1, `elasticOut` 400 ms, from its tail tip), with the hint fading in and the tile's one attention pulse, as the arrow does. Reduce motion: it fades in (150 ms). |
| Opening | the icon and label cross-fade to the three dots (`BusyDots`), as every Video button; the whole panel ignores taps. |
| Earned | the check for 300 ms (and the medium haptic), then the free level (below). |
| Failed / Closed early | the toast "No video right now" (Failed only); the tab fades out (150 ms), the gap closes 44→12 (200 ms `easeOut`, as every reward button's space closes), then the hint arrow pops in where it always is. |
| The skill reaches level 10 another way (bought with coins) | the tab fades out with the arrow and the hint (150 ms), and the gap closes. |
| Weekly Climb, tile not suggested, no arrow | no tab and no 44 gap. |

**The free level** (Earned, or a tap on the Free tab): the same feedback as a level bought ([[building-skills]], Skill button), without the coins:
- the tile pops (1→1.1→1, `elasticOut` 300 ms) and its border flashes `uiGold` (300 ms);
- the level rolls ("Lv 3" up and out, "Lv 4" in, 200 ms `easeOut`);
- the price foot cross-fades to the price the game now asks (150 ms), or to MAX;
- `buy` sound; no second haptic (the check already gave it); no coin flight and the balance chip doesn't move, because nothing was spent;
- the screen reader announces "{name}, level {n}", as a buy.
- Then the tab fades out (150 ms), the gap closes 44→12 (200 ms `easeOut`), and the arrow pops back in at its usual place (the skill is still the one that would help), unless the skill is now at 10: then no arrow and the hint fades.
- Reduce motion: no pop, roll or gap animation: the level and price cross-fade, the tab fades, the gap closes at once.

**Supporter Pack owners:** the same tab in the Free variant (`uiGold`, ink star 18, "FREE" 15 w900), once per climb. A tap gives the level at once, with the check and the sequence above. It is a tap, not automatic: the player sees which skill got the level and when.

**Interactions**
- The panel's 300 ms tap guard covers the tab.
- A tap on the tab during the count-ups first skips them, as a tap on a skill does, so the tab only acts on a settled screen (it appears only after the bank flight, so in practice it is already settled).
- Buying the suggested skill with coins while the tab shows keeps the tab: the free level is still there to take.
- PLAY AGAIN, Scores and Home work while the tab is ready; the offer is lost with the screen (once per climb).

**Large text:** the tab's text is clamped to 1.3× and scales to fit, as the tiles; the tab, the gap and the row never change size. At 1.6× the panel scrolls, as today.

**Fit on an iPhone SE:** the offer adds 32 to the panel. PLAY AGAIN, the tab and the whole row stay on screen at the default text size; Scores and Home may need a short scroll on the SE (the panel already scrolls). This is the only game over where that happens, and only while the offer stands: after the tab goes, the panel is as tall as before.

**Accessibility:** reading order PLAY AGAIN, the tab, the four tiles. The tab is one button; its label names the skill and the reward (Copy needed), "Loading video" while opening. The tail is excluded.

**Not with the coach mark:** on the one game over that shows the first-run coach mark ([[first-run-tutorial]]), no free level is offered, so the new player meets one idea at a time (spend coins on skills). The offer starts from the next game over.

### Stage reward ×2

**Purpose:** "I just cleared the whole city and got 1,000 coins; let me make it 2,000 with one video, then collect."

It lives on the stage reward card ([[buildings-and-stages]], Stage cleared), in the **coins row**, the way Double coins lives in the game over's coins row: the same reward ("×2 coins"), the same place beside the amount, the same compact button and badge. It is not under COLLECT: COLLECT stays the card's last element and keeps its pinned place at the bottom.

```
[Ribbon · tile · name · line · caption]            scrolls inside the card only if it can't fit
16 (10 compact)
[Coins row, centred, 12 gap: CoinIcon 22 + "+1,000" 20 w900 ink · compact Video button ▶ "×2"]   pinned
20 (14 compact)
[COLLECT: ChunkyButton big, uiAccent, full width]                                                pinned, last
```

**Change to the card:** the coins row moves out of the scrolling part and is pinned in the card's footer, right above COLLECT, so the amount and the ×2 are always on screen with COLLECT (on the largest text on an SE the row was scrolled away; now only the tile, name and lines scroll). Without a video ready and for a reward without coins the footer is as before, with the row at its 24 height.

**Sizes:**
- **Compact Video button:** the game over's: `ChunkyButton` 44 tall (the minimum target), horizontal padding 14, depth 4, radius 18, ink icon 22 + "×2" 20 w900. About 84 wide; with "+1,000" the row is about 230 wide, inside the card's inner width on an SE (287).
- **The coins row** is 44 tall with the button (24 without), at every card size. The card's other sizes don't change: normal and compact gaps as marked, compact tile 64.
- **Fit:** at the default text size the card grows by 20; on an iPhone SE the compact card with the button still fits with COLLECT on screen and no scrolling (about 340 of card in about 450 of room). Up to 1.6× text on 390 × 844 and 375 × 667, the content above the footer scrolls if it must; the footer (coins row and COLLECT) never scrolls and COLLECT is always the last thing on the card.
- **At large text** the row's text is clamped to 1.3× (as `CoinChip`), so the row stays one line on an SE at 1.6×; if it ever can't, the button wraps under the amount, centred, 8 under it, and the footer grows (the scrolling part gives the room).

**When:** a video ready when the card opens (or a supporter), and a reward with coins. The row is laid out with the button's room from the start (the amount sits where it will be, nothing re-centres when the button comes in). The button fades in (150 ms) after the tile's burst (2,000 ms on the celebration's clock), as one more step: gear, coins, then ×2. A skip tap brings the card in at once, and the button 300 ms after it (so the skip tap can't land on it).

**Earned: what the coins do**
- the button collapses (150 ms) into the static badge in the same place: `success` pill, 2 px ink border, 28 tall, ink check 16 + "×2" 15 w900 (the game over's);
- the amount counts from +1,000 to +2,000 (600 ms `easeOutCubic`) with the `coin` pitch chain and a medium haptic; the balance chip doesn't move yet (the coins are still on the card);
- the doubled amount is saved the moment the video is earned (so closing the app now loses nothing);
- COLLECT, a scrim tap or Android back then fly all of it: the `CoinFly` (big tier) carries +2,000 to the balance chip, which counts up by 2,000; then the card fades as before.
- Reduce motion: the badge fades in, the amount shows +2,000 at once.

**Failed or closed early:** the toast (Failed only), the button fades out and closes up, "+1,000" re-centres (200 ms). COLLECT collects +1,000.

**While the video is opening** COLLECT, the scrim and Android back are ignored (as in the daily popup), so the reward can't be collected single while it is being doubled.

**Supporter Pack owners: automatic, as on game over.** After the tile's burst, the gold badge stamps in where the button would be (`uiGold` pill, 2 px ink, 28 tall, ink star 16 + "×2" 15 w900; scale 1.4→1, `elasticOut` 400 ms), then the amount doubles as above. COLLECT collects the doubled coins. Reduce motion: the badge fades in, the amount is final.

**Accessibility:** reading order: the card's announcement, the ×2 button, COLLECT (focus still moves to COLLECT with the card, Behavior; the ×2 is one swipe back). The button's label says what it does (Copy needed); "Loading video" while opening; after earning, "Coins doubled. {n} coins." (the game over's announcement) and COLLECT reads "Collect {n} coins" with the doubled amount.

### Consent at first launch

- Google's consent form is its own native screen; the game only decides **when**: on the first launch, after the menu's first frame, before the tutorial or any popup. The daily reward and every other popup wait until it is closed ("never while another dialog is open", [[daily-reward]]).
- Where it isn't required, nothing shows.

### Settings: privacy rows

A new well at the bottom of the settings sheet ([[settings-and-sound]]), after STATS and before the version footer, 24 above and below. Same row style as the other wells (56 tall, icon 24, 17 w800, 2 px ink 10% dividers):

```
[Well: creamDeep, radius 18
   shield icon (Icons.privacy_tip_rounded) · "Privacy choices" ............ chevron   → Google's consent form again
   document icon (Icons.description_rounded) · "Privacy policy" ...... open-in-new icon 20 → the policy in the browser]
```

- **Privacy choices** shows only where the consent form is required (the consent SDK says whether privacy options are required). Elsewhere the well has only the policy row.
- **Privacy policy** opens the URL from [[store-presence]] in the system browser (external application, not an in-app web view). The open-in-new icon, instead of a chevron, tells the player it leaves the game.
- If the form can't load, a `Toast`, "Can't open that right now".

### Changes to existing screens

All in slots Part 1 left, so the specs there stay true; their Design sections need a line each pointing here (team lead, on merge):
- **Second Wind** ([[climbing-run]]): the Video row; the can't-afford case now shows the dialog when a video is ready; supporters see one Free button instead of the coin button.
- **Game over** ([[game-over-and-retry]]): the ×2 button or badge at the end of the coins row; the breakdown's last part.
- **Daily reward** ([[daily-reward]]): the CLAIM ×2 row; supporters get one CLAIM ×2 button.
- **Settings** ([[settings-and-sound]]): the privacy well.
- **Game over in a building climb** ([[building-skills]]): with a free level to offer, the gap between PLAY AGAIN and the skills row is 44 instead of 12 and the tab replaces the arrow until it goes; the tile itself is unchanged.
- **Stage reward card** ([[buildings-and-stages]], Reward card): the coins row moves from the scrolling part into the pinned footer, right above COLLECT, and holds the ×2 button or badge. Its Design section and its fit checks (390 × 844 and 375 × 667, 1× and 1.6×) must say so.

## Copy

English only, final. Coins over 999 take a comma. `{n}` marks a number. The player-facing word is **video**, never "ad". "Free" appears only on supporters' buttons and the supporter's skill tag, where nothing is watched.

### Reward buttons

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Toast | the video failed to load or play | No video right now | 30 |
| Screen reader: any Video button, opening | | Loading video | |

### Second Wind dialog

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Video button | a video is ready | (video icon) CONTINUE | 16 |
| Free button | supporter | (star icon) CONTINUE FREE | 16 |
| Screen reader: Video button | | Continue with a video | |
| Screen reader: Free button | | Continue for free | |
| Screen reader announcement | can afford, video ready | Second wind. Continue for 200 coins, continue with a video, or choose No thanks. | |
| Screen reader announcement | can't afford, video ready | Second wind. You have {n} coins. Continue with a video, or choose No thanks. | |
| Screen reader announcement | supporter | Second wind. Continue for free, or choose No thanks. | |

The Part 1 texts (title, CONTINUE 200, "You have {n}", No thanks, the ring) are unchanged.

### Game over: double coins

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Video button | 10+ coins, video ready | (video icon) ×2 | 4 |
| Badge | doubled | (check) ×2 | 4 |
| Badge | supporter, automatic | (star) ×2 | 4 |
| Breakdown part | doubled with a video | {n} doubled | |
| Breakdown part | supporter | {n} supporter bonus | |
| Screen reader: Video button | | Double your coins with a video | |
| Screen reader announcement | doubled | Coins doubled. {n} coins. | |
| Screen reader: summary ending | doubled / supporter | {n} coins, doubled. / {n} coins, doubled with your supporter bonus. | |

### Daily reward ×2

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Video button | video ready | (video icon) CLAIM ×2 | 12 |
| Free button | supporter (replaces CLAIM) | (star icon) CLAIM ×2 | 12 |
| Screen reader: Video button | | Claim {n} coins with a video | |
| Screen reader: Free button | | Claim {n} coins | |

### Game over: free skill level

On the suggested skill's tile (the one the hint arrow points at, [[building-skills]]). `{skill}` is the skill's name (Stamina, Strength, Agility, Income).

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Video button | the arrow shows, the skill isn't maxed, a video is ready | (video icon) +1 | 4 |
| Free tag | supporter, the arrow shows, the skill isn't maxed | (star icon) FREE | 4 |
| Screen reader: Video button | | Level up {skill} with a video | |
| Screen reader: tile with the Free tag | supporter | {skill}, level {n} of 10, next {value}, next level free, suggested for this fall | |
| Screen reader announcement | the free level is given (video or Free) | {skill}, level {n} (the same as a bought level) | |

"+1" sits on the tile, right above its "Lv" line, so it reads as one more level; the screen reader label names the skill. (Lead: "+1 LV" did not fit the 71 pt tab with its icon.) It never says "free": the player watches something for it. The supporter's tag says FREE because nothing is watched and no coins are spent. With the tag on, the tile's label adds "next level free" in place of the price, so a screen reader user isn't told to pay.

### Stage reward ×2

On the stage reward card ([[buildings-and-stages]]), in the coins row beside the amount. `{n}` is the doubled amount, as in the daily ×2.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Video button | the reward has coins, a video is ready | (video icon) ×2 | 4 |
| Badge | doubled with a video, in the coins row | (check) ×2 | 4 |
| Badge | supporter, automatic, in the coins row | (star) ×2 | 4 |
| Screen reader: Video button | | Double to {n} coins with a video | |
| Screen reader announcement | doubled with a video | Coins doubled. {n} coins. | |
| Screen reader: COLLECT | after doubling, or supporter | Collect {n} coins (the doubled amount) | |
| Screen reader announcement: the card opens | supporter | (the card's announcement in [[buildings-and-stages]], ending) {n} coins, doubled with your supporter bonus. | |

The badges and the "Coins doubled" announcement are the game over's, so doubling reads the same everywhere.

### No video available

Every placement uses the toast at the top of this section, "No video right now", including the two above. No new text.

### Settings: privacy

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Row | consent required in the player's region | Privacy choices | 20 |
| Row | always | Privacy policy | 20 |
| Toast | the consent form or the browser can't open | Can't open that right now | 30 |
| Screen reader: Privacy choices | | Privacy choices, opens the consent form | |
| Screen reader: Privacy policy | | Privacy policy, opens in your browser | |

## Screens

![Stage reward card with the ×2 video button](rewarded-ads-screens/01-stage-reward-x2-button-17e.png)

Stage reward card with the ×2 video button. iPhone 17e, iOS simulator.

![Stage reward doubled to +2,000](rewarded-ads-screens/02-stage-reward-doubled-17e.png)

Stage reward doubled to +2,000. iPhone 17e, iOS simulator.

![Stage reward card with the ×2 video button](rewarded-ads-screens/03-stage-reward-x2-button-pro-max.png)

Stage reward card with the ×2 video button. iPhone 17 Pro Max, iOS simulator.

![Game over with the +1 free level tab](rewarded-ads-screens/04-gameover-free-level-tab-17e.png)

Game over with the +1 free level tab. iPhone 17e, iOS simulator.

![Game over after the free level](rewarded-ads-screens/05-gameover-after-free-level-17e.png)

Game over after the free level. iPhone 17e, iOS simulator.

![Game over with videos off](rewarded-ads-screens/06-gameover-ads-off-nothing-shown-17e.png)

Game over with videos off. iPhone 17e, iOS simulator.

![Game over, coins doubled](screens/rewarded-ads-gameover-doubled.png)
![Second Wind, can't afford 200 coins, video button](screens/rewarded-ads-second-wind-video.png)
![Daily reward with CLAIM x2](screens/rewarded-ads-daily-claim-x2.png)
![Settings, privacy rows](screens/rewarded-ads-settings-privacy.png)

## How to test

- Videos are off by default (`AdsConfig.enabled`): run with `--dart-define=ADS=true` to test everything below with Google's test videos. With the default build: no Video button in Second Wind, game over or the daily popup, no "Privacy choices", no consent form, and the daily popup opens without waiting; a supporter still gets CONTINUE FREE, the automatic ×2 and CLAIM ×2 (unit test with `NoRewardedAds`).
- Unit tests with a fake ad service: buttons hidden when no ad is ready; reward granted only on the "earned" callback; limits per climb/day; ad-free players get the reward without a video.
- Simulator (test ads): watch the Second Wind video → the climb continues without spending coins; double coins on game over adds the climb's coins once; daily ×2 gives double.
- Close a video early: no reward, the flow continues.
- Flight mode: no ad buttons anywhere, nothing breaks.
- Design: each Video button state (ready, opening dots, earned check, failed toast and close-up, closed early with no toast) in all three placements. A video that finishes loading while a screen is open doesn't add a button to it.
- Design: Second Wind with 120 coins and a video ready shows the disabled coin button with "You have 120" and an active Video button; the ring freezes while the video is up and resumes with the seconds it had.
- Design: as a supporter, Second Wind shows only CONTINUE FREE and No thanks; game over doubles by itself with the gold badge; the daily popup shows one gold CLAIM ×2.
- Design: no button or text anywhere says "ad". Labels on green and gold are ink. On an iPhone SE the Second Wind dialog with caption and Video button fits without scrolling at the default text size.
- Design: Privacy choices shows only in a consent region (test with the consent SDK's debug geography set to EEA); Privacy policy opens the browser.
- Design, free skill level: after a grip fall with a video ready, the gap under PLAY AGAIN is 44 from the first frame, and the green "+1" tab pops in on the Stamina tile after the bank flight, with no arrow; the tile's icon, name, level and price foot are all visible on 375 × 667 and on a Pro Max. Each state: opening dots, earned (check, tile pop, level roll, no coin flight, balance unchanged, then the tab goes, the gap closes and the arrow comes back), failed (toast, close-up, arrow), closed early (no toast). A coin buy on that tile keeps the tab; reaching level 10 removes tab, arrow and hint. Supporter: the gold "FREE" tab. No tab in the Weekly Climb, on a maxed suggested skill, or on the coach mark's game over. Reduce motion: fades only.
- Design, stage reward ×2: on the reward card the ×2 button sits beside "+1,000" in the coins row, right above COLLECT; it fades in after the tile's burst. Earned: the badge, +1,000 counts to +2,000, COLLECT flies 2,000 and the chip counts up by 2,000. While the video opens, COLLECT, the scrim and back do nothing. Supporter: the gold badge stamps in and the amount doubles by itself. On 390 × 844 and 375 × 667 at 1× and 1.6× text: COLLECT is the last element, on screen, never scrolled; the coins row is always visible above it; at 1× on the SE nothing scrolls.

---

## Context for agents

- `AdsConfig.enabled` is read once, in `main.dart`: off, the app gets `NoRewardedAds` (never ready, consent settled at once, no privacy options) instead of `GoogleRewardedAds`, and every placement already hides itself because nothing is ready. No screen checks the switch, except the Supporter Pack's copy (which can't promise "no videos" when there are none). The Android manifest removes the SDK's AD_ID permission while it is off; delete that when turning it on.
- `lib/services/ad_service.dart`: interface `RewardedAds` (`ready`, `loading`, `start()`, `consentSettled`, `show() → VideoResult`, `privacyOptionsRequired`, `showPrivacyOptions()`), `GoogleRewardedAds` on google_mobile_ads + UMP, `NoRewardedAds`; the fake is in `test/helpers/fakes.dart`. The game and UI never import google_mobile_ads. One rewarded unit per platform serves every placement; the placement rules (limits, the 10-coin minimum, once per climb/day) live in the game and the screens.
- `VideoResult` has three outcomes because "closed early" (no reward, no message) and "failed" ("No video right now") look different to the player.
- Ad unit IDs in `lib/services/ads_config.dart`, app IDs in `Info.plist` and `AndroidManifest.xml`; Google's test IDs until `docs/MONETIZATION_SETUP.md` is done. `--dart-define=CONSENT_EEA=true` shows the EEA consent form anywhere (and resets it each launch): testing only.
- Consent: nothing is requested before the form is settled (`canRequestAds`). After that, `nonPersonalizedAds` is set only when the status is not obtained / not required; with the form answered, Google reads the player's choice from the TCF string, so "Do not consent" still gives non-personalised videos. The SDK can answer the info update twice: the form is asked once (`formAsked`).
- Supporters never start the ads SDK, the consent form or a load (the privacy policy says so); a pack bought mid-session drops the loaded video and stops loading. When "Privacy choices" changes consent so ads become allowed, the SDK starts in the same session.
- `ParkourRushGame.watchVideo()` is the one place that pauses the engine, mutes the feedback and restores the idle loop around a video; every placement goes through it.
- **Button visibility is sampled when a screen opens**, so an ad that loads mid-screen never pops a button under the thumb. The daily popup is the exception in timing only: the menu waits up to 3 s (`settledWithin`) for a video that is still loading before opening it. After a failed or closed video the button is removed because that ad is consumed.
- **"Free replaces what it beats"** for supporters: the coin button in Second Wind and the plain CLAIM are hidden, and game-over doubling is automatic, because offering a worse option next to a free better one is a trap, and a mandatory tap is a chore.
- The word "ad" never appears on screen: "video" is what the player actually sees and chooses.
- Known SDK issue (iOS, UMP via google_mobile_ads 9.3.0): after the consent form is dismissed, its WebContent nodes ("Consent", "Do not consent", "Manage options") stay in the accessibility tree over every screen until the app restarts, although nothing is drawn. The form's window belongs to the SDK and the plugin exposes no handle to tear it down, so there is no fix on our side; check again when updating google_mobile_ads, and test VoiceOver on a real device before release.
- **An earned video counts the moment it is earned**, not when the button's check animation ends: the daily popup sets ×2 before any close can claim, and Second Wind keeps its ring and No thanks blocked until the continue runs.
- **The free-level button is a tab above the tile, not a badge on it:** a 71-wide tile has no room for a 44 target without taking part of the tile's own (coin-spending) target, and a mis-tap there would spend coins. The tab's target is only the gap above, so the two never overlap. Don't move it onto the tile.
- **The stage ×2 is in the coins row, not under COLLECT:** COLLECT must stay the card's last element and pinned (the fit fix for the iPhone 17e and 375 × 667 up to 1.6×), and the game over already doubles coins beside the amount. The coins row is pinned with COLLECT so the ×2 can never be scrolled away.
