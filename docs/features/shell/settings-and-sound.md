---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Settings and sound

## Behavior

**Sound effects**, generated in code (no licences): `tool/gen_sfx.dart` synthesizes 16-bit 44.1 kHz mono WAVs into `assets/audio/` (committed). Sounds: `coin`, `swipe`, `jump`, `duck`, `helmet_get`, `helmet_break`, `magnet`, `rocket_start`, `close_call`, `pigeon_warn`, `pot_warn`, `crash`, `new_best`, `zone`, `milestone`, `mission`, `rank_up`, `ui_tap`, `countdown`.
- Coin pitch chain: each coin within **0.6 s** of the previous plays one semitone higher, up to +12, then stays there; a gap resets it.
- Short, soft, cartoon sounds; nothing louder than the crash. Music: none in Part 1.
- Sounds respect the phone's silent switch on iOS (ambient audio session) and never stop other apps' music.

**Feedback service** (`lib/services/feedback.dart`): every sound and haptic in the game goes through it and obeys the settings. Haptic levels: light (coin, at most one per 80 ms; swipe; milestone), medium (power-up, zone, mission), heavy (crash, shield break). A swipe against the building edge gives a tiny shake, no haptic.

**Pause screen:** RESUME and QUIT the same width, Sound and Haptics toggles under them, and QUIT asks "Leave this climb?" (KEEP CLIMBING first, LEAVE second); leaving banks the run's coins but doesn't count as a finished run.

**Settings sheet** (gear button on the menu):
- Sound on/off
- Haptics on/off
- Reduce motion: no screen shake, no slow-motion pulse animations, simpler banner animations
- Name (the leaderboard name)
- Replay tutorial
- Stats: runs played, time played, best height, best zone, total coins earned, deaths by cause
All settings are saved immediately.

## How to test

- Sound off: no sound anywhere; haptics off: no vibration; reduce motion: the camera never shakes.
- Coins collected quickly rise in pitch; after a pause they start low again.
- With the iPhone silent switch on, no game sound; music from another app keeps playing.
- Change the name: the on-phone leaderboard shows the new name for past entries.

---

## Context for agents

- Audio via `flame_audio` (AudioPool for coins and other rapid sounds); preload everything at startup without blocking the first frame.
- Settings live in the progress store (see [[shop]] context), not in separate prefs keys.
- Large system text: the HUD is clamped to 1.3× text scale, menus and panels to 1.6×; nothing overflows.
