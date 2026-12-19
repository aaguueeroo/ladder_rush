---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Settings and sound

## Behavior

**Sound effects**, generated in code (no licences): `tool/gen_sfx.dart` synthesizes 16-bit 44.1 kHz mono WAVs into `assets/audio/` (committed). Sounds: `coin`, `swipe`, `jump`, `duck`, `helmet_get`, `helmet_break`, `magnet`, `rocket_start`, `close_call`, `pigeon_warn`, `pot_warn`, `crash`, `new_best`, `zone`, `milestone`, `mission`, `rank_up`, `buy`, `ui_tap`, `countdown`.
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

## Design

The shared tokens and widgets are in [[menu]] (Shared design system). All texts are placeholders.

### Pause screen

**Purpose:** a short break. Resume in one tap, or adjust sound and haptics without leaving the run.

```
scrim
Panel, 300 wide, 24 padding
[Title, ink w900 32: "PAUSED"]
16
[Missions well: creamDeep, radius 18, padding 12: 3 compact mission rows ([[missions-and-rank]])]
20
[RESUME: ChunkyButton, uiAccent, play icon, full inner width]
12
[QUIT: ChunkyButton, uiInk, home icon, same width]
20
[Row 48: speaker icon 22 · "Sound" 17 w800 · spacer · ChunkyToggle]
[Row 48: vibration icon 22 · "Haptics" 17 w800 · spacer · ChunkyToggle]
```

- **RESUME:** the panel fades out (150 ms), then the `CountdownOverlay` plays ([[climbing-run]]).
- **QUIT** opens a confirm dialog over the pause panel:

```
AppDialog
[Title, ink w900 26: "Leave this climb?"]
8
[15 w800 ink 70%: "Your 34 coins are kept."]
20
[KEEP CLIMBING: ChunkyButton, uiAccent, full width]
12
[LEAVE: ChunkyButton, uiInk, full width]
```

- **KEEP CLIMBING:** closes the confirm and goes back to the pause panel.
- **LEAVE:** goes to the menu, with the menu's return transition.
- **Large text:** the pause panel scrolls inside the safe area.

### Settings sheet

**Purpose:** set sound, haptics and motion once, fix your name, and see your own numbers.

- **Form:** a bottom sheet, a `Panel` with only its top corners rounded (24), full width, as tall as its content up to 85% of the screen, scrolling. Side padding 24; at the bottom, the safe area plus 16.
- **Opening and closing:** it slides up 280 ms `easeOutCubic`. Drag it down, tap the scrim, or tap ✕ to close (200 ms).

```
[Grabber: 40 × 5, ink 30%, radius 3, centred, 8 from the top]
[Row: "SETTINGS" ink w900 26, centred · RoundIconButton 44 ✕ "Close", at the right]
16
[Well 1 (creamDeep, radius 18, 16 side padding), rows 56 tall, divided by 2 px ink 10% lines:
   speaker icon 24 · "Sound" 17 w800 ............ ChunkyToggle
   vibration icon 24 · "Haptics" ................ ChunkyToggle
   motion icon 24 · "Reduce motion" + caption 13 ink 60% "Less shaking and flashing" ... ChunkyToggle]
16
[Well 2:
   person icon · "Name" ......... the name, 17 w800 ink 70%, + pencil 20  → the name dialog ([[game-over-and-retry]]), titled "Your name"
   replay icon · "Replay tutorial" ................ chevron  → Toast "The tutorial plays on your next climb"
   (Part 2: "Restore purchases" joins this well)]
24
[Section label: 13 w900 ink 60%, letter spacing 1.5: "STATS"]
8
[Stats well: a 2-column grid of tiles, 12 gap; each tile is a value (20 w900 ink) over a label (13 w700 ink 60%):
   Runs played · Time played ("2 h 14 min") · Best height · Best zone · Coins earned
 then "Deaths by cause": up to 5 rows (15 w800), the cause's short name on the left, the count on the right, most frequent first]
24
[Footer: 13 ink 50%, centred: "Version 1.0.0 (1)"]
```

**Interactions**
- A toggle saves the moment it changes.
- Turning Sound on plays `ui_tap` as a preview. Turning Haptics on plays one medium haptic.
- Reduce motion applies when this toggle **or** the system setting is on. The toggle shows only the player's own setting.

**States**
- **No runs yet:** the stats tiles show "0" and "—", and the deaths list reads "No falls yet" (15 ink 60%).
- **Long name:** at most 14 characters, so it fits; at large text it ellipsizes in the row.
- **Large text:** the rows grow taller (minimum 56) and the labels wrap to 2 lines; the toggles stay at their size.

**Accessibility**
- Each toggle row is one control: "Sound, on". The Name row reads "Name, Julia, edit". Each stats tile reads "Runs played, 42".

### Changes to existing screens

The pause panel gains the missions well, the toggles and the QUIT confirm. RESUME and QUIT are now the same width.

## Screens

(QA adds the screens as built.)

## How to test

- Sound off: no sound anywhere; haptics off: no vibration; reduce motion: the camera never shakes.
- Coins collected quickly rise in pitch; after a pause they start low again.
- With the iPhone silent switch on, no game sound; music from another app keeps playing.
- Change the name: the on-phone leaderboard shows the new name for past entries.
- Design: RESUME and QUIT are the same width. QUIT asks first, and KEEP CLIMBING comes first.
- Design: the settings sheet closes by dragging, by the scrim and by ✕. Every whole row toggles. At 1.6× text the labels wrap and the toggles keep their size.

---

## Context for agents

- Audio via `flame_audio` (AudioPool for coins and other rapid sounds); preload everything at startup without blocking the first frame.
- Settings live in the progress store (see [[shop]] context), not in separate prefs keys.
- Large system text: the HUD is clamped to 1.3× text scale, menus and panels to 1.6×; nothing overflows.
