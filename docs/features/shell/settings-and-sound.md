---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-19
---

# Settings and sound

## Behavior

**Audio engine:** `flutter_soloud` (pinned exact version) mixes everything natively, with an iOS **ambient** audio session set through `audio_session`: the silent switch mutes the game and other apps' music keeps playing. Android: no audio focus, so other apps' music keeps playing too. `flame_audio` is gone. Three buses, each with its own volume: **music**, **sfx** (gameplay) and **ui**, into a master limiter at −1 dBFS. After a rewarded video and on every return to the foreground, the session is set active again and the audio device restarted if it stopped, so sound never goes silent for good.

**Sound effects**, generated in code (no licences): `tool/gen_sfx.dart` synthesizes 16-bit 44.1 kHz mono WAVs into `assets/audio/` (committed). Every play can set its own pitch (playback speed), volume and pan.
- Coin pitch chain: each coin within **0.6 s** of the previous plays one semitone higher, up to +12, then stays there; a gap resets it. One `coin` file, pitched at play time.
- Short, soft, cartoon sounds; nothing louder than the crash. Failure always sounds playful, never like a fail buzzer.
- **Music:** none yet; the music bus and the Music setting exist for [[music]].

Mix rules for every sound effect:
- Authored to peak −3 dBFS, then a per-sound gain relative to the coin (0 dB): movement −6 dB, UI −8 dB, warnings +2 dB, crash +3 dB (still the loudest). Balanced by loudness (RMS over the sound), not by peak.
- High-passed at 180 Hz; anything that needs weight gets harmonics above 300 Hz so a phone speaker plays it. No pure sines for short cues: add a 2nd/3rd harmonic.
- 5 ms attack minimum, release to zero (no clicks).

Variation (sounds heard hundreds of times: leap, grab, jump, duck, climb taps, coin is excluded because of its chain): 3 rendered variants each, never the same variant twice in a row, plus random pitch ±5% and volume ±1.5 dB at play time.

| Sound | What it is |
|---|---|
| `leap` (replaces `swipe`) | band-pass noise whoosh 1.2→2 kHz, 110 ms; varied |
| `grab` (new) | on landing a leap or jump: 20 ms noise LP 3 kHz + a 250/500 Hz thump; varied |
| `climb_tap` (new) | very quiet hand-on-sill pats (−24 dB vs coin), one per hand-over-hand cycle, so speed is heard; varied; off during rocket |
| `jump` | triangle 400→900 Hz "hup", 150 ms, plus a small whoosh, then `grab`; varied |
| `duck` | whoosh 700→350 Hz plus a cloth rustle; nothing below 300 Hz; varied |
| `coin` | G5 then C6 (a fourth, a major third lower than before), sine plus a soft 3rd harmonic instead of the soft square; the chain's top (+12) is C7 |
| `crash` | cartoon bonk: wood-block (inharmonic partials 400/1080 Hz, pitch dropping) + thud at 150/300 Hz + short noise; then `fall_whistle` |
| `fall_whistle` (new) | slide whistle 1200→300 Hz over the slow motion, playful, never a fail buzzer |
| `helmet_break` | plastic crack (noise HP 2 kHz, partials 1 : 2.76 : 5.4) then a rising "saved!" blip |
| `rocket_start`, `rocket_loop` (new), `rocket_end` (new) | loop: noise band 400 Hz–3 kHz with 18 Hz flutter, seamless, pitch following the climb speed; end: a "pfft" |
| `magnet`, `magnet_loop` (new), `magnet_end` (new) | loop: soft tremolo hum with harmonics, seamless |
| `powerup_ending` (new) | 3 rising beeps 1.5 s before any power-up ends (rocket, magnet; helmet has no timer) |
| `countdown`, `go` (new) | 3, 2, 1 on G5 blips (with harmonics); GO on C6 plus a whoosh |
| `ui_press` (replaces `ui_tap`) | on finger down for every ChunkyButton, RoundIconButton, toggle and tappable row: 2 ms click + sine 1.2 kHz→800 Hz with a 2nd harmonic, 35 ms |
| `ui_primary` (new) | the main button of a screen (PLAY, RETRY, RESUME, CLAIM): `ui_press` plus a rising second note |
| `ui_back` (new) | close, back, ✕, scrim tap: the press falling |
| `sheet_open`, `sheet_close` (new) | band-pass whoosh rising / falling, 180 ms: sheets, dialogs, panels sliding in and out |
| `count_tick` (new) | coin count-ups (game over, rewards): at most 30 per second, pitch rising with progress |
| `cha_ching` (new) | end of a count-up |
| `reward` (new) | daily reward claim, rank up, Supporter Pack: noise riser into a sparkle arpeggio of the hook (G A C D C) |
| `trophy` | retuned to a real interval (a perfect fourth above `mission`) |
| `cant_afford` (new) | soft muted "boop-boop", a major 2nd down; never a buzzer |
| `second_wind_tick` (new) | the Second Wind countdown's tick each second (replaces reusing `countdown`) |

