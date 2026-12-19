---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Supporter Pack

## Behavior

One optional purchase, the "remove ads" item the money model planned, made more generous.

- **Supporter Pack**, non-consumable, suggested price **$3.99** (tier set by Julia in the stores): 
  - ad-free rewards forever: every "Watch video" button gives its reward at once, with no video (see [[rewarded-ads]]);
  - **2,000 coins**, once;
  - the **Gold Climber**, an exclusive climber (gold suit, white helmet), only in the pack;
  - a small gold "Supporter" badge next to the rank on the menu.
- **Where it's sold:** a card at the top of the shop's Climbers tab, a row in Settings, and the Gold Climber's card in the grid (tapping it opens the pack). Never as a popup.
- **Buying:** the store's own sheet; on success, a celebration popup (confetti, "Thanks for supporting Ladder Rush!"), coins fly to the coin chip, the Gold Climber is selected. Cancelled: nothing happens. Pending (Android "pay later"): a toast "Purchase pending"; it's granted when it completes.
- **Restore purchases** in Settings (required on iOS): restores the pack on a new phone; the coins are not given twice on the same install.
- If the store is unavailable (no account, offline), the pack card shows "Store not available right now" and no price.
- The store price is shown in the player's currency from the store, never hard-coded.

## How to test

- Unit tests with a fake store: buy grants everything once; restore grants ad-free and the climber but not the coins twice; pending then completed; cancelled; store unavailable hides the price.
- iOS Simulator with a StoreKit configuration file (`ios/Runner/Products.storekit`, product `ladder_rush.supporter_pack`): buy, restore, refund in Xcode's transaction manager removes ad-free.
- Android: Play billing test needs an uploaded build and license testers (founder action); the fake covers the logic.

---

## Context for agents

- `lib/services/purchase_service.dart`: interface `Purchases` (`products`, `buy(id)`, `restore()`, stream of entitlements), implementation on `in_app_purchase`, fake for tests. Entitlement `supporter` stored in the progress store; purchases verified locally only (no backend).
- Product IDs: `ladder_rush.supporter_pack` on both stores (`lib/services/purchase_config.dart`).
