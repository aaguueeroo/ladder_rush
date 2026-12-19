# Parkour Rush: art asset spec

Everything in the game is currently drawn in code, so it runs without image
files. This file lists every image that can replace that code art, with a
prompt to paste into an image generator. Drop finished files into
`assets/images/` with the exact file names below, and they get wired in.

---

## 1. Rules for every image

- **Format:** PNG with a **transparent background** (except the tiles in
  section 3, which are opaque). Most generators return a white or coloured
  background: remove it afterwards (remove.bg, Photoshop, Figma) and check
  that no halo is left around the edges.
- **Size:** export at the **exact pixel size** listed. The sizes are 3× the
  in-game size, so the art stays sharp on modern phones. If the generator
  only does square images, generate square and crop or pad it to size.
- **Framing:** the object fills the canvas with **4–6 px of empty padding**
  on each side. Nothing gets cut off at the edges.
- **Facing:** the camera looks straight at the building wall (flat front
  view, no perspective). The climber is **seen from behind**, climbing the
  wall itself, hand over hand up its windows. There are **no ladders**
  anywhere in the game.
- **Light:** soft light from the **top left**, with one shadow direction for
  everything (shadow falls to the bottom right).
- **Consistency:** make every asset in the same session or with the same
  style reference image, so line weight and shading match. Generate the
  player first and use it as the reference for the rest.

### Master style (put this at the start of every prompt)

```
Flat 2D mobile game art in a bright, friendly cartoon style like modern
casual mobile games. Clean vector shapes, a bold dark navy outline
(#1E2140) of even thickness around every shape, simple cel shading with one
flat shadow tone and one small highlight, no gradients, no textures, no
noise, no text, no watermark. Straight-on front orthographic view, no
perspective. Lit from the top left. Isolated on a plain transparent
background.
```

### Palette (use only these colours)

| Use | Hex |
|---|---|
| Outline / ink | `#1E2140` |
| Brick wall | `#C9694C`, shade `#B25B41` |
| Ledges, lintels and sills (climbing holds) | `#EAD9BF` |
| Window frames (climbing holds) | `#F3E9D7` |
| Dark glass | `#2F4858`, reflection `#89C2E0` |
| Lit window | `#FFD86B` |
| Climber | shirt `#FF5A36`, overalls `#2E6FD8` / `#2257AE`, skin `#F5C29A`, hair and boots `#3B2A20` |
| Helmet, warnings, bare-wall tape | `#FFD23F` |
| Green (shutters, plants) | `#3E8E6E`, `#4CAF50`, `#2E7D32` |
| Terracotta pot | `#D9734E`, rim `#B85A3A` |
| Coin | `#FFC83D`, edge `#E09B12`, shine `#FFF1B8` |
| Cream (UI) | `#FFF4E0` |
| Danger red | `#E53935` |

---

## 2. The climber

Anchor for every player frame: **centre of the image = centre of the
body**. Hands at the top edge, boots at the bottom edge. All frames share
the same canvas size and the body stays in the same place, so the
animation does not jitter.

| File | Size (px) | What |
|---|---|---|
| `player_climb_1.png` … `player_climb_4.png` | 144 × 216 | 4-frame climbing loop |
| `player_leap.png` | 144 × 216 | leaping sideways to the next column of windows (drawn leaping right; the game mirrors it for left) |
| `player_jump.png` | 144 × 216 | leaping up the wall |
| `player_duck.png` | 144 × 140 | pressed flat against the wall |
| `player_fall.png` | 180 × 180 | knocked off, falling |
| `player_helmet.png` | 72 × 48 | helmet only, laid over the head when shielded |
| `jetpack.png` | 108 × 96 | jetpack only, laid on the back during the boost |

**Prompt: climbing loop (`player_climb_1`–`4`)**
```
[MASTER STYLE] A small cheerful free-runner character seen from directly
behind, climbing straight up the face of a building hand over hand, gripping
window frames and ledges (the wall and the windows are NOT drawn, only the
character). Hands a little wider than the shoulders, knees out, boots
pressing on the wall. Red-orange t-shirt (#FF5A36), blue work overalls
(#2E6FD8) with straps, short dark brown hair (#3B2A20), dark brown boots,
skin #F5C29A. Chunky, round proportions: big head, short limbs. Draw 4
animation frames of a climbing cycle, side by side in one row, evenly spaced,
same size and same body position in each frame:
frame 1: left hand high, right hand low, right knee raised;
frame 2: both hands level, legs level;
frame 3: right hand high, left hand low, left knee raised;
frame 4: both hands level, legs level (mirror of frame 2).
Hands reach above the head toward the top of the frame, boots at the bottom.
```
Cut the row into 4 separate files, each 144 × 216 px.