**Danger sounds** (every hazard is heard as well as seen, so the ear gets ready before the eye has to). Each one follows the same grammar: a **notice** when it appears, a **warning** that repeats faster as it gets closer, and a **now** when the move must happen. Warnings are panned to the hazard's column (left column −0.6, middle 0, right +0.6; a pigeon or gust from its side), so stereo iPhones and headphones place it; on a mono speaker nothing is lost. Never a harsh alarm: short, cartoon, under the crash.

| Hazard | Notice | Warning (repeats faster as it nears) | Now |
|---|---|---|---|
| Flower pot | `window_creak`: a shutter creaks as the neighbour leans out | `pot_fall`: a falling whistle while the pot drops, its pitch sliding down as impact nears (replaces `pot_warn`) | — |
| Pigeon | `pigeon_warn` (kept) | `wing_flap`: a soft flap every 0.35 s while it hovers, down to every 0.15 s just before it launches | `duck_now` (kept) |
| Bare wall | — | — | `jump_now` (new): a short bright blip rising a fifth as the ↑ jump sign appears on the climber's column, the twin of `duck_now`; none for a long gap too far to jump (grey sign) |
| Window-washer cradle | `cradle_creak`: a rope creak when it scrolls in | a quiet motor hum while it's on screen, panned with its position | — |
| Gust | `gust` (kept): the wind rising over its 0.9 s warning, panned to the side it blows from | — | `gust_push`: a whoosh panned toward where it pushes, as it pushes (or a soft "hold" thud when the climber leans into it) |
| Neon sign | — | `neon_hum`: a quiet hum while it's on screen, louder while lit | `buzz` (kept, danger priority) when it lights |
| Power line | `crackle` (kept) | sparks crackling faster as it nears: every 0.4 s, down to every 0.12 s in the last 0.5 s | — |
| Space junk (Weekly Climb) | — | `junk_whistle`: a lower falling whistle over its 1.0 s ring | `junk_land`: a hollow clank where it lands |
| Grip low ([[building-skills]]) | `tired` (kept) | — | — |

- At most 2 warning voices at once (the closest hazards win); a hazard's notice and now always play. Repeats stop the moment the hazard is passed, dodged or the climb stops (pause, fall, Second Wind, rocket).
- During the rocket boost, hazards are smashed, so no danger sound plays at all: no notice, warning or now (a "jump now" while invulnerable would mislead).
- Danger sounds dip the music a little ([[music]]).

Voice priority: danger, reward, movement, ambience; when too many voices play, movement sounds are dropped first.

Unchanged: `close_call`, `pigeon_warn`, `duck_now`, `gust`, `buzz`, `crackle`, `zone`, `milestone`, `mission`, `rank_up`, `buy`, `new_best`, `helmet_get` get only the mix rules (loudness, high-pass, harmonics).

