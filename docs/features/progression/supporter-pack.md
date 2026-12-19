---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-19
---

# Supporter Pack

## Behavior

One optional purchase, the "remove ads" item the money model planned, made more generous.

- **Supporter Pack**, non-consumable, suggested price **$3.99** (tier set by Julia in the stores): 
  - ad-free rewards forever: every "Watch video" button gives its reward at once, with no video (see [[rewarded-ads]]). While videos are switched off (`AdsConfig.enabled`, currently off), supporters keep the same free rewards (free Second Wind, automatic ×2 coins on game over, daily CLAIM ×2), and the pack's copy says "free" instead of "no videos" (Copy);
  - **2,000 coins**, once;
  - the **Gold Climber**, an exclusive climber (gold suit, white helmet), only in the pack;
  - a small gold "Supporter" badge next to the rank on the menu.
- **Where it's sold:** a card at the top of the shop's Climbers tab, a row in Settings, and the Gold Climber's card in the grid (tapping it shows the climber in the preview, like any card, and its bottom button opens the pack). Never as a popup.
- **Buying:** the store's own sheet; on success, a celebration popup (confetti, "Thanks for supporting Parkour Rush!"), coins fly to the coin chip, the Gold Climber is selected. Cancelled: nothing happens. Pending (Android "pay later"): a toast "Purchase pending"; it's granted when it completes.
- **Restore purchases** in Settings (required on iOS): restores the pack on a new phone; the coins are not given twice on the same install.
- If the store is unavailable (no account, offline), the pack card shows "Store not available right now" and no price.
- The store price is shown in the player's currency from the store, never hard-coded.

## Design

Phone only, portrait, iPhone SE to Pro Max class. The shared tokens and widgets are in [[menu]] (Shared design system); the reward buttons the pack changes are in [[rewarded-ads]].

**The pack's colour is gold.** `uiGold` with ink text and the `Icons.star_rounded` star mark the pack everywhere (card, climber chip, dialog, Free buttons, menu badge), so "gold star" means "Supporter" across the game. Gold with ink on it is already the game's "reward" look (coin buttons, the daily "today" tile), so it feels like a treat, not an advert.

**New palette entries** (for the Gold Climber only, from existing gold tones):

| Token | Hex | Use |
|---|---|---|
| `goldSuit` | `#FFC83D` (same as `coin`) | the Gold Climber's shirt |
| `goldSuitDark` | `#E09B12` (same as `coinEdge`) | its overalls |
| `goldSuitShade` | `#B97C0A` | the overalls' darker strap and seams |
| `helmetWhite` | `#ECEFF1` (same as `rocket`) | its helmet, worn always, like the Firefighter's helmet look |

The ink outline keeps the gold suit readable on a lit window and on the sandstone facade.

### Where it's sold

Three ways in, all opening the same **Supporter Pack dialog**. Never a popup on its own.

| Where | What the player taps |
|---|---|
| Shop, Climbers tab | the Supporter Pack card at the top |
| Shop, Climbers tab | the Gold Climber's card (focuses it), then the bottom button "GET THE PACK" |
| Settings | the "Supporter Pack" row |

### Shop: the Supporter Pack card

**Purpose:** let a player who loves the game see, in one line, what the pack gives, without getting in the way of the climbers.

It sits at the top of the Climbers tab's scrolling content, above the preview, 16 above it. It scrolls away with the content.

```
[Card, full width (screen − 48), uiGold fill, 3 px ink border, radius 18, padding 16, depth 5 like a ChunkyButton (the whole card is one button)]
  Row:
  [Gold Climber thumbnail: its top half at 1.2×, in a uiCream circle 56, 2 px ink border]
  12
  [Column, expanded:
     "SUPPORTER PACK" 17 w900 ink, scaled down to fit
     4
     "No videos · 2,000 coins · Gold Climber" 13 w800 ink 75%, up to 2 lines (videos off: "Free bonuses · …")
     8
     price chip: uiCream pill, 2 px ink border, 13 w900 ink, padding 4/10: "$3.99"]
  8
  [chevron 20, ink, centred vertically]
```