**Prompt: leap (`player_leap`)**
```
[MASTER STYLE] The same character from behind, leaping sideways to the
right along a building wall: right arm stretched out to the right reaching
for the next window, left hand just letting go, body tilted slightly to the
right, right foot forward, left foot kicked off behind.
```

**Prompt: jump (`player_jump`)**
```
[MASTER STYLE] The same character from behind, mid-leap straight up a
building wall: both arms stretched straight up reaching for the next ledge,
legs tucked, body slightly stretched, a few short white speed lines below
the boots.
```

**Prompt: duck (`player_duck`)**
```
[MASTER STYLE] The same character from behind, pressed flat against a
building wall to dodge something: head pulled down between the shoulders,
elbows bent out to the sides with the palms flat on the wall at shoulder
height, knees bent tight, squashed and wide.
```

**Prompt: fall (`player_fall`)**
```
[MASTER STYLE] The same character seen from behind, knocked off the wall
and falling backward, arms and legs flailing in a star shape, three
small cartoon stars circling the head.
```

**Prompt: helmet (`player_helmet`)**
```
[MASTER STYLE] A yellow (#FFD23F) construction hard hat seen from behind,
with a small brim and a ridge down the middle. Object only.
```

**Prompt: jetpack (`jetpack`)**
```
[MASTER STYLE] A small white and light grey retro jetpack seen from behind,
two round nozzles at the bottom, two shoulder straps at the top. No flames.
Object only.
```

---

## 3. The building

The building is assembled from tiles that repeat vertically. One floor is
**150 units tall**; the wall is **372 units wide** (the full screen minus
a thin strip of sky on each side).

| File | Size (px) | What |
|---|---|---|
| `facade_floor.png` | 1116 × 450 | one floor of bare brick wall, **opaque**, tiles seamlessly top-to-bottom |
| `shopfront.png` | 1116 × 450 | ground floor: awning, door, shop windows, **opaque** |
| `window_dark.png` | 156 × 264 | the glass of a closed window, unlit, with its mullion cross (no frame: the frame is `window_holds.png`) |
| `window_lit_pink.png`, `window_lit_green.png`, `window_lit_purple.png` | 156 × 264 | the glass of a lit window with curtains of that colour |
| `window_open.png` | 156 × 264 | the glass of an open window, dark empty room inside (for the pot thrower) |
| `flower_box.png` | 144 × 66 | window flower box, standing on the sill |
| `floor_sign.png` | 150 × 66 | small navy plaque, no text (the game writes the height on it) |

**Prompt: facade floor (`facade_floor`)**
```
[MASTER STYLE, but opaque, no transparent background] One storey of a red
brick apartment building wall (#C9694C), flat front view, filling the whole
canvas edge to edge. Thin subtle horizontal mortar lines. A cream stone
ledge (#EAD9BF) across the full width at the very bottom, 9% of the height.
Two slightly darker vertical brick pillars at 36% and 64% of the width, each
with a thin grey drainpipe down its centre. Slightly darker vertical bands at
the far left and right edges. NO windows, no doors, no ladders. The top and
bottom edges must line up perfectly so the image tiles vertically without a
visible seam.
```
Check the seam by stacking two copies on top of each other.

**Prompt: shop front (`shopfront`)**
```
[MASTER STYLE, but opaque] The ground floor of the same red brick building,
flat front view, full canvas: a red and cream striped scalloped awning
across the top quarter, a brown wooden door in the exact centre with a gold
knob, a big warm-lit shop window on each side of the door, a cream ledge at
the top.
```

**Prompt: windows (`window_dark`, `window_lit_*`, `window_open`)**
```
[MASTER STYLE] The glass of a single tall, narrow apartment window, flat
front view, filling the canvas edge to edge, with NO outer frame and NO
sill (they are a separate image): a thin cream (#F3E9D7) cross-shaped
mullion dividing it into four panes.
Variant A (window_dark): dark blue-grey glass (#2F4858) with one diagonal
light reflection streak in the top-left pane.
Variant B (window_lit_pink / green / purple): warm yellow lit glass
(#FFD86B) with curtains pulled to both sides, in pink #E86A92 / green
#7BC6A4 / purple #8E7DD8.
Variant C (window_open): both panes swung open inward, dark empty room
inside (#1B2733).
```

**Prompt: flower box (`flower_box`)**
```
[MASTER STYLE] A long terracotta window flower box (#D9734E) seen from the
front, full of round green leafy plants (#4CAF50, #2E7D32) with a few small
pink flowers. Object only.
```

**Prompt: floor sign (`floor_sign`)**
```
[MASTER STYLE] A small blank rounded-rectangle metal plaque, dark navy
(#1E2140), with two tiny screws on the left and right. No text.
```