**Feedback service** (`lib/services/feedback.dart`): every sound and haptic in the game goes through it and obeys the settings. Haptic levels: light (coin, at most one per 80 ms; swipe; milestone), medium (power-up, zone, mission), heavy (crash, shield break). A swipe against the building edge gives a tiny shake, no haptic.

**Pause screen:** RESUME and QUIT the same width, Music, Sound effects and Haptics toggles under them, and QUIT asks "Leave this climb?" (KEEP CLIMBING first, LEAVE second); leaving banks the run's coins but doesn't count as a finished run.

**Settings sheet** (gear button on the menu):
- Music on/off
- Sound effects on/off
- Haptics on/off
- Reduce motion: no screen shake, no slow-motion pulse animations, simpler banner animations
- Name (the leaderboard name)
- Replay tutorial
- Stats: runs played, time played, best height, Weekly best zone, total coins earned, deaths by cause
All settings are saved immediately.

## Design

- **Achievements** ([[achievements]]): a trophies row at the end of STATS, after HOW YOU FELL.
- **Zone hazards** ([[zone-hazards]]): HOW YOU FELL has five more rows.
- **Building skills** ([[building-skills]]): HOW YOU FELL has two more rows, Out of grip and Too far to jump. Sounds: `tired` (new, warning group, danger priority) when the grip drops below 20%; DODGE! plays `leap` at half volume; a skill tile that can be bought plays `ui_press` on finger down and `buy` when bought; one that can't be afforded is silent on finger down and plays `cant_afford` on the tap, as the shop's buttons; the levels' roll-down after a clear plays `leap` once.

- **Buildings and stages** ([[buildings-and-stages]], [[shop]]): no new files; the stage's moments use the sounds above.
  - Stage cleared: the title plays `new_best` (heavy haptic); the reward card's burst plays `reward` (medium haptic); a tap on the scene before the card plays `ui_press`, COLLECT plays `ui_primary` on finger down, then the coins fly with their own sounds.
  - City map welcome: the ribbon `zone`, the Corner House opening `buy`, the marker landing `grab`.
  - GLIDE!: `glide`, the `leap` files at danger priority so it is never dropped, with a medium haptic.
  - A locked gear card's tap: `cant_afford` with the padlock's shake (as a locked building on the map).
  - The Spare helmet going on at the climb's start: `helmet_get` with a light haptic (its first-time toast is silent).

> Part 2 changes the settings sheet: the Supporter Pack and Restore purchases rows are designed in [[supporter-pack]], Privacy choices and Privacy policy in [[rewarded-ads]].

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
[Row 48: music note icon 22 · "Music" 17 w800 · spacer · ChunkyToggle]
[Row 48: speaker icon 22 · "Sound effects" 17 w800 · spacer · ChunkyToggle]
[Row 48: vibration icon 22 · "Vibration" 17 w800 · spacer · ChunkyToggle]
```

- **RESUME:** the panel fades out (150 ms), then the `CountdownOverlay` plays ([[climbing-run]]).
- **QUIT** opens a confirm dialog over the pause panel:

```
AppDialog
[Title, ink w900 26: "Leave this climb?"]
8
[15 w800 ink 70%: "You keep the 34 coins from this climb."]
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
   music note icon 24 · "Music" 17 w800 ......... ChunkyToggle
   speaker icon 24 · "Sound effects" ............ ChunkyToggle
   vibration icon 24 · "Vibration" .............. ChunkyToggle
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
   Climbs · Time played ("2 h 14 min") · Best height · Weekly best zone · Coins earned
 then the section label "HOW YOU FELL": up to 5 rows (15 w800), the cause's short name on the left, the count on the right, most frequent first]