- **Press:** the `ChunkyButton` press (60 ms, depth to 0) and `ui_tap`; it opens the dialog.
- **Owned:** the card is not shown (its job is done). The Gold Climber's card and the menu badge show the pack is owned.
- **Pending:** the price chip becomes "Pending" with `Icons.schedule_rounded` 12; tapping opens the dialog in its pending state.
- **Price loading** (the products are queried at launch, so this is rare): the chip is a `creamDeep` skeleton pill 56 × 22, no text; the price cross-fades in (150 ms) without the card changing size.
- **Store unavailable:** the chip is replaced by "Store not available right now" (13 w800 ink 75%). The card still opens the dialog, which says the same.
- **Large text:** the card grows taller; the title scales down; the perks line wraps to 3 lines at most.

### Shop: the Gold Climber

- **Sixth card in the grid**, after the Astronaut, so the grid is two full rows of three.
- **Not owned:** the thumbnail in full colour (it is a showcase, not a silhouette); the status is a `uiGold` pill, 2 px ink border, ink star 12 + "Supporter" 13 w900, scaled down to fit. No padlock and no coin price: coins can't buy it.
- **Focused, not owned:**
  - the preview shows the Gold Climber idling, with 4 `coinShine` sparkles twinkling around it (static with reduce motion);
  - name "Gold Climber" and its flavour line;
  - under them, the ink 60% pill (as for the Astronaut): "Only in the Supporter Pack";
  - the bottom action: `ChunkyButton`, `uiGold`, ink label, star icon: "GET THE PACK" → opens the dialog.
- **Owned:** a normal climber card (Owned / In use, SELECT / IN USE), as in [[shop]].

### The Supporter Pack dialog

**Purpose:** "What do I get for $3.99?" answered at a glance, and buy in one tap.

```
AppDialog (title in OutlinedText for a special moment)
[OutlinedText 32 uiGold, stroke 5: "SUPPORTER PACK"]
4
[15 w800 ink 70%, centred: "One purchase, yours forever"]
16
[Preview well: creamDeep, radius 18, 112 tall, full width:
   one climbing window, as in the shop's preview ([[shop]], Climbers tab), and the Gold Climber at 1.8×, idling, 4 coinShine sparkles]
16
[Perk rows, 8 gap; each row 36 tall: a 36 circle (tinted fill, 2 px ink border, ink icon 20) · 12 · text 15 w800 ink]
   Icons.smart_display_rounded on success 25%  ·  "No videos, rewards are instant"   (videos off: Icons.redeem_rounded · "Free revives and double rewards")
   CoinIcon 20 on uiGold 35%                    ·  "2,000 coins"
   the Gold Climber's head on uiCream          ·  "The Gold Climber, only here"
   Icons.star_rounded on uiGold                 ·  "A Supporter star by your rank"
20
[BUY: ChunkyButton big, uiGold, ink label: "BUY $3.99"]
8
[Text button, 44 tall, full width, 15 w800 ink 70%: "Not now"]
4
[13 w700 ink 60%, centred: "One-time purchase. Restore it in Settings."]
```

On an iPhone SE this is about 585 pt, inside the 619 pt available; at larger text the panel scrolls with BUY reachable by scrolling.

**Dialog states**