---

## 4. Climbing windows and bare wall

The climber climbs the windows themselves: three columns of windows, one
window per column per floor. Each window's **holds** (the lintel above it,
its frame and its sill) are one image drawn over the glass, so they stay
bright at night. A **bare wall** is a floor where one column's window is
missing: plain wall, taped off with yellow warning tape, cracked.

| File | Size (px) | What |
|---|---|---|
| `window_holds.png` | 204 × 342 | lintel (top), frame 192 × 300 with a see-through centre where the glass goes, sill (bottom), each with a thin dark under-edge; transparent around and inside |
| `bare_wall_tape.png` | 216 × 216 | two strips of yellow warning tape crossed in an X, corner to corner |
| `bare_wall_cracks.png` | 216 × 348 | thin dark cracks in plaster, transparent, laid over the plain wall where the window would be |

**Prompt: window holds (`window_holds`)**
```
[MASTER STYLE] The stone surround of one tall narrow apartment window, flat
front view, with NO glass (the centre is empty and transparent): a cream
stone lintel (#EAD9BF) across the top, slightly wider than the window; a
cream window frame (#F3E9D7) of even, chunky bars around a tall narrow
opening; a cream stone sill (#EAD9BF) across the bottom, as wide as the
lintel, with a small soft shadow under it. Every piece has a thin navy
under-edge so it reads as something solid to grab.
```

**Prompt: bare-wall tape (`bare_wall_tape`)**
```
[MASTER STYLE] Two strips of bright yellow (#FFD23F) warning tape crossed
in a big X, corner to corner, each strip with a few short navy bars across
it, flat front view, with a hard dark drop shadow to the bottom right.
Object only.
```

**Prompt: bare-wall cracks (`bare_wall_cracks`)**
```
[MASTER STYLE, but no outline] Three thin dark navy cracks in a plaster
wall, branching once or twice: one from the top left corner, one from the
bottom right corner, one short one at the top right, the middle left empty.
Only the cracks, on a transparent background.
```

## 5. Obstacles

Anchor: the centre of the image is the centre of the obstacle.

| File | Size (px) | What | How to get past it |
|---|---|---|---|
| `obstacle_shutters.png` | 384 × 300 | lit window with both green shutters swung wide open | change column |
| `obstacle_ac.png` | 192 × 156 | air conditioner box (fan drawn separately) | change column |
| `obstacle_ac_fan.png` | 102 × 102 | 3-blade fan, spun by the game | — |
| `obstacle_balcony.png` | 276 × 180 | small iron balcony with three potted plants | change column |
| `neighbor_1.png`, `neighbor_2.png` | 120 × 150 | grumpy neighbour leaning out, frame 1 calm, frame 2 arms up | — |
| `flower_pot.png` | 96 × 120 | falling terracotta pot with a plant | change column |
| `pigeon_1.png` … `pigeon_3.png` | 168 × 108 | pigeon flapping, 3 frames, facing **right** | duck |
| `warning.png` | 96 × 84 | yellow warning triangle with an exclamation mark | — |

**Prompt: open shutters**
```
[MASTER STYLE] A tall narrow apartment window seen from the front, with a
cream frame, lintel and sill like every climbing window, warm yellow lit
inside, with two wooden louvred shutters (#3E8E6E with darker slats
#2F6E55) swung fully open flat against the wall on the left and right, so
the whole thing is very wide. Cream sill at the bottom.
```

**Prompt: air conditioner**
```
[MASTER STYLE] A boxy light grey (#DDE2E5) window air-conditioning unit,
straight front view: a large round grill on the left two thirds (leave the
centre of the grill EMPTY, no fan blades), vertical vent slats on the right
third, a small dark drip stain under it.
```

**Prompt: AC fan**
```
[MASTER STYLE] A simple 3-blade fan seen straight on, light grey blades
around a small dark hub, perfectly centred and evenly spaced so it can spin.
```

**Prompt: balcony**
```
[MASTER STYLE] A small wrought-iron balcony seen from the front: a brown
stone floor slab (#8A6E5E), dark iron railings (#4A3B34) with vertical bars,
and three terracotta pots with round leafy green plants behind the railing.
```

**Prompt: neighbour**
```
[MASTER STYLE] A grumpy elderly neighbour with grey hair and angry eyebrows,
purple cardigan (#8E7DD8), leaning out of a window, seen from the front, only
from the waist up (the window itself is NOT drawn). Frame 1: leaning out
with crossed arms. Frame 2: both arms raised overhead as if about to throw
something. Draw both frames side by side, same size.
```

