---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-20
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
- **Pause:** the music bus low-passes from fully open to 700 Hz over 300 ms and drops 6 dB; it stays muffled through the 3-2-1 and opens again over 300 ms on GO. In the menu this does nothing.
- **Climb music** (an adaptive loop): C major, 120 BPM, 32 s, five stems that always play in sync: DRUMS, BASS, HARMONY, LEAD and ARP, plus a ROCKET arp layer and a RISER (a bar of wind, one stem per beat it starts on). Which stems are heard, and how fast the loop plays, follow the climb:

  | On a building ([[buildings-and-stages]]) | Heard |
  |---|---|
  | start | drums (muffled to 2 kHz) and bass |
  | 25% milestone | drums open (to 8 kHz), + harmony |
  | 50% milestone | + lead |
  | 75% milestone | + arp (everything) |
  | last 10% before the roof | everything, the drums fully open (the hats brighter), and the riser: from the next beat, one bar of wind sweeping up with the rocket's bells (on the bar's chord) swelling in, under the lead; the roof's fanfare may cut it |

  | Building | Speed (tempo, key) |
  |---|---|
  | Corner House | 1.000 (120 BPM, C) |
  | Apartment Block | 1.0595 (127, C#) |
  | Office Tower | 1.1225 (135, D) |
  | Grand Hotel | 1.1892 (143, D#) |
  | Sky Palace | 1.2599 (151, E) |

  The **Weekly Climb** (endless, with altitude zones) follows the zones instead: STREET drums (muffled) + bass at 1.000; DOWNTOWN drums open (8 kHz) + harmony at 1.0595; SKYLINE + lead at 1.1225; SUNSET HEIGHTS everything at 1.1892; NIGHT TOWER everything at 1.2599; STRATOSPHERE everything at 1.2599. A stem joins on the next bar line with a 1-bar fade; a speed change glides over 1 bar from the next bar line, under the milestone or zone banner's sound.
- **Climb start:** the climb music starts as the climb does, once the menu theme has faded out (400 ms); on a resumed climb (pause, then 3-2-1) it carries on where it was.
- **Rocket:** while the rocket boost runs, the ROCKET arp layer joins (fades in 1 beat, out over 1 bar after).
- **Fall:** the hit's slow motion is a tape stop: the climb music slows from its speed to 40% and closes to 700 Hz over 400 ms, then stops.
- **Second Wind:** a 4 s tension loop (A minor, a heartbeat bass, a ticking woodblock on each second) plays at the climb's speed while the dialog is open; CONTINUE resumes the climb music where it stopped, at its speed, its filter opening over 300 ms; giving up goes to the game-over sting.
- **Danger and the climb music:** while a danger sound plays (every notice, warning and now of [[settings-and-sound]]'s Danger sounds but the cradle's and the neon sign's hums, and `tired`) the music bus dips 3 dB in 30 ms and recovers over 400 ms.
- **Ducking:** while a reward fanfare-like sound effect plays (`rank_up`, `reward`, `mission`, `trophy`, `new_best`) the music bus dips 4 dB in 30 ms and recovers over 400 ms. Coins never duck it.

**Rules**
- The Music setting ([[settings-and-sound]]) turns all music off and on with a 300 ms fade; Sound effects is separate.
- If another app is already playing audio, our music stays silent; sound effects still play. On iOS (`secondaryAudioShouldBeSilencedHint`) this is asked when the game starts, at every cue change and when it returns to the foreground, so the music starts again when the other audio stops and the game next changes cue or comes back. On Android (`AudioManager.isMusicActive`, which also counts the game's own sound) it is asked only when the game starts, before its sound starts: music silenced at launch stays silent until the next launch.
- Music never plays during a rewarded video or while the app is in the background; it resumes where it was after it (a sting's wait for the menu theme pauses with it).
- Mix: the music sits about 6 dB under the sound effects' moments; nothing clips (master limiter −1 dBFS).

**Files**: `tool/gen_music.dart` synthesizes every cue into `assets/music/` as Ogg Vorbis (oggenc; dev machine only) at 44.1 kHz: the menu and stings at quality 3, the climb's stems mono at quality 2 (the quiet arp, rocket and risers at 1); loops are rendered with their tails wrapped, and loop exactly. Music streams from disk. Total music budget: about 2 MB (now 1.95 MB).

## How to test

- Home: the menu theme plays and loops without a gap or click (listen across the 40 s seam).
- CLIMB!: the theme fades out. Fall: the sting plays, then the theme fades in. Reach a roof (`--dart-define=BUILDING=0` and START_METERS near the roof): the fanfare plays instead, then the theme.
- Pause: the music goes muffled and quieter, stays so through 3-2-1; GO opens it again.
- A building climb (`--dart-define=BUILDING=n`): drums and bass at the start; harmony at 25%, lead at 50%, everything at 75%, the lift in the last 10%; each building a little faster and higher than the one before. No gap, no restart, no click when a stem joins.
- Weekly Climb with START_METERS at each zone's start: the stems and speed of the zone table.
- Rocket: the arp layer joins and leaves. Fall: the tape stop. Second Wind: the tension loop; CONTINUE carries the climb music on; no thanks → the sting.
- A hazard warning dips the music a little.
- Music off: no music anywhere, sound effects still play; Sound effects off: music still plays.
- With Spotify playing, the game's music stays silent and Spotify keeps playing; the sound effects still play (unless the silent switch is on).
- A rewarded video: no game music during it; after it the music fades back (200 ms) and carries on.
- Total `assets/music/` size under about 2 MB.

---

## Context for agents

- Patches are named as on the score's patch sheet (`_patchSheet`); parts pick them by name. `NOISE_SWEEP` (the riser's wind) isn't on the score: it is ours.
- The score and patch sheet live in code (`tool/gen_music.dart`) as data: notes as `Note+octave:steps` per bar, drum grids, chord tables, patches as layers with their own envelope. Change the music there and regenerate (`dart run tool/gen_music.dart`, needs `oggenc`/`oggdec` from `brew install vorbis-tools`); never edit the Ogg files by hand. Every bar must add up to 16 steps (the generator stops otherwise).
- Deterministic: each hit's noise is seeded by cue, part and step (the same in every pass), and oggenc gets a fixed `--serial`. An unchanged score rewrites byte-identical Ogg files; keep it that way.
- Loops render three passes and keep the second; the table checks pass two against pass three ("periodic", must be -120 dB, i.e. identical), the seam jump against the largest step, and that the Ogg decodes to exactly the loop's length. Mono parts are cut by the next pass's first note, so a loop's last bass note wraps like the real thing. Check the printed table after any change; RMS "vs sfx" is against `new_best.wav`, measured as `gen_sfx` measures (shared `tool/audio_dsp.dart`).
- The run's stems share one gain (group `run`): drums, bass, harmony, lead and arp summed peak at -3 dBFS (the `run (mix)` row); the rocket and riser layers get the same gain but aren't counted. Each stem is a whole 32 s loop, so any set of them plays alone. The riser is four 1-bar stems (`run_riser_1` to `_4`), the same sweep starting on beat 1, 2, 3 or 4 of every bar, all playing silent with the others; the game fades in the one that starts on the next beat, so it lands on the beat at any moment. Its wind is dry: a 2 s loop is too short for the reverb's tail to settle (it wouldn't loop exactly). Its bells are the rocket stem's, already on every bar's chord.
- The budget is nearly used (1.95 of 2 MB, the generator fails past 2 MB): a new stem or cue needs room made (lower quality for quiet layers first).
- Ogg Vorbis streamed from disk (`LoadMode.disk`) loops sample-exactly in flutter_soloud 4.1.7: libvorbisfile trims to the exact length and SoLoud seeks back inside the same mix block. Checked by mixing the menu theme offline with SoLoud's own sources (null driver) for 85 s: no sample lost or added across both seams. `getPosition` on a looped stream drifts by ~30 ms after a wrap; it is not a gap.
- **The speed is each music voice's own**, never the bus's: a bus's play speed resamples its voices back to their own rate, so the music bus at 1.26 still plays at 120 BPM in C (checked offline: a 1 kHz tone stays at 1001 Hz). The stems' speed is set on their voice group, so every stem changes in the same mix step. SoLoud can't glide a group (`fadeRelativePlaySpeed` reads a group's "from" speed as 1, a jump), and gliding each voice on its own lands them in different mix blocks, so `setMusicSpeed` glides in 16 ms steps of `setRelativePlaySpeed(group)`. The Second Wind loop is played at the music's speed too; the menu and stings come after the climb, at 1.
- **Stems stay on one sample:** they start paused, in one voice group, and `setPause(group, false)` starts them in one mix step; the group also holds them (the fall, a video). Every stem is protected and ticks while silent (`setInaudibleBehavior(true, false)`), or a stem at volume 0 would stop and fall out of step. Checked offline (null driver, the real Ogg stems, a reference voice in the group playing minus their sum): through stepped glides, a tape stop, holds and loop wraps the residual stayed at -144 dBFS peak against the stems' -28 dBFS RMS, while a reference one sample late leaves -23 dBFS.
- **Filters and speed:** a voice's own filter runs at its source's rate times its speed, so the drums' low-pass is heard where it is set at any speed; slowed down, a cutoff near the top would pass that rate's Nyquist and turn the filter to NaN (silence for good), so the drums open to 16 kHz times the speed at most. The bus's low-pass (pause, tape stop) runs at speed 1.
- The stems' place in their loop is the drums voice's own `getPosition`. SoLoud resets it when the loop's reader wraps, a mix block ahead of what is heard, and a resampled voice plays slightly faster than its place says: it reads up to about 90 ms behind what is heard (checked offline over 300 s at every speed), never more. So bar-line moves and the riser land up to that late: the riser's wind starts near silent and fades in over an eighth of a beat to hide it.
- Climb rules: `ClimbMix` (`lib/services/climb_music.dart`, plain Dart) says what plays at a moment of a climb; tuning in `config.dart` (music section). The game asks for the mix only on events (start, milestone, zone, the last stretch, rocket on/off, fall, Second Wind, CONTINUE), never per frame. The service moves to whatever mix is current when a bar line comes, so asks inside one bar make one move. Stems only join during a climb; a new climb starts fresh. Bar-line timers and the tape stop's end carry the cue: any other cue (menu, sting, stop) drops them and ends the climb's music (stems stop, speed back to 1, filter open).
- A fall before the stems started (inside the menu's 400 ms fade) cancels their start; CONTINUE starts them.
- No mix move during a fall: one due at the bar line is dropped and CONTINUE makes it from the next bar line. Timers count wall time, so a fall, a video or the background drops a riser that is due or playing (it comes on the next beat after them). While the riser plays, the rocket stem is its bells: the rocket ending then doesn't fade it. The climb ends whenever the roof is reached, heard or not (`fanfare()`), and ending it always sends speed 1 (a tape stop leaves the music slower than the climb's speed).
- Cue rules live in `FeedbackService`: a loop asked for while a sting plays waits for it; the same loop asked for again carries on (HOME after the game-over sting doesn't restart the theme); every new cue unmuffles; `stopMusic` cancels what was due. The game only says what happens (`playMusic`, `stopMusic`, `muffleMusic`, `fanfare`, `climbMusic`, `rocketMusic`, `fallMusic`, `secondWindMusic`, `continueMusic`).
- Each cue peaks at -3 dBFS; the music bus sits at `kMusicLevelDb` (about 6 dB under the reward jingles). The bus level is one product of every reason at once (Music setting, video, other app, pause -6 dB, each `MusicDip`: reward -4 dB, danger -3 dB) in `FeedbackService._syncMusic`: never set the music bus volume from anywhere else. Its low-pass likewise is one rule, `_syncCutoff` (pause, tape stop until the Second Wind loop plays); CONTINUE alone sets it closed first, to open from there.
- The pause muffle stays on through the 3-2-1: the game opens it on GO, not on RESUME.
- `fanfare()` plays the rooftop sting only when music can be heard; with Music off or another app playing it falls back to the `new_best` jingle, so a roof is never silent.
- Other apps' audio: iOS asks `secondaryAudioShouldBeSilencedHint` at every cue and on resume. Android's `isMusicActive` counts the game's own engine too (it always runs), so it is asked once, at launch, and the engine waits for that answer (`preload` and the first cue await it): on Android music silenced by another app at launch stays silent until the next launch.
- During a rewarded video or in the background (`GameFeedback.inBackground`, set by the game's lifecycle) the music voice and the stems are paused, not just silenced, so they carry on where they were; a sting's "menu after" timer keeps its time left. Back in front, other apps are asked before the music goes on. After a video the bus fades back over 200 ms.
- Timers that end something (the dips, a sting's end) are matched by a counter, never by comparing clocks, so a timer that fires early can't leave the music stuck. A loop or stems that failed to start (the engine couldn't) are not "already playing": asking again or `wake` tries again.
- Music runs on the music bus of the feedback service ([[settings-and-sound]]); never play music through another path. The bus low-pass is a biquad, always on, open at 16 kHz (its maximum).
- With Music off the stems still play, silent (like the menu theme), so turning it on mid-climb carries on in place.