| State | Look |
|---|---|
| Ready | as above |
| Price loading | BUY shows "BUY" plus a `creamDeep` skeleton pill 48 × 18 where the price goes, and is disabled until the price arrives (cross-fade 150 ms) |
| Store unavailable | BUY is the disabled `ChunkyButton` labelled "BUY"; the caption under it becomes "Store not available right now" (13 w800 ink 75%) |
| Buying (the store's sheet is up) | BUY shows the three pulsing ink dots of [[rewarded-ads]]; every tap in the dialog and on the scrim is ignored |
| Cancelled in the store sheet | back to Ready, no message |
| Pending ("pay later") | the dialog closes (150 ms fade) and a `Toast`, "Purchase pending". The card and the Settings row show "Pending" |
| Success | the dialog fades out (150 ms) and the celebration popup comes in |
| Store error (not a cancel) | back to Ready and a `Toast`, "That didn't go through. Try again?" |

- **Not now, the scrim and Android back** close the dialog (it's a choice, nothing is lost).

### Celebration popup

**Purpose:** a warm thank-you, and a clear "here's what you got".

```
AppDialog, celebration
confetti over the top of the panel (24 rectangles, the game-over confetti), 1.2 s
[OutlinedText 32 uiGold, stroke 5: "YOU'RE A SUPPORTER!" (scaled down to fit, 2 lines at most)]
4
[15 w800 ink 70%, centred: "Thanks for supporting Parkour Rush!"]
16
[Preview well 112: the Gold Climber jumps once (the run's squash and stretch), sparkles]
12
[CoinChip, centred: the balance, counting up by 2,000]
8
[13 w800 ink 70%, centred, up to 2 lines: "Gold Climber is on, and every reward is instant."]
20
[LET'S CLIMB!: ChunkyButton big, uiAccent (white label with the ink stroke), full width]
```

**Sequence**
1. Popup in (the shared dialog motion), confetti and the `new_best` sound, a heavy haptic.
2. At 300 ms, `CoinFly` from the preview well to the popup's own CoinChip; it counts up by 2,000 with the coin pitch chain. (The popup's chip is used because the pack can be bought from Settings, where no other coin chip is visible.)
3. The Gold Climber is now selected.

- **LET'S CLIMB!** (or the scrim, or Android back, after 600 ms so a stray tap can't skip it) closes the popup. Bought from the shop: the shop is back with the Supporter card gone and the Gold Climber focused and in use. From Settings: the sheet is back with the row showing "Owned".
- **A pending purchase that completes later** shows this popup the next time the menu or the shop is on screen, never during a climb or over game over.
- **Reduce motion:** no confetti, no jump, no flight; the chip counts up.

### Supporter badge on the menu

- A gold star badge at the end of the **rank chip** on the menu ([[menu]]): a 20 pt `uiGold` circle with a 2 px ink border and an ink star 13, 6 after "Rank 7 Climber", inside the same chip, so the chips row doesn't get wider than one badge.
- It mirrors the gold rank circle at the start of the chip, so the chip reads as a set: rank number, title, star.
- Screen reader: the rank chip reads "Rank 7 Climber, Supporter".
- The celebration popup's star perk ("A Supporter star by your rank") is what teaches what the star means.

### Settings: purchases well

A new well in the settings sheet ([[settings-and-sound]]), after the Name / Replay tutorial well and before STATS, 16 above, 24 below. The same row style (56 tall, icon 24, 17 w800 ink, 2 px ink 10% dividers):

```
[Well: creamDeep, radius 18
   star icon in a 28 uiGold circle · "Supporter Pack" ........ price chip "$3.99"  → the Supporter Pack dialog
   Icons.restore_rounded · "Restore purchases" .................. chevron         → restore]
```

**Supporter Pack row states**

| State | Trailing | Tap |
|---|---|---|
| Not owned | price chip (`uiCream` pill, 2 px ink border, 13 w900 ink) | opens the dialog |
| Price loading | skeleton pill 56 × 22 | opens the dialog |
| Store unavailable | "Not available" 13 w800 ink 60% | opens the dialog |
| Pending | clock icon 14 + "Pending" 13 w800 ink 70% | opens the dialog (pending state) |
| Owned | `success` check circle 24 (2 px ink border) + "Owned" 13 w800 ink 70% | nothing (not a button) |

**Restore purchases**
- **Tap:** the chevron becomes a spinner (a 20 pt `CircularProgressIndicator`, ink, 3 stroke); the row ignores taps until the store answers.
- **Restored:** a `Toast`, "Supporter Pack restored"; the row above turns to Owned; the Gold Climber and the badge appear. No celebration popup and no coins on the same install: the toast is enough, and the coins were already given.
- **On a new phone** (coins never given on this install): the 2,000 coins are added and the toast names them (Copy).
- **Nothing to restore / store error:** a toast each (Copy).
- iOS shows Apple's sign-in prompt on its own; nothing to design.

### Changes to existing screens

- **Shop, Climbers tab** ([[shop]]): the Supporter card at the top of the content; the Gold Climber as the sixth card. The "Get coins" button Part 1 left room for under the bottom action is not needed (there are no coin packs), so that room goes away.
- **Menu** ([[menu]]): the star badge in the rank chip.
- **Settings** ([[settings-and-sound]]): the purchases well.
- **Every reward button**, for owners: see [[rewarded-ads]].

The team lead adds a line to each of those specs' Design sections on merge.

## Copy

