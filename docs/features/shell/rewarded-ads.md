---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Rewarded ads

## Behavior

Ads are **always optional**: the player taps a button that says it plays a video, and gets a reward for watching it. There are no forced ads: no interstitials, no banners, nothing during a climb.

**Three placements:**

| Placement | Where | Reward | Limit |
|---|---|---|---|
| Free Second Wind | Second Wind dialog, a green "Watch video" button under the coin button | the revive, without spending coins | once per climb (Second Wind itself stays once per climb) |
| Double coins | game over, in the coins row | the climb's coins again (×2 total) | once per climb, only when the climb earned at least 10 coins |
| Daily ×2 | daily reward popup, under CLAIM | today's reward ×2 | once per day |

- With an ad placement, the Second Wind dialog also shows when the player can't afford 200 coins (only the video button is active).
- While the video is open the Second Wind ring pauses; if the video fails or is closed early, no reward, a toast "No video right now" (or nothing if closed early), and the ring goes on from where it was.
- A button only shows when an ad is loaded and ready; it is hidden (never disabled) otherwise, and the layouts already leave room for it. Ads load in the background after the menu settles and after each one is shown.
- Sound: the game mutes its own sounds while a video plays.
- **Ad-free players** (see [[supporter-pack]]): every video button becomes a gold "Free" button that gives the reward at once, with no video.

**Consent and privacy**
- Google's consent form (UMP) shows at first launch where the law requires it (EEA, UK, Switzerland), before any ad loads. "Privacy choices" in Settings opens it again.
- No App Tracking Transparency prompt on iOS in v1: ads are served without the advertising ID (non-tracked). Info.plist still carries the SKAdNetwork IDs AdMob needs.
- Ads are requested as non-personalized until consent allows personalization. No child-directed treatment (the game is rated for everyone but not designed for children).

**Test mode:** until real ad unit IDs exist, the app uses Google's official test app and ad unit IDs, in every build. Real IDs go in `lib/services/ads_config.dart` and the native app IDs (Info.plist `GADApplicationIdentifier`, AndroidManifest `com.google.android.gms.ads.APPLICATION_ID`); setup steps in `docs/MONETIZATION_SETUP.md`.

## How to test

- Unit tests with a fake ad service: buttons hidden when no ad is ready; reward granted only on the "earned" callback; limits per climb/day; ad-free players get the reward without a video.
- Simulator (test ads): watch the Second Wind video → the climb continues without spending coins; double coins on game over adds the climb's coins once; daily ×2 gives double.
- Close a video early: no reward, the flow continues.
- Flight mode: no ad buttons anywhere, nothing breaks.

---

## Context for agents

- `lib/services/ad_service.dart`: interface `RewardedAds` (`isReady(placement)`, `show(placement) → Future<bool earned>`, `ValueListenable<bool> ready`), implementation on `google_mobile_ads`, fake for tests. The game and UI never import google_mobile_ads directly.
- Ad unit IDs per platform in `lib/services/ads_config.dart`; Google's test IDs by default.
- Pause the Flame engine and the audio while a video is up.
