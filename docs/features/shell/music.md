---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-19
---

# Music

## Behavior

Original music composed and synthesized by our own code (no licences, no samples): upbeat cartoon funk. One five-note hook (G A C D C in C) ties the menu, the climb and the fanfares together.

**Cues**
- **Menu theme:** F major, 96 BPM, 40 s gapless loop, stereo: whistle lead with the hook, marimba arpeggio, wide pad, soft bass, kick, rim and shaker. Plays on the home screen and every screen over it (city map, shop, trophies, settings, daily reward, weekly).
- **Game-over sting:** 2.5 s, a gentle fall that resolves to a major chord (warm, never a sad trombone). Plays when the game-over panel opens; then the menu theme fades in from its start.
- **Rooftop fanfare:** 3 s plus a short echo (3.4 s), brass-like hook with a snare roll and a cymbal. Plays instead of the `new_best` sound effect when the climber reaches a roof ([[buildings-and-stages]]), and when a Weekly Climb ends higher than the week's best so far: then it plays at once as the climb ends, in place of the game-over sting. The menu theme waits for it to end. With music off or silenced, the `new_best` sound effect plays instead.

**Transitions**
- Menu → climb: the menu theme fades out over 400 ms as CLIMB! is pressed.
- Climb → game over (a fall): the sting plays when the game-over panel opens; the menu theme fades in over 1.5 s as it ends.
- Climb → roof: the fanfare plays on landing; the building-cleared screen and the city map's clear animation follow with no music until the fanfare ends, then the menu theme fades in over 1.5 s.
- Quitting a climb from pause: the menu theme fades in over 600 ms.
- **Pause:** the music bus low-passes from fully open to 700 Hz over 300 ms and drops 6 dB; on GO it opens again over 300 ms. In the menu this does nothing.
- **Second Wind:** the music stays stopped while the Second Wind dialog is open (its tension loop comes with the climb music).
- **Climb music:** none yet; during a climb only the sound effects play.
- **Ducking:** while a reward fanfare-like sound effect plays (`rank_up`, `reward`, `mission`, `trophy`, `new_best`) the music bus dips 4 dB in 30 ms and recovers over 400 ms. Coins never duck it.

**Rules**
- The Music setting ([[settings-and-sound]]) turns all music off and on with a 300 ms fade; Sound effects is separate.
- If another app is already playing audio, our music stays silent; sound effects still play. On iOS (`secondaryAudioShouldBeSilencedHint`) this is asked when the game starts, at every cue change and when it returns to the foreground, so the music starts again when the other audio stops and the game next changes cue or comes back. On Android (`AudioManager.isMusicActive`, which also counts the game's own sound) it is asked only when the game starts, before its sound starts: music silenced at launch stays silent until the next launch.
- Music never plays during a rewarded video or while the app is in the background; it resumes where it was after it (a sting's wait for the menu theme pauses with it).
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

- Patches are named as on the score's patch sheet (`_patchSheet`); parts pick them by name. Some (hats, `LEAD`, `STAB`, `FM_BELL`, `WOOD`, `PULSE_BASS`, `PAD_TREM`, `FM_BELL_BRIGHT`) wait for the run's cues and are listed there so no lint is suppressed.
- The score and patch sheet live in code (`tool/gen_music.dart`) as data: notes as `Note+octave:steps` per bar, drum grids, chord tables, patches as layers with their own envelope. Change the music there and regenerate (`dart run tool/gen_music.dart`, needs `oggenc`/`oggdec` from `brew install vorbis-tools`); never edit the Ogg files by hand. Every bar must add up to 16 steps (the generator stops otherwise). The run stems, Second Wind and rocket arp are the next cues: their patches and the run's chords and lead are already there, so they only need their parts written as data.
- Deterministic: each hit's noise is seeded by cue, part and step (the same in every pass), and oggenc gets a fixed `--serial`. An unchanged score rewrites byte-identical Ogg files; keep it that way.
- Loops render three passes and keep the second; the table checks pass two against pass three ("periodic", must be -120 dB, i.e. identical), the seam jump against the largest step, and that the Ogg decodes to exactly the loop's length. Mono parts are cut by the next pass's first note, so a loop's last bass note wraps like the real thing. Check the printed table after any change; RMS "vs sfx" is against `new_best.wav`, measured as `gen_sfx` measures (shared `tool/audio_dsp.dart`).
- Ogg Vorbis streamed from disk (`LoadMode.disk`) loops sample-exactly in flutter_soloud 4.1.7: libvorbisfile trims to the exact length and SoLoud seeks back inside the same mix block. Checked by mixing the menu theme offline with SoLoud's own sources (null driver) for 85 s: no sample lost or added across both seams. `getPosition` on a looped stream drifts by ~30 ms after a wrap; it is not a gap.
- Each cue peaks at -3 dBFS; the music bus sits at `kMusicLevelDb` (about 6 dB under the reward jingles). The bus level is one product of every reason at once (Music setting, video, other app, pause -6 dB, duck -4 dB) in `FeedbackService._syncMusic`: never set the music bus volume from anywhere else.
- Cue rules live in `FeedbackService`: a loop asked for while a sting plays waits for it; the same loop asked for again carries on (HOME after the game-over sting doesn't restart the theme); every new cue unmuffles; `stopMusic` cancels what was due. The game only says what happens (`playMusic`, `stopMusic`, `muffleMusic`, `fanfare`).
- `fanfare()` plays the rooftop sting only when music can be heard; with Music off or another app playing it falls back to the `new_best` jingle, so a roof is never silent.
- Other apps' audio: iOS asks `secondaryAudioShouldBeSilencedHint` at every cue and on resume. Android's `isMusicActive` counts the game's own engine too (it always runs), so it is asked once, at launch, and the engine waits for that answer (`preload` and the first cue await it): on Android music silenced by another app at launch stays silent until the next launch.
- During a rewarded video or in the background (`GameFeedback.inBackground`, set by the game's lifecycle) the music voice is paused, not just silenced, so it carries on where it was; a sting's "menu after" timer keeps its time left. Back in front, other apps are asked before the music goes on.
- Timers that end something (the duck, a sting's end) are matched by a counter, never by comparing clocks, so a timer that fires early can't leave the music stuck. A loop that failed to start (the engine couldn't) is not "already playing": asking for it again or `wake` tries again.
- Music runs on the music bus of the feedback service ([[settings-and-sound]]); never play music through another path. The pause filter is a biquad low-pass on the music bus, always on, open at 16 kHz (its maximum).