English only, final. `{price}` is the store's own localized price string, shown exactly as the store gives it (e.g. "$3.99", "3,99 €"). Coins over 999 take a comma.

### Shop: Supporter card

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | not owned | SUPPORTER PACK | 16 |
| Perks line | not owned | No videos · 2,000 coins · Gold Climber | 40 |
| Perks line | not owned, videos off | Free bonuses · 2,000 coins · Gold Climber | 41 |
| Price chip | price known | {price} | 10 |
| Price chip | pending | (clock) Pending | 10 |
| Unavailable line | store unavailable | Store not available right now | 32 |
| Screen reader: card | ready | Supporter Pack, {price}. No videos, 2,000 coins and the Gold Climber. Opens details. | |
| Screen reader: card | ready, videos off | Supporter Pack, {price}. Free bonuses, 2,000 coins and the Gold Climber. Opens details. | |
| Screen reader: card | pending / unavailable | Supporter Pack, purchase pending. / Supporter Pack, store not available right now. | |

### Shop: Gold Climber

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name | always | Gold Climber | 14 |
| Flavour line | always | Shines brighter the higher it goes. | 40 |
| Card status | not owned | (star) Supporter | 10 |
| Preview pill | not owned | Only in the Supporter Pack | 40 |
| Bottom button | focused, not owned | (star) GET THE PACK | 16 |
| Screen reader: card | not owned | Gold Climber, in the Supporter Pack | |
| Screen reader: bottom button | | Get the Supporter Pack | |

### Supporter Pack dialog

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | SUPPORTER PACK | 16 |
| Subtitle | always | One purchase, yours forever | 32 |
| Perk | videos on | No videos, rewards are instant | 32 |
| Perk | videos off | Free revives and double rewards | 32 |
| Perk | always | 2,000 coins | 32 |
| Perk | always | The Gold Climber, only here | 32 |
| Perk | always | A Supporter star by your rank | 32 |
| Main button | price known | BUY {price} | 16 |
| Main button | price loading or unavailable | BUY | 16 |
| Text button | always | Not now | 12 |
| Footnote | always | One-time purchase. Restore it in Settings. | 2 lines |
| Footnote | store unavailable | Store not available right now | 2 lines |
| Toast | pending | Purchase pending | 30 |
| Toast | store error | That didn't go through. Try again? | 40 |
| Screen reader announcement | opens | Supporter Pack. One purchase, yours forever. No videos, rewards are instant. 2,000 coins. The Gold Climber. A Supporter star by your rank. (videos off: "Free revives and double rewards" in place of "No videos, rewards are instant") | |
| Screen reader: BUY | | Buy the Supporter Pack for {price} | |
| Screen reader: BUY, buying | | Waiting for the store | |
| Screen reader: BUY, unavailable | | Buy, dimmed, store not available right now | |

### Celebration popup

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | purchase completed | YOU'RE A SUPPORTER! | 20 |
| Body | | Thanks for supporting Parkour Rush! | 40 |
| Line under the coin chip | | Gold Climber is on, and every reward is instant. | 2 lines |
| Main button | | LET'S CLIMB! | 14 |
| Screen reader announcement | opens | You're a supporter! Thanks for supporting Parkour Rush! 2,000 coins added. Gold Climber is on, and every reward is instant. | |
| Screen reader: main button | | Let's climb, close | |

### Menu badge

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Screen reader: rank chip | owner | Rank {n} Climber, Supporter | |

### Settings: purchases

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Row | always | Supporter Pack | 20 |
| Row trailing | not owned, price known | {price} | 10 |
| Row trailing | store unavailable | Not available | 14 |
| Row trailing | pending | Pending | 10 |
| Row trailing | owned | Owned | 10 |
| Row | always | Restore purchases | 20 |
| Toast | restored, same install | Supporter Pack restored | 40 |
| Toast | restored on a new install (coins given) | Supporter Pack restored, plus 2,000 coins | 40 |
| Toast | nothing to restore | Nothing to restore | 40 |
| Toast | store error | Can't reach the store. Try again later. | 40 |
| Screen reader: Supporter row | not owned / pending / owned | Supporter Pack, {price}, opens details / Supporter Pack, purchase pending / Supporter Pack, owned | |
| Screen reader: Restore row | idle / working | Restore purchases / Restoring purchases | |