24
[Footer: 13 ink 50%, centred: "Version 1.0.0 (1)"]
```

**Interactions**
- A toggle saves the moment it changes.
- Turning Sound effects on plays `ui_press` as a preview; turning Music off fades the music out over 300 ms, on fades it in. Turning Haptics on plays one medium haptic.
- Reduce motion applies when this toggle **or** the system setting is on. The toggle shows only the player's own setting.

**States**
- **No runs yet:** the stats tiles show "0" and "—", and the deaths list reads "No falls yet" (15 ink 60%).
- **Long name:** at most 14 characters, so it fits; at large text it ellipsizes in the row.
- **Large text:** the rows grow taller (minimum 56) and the labels wrap to 2 lines; the toggles stay at their size.

**Accessibility**
- Each toggle row is one control: "Sound effects, on". The Name row reads "Name, Julia, edit". Each stats tile reads "Climbs, 42".

### Changes to existing screens

The pause panel gains the missions well, the toggles and the QUIT confirm. RESUME and QUIT are now the same width.

## Copy

English only. Heights: "612m". Numbers over 999 take a comma. `{n}` marks a number. **Vibration** replaces "Haptics" on screen: it's the plainer word for casual players, and Android calls it that too.

### Pause screen

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | PAUSED | 12 |
| Main button | always | RESUME | 12 |
| Second button | always | QUIT | 12 |
| Toggle row | always | Music | 18 |
| Toggle row | always | Sound effects | 18 |
| Toggle row | always | Vibration | 18 |
| Screen reader: toggle rows | | Music, on / Music, off; Sound effects, on / Sound effects, off; Vibration, on / Vibration, off | |

### QUIT confirm

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | Leave this climb? | 22 |
| Body | many / 1 / 0 coins this climb | You keep the {n} coins from this climb. / You keep the 1 coin from this climb. / You can start a new climb anytime. | 2 lines |
| Main button | always | KEEP CLIMBING | 16 |
| Second button | always | LEAVE | 12 |

### Settings sheet

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | SETTINGS | 14 |
| Screen reader: ✕ | | Close | |
| Toggle row | always | Music | 18 |
| Toggle row | always | Sound effects | 18 |
| Toggle row | always | Vibration | 18 |
| Toggle row | always | Reduce motion | 18 |
| Caption under Reduce motion | always | Less shaking and flashing | 30 |
| Row | always | Name | 14 |
| Row value | always | {name} | 14 |
| Row | always | Replay tutorial | 20 |
| Toast | Replay tutorial tapped | The tutorial plays on your next climb | 40 |
| Footer | always | Version {version} ({build}) | |
| Screen reader: toggle rows | | Music, on / off; Sound effects, on / off; Vibration, on / off; Reduce motion, less shaking and flashing, on / off | |
| Screen reader: Name row | | Name, {name}, edit | |
| Screen reader: Replay tutorial | | Replay tutorial | |

### Stats

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Section label | always | STATS | 12 |
| Tile label | always | Climbs | 14 |
| Tile label | always | Time played | 14 |
| Tile label | always | Best height | 14 |
| Tile label | always | Weekly best zone | 16 |
| Tile label | always | Coins earned | 14 |
| Tile value: Climbs | | {n} (0 when none) | 8 |
| Tile value: Time played | none / under a minute / under an hour / more | — / Under 1 min / {m} min / {h} h {m} min | 12 |
| Tile value: Best height | none / some | — / {n}m | 8 |
| Tile value: Weekly best zone | none / some | — / {ZONE} (e.g. SKYLINE) | 14 |
| Tile value: Coins earned | | {n} (0 when none) | 8 |
| Section label | always | HOW YOU FELL | 16 |
| Fall row: shutters | | Shutters | 18 |
| Fall row: AC unit | | Air conditioners | 18 |
| Fall row: balcony | | Balconies | 18 |
| Fall row: bare wall (gap) | | Gaps | 18 |
| Fall row: flower pot | | Flower pots | 18 |
| Fall row: pigeon | | Pigeons | 18 |
| Fall row count | | {n} | 6 |
| Empty | no falls yet | No falls yet | 24 |
| Screen reader: stats tile | | {label}, {value} (e.g. Climbs, 42; Time played, 2 hours 14 minutes; Weekly best zone, Skyline) | |
| Screen reader: fall row | 1 / many | {cause}, 1 fall / {cause}, {n} falls | |

"Climbs" replaces "Runs played": the player-facing word is climb. "HOW YOU FELL" replaces "Deaths by cause": the game is a cartoon fall, never a death, and it matches "No falls yet". Screen readers get "hours" and "minutes" in full, not "h" and "min".

## Screens

![Settings sheet](screens/settings-and-sound-settings.png)

Settings sheet. iPhone 17 Pro Max, iOS simulator.

![Pause screen](screens/settings-and-sound-pause.png)

Pause screen. iPhone 17 Pro Max, iOS simulator.


## How to test

- Sound effects off: no sound effect anywhere; Music off: no music; an old save with Sound off starts with both off; haptics off: no vibration; reduce motion: the camera never shakes.
- Coins collected quickly rise in pitch; after a pause they start low again.
- With the iPhone silent switch on, no game sound; music from another app keeps playing.
- After a rewarded video (`--dart-define=ADS=true`), after backgrounding and returning, and after a phone call or Siri, sounds still play.
- Quick coin chains rise smoothly and none is dropped.
- Every button, round icon button, toggle and tappable row clicks on finger down; the main button of a screen has the two-note click; ✕, back and scrim taps fall; sheets and dialogs whoosh in and out.
- Leaps, jumps and ducks never sound the same twice in a row; a landing grabs; at top speed the climbing pats are heard faster, quietly.
- Rocket and magnet hum while active, beep three times 1.5 s before they end, and end with a "pfft".
- 3, 2, 1 then GO; Second Wind ticks once a second; game-over coins tick up and end in a cha-ching; a too-expensive shop item boops softly.
- Danger: each hazard of the table above plays its notice, warning and now; warnings speed up as it nears and stop as soon as it's passed; at a debug start in each zone ([[zone-hazards]]) and on each building, every hazard is heard before it must be dodged; with headphones, a hazard on the left column is heard on the left.
- A crash is a cartoon bonk and a slide whistle, still the loudest sound; on a phone speaker nothing important is only bass.
- Change the name: the on-phone leaderboard shows the new name for past entries.
- Design: RESUME and QUIT are the same width. QUIT asks first, and KEEP CLIMBING comes first.
- Design: the settings sheet closes by dragging, by the scrim and by ✕. Every whole row toggles. At 1.6× text the labels wrap and the toggles keep their size.

---

## Context for agents

- Audio via `flutter_soloud`: sounds load once at startup without blocking the first frame; music streams from disk (`LoadMode.disk`) so decoded stems don't fill memory. Never bring back `flame_audio`/`audioplayers`: two engines fight over the iOS session.
- `flutter_soloud` is pinned at 4.1.7: 5.x needs a newer Flutter than 3.44 (Dart 3.13 for `web` 1.1.2, `meta` 1.19 for its build hooks). Its iOS build compiles C++ with CMake (`brew install cmake`). SoLoud leaves the iOS session alone (miniaudio's session category is "none"), so `audio_session` alone sets it; on Android the session is never set active, because that would request audio focus and pause other apps' music. SoLoud can only tag its Android stream as media, not game.
- Pitched sounds start paused and are unpaused after their speed is set, so no sample plays at the wrong pitch. The three bus voices are protected and keep ticking while silent: a bus that stops kills everything routed through it.
- Known engine pitfalls: no sound after an AdMob video on iOS (reactivate the session and restart the device), lasting ducking if the session has duck options (it has none), an interruption that never ends on iOS 27 (restart the device on resume).
- Old saves have one `sound` key: it seeds both `music` and `sfx`.
- **Loudness** is set by `tool/gen_sfx.dart`, not at play time: RMS is measured over 10 ms blocks within 30 dB of the loudest (so gaps and quiet tails don't count), one-shots are limited to at most 12 dB of crest (peak over RMS), then the whole set moves down together until the loudest peak is at −1 dBFS (today the crash sets it). Its table (peak, RMS, dB vs coin, DC, first/last sample, loop seam) prints on every run: check it after changing a sound. A new sound gets a mix group there, never a hand-tuned gain. Change the generator only in ways that keep it deterministic (each sound seeds its own noise from its name).
- **Loops** (`rocket_loop`, `magnet_loop`, 1 s) are seamless because every rate in them is a whole number of cycles per second, their noise is one repeated table, and the filters run two periods with the second kept. Don't fade or trim them like one-shots.
- **Variants and voices:** a `varied` `Sfx` has `kSfxVariants` files `name_0`…; `VariantPicker` never repeats the last one, and each play gets ±5% pitch and ±1.5 dB. `VoiceBudget` (fixed array, no allocation) drops ambience past 4 playing sounds and movement past 6; danger and rewards always play. The engine mixes up to 24 voices.
- **Sounds that arrive together:** one file never starts twice within `kSameSoundGap` (80 ms; a `Sfx`'s `gap`, 0.5 s for `powerUpEnding` so a rocket and a magnet ending together warn once, 0 for `countTick`, which has its own throttle). A `Sfx` with a `jingle` rank (new best, rank up, reward, zone, trophy, mission, milestone) is queued and played `kJingleGap` (150 ms) apart, lowest rank first; even a lone jingle waits for the end of the frame. Coins, cha-ching, close calls, pickups and UI sounds are never queued. The coin bypasses the gap: its chain changes pitch every coin.
- **Loops in the game:** `_syncLoops` tells `GameFeedback.loop` every frame whether the rocket and magnet hum (only while playing) and the rocket's pitch (`rocketLoopPitch(speed)`); the service only acts on a change. `pauseRun` calls it too, because a paused engine runs no frames. The power-up warning, `rocket_end` and `magnet_end` come from what the timers held before and after `player.tick`.
- **Climb taps** follow the climber's animation phase (one per hand-over-hand cycle, `Player.update`), not a timer, so they speed up with the climb and stop in the air.
- **Every tap target is a `Pressable`** (`lib/ui/widgets.dart`): it plays its `PressSound` on finger down; its `builder` draws it pressed while a finger is on it (`_Chunky`, the menu's building pill). Inside a scroll view Flutter delays the tap down until the finger lifts or 100 ms pass, so scrolling never clicks. A disabled `ChunkyButton` is silent; `onDisabledTap` lets it say why (the shop's `cant_afford`). Sound effects turned on plays `ui_press` from the feedback service (the toggle's own tap down was silent).
- **Sheet sounds** live in the `SheetSounds` route mixin: every `showAppDialog`, every `FullScreenRoute` (the shop, trophies, the city map) and the settings sheet (which pushes its own `ModalBottomSheetRoute` subclass to get it). A new full-screen panel or sheet uses the mixin. A close whoosh waits for the end of the turn: a route pushed in the same turn (settings swapped for trophies) cancels it, so only the open plays.
- **Buildings:** landing on a roof plays the rooftop fanfare (`GameFeedback.fanfare`: music, or `new_best` where music can't be heard; [[music]]); a building milestone plays `zone`. On the city map the flag plants with `mission`, the next building unlocks with `buy` (a stage with `new_best`) and the marker hops over with `leap`; a building tap plays `ui_primary` when it climbs, `ui_press` when it selects or skips, `cant_afford` when locked.
- **Danger sounds** (`lib/game/danger_sounds.dart`): a notice or a now is `game.danger.say(this, …)` from the hazard, panned with `dangerPan(x0)`. A warning is offered by the hazard every frame it warns (`game.danger.offer`, with the seconds until it reaches the climber); the game ends the frame after the world's update (`_syncDanger`, and once more in `pauseRun`, since a paused engine runs no frames), so a warning is heard the frame it starts and never later than what is seen. Only the 2 smallest times are heard, counted in voices: hazards sharing a loop are one voice. Notices and nows go through `game.danger.say` too: never in the rocket (`DangerSounds` is the one place that knows it; `say` returns false and the hazard says it again the next frame while it still applies, so a jump sign or a coo silenced in the rocket's last frames is heard the frame it ends), and the 80 ms same-sound gap holds back only the same hazard's sound, never another's (two power lines both crackle). A hazard that stops offering stops at once: that is the whole of "passed or dodged", so a new hazard only has to stop offering when it is past. While the climb isn't `playing`, or in the rocket, nothing is offered and every danger loop stops; Sound effects off stops them in the feedback service, as any loop.
- **Repeats** speed up the moment the hazard gets closer: a repeat plays once the time since the last one reaches the interval for where it is now (not one fixed when it last played, which would skip the fast end). The first repeat comes one interval after the notice, and on a hazard's first offer never before its notice has ended (`lengthOf`), so the flaps don't play over the coo; after a pause they don't wait again. Slots are fixed (8 offers a frame, the farthest dropped) and hold the hazards themselves, compared by identity: no allocation per frame.
- **Loops** (`pot_fall`, `junk_whistle`, `cradle_hum`, `neon_hum`) are one voice each: with two pots falling, the closer one holds the whistle; when another hazard takes a loop over, it starts again with its fade instead of jumping in pitch and pan. `loop()` takes volume and pan too (volume eased over 60 ms, so the neon's lit/dark change never clicks). A loop with a `dip` (the two whistles) holds the music's danger dip while it plays.
- **Whistles slide by play speed:** `pot_fall` and `junk_whistle` are steady tones; `fallingWhistlePitch` takes them from 1 down to `kWhistleLowPitch` at impact. The pot's time to impact comes from `potTimeToImpact` with its current fall speed, the junk's from its ring (always `kJunkWarnTime`).
- **What each hazard says when:** the pot's creak is its windup (the target column), the cradle's creak and the power line's first crackle their telegraph, the pigeon's coo its arrival; the pigeon flaps only while hovering and until its duck sign shows (time to its launch drives the repeats); `jump_now` plays once per bare wall, the first frame its ↑ sign is on screen with the climber on its column, so a long gap the climber isn't on stays silent, and so does one too far to jump (its grey sign); the gust's push or hold comes with the push in `gustBlows` (a lean at the edge or by itself is a hold too). The power line's sparks no longer follow its drawn bursts, so they play with Reduce motion too.
- The new sounds keep every older WAV byte-identical: the crash still sets the ceiling. A warning one-shot can't be louder than 12 dB crest over the warning group's RMS, which stays under the crash's peak; a new group that peaks higher would move every file.
- Count-ups tick only on `CoinChip.plain(countSound: true)` (the game-over coins and their ×2); coins flying into a balance already play the coin chain. `reward` plays as the coins are claimed (daily reward, rank-up's NICE!, the Supporter Pack's thank-you); `rank_up` still plays as its popup opens.
- Settings live in the progress store (see [[shop]] context), not in separate prefs keys. The sheet and pause call `ProgressStore.updateSettings`, which changes the settings as they are at that moment (two quick toggles both stick); the feedback service reads the settings on every call, so a toggle applies at once.
- Every sound and haptic goes through `GameFeedback` (`lib/services/feedback.dart`): never call `HapticFeedback` or an audio player directly. The WAVs are generated by `dart run tool/gen_sfx.dart`; the coin pitch chain changes the playback speed of one file (in SoLoud that changes the pitch).
- `game.reduceMotion` is the player's setting or the system's; shakes, the death flash and slow motion check it.
- Large system text: the HUD is clamped to 1.3× text scale, menus and panels to 1.6×; nothing overflows.