**Prompt: flower pot**
```
[MASTER STYLE] A small terracotta flower pot (#D9734E, rim #B85A3A) with
dark soil and a round green leafy plant sticking out of the top, front
view, slightly tilted, a few small motion lines above it as if it is
falling.
```

**Prompt: pigeon**
```
[MASTER STYLE] A plump city pigeon flying to the right, side view: pale grey-blue
body (#D5DBE8, wings #9AA4BA), iridescent green-teal neck (#6FB59A), small yellow beak,
round black eye, a slightly silly determined expression. Draw 3 flapping
frames side by side, same size and same body position: wings up, wings
level, wings down.
```

**Prompt: warning**
```
[MASTER STYLE] A bold yellow (#FFD23F) warning triangle with rounded
corners, a thick navy outline and a navy exclamation mark in the middle.
```

---

## 6. Pickups

| File | Size (px) | What |
|---|---|---|
| `coin_1.png` … `coin_6.png` | 72 × 72 | spinning gold coin, 6 frames from facing front to edge-on and back |
| `powerup_helmet.png` | 156 × 156 | shield power-up |
| `powerup_magnet.png` | 156 × 156 | magnet power-up |
| `powerup_rocket.png` | 156 × 156 | rocket boost power-up |

**Prompt: coin**
```
[MASTER STYLE] A shiny gold coin (#FFC83D, edge #E09B12) with a raised
vertical bar embossed in the middle and a small white shine spot at the top
left. Draw 6 frames of it spinning on its vertical axis, side by side, same
size: frame 1 facing front, frames 2–3 turning narrower, frame 4 edge-on
(a thin vertical sliver), frames 5–6 widening back.
```

**Prompt: power-ups**
```
[MASTER STYLE] A round cream (#FFF4E0) bubble badge with a soft glow ring
around it, with one icon in the middle:
(helmet) a yellow construction hard hat;
(magnet) a red horseshoe magnet with silver tips;
(rocket) a small white rocket with a blue window, red fins and an orange
flame.
All three must be the same size and share the same bubble.
```

---

## 7. Sky (optional)

The sky colour changes with height in code (day, sunset, night, space), so
only clouds are needed.

| File | Size (px) | What |
|---|---|---|
| `cloud_1.png` … `cloud_3.png` | 360 × 180 | soft white clouds, slightly different shapes |

**Prompt: clouds**
```
[MASTER STYLE, but with a very thin light grey outline instead of navy]
A fluffy white cartoon cloud made of overlapping round puffs, with a flat
light blue-grey shadow along the bottom. Draw 3 different shapes side by
side.
```

---

## 8. Interface

The buttons and panels are built in Flutter and need no images. These would
make it look more finished:

| File | Size (px) | What |
|---|---|---|
| `logo.png` | 1050 × 600 | "PARKOUR RUSH" title logo |
| `app_icon.png` | 1024 × 1024 | app icon, **opaque**, no rounded corners (the stores add them) |
| `icon_coin.png`, `icon_shield.png`, `icon_magnet.png`, `icon_rocket.png` | 96 × 96 | small HUD icons |

**Prompt: logo**
```
[MASTER STYLE] The game title "PARKOUR RUSH" in two stacked lines, chunky
rounded heavy sans-serif letters, white fill with a thick navy (#1E2140)
outline and a darker navy drop shadow straight down. The word PARKOUR sits
on a cream stone window ledge (#EAD9BF) like a climber's hold, and a
red-orange (#FF5A36) speed streak sweeps behind RUSH. Spell the words
exactly: P-A-R-K-O-U-R R-U-S-H.
```
Image generators often misspell words. If the letters come out wrong, ask
for the logo without text and the title stays as live text in the app.

**Prompt: app icon**
```
[MASTER STYLE, but opaque] A square app icon: a tall red brick building
wall in the middle with bright blue sky on both sides, one big warm-lit
window with a cream frame and a cream stone lintel above it, and the
free-runner character seen from behind in front of the window, one hand
gripping the top of the frame, the other on its side, a few short speed
lines under the boots, dynamic upward feel. No ladder. Bold, readable at
small sizes, no text.
```

**Prompt: HUD icons**
```
[MASTER STYLE] Four small simple game interface icons, each centred in its
own square, same size and line weight: a gold coin, a yellow hard hat
shield, a red horseshoe magnet, a white rocket with a flame.
```

---

## 9. Delivery checklist

- [ ] Every file name matches the tables above, lowercase.
- [ ] Transparent background where required, no white halo.
- [ ] Exact pixel size.
- [ ] Animation frames: same canvas size, body in the same position.
- [ ] The tile (`facade_floor`) tiles without a seam.
- [ ] `window_holds` lines up with the `window_*` glass: the glass fits
  exactly in the frame's opening when both are centred.
- [ ] Put everything in `assets/images/`.