"Pending" is the store's own word, so players recognise it from their payment app. "Restore" is the word both stores and players expect for getting a purchase back.

## Screens

![Supporter Pack dialog, store not available](screens/supporter-pack-dialog.png)
![Shop Climbers tab with the Supporter card](screens/supporter-pack-shop-card.png)
(Buy, celebration, Gold Climber in use and the menu star were not captured: purchases need the app run from Xcode.)

## How to test

- Unit tests with a fake store: buy grants everything once; restore grants ad-free and the climber but not the coins twice; pending then completed; cancelled; store unavailable hides the price.
- iOS Simulator with a StoreKit configuration file (`ios/Runner/Products.storekit`, product `parkour_rush.supporter_pack`): buy, restore, refund in Xcode's transaction manager removes ad-free.
- Android: Play billing test needs an uploaded build and license testers (founder action); the fake covers the logic.
- Design: the shop card in each state (price loading, ready, pending, unavailable) and gone once owned; the Gold Climber card is the sixth, never a silhouette, and its bottom button opens the dialog.
- Design: the dialog in each state (loading, ready, buying dots, cancelled, pending toast, store error toast, unavailable); on an iPhone SE it fits without scrolling at the default text size.
- Videos off (the default build): the card says "Free bonuses · 2,000 coins · Gold Climber" and the dialog's first perk "Free revives and double rewards" with the gift icon; both fit on an iPhone SE and at the largest text like the videos-on copy.
- Design: buying shows the celebration popup with confetti, coins flying into the popup's chip (+2,000), and the Gold Climber in use afterwards; with reduce motion, no confetti or flight. A pending purchase completed later shows the popup on the next menu or shop, never in a climb.
- Design: the menu's rank chip shows the gold star for owners only, and VoiceOver reads "Supporter". The Settings row shows the price, Pending or Owned; Restore shows a spinner, then the right toast.
- Design: a long localized price (e.g. "R$ 21,90") fits the chip, the BUY label and the Settings row.

---

## Context for agents

- The pack's first perk follows `AdsConfig.enabled` (`_rewardsPerk` in `supporter_pack_dialog.dart`, `_packLead` in `shop_screen.dart`): with videos off, "no videos" would promise nothing. The free rewards themselves don't depend on the switch: the game gives them to supporters whatever the ad service is.
- `lib/services/purchase_service.dart`: interface `Purchases` (`listing`, `start(onGrant)`, `refresh()`, `buy()`, `restore()`), `StorePurchases` on in_app_purchase; the fake is in `test/helpers/fakes.dart`. `lib/services/supporter_pack.dart` (`SupporterPack`) is the one place that turns a store grant into progress (`ProgressStore.grantSupporter`) and decides when the celebration is owed (`celebrationDue`, for purchases that complete later). Entitlement `supporter` and `supporterCoinsGiven` are additive fields of the progress blob; purchases are verified locally only (no backend).
- The purchase stream is listened to from launch (`main.dart`). On Android, Google Play doesn't resend past purchases by itself, so `StorePurchases` also queries them at launch and on every return to the app: a purchase paid later (or never acknowledged because the app was closed) is granted and acknowledged then. Google refunds a purchase not acknowledged within 3 days. A Play purchase is granted and completed only in the `purchased` state (`isPaidPurchase`): an unpaid one can arrive as "restored" and stays pending. The 2,000 coins are given once per install (`supporterCoinsGiven`); a restore on a new phone gives them again, as the spec says.
- A refund can't be seen without a server (in_app_purchase reports no revocations): the "refund removes ad-free" check is a known gap.
- Simulator purchases need the app run from Xcode (the Runner scheme uses `ios/Runner/Products.storekit`); `flutter run` shows "Not available". See `docs/MONETIZATION_SETUP.md`.
- Product IDs: `parkour_rush.supporter_pack` on both stores (`lib/services/purchase_config.dart`).
- **One dialog for every way in** (shop card, Gold Climber, Settings), so the price and the perks are explained in one place, and the store's sheet only opens from an explicit BUY.
- **Gold plus the star means Supporter** everywhere; don't reuse the star for anything else.
- The celebration popup has its own CoinChip because the pack can be bought from Settings, where no coin chip is visible.
- The shop card disappears once owned; the Settings row and the menu badge stay as the proof of purchase.
