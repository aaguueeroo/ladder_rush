---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: in-progress
updated: 2026-12-19
---

# Music

## Behavior

Original music composed and synthesized by our own code (no licences, no samples): upbeat cartoon funk. One five-note hook (G A C D C in C) ties the menu, the climb and the fanfares together.

**Cues**
- **Menu theme:** F major, 96 BPM, 40 s gapless loop, stereo: whistle lead with the hook, marimba arpeggio, wide pad, soft bass, kick, rim and shaker. Plays on the home screen and every screen over it (city map, shop, trophies, settings, daily reward, weekly).
- **Game-over sting:** 2.5 s, a gentle fall that resolves to a major chord (warm, never a sad trombone). Plays when the game-over panel opens; then the menu theme fades in from its start.
- **Rooftop fanfare:** 3 s, brass-like hook with a snare roll and a cymbal. Plays instead of the `new_best` sound effect when the climber reaches a roof ([[buildings-and-stages]]) and when a Weekly Climb beats its best height; the menu theme waits for it to end.

**Transitions**
- Menu → climb: the menu theme fades out over 400 ms as CLIMB! is pressed.
- Climb → game over (a fall): the sting plays when the game-over panel opens; the menu theme fades in 1.5 s after it ends.
- Climb → roof: the fanfare plays on landing; the building-cleared screen and the city map's clear animation follow with no music until the fanfare ends, then the menu theme fades in over 1.5 s.
- Quitting a climb from pause: the menu theme fades in over 600 ms.
- **Pause:** the music bus low-passes from fully open to 700 Hz over 300 ms and drops 6 dB; on GO it opens again over 300 ms. In the menu this does nothing.
- **Second Wind:** the music stays stopped while the Second Wind dialog is open (its tension loop comes with the climb music).
- **Climb music:** none yet; during a climb only the sound effects play.
- **Ducking:** while a reward fanfare-like sound effect plays (`rank_up`, `reward`, `mission`, `trophy`, `new_best`) the music bus dips 4 dB in 30 ms and recovers over 400 ms. Coins never duck it.

**Rules**
- The Music setting ([[settings-and-sound]]) turns all music off and on with a 300 ms fade; Sound effects is separate.
- If another app is already playing audio when the game starts or returns to the foreground (iOS `secondaryAudioShouldBeSilencedHint`, Android `AudioManager.isMusicActive`), our music stays silent; sound effects still play. It starts again when the other audio stops and the game next changes cue.
- Music never plays during a rewarded video; it resumes where it was after it.
- Mix: the music sits about 6 dB under the sound effects' moments; nothing clips (master limiter −1 dBFS).

**Files**: `tool/gen_music.dart` synthesizes every cue into `assets/music/` as Ogg Vorbis (oggenc, quality 3; dev machine only) at 44.1 kHz; loops are rendered twice with the second pass kept so tails wrap, and loop exactly. Music streams from disk. Total music budget: about 2 MB.

## How to test

- Home: the menu theme plays and loops without a gap or click (listen across the 40 s seam).
- CLIMB!: the theme fades out. Fall: the sting plays, then the theme fades in. Reach a roof (`--dart-define=BUILDING=0` and START_METERS near the roof): the fanfare plays instead, then the theme. Second Wind: no music while it shows.
- Pause: the music goes muffled and quieter; GO opens it again.
- Music off: no music anywhere, sound effects still play; Sound effects off: music still plays.
- With Spotify playing, the game's music stays silent and Spotify keeps playing; the sound effects still play (unless the silent switch is on).
- A rewarded video: no game music during it; after it the music carries on.
- Total `assets/music/` size under about 2 MB.

---

## Context for agents

- The score and patch sheet live in code (`tool/gen_music.dart`) as data: notes as `Note+octave:steps` per bar, drum grids, chord tables. Change the music there and regenerate; never edit the Ogg files by hand.
- Music runs on the music bus of the feedback service ([[settings-and-sound]]); never play music through another path.
