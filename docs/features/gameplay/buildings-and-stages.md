---
type: feature
project: Parkour Rush
tags: [feature, project/parkour-rush]
status: shipped
updated: 2026-12-21
---

# Buildings and stages

## Behavior

The main climb is no longer endless: every climb is on **one building with a roof**. Reaching the roof clears the building and opens the next one. Five buildings make **Stage 1**, from a small house in a quiet neighbourhood to a luxury skyscraper. (Stages after the first, the stage reward and the stage-clear celebration are in Phase 3; the skills that reset on each building are in [[building-skills]], Phase 2.)

**The buildings of Stage 1** (data in `lib/game/buildings.dart`, every number in `config.dart`):

| # | Building | Height (roof) | Hazards it reaches (by the height on it) | Time of day |
|---|---|---|---|---|
| 1 | Corner House | 60 m | shutters, AC units, balconies, flower pots | morning |
| 2 | Apartment Block | 150 m | + bare wall (from 100 m) | midday |
| 3 | Office Tower | 300 m | + window-washer cradles (from 150 m), pigeons (from 160 m), 2-floor long gaps (from 150 m) | afternoon |
| 4 | Grand Hotel | 500 m | + gusts (from 400 m), 3-floor long gaps (from 400 m) | sunset |
| 5 | Sky Palace | 800 m | the same, faster | dusk, city lights |

- **Pace: the endless climb's, by the height on the building.** Difficulty and climbing speed are the Weekly Climb's at the same height (`difficultyFor`, `climbSpeedFor`: from 0 at the foot, ramping over 2,000 m, then creeping faster). Every building starts at the bottom of that curve; a taller one reaches further up it.
- **Hazards by the height on the building, at the Weekly Climb's heights:** window-washer cradles from 150 m, pigeons from 160 m, gusts from 400 m, neon signs from 900 m, power lines from 1,600 m, space junk from 2,600 m (above every roof, so never on a building); bare wall from 100 m. The newest is twice as likely as each older one, as in the Weekly Climb. All spawner fairness rules hold (never three columns blocked, warnings, gust clear floors). The first-meeting hint pills work as before.
- **The roof.** The last 2 floors below the roof have no hazards and no bare wall. When the climber reaches the roof height the climb ends **as a success**: the climber pulls up onto the rooftop (0.8 s), a **ROOFTOP!** banner, confetti, the `zone` sound and a heavy haptic, and a **roof bonus** of 50 × building number coins (flies into the coin chip). Then the **building-cleared** screen (see Game over below). Hazards above the roof are never generated; the rooftop is drawn above the last floor (each building has its own).
- **Quarter marks** replace altitude zones in the main climb: at 25%, 50% and 75% of the height a small banner ("HALFWAY · 75 m to go", "25% · …") with 10 × building number coins. The "100 m" pops stay.
- **The current building.** The player always climbs the first building of the current stage they haven't cleared. Cleared buildings of the current stage can't be climbed again. Clearing the Sky Palace clears the stage (see Stages after the first).
- **Best per building.** The best height on each building is saved; the menu, HUD and game over show it as a percentage of the roof.
- **Fall = progress kept.** Falling ends the climb as today (Second Wind, game over, coins banked). The building's best stays.
- **The city map.** The menu's building line (with a MAP tag) opens the stage's map: the five buildings side by side as a skyline, small to tall, each with its name and state: cleared (a flag on its roof), current (its best % and a "You are here" marker), locked (a silhouette with a padlock). Tap the current one to start climbing it. The map is also shown, animated, after a building is cleared (the flag goes up, the marker walks to the next building).
- **Menu.** The line "Next zone: …" becomes the current building and its progress: "Apartment Block · best 62%". The idle building behind the menu is the current building, with its look and sky.
- **Endless climbs stay in the Weekly Climb.** [[weekly-climb]] keeps the endless building with the altitude zones, zone banners and zone coins, zone hazards by altitude, and the leaderboards. Zone missions and zone trophies count only there (Phase 3 moves missions and trophies to buildings).
- **Leaderboards.** Until Phase 3, main climbs still save to MY BEST (their height) but no longer submit to the world leaderboard: only weekly climbs do. The height lines in the world follow the climb: on a building only its own YOUR BEST; on the Weekly Climb's endless building the records and world leaders as before.
- **Height mission.** "Climb {n} m in one climb" is offered with its goal capped at 80% of the current building's height (rounded to a nice number), so it can be done on any building.
- **Save.** The progress blob gains `stage` (1), `buildingBest` (meters per building), `buildingsCleared` and `mapClearsSeen` (the clears the city map has animated; the MAP dot shows while it is below `buildingsCleared`). The current building is not stored: it is the first not cleared (the Sky Palace once Stage 1 is done), derived from `buildingsCleared`. Existing saves start at the Corner House, coins and upgrades kept. A save from a newer version that the old code can't read is never wiped.
- **Tutorial.** The first-run tutorial happens at the foot of the Corner House as today; its meters count toward the Corner House. Its rows are 3 floors apart, the first 1 floor up (they were 4 apart), so they all fit below the roof's calm floors.
- **Debug.** `--dart-define=BUILDING=n` (0–4) makes building n the current one in debug builds; `START_METERS` still works (capped below the roof).

### Building looks

Each building has its own code-drawn look, so climbing the next one feels new. Colours come only from `Palette` (new entries added there). The climbing windows (three columns, holds, sills, the ink under-stroke, bare wall) keep their shape and readability on every facade; only colours, frames and decoration change.

| Building | Facade | Windows and decoration | Rooftop | Street and sky |
|---|---|---|---|---|
| Corner House | pastel plaster (peach) with white trim | a wood-coloured line inside the cream frames, many flower boxes, white corner trim | red tiled roof with a chimney and a TV aerial | picket fences, a tree, a cat; morning sky |
| Apartment Block | red brick (today's) | cream frames, fire-escape railings between floors as decoration | water tank and laundry lines | parked cars, a bus stop; midday sky |
| Office Tower | blue glass curtain wall with steel mullions | flush glass, cold light | antenna and a company sign (no real brand) | taxis, a plaza; afternoon sky |
| Grand Hotel | sandstone with gold trim | a fanlight arch above each window, sill planters | a lit hotel sign "GRAND" and a flag | doorman canopy, red carpet; sunset |
| Sky Palace | dark tinted glass between marble pillars | a gold line inside the cream frames, sill planters | helipad and an infinity pool | the city lights far below; dusk |

### Stages after the first

**Stage clear.** Clearing the Sky Palace clears the stage. After the ROOFTOP! arrival: a **STAGE {n} CLEARED!** celebration (big confetti, the `new_best` sound, a heavy haptic), then the **stage reward** card (what was unlocked, its coins flying into the balance), then the city map of the next stage, starting at its Corner House. Skills start again as on any new building; gear is kept for ever.

**Stage rewards** (paid once per stage):

| Stage cleared | Reward |
|---|---|
| 1 | **Rocket** unlocked (gear) + 1,000 coins |
| 2 | **Spare helmet** unlocked (gear): every climb starts wearing a helmet (it saves a hit as any helmet; never a jump too far) + 2,000 coins |
| 3 | **Glider** unlocked (gear): once per climb, a hit that would end the climb (not Out of grip, not Too far to jump) becomes a glide back to the wall: the hazard is removed, 1.5 s invulnerability, a GLIDE! pop + 3,000 coins |
| 4 and later | 1,000 × stage coins and a stage badge in TROPHIES ("Stage 5") |

**Stages 2 and later** are the same five buildings, in a new **season** (the looks keep their shapes; wall tint, sky, street and rooftop details change; holds keep their contrast; colours as new Palette entries):
- Stage 2 **Autumn**: orange leaves on sills, rooftops and street, warm hazy sky.
- Stage 3 **Winter**: snow caps on cornices, rooftops and street, cold sky, light snowfall (decoration only, a few flakes, no per-frame garbage).
- Stage 4 **Rainy night**: a wet sheen on the wall, puddles, a dark sky with lit windows, light rain streaks.
- Then the cycle repeats (Stage 5 Autumn…), the stage number always shown. Stage 1 is the summer look built in Phase 1.

Each stage is harder:
- **Taller:** roof height × (1 + 0.25 × (stage − 1)), capped at × 2.5, rounded to 5 m (Stage 2: 75, 190, 375, 625, 1,000 m). Milestones and the calm floors follow the new height.
- **Faster and with more hazards, only through the height:** the pace, the hazards and the long gaps come by the height on the building, the same in every stage, so a taller building reaches further up them: faster near its roof, and new hazards on the tallest (neon signs and 4-floor long gaps from Stage 2's Sky Palace, 1,000 m; power lines from Stage 6's, 1,800 m).
- **Prices and coins:** skill prices × (1 + 0.5 × (stage − 1)); the roof bonus and milestone coins × stage. The pacing simulation covers Stages 2 and 3 with the same per-building targets.

**Map and menu.** The map's title shows the stage and its season ("Stage 2 · Autumn"); the menu's building line too ("Stage 2 · Apartment Block · best 62%"). The idle building behind the menu wears the season.

**A gap too far is Strength's gate.** No gear and no power-up saves a jump too far: with a helmet (the Spare helmet or one picked up) or a glide left, the climber still falls ("A jump too far, for now"), and the helmet or glide isn't used up. Only Strength clears a long gap.

**Save.** `stage` (1…) and `stageRewardsClaimed`. Clearing a stage moves to the next stage's Corner House and resets `buildingsCleared` for it; the per-building bests are kept per stage. Existing saves are on Stage 1, nobody has the Rocket, except:
- **A save from before stages with the Sky Palace cleared** (`buildingsCleared` 5, no `stageRewardsClaimed`) counts as Stage 1 cleared on load, through the same once-only path as a clear: the Rocket unlocked, +1,000 coins, `stageRewardsClaimed` 1, on Stage 2 at the Corner House (Stage 1's bests kept). The first menu shows a one-time toast (Copy), then the city map's Stage 2 welcome plays as usual the first time it opens.

**Debug.** `--dart-define=STAGE=n` makes stage n the current one in debug builds.

## Copy

English only. Heights: "612m" (no space), as everywhere else. Coins over 999 take a comma. `{n}` marks a number, `{building}` a building's name, `{next}` the next building's name, `{previous}` the one before, `{stage}` the current stage's number, `{season}` its season. Building names are title case (they are names) and take "the" inside a sentence ("Clear the Corner House first"). On screen "·" may join parts; screen reader labels never contain "·", "/" or "%": they say "percent" and join parts with commas.

**Percentages.** Always whole numbers, rounded down, so the player never sees 100% before the roof. A best above 0m shows at least 1%. A best of 0m counts as no best.

**Words.** A building is **cleared** when the climber reaches its **roof**. The 25%, 50% and 75% banners are **milestones** in the coin breakdown. The map is the **city map** ("MAP" on the menu tile). A **stage** is the five buildings in one **season**; clearing the Sky Palace **clears the stage**. What a stage clear gives is the **stage reward**. The Rocket, Spare helmet and Glider are **gear** (never "upgrades" or "power-ups": the power-ups are the helmet, magnet and rocket picked up in a climb). The word is always "Stage 2", never "Level 2" or "World 2": levels belong to skills and gear.

### The buildings (every stage)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Name, building 1 | map, menu, cleared screen | Corner House | 16 |
| Flavour line | map (current or cleared), "Up next" on the cleared screen | A quiet street and a sleepy cat. | 40 |
| Name, building 2 | | Apartment Block | 16 |
| Flavour line | | Laundry lines and nosy neighbours. | 40 |
| Name, building 3 | | Office Tower | 16 |
| Flavour line | | Glass, steel and window cleaners. | 40 |
| Name, building 4 | | Grand Hotel | 16 |
| Flavour line | | Gold trim, red carpet, a long way up. | 40 |
| Name, building 5 | | Sky Palace | 16 |
| Flavour line | | Top of the city. Hold on tight. | 40 |
| Stage name | map, menu, cleared screen | Stage {stage} (Stage 1 … Stage 12) | 10 |

Each flavour line hints at what the building is like without a rule to learn, and only names a hazard Stage 1's building really has (the Office Tower's window cleaners are its cradles). The names and flavour lines are the same in every stage: a later stage's taller building reaches more hazards, so a line may describe a building more gently than it climbs, never more harshly.

### Seasons

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Season, Stage 1 | map subtitle, next-stage teaser | Summer | 12 |
| Season, Stage 2, 5, 8… | | Autumn | 12 |
| Season, Stage 3, 6, 9… | | Winter | 12 |
| Season, Stage 4, 7, 10… | | Rainy night | 12 |

Sentence case, as a name inside a line ("Stage 4 · Rainy night"). Stage 1 is called Summer wherever a season is shown, so every stage reads the same way; it never repeats, so after Stage 4 the cycle is Autumn, Winter, Rainy night.

### Rooftop signs (art, not UI)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Office Tower company sign | always, on its rooftop | TALLCO | 8 |
| Grand Hotel sign | always, lit, on its rooftop | GRAND | 6 |

TALLCO is invented ("Tall Co."), so it names no real company. Signs are drawn into the world and excluded from semantics.

### Menu

The building line replaces the next-zone pill ([[menu]]), in the same place and style.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Building line | a best exists on the current building | Stage {stage} · {building} · best {n}% (Stage 2 · Apartment Block · best 62%) | 44 |
| Building line | no best on the current building yet | Stage {stage} · {building} · roof at {n}m (Stage 1 · Corner House · roof at 60m) | 44 |
| Square button | always | MAP | 7 |
| Screen reader: building line | best / no best | Stage {stage}, {building}, best {n} percent / Stage {stage}, {building}, roof at {n} meters | |
| Screen reader: MAP | | City map, Stage {stage}, {season}, {n} of 5 buildings cleared | |
| Screen reader: MAP, 1 | one cleared | City map, Stage {stage}, {season}, 1 of 5 buildings cleared | |

The stage shows from Stage 1, so a new player learns there are stages before the first one ends. The season stays off the menu line (the map says it), so the line fits. Longest: "Stage 10 · Apartment Block · roof at 375m" (41). The old "Sky Palace · Stage 1 cleared" line is gone: clearing the Sky Palace now moves on to the next stage.

### HUD (building climbs)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Progress | always in a building climb | {n}% climbed (0% climbed … 99% climbed) | 12 |
| BEST chip | a best exists on this building and isn't passed yet | BEST {n}% | 12 |
| BEST chip, passed | after passing this building's best | NEW BEST (unchanged) | 10 |
| Screen reader: progress | | {n} percent climbed, {m} meters to the roof | |
| Screen reader: BEST chip | | Best, {n} percent / New best | |

The BEST chip is hidden on a building with no best yet, as the menu's is on a first launch. "Climbed" and not "to the roof": "42% to the roof" can be read as 42% still to go.

### Milestone banners (25%, 50%, 75%)

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Banner title | at 25% of the height | 25% | 14 |
| Banner title | at 50% | HALFWAY | 14 |
| Banner title | at 75% | 75% | 14 |
| Banner line | under the title | {n}m to go · +{coins} (with the coin icon; 600m to go · +50) | 16 |
| Screen reader announcement | 25% / 50% / 75% | 25 percent, {n} meters to go, {coins} coins / Halfway, {n} meters to go, {coins} coins / 75 percent, {n} meters to go, {coins} coins | |

No exclamation marks: these are steps on the way, not the celebration. The roof is.

### The roof

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Banner title | the climber reaches the roof | ROOFTOP! | 10 |
| Banner line | under the title | Roof bonus · +{coins} (with the coin icon; Roof bonus · +250) | 20 |
| Screen reader announcement | | Rooftop! Roof bonus, {coins} coins | |

### Building-cleared screen

The game-over panel's layout ([[game-over-and-retry]]) with these texts. The cause line is gone (nobody fell); the title takes its place.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | {building} cleared! (Apartment Block cleared!) | 24, 2 lines |
| Score | always | {n}m (the roof height) | 7 |
| Stage chip | the Sky Palace is cleared | STAGE {stage} CLEARED! (the NEW BEST! chip style) | 18 |
| Coins row | always (the roof bonus is never 0) | +{n} | 6 |
| Breakdown part | roof bonus | {n} roof bonus | |
| Breakdown part | milestone coins above 0 | {n} milestones | |
| Breakdown | parts joined | the parts as in [[game-over-and-retry]], joined by ", " (e.g. 31 picked up, 100 roof bonus, 60 milestones) | 2 lines |
| Teaser label | a next building exists | UP NEXT | 10 |
| Teaser name | | {next} | 16 |
| Teaser line | | {next}'s flavour line (above) | 40 |
| Teaser height | | Roof at {n}m | 14 |
| Teaser label | the Sky Palace is cleared | UP NEXT | 10 |
| Teaser name | the Sky Palace is cleared | Stage {stage + 1} · {season} (Stage 2 · Autumn) | 22 |
| Teaser line | the Sky Palace is cleared | Taller buildings, faster climbs. | 40 |
| Teaser height | the Sky Palace is cleared | Roof at {n}m (the next stage's Corner House: 75m on Stage 2) | 14 |
| Main button | a next building exists | NEXT BUILDING | 14 |
| Main button | the Sky Palace is cleared | NEXT STAGE | 14 |
| Round button labels | always | Scores / Home (unchanged) | 8 |
| Screen reader: summary | a next building exists | {building} cleared! {n} meters. {coins} coins. You now have {total} coins. Up next, the {next}, roof at {n} meters. | |
| Screen reader: summary | the Sky Palace is cleared | Sky Palace cleared! Stage {stage} cleared! {coins} coins. You now have {total} coins. Up next, Stage {stage + 1}, {season}. Taller buildings, faster climbs. | |
| Screen reader: NEXT BUILDING | | Next building, open the city map | |
| Screen reader: NEXT STAGE | | Next stage, open the city map | |

Both buttons open the city map: NEXT BUILDING with the flag and the walk, NEXT STAGE on the next stage's map. The Sky Palace teaser replaces the old stage lines ("You've climbed every building in Stage 1." / "Climb the Sky Palace again for coins."): the Sky Palace is no longer climbed again. Longest teaser name: "Stage 10 · Rainy night" (22), over the 16 of a building's name: see the report. The teaser line says what is harder, as each building's flavour line does; "faster" is true from the first step: a taller building climbs further up the pace curve, so it ends faster.

### Stage cleared and the stage reward

After the ROOFTOP! arrival on the Sky Palace. The reward card is paid once per stage; the coins fly into the balance.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Celebration title | the stage is cleared | STAGE {stage} CLEARED! | 18 |
| Screen reader announcement | | Stage {stage} cleared! | |
| Card label | Stages 1, 2 and 3 (gear) | NEW GEAR | 12 |
| Card label | Stage 4 and later | NEW BADGE | 12 |
| Reward name | Stage 1 | Rocket | 16 |
| Reward line | | Coins charge it, then it blasts you up the wall. | 56, 2 lines |
| Reward name | Stage 2 | Spare helmet | 16 |
| Reward line | | Every climb now starts with a helmet on. | 56, 2 lines |
| Reward name | Stage 3 | Glider | 16 |
| Reward line | | Once a climb, a hit sends you gliding back to the wall. | 56, 2 lines |
| Reward name | Stage 4 and later | Stage {stage} badge (Stage 5 badge) | 16 |
| Reward line | | Find it in TROPHIES. | 56, 2 lines |
| Caption | gear only, under the line | Yours for good, on every building. | 40 |
| Coins row | always | +{coins} (+1,000) | 7 |
| Button | always | COLLECT | 12 |
| Screen reader announcement | the card opens, gear | New gear, {name}. {line} Yours for good. {coins} coins. | |
| Screen reader announcement | the card opens, badge | New badge, Stage {stage}. {coins} coins. | |
| Screen reader: COLLECT | | Collect {coins} coins | |

The caption is the GEAR tab's own line ([[building-skills]]), so the player meets the same words in the shop. The Glider's line says "a hit", which is true: running out of grip or a jump too far isn't a hit, and the Glider doesn't save those. The Rocket's line doesn't say how many coins charge it: the GEAR card does, and it changes with Rocket recharge.

### Glider in a climb

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Pop | the Glider turns a hit into a glide | GLIDE! | 8 |
| Screen reader: Glider badge (HUD) | Glider ready | Glider ready, {n} left | |
| Toast | first climb after the Spare helmet unlocks | You start with a helmet now | 30 |
| Toast | the first menu after a save from before stages loads with the Sky Palace cleared | Stage 1 cleared! Rocket unlocked | 40 |
| Menu building button | every stage | two lines, split at the first " · ": "Stage {stage}" over "{building} · best {n}%" | |

Like SAVED!, the pop announces nothing to the screen reader (pops never do); the climb carrying on says it.

### City map

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Title | always | CITY MAP | 12 |
| Subtitle | always | Stage {stage} · {season} (Stage 1 · Summer, Stage 2 · Autumn) | 28 |
| Ribbon | the map opens on a new stage, the first time | Welcome to Stage {stage}! | 24 |
| Building name | under each building | {building} | 16 |
| Status | cleared | Cleared | 12 |
| Marker | the current building | You are here | 14 |
| Status | current, a best exists | Best {n}% | 12 |
| Status | current, no best yet | Roof at {n}m | 12 |
| Status | locked | Locked | 12 |
| Main button | always | CLIMB! | 10 |
| Toast | a locked building is tapped | Clear the {previous} first | 36 |
| Screen reader: back | | Back | |
| Screen reader: building | cleared | {building}, {h} meters, cleared | |
| Screen reader: building | current, best / no best | {building}, {h} meters, you are here, best {n} percent / {building}, {h} meters, you are here, not climbed yet | |
| Screen reader: building | locked | {building}, {h} meters, locked. Clear the {previous} to open it. | |
| Screen reader: CLIMB! | | Climb the {building} | |
| Screen reader: subtitle | | Stage {stage}, {season}, {n} of 5 buildings cleared | |
| Screen reader announcement | the map opens after a building is cleared | {building} cleared. Up next, the {next}. | |
| Screen reader announcement | the map opens on a new stage, the first time | Welcome to Stage {stage}, {season}! Up next, the Corner House, roof at {h} meters. | |

Longest toast: "Clear the Apartment Block first" (31). Longest subtitle: "Stage 10 · Rainy night" (22). The subtitle no longer counts the buildings cleared (with the season, "Stage 10 · Rainy night · 0 of 5 cleared" is 39, too long for one line): the flags and "Cleared" labels show it, and the screen reader's subtitle still says it. The ribbon replaces the old "Stage 1 cleared!" ribbon: the stage was celebrated on the cleared screen, so the map greets the new one. `{h}` is the building's height in this stage.

### Game over in a building climb

These replace "{n}m to your best" and its summary in [[game-over-and-retry]] for building climbs. The Weekly Climb keeps its texts.

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Status line | not a new best on this building, or the first climb on it | {p}% climbed · {n}m to go (50% climbed · 30m to go) | 24 |
| Status chip | a new best on this building | NEW BEST! (unchanged) | 10 |
| Status line | first climb ever (the tutorial's climb) | First climb done! Now beat it. (unchanged) | 32 |
| Under the flag | always | Roof {n}m | 10 |
| Breakdown part | milestone coins above 0 | {n} milestones (instead of "{n} zones") | |
| Screen reader: summary | not a new best | Game over. {cause}. {n} meters, {p} percent climbed. {m} meters to the roof. {coins} coins. | |
| Screen reader: summary | new best | Game over. {cause}. {n} meters, {p} percent climbed. New best! {coins} coins. | |

The longest status line is "50% climbed · 400m to go" (24). The first climb on a building that isn't the player's first climb ever shows the status line, not NEW BEST!: there was no best on it to beat.

### Second Wind dialog in a building climb

| Element | When it shows | English | Limit |
|:--|:--|:--|:--|
| Distance line | a building climb | {n}m to the roof (instead of "{n}m to your best") | 24 |

### Texts in other specs that change

Only listed here; the other specs aren't edited by this one.

| Spec | Text now | Proposed | Why |
|:--|:--|:--|:--|
| [[menu]] | Next-zone pill: "Next zone: {ZONE}, {n}m above your best" / "Next zone: DOWNTOWN at 150m", and their screen reader labels | the building line above | main climbs have no zones |
| [[game-over-and-retry]] | Status line "{n}m to your best" and its summary | building-climb texts above (Weekly Climb unchanged) | |
| [[game-over-and-retry]] | Breakdown part "{n} zones" | "{n} milestones" and "{n} roof bonus" in building climbs; "{n} zones" stays for the Weekly Climb | |
| [[climbing-run]] | BEST chip "BEST {n}m" | "BEST {n}%" in building climbs (Weekly Climb unchanged) | best is per building, as a percentage |
| [[climbing-run]] | Second Wind "{n}m to your best" | "{n}m to the roof" in building climbs | |
| [[missions-and-rank]] | New zone: "Reach {zone} for the first time" | Reach {zone} in a Weekly Climb (longest: Reach SUNSET HEIGHTS in a Weekly Climb, 38) | zones exist only there |
| [[achievements]] | Zone goals: "Reach DOWNTOWN" … "Reach the STRATOSPHERE" | Reach DOWNTOWN in a Weekly Climb … Reach the STRATOSPHERE in a Weekly Climb (40; limit 60) | |
| [[shop]] | Preview pill "Or reach STRATOSPHERE to get it free" | Or reach STRATOSPHERE in a Weekly Climb (39) | |
| [[shop]] | Screen reader "Astronaut, 10,000 coins or reach Stratosphere, locked" | Astronaut, 10,000 coins or reach Stratosphere in a Weekly Climb, locked | |
| [[leaderboards]] | WORLD signed out: "Sign in to Game Center to see the world's best climbers." (and the Google Play Games one) | Sign in to Game Center to see the best Weekly Climbs in the world. / Sign in to Google Play Games to see the best Weekly Climbs in the world. | only weekly climbs reach the world leaderboard now |
| [[leaderboards]] | WORLD no scores: "No world scores yet. Yours could be the first." | No world scores yet. Do a Weekly Climb and be the first. | |
| [[building-skills]] | Skills line on the Sky Palace: "Skills start again on your next climb." (and its summary) | Skills start again on the next building. (the same line as every other building) | Phase 3: clearing the Sky Palace moves on to the next stage's Corner House |
| [[menu]] | Building line "Sky Palace · Stage 1 cleared" | removed; every building line starts with "Stage {stage} · " (Menu, above) | |

## Design

- **Building skills** ([[building-skills]]): the menu's bottom is reworked there (skills row, side rails, one-line wordmark); the building-cleared screen gets the skills line in the teaser well and the gap above NEXT BUILDING becomes 16.

Phone only, portrait (iOS and Android), as every screen: iPhone SE (375 × 667 pt) to Pro Max class (440 × 956 pt). The shared tokens and widgets are in [[menu]] (Shared design system); the world art rules (outlines, shadows, holds, the ink under-stroke) in [[climbing-run]] (World art rules). The texts are the Copy section's; where this section quotes one, the Copy wins.

### The rule for every building look

**Purpose:** "This is a new building" in the first second, and "I know exactly where I can hold" every second after.

- **The holds never change.** Lintel, frame, sill, mullion cross and the sill's shadow keep their measures (`WindowArt`), their colours (`ledge`, `windowFrame`, `holdShadow`) and the 50% ink under-stroke on all five buildings, drawn after the night tint. A cream frame still means "you can hold here", everywhere. A building changes only the wall, the glass, the pillars, the cornice and the decoration around the frames.
- **Decoration never looks like a hold or a hazard.** It is never cream (`windowFrame`/`ledge`) inside a column, never has an ink outline or a hard shadow, and never takes the shape of a hazard (no decorative shutters, balconies, awnings over climbing windows or signs on the wall). Where the Behavior's table asked for one of these, this section replaces it (see Decisions).
- **Where decoration may go**, in floor space (x across the screen, y down from the floor's top, 0 to 150; window centre at y 75; columns at x 88, 200, 312):
  - frames: x 56–120, 168–232, 280–344; lintels and sills reach 34 each side of a column (54–122, 166–234, 278–346);
  - pillars: 18 wide, centred at x 144 and 256; wall edges: 14–22 and 378–386 (the shaded strips);
  - **crown band** above the lintel: y 6–17, at most 64 wide, centred on the column;
  - **side spans** beside the frames: 22–50, 126–162 (minus the pillar), 238–274 (minus the pillar), 350–378;
  - **sill**: the flower box slot (48 × 10, y 115–125), never on a window with a hazard in that floor and column (as today).
- **Contrast of the holds against the wall:** cream frame against the wall at least 1.6:1 (sandstone, today's lightest, is 1.61:1) with the ink under-stroke at least 6:1 against the wall, or the frame alone at least 3:1. Every facade below meets it (measured in the table).
- **The bare wall** is drawn with the building's own wall and pattern, so the missing window always looks like plain wall of that building; the tape, cracks and jump sign keep their looks.
- **Hazards keep their looks**, and so does the window a hazard draws itself (`WindowArt.drawWhole`: shutters, AC, pot thrower): standard cream frame and today's glass, without the building's accent. That small difference is fine: it marks the hazard's window.
- **Built like today:** each building is one `FacadeArt` (its floor image, ground floor, lit windows, flower boxes, bare-wall patches and its own `HoldsTile`), rendered once per scale; the rooftop and the street are drawn once each, only while on screen. Only one building's art exists in a climb (no cross-fades: the facade no longer changes with altitude in building climbs; the Weekly Climb keeps its zone facades).
- **No partial floors.** A roof height that isn't a whole number of floors (Grand Hotel 500 m = 133⅓ floors, Sky Palace 800 m = 213⅓) ends with a **frieze band**: the wall from the top of the last whole floor up to the roof line (50 units on both), drawn with the building's frieze decoration, no windows. The first three buildings end on a whole floor (16, 40, 80 floors).

### The five buildings

Measures are design units (screen 400 wide, a floor 150). "Per floor" means drawn into the floor image (or the holds tile) and repeated; "once" means drawn once, where it is. Shade and pillar colours follow today's rule (the facade lerped 12% and 6% toward black) unless given.

| | Corner House | Apartment Block | Office Tower | Grand Hotel | Sky Palace |
|---|---|---|---|---|---|
| Wall | `facadePlaster #E3926C`, flat plaster | `facade #C9694C` brick (today's) | `facadeGlass #3E6A8A` curtain wall | `facadeSandstone #D8B48A` ashlar | `facadePalace #2C3E5A` tinted glass |
| Frame / wall contrast; under-stroke / wall | 2.0:1; 6.4:1 | 3.1:1; 4.2:1 | 4.8:1 (frame alone) | 1.6:1; 8.0:1 | 9.0:1 (frame alone) |
| Time of day, sky (top → bottom) | morning, `skyMorning #7EC8F0 → #FFE0BF` | midday, `skyDay` (today's) | afternoon, `skyAfternoon #3E92D6 → #F7E2A8` | sunset, `skySunset` (today's) | dusk, `skyDusk #1F2156 → #C8637C`, stars |
| Night value (dims the wall, lights windows) | 0 | 0 | 0 | 0.25 | 0.7 |

**Sky.** In a building climb the sky is the building's gradient for the whole climb (no altitude bands); `Sky.nightness` returns the building's night value. The margins show it as today, and above the roof line the sky fills the whole width (the rooftop scene is drawn over it). Stars (today's) show only on the Sky Palace, over the whole width above its roof.

#### 1. Corner House (60 m, 16 floors)

- **Per floor:**
  - Wall flat `facadePlaster`, no courses. Shaded edges carry **quoins**: on each 8-wide edge strip, blocks 8 × 15 alternating `trimWhite #FBF6EC` and the shade, starting with white at y 0 (the white corner trim).
  - Pillars: the facade 6% darker, with today's drainpipe.
  - Cornice: `trimWhite` (9 tall, as today's ledge), its shadow as today.
  - Glass: `glassDark` with the reflection; lit `glassLit` with curtains `curtainA` or `curtainB` (by today's hash; `null` stays one of three).
  - **Wood accent** (in the holds tile, so it stays bright): a 2-wide `woodTrim #A0673F` ring just inside the frame, over the glass's outer edge (outer 52 × 88, inner 48 × 84).
  - Flower boxes more often (hash % 3 instead of % 7): the box in `woodTrim`, `plant` circles as today, with a `curtainA` dot (radius 2) on every second circle (flowers).
- **Ground floor (once):** a house front, no awning, no shop.
  - Door, column 1: today's door rect (52 wide, y 60–150) in `doorBlue #3F6FB5`, with today's 6-wide cream frame and under-stroke, a `coin` knob; over it a porch roof, a triangle 76 wide, y 40–58, `roofTile` with a 2-tall `trimWhite` edge.
  - Windows, columns 0 and 2: today's shop-window rects and frames, glass `glassDark` with the reflection and the mullion cross (a house window, not a shop).
- **Street (once):** sidewalk and road as today, without the centre dashes (a quiet street).
  - Picket fence on the sidewalk's front edge (its top at 14 below street level, standing on y 36): pickets 6 wide, 22 tall with a pointed top (a 3-tall triangle), every 12, `trimWhite`; two rails 2 tall at 6 and 16 from the bottom. From x −20 to 160 and 240 to 420: the gap at 160–240 is the garden path, where the climber stands on the menu.
  - Tree at the far left, mostly in the sky margin: trunk 10 × 44 `door` at x 2–12 from the sidewalk up; canopy three circles (centres (−4, −70) r 30 `plant`, (18, −88) r 22 `plantDark`, (−14, −98) r 18 `plant`, relative to street level and x 0). It covers at most the left 20 of the ground floor's wall, never a frame.
  - A cat on the right fence: `uiInk` silhouette at x 330, sitting on the top rail: body ellipse 14 × 12, head circle r 5, two triangle ears 4 tall, tail a 2-wide arc curling right; two `glassLit` eyes r 1.2. Every 4 s its tail flicks (rotates 20° and back, 300 ms); reduce motion: still.
- **Rooftop (once, from the roof line up):** a low gable roof.
  - Fascia: `trimWhite`, x 4–396, 8 tall on the roof line.
  - Tiles: a triangle from (4, 8) to (396, 8) up to the ridge (200, 88) above the roof line, `roofTile #C4473A`, with rows of scallops every 14 up the slope (arcs r 7, 2 wide, `roofTileDark #9E352B`), clipped to the triangle.
  - Chimney: x 296–328, from the tiles up to 140 above the roof line, `facade` brick with today's courses, a `ledge` cap 40 × 8; a smoke puff (three `uiCream` circles r 6, 8, 10 at 40%, rising 30 and fading over 2 s, looping). Reduce motion: no smoke.
  - TV aerial: a 3-wide `bracket` pole at x 120 from the tiles up to 72 above them, crossbars 30 × 2 and 22 × 2 at the top and 12 below it.
  - Where the climber stands (`standHeight`, above the roof line): column 0 and 2: 44; column 1: 88 (the ridge).
  - Far skyline behind: three neighbouring roofs (triangles 90–120 wide, 30–50 tall) and two round tree tops, in the far colour (below).
- **Frieze:** none (whole floors).

#### 2. Apartment Block (150 m, 40 floors)

- **Per floor:** today's brick facade exactly: wall, courses every 15, pillars and drainpipes, `ledge` cornice, cream frames, curtains `curtainB`/`curtainC`, flower boxes at hash % 7.
  - **Fire-escape railings**, on every second floor (floor index even), standing on the cornice in the four side spans (22–50, 126–135 and 153–162, 238–247 and 265–274, 350–378; never over a pillar or a column's reach): `iron #3A3A44`, a top rail 2 tall at 16 above the cornice's top, verticals 2 wide every 8 between it and the cornice. No outline, no shadow.
- **Ground floor:** today's shop front (awning, door, shop windows).
- **Street:** today's sidewalk and road with dashes, plus:
  - a bus shelter on the sidewalk at x 24–96: roof 72 × 6 `bracket`, back panel 64 × 44 `glassReflect`, a bench 40 × 4 `balconyFloor` at 14 above the sidewalk, a 3-wide post at each end;
  - a parked car on the road at x 250–370: body 120 × 28, radius 10, `awningA`; cabin 70 × 20, radius 8, `glassDark`; wheels r 10 `uiInk` with `acGrill` hubs r 4.
- **Rooftop:** a flat roof.
  - Parapet: 20 tall, x 14–386, the brick wall with its courses, a `ledge` coping 6 tall on top.
  - Water tank on legs at x 260–340: four 4-wide `iron` legs from the coping to 40 above it; a barrel 70 × 64 `door` with three `iron` hoops (2 tall), a conical top (a triangle 76 wide, 20 tall, `iron`).
  - Laundry line between two `bracket` poles (3 × 70) at x 40 and 170: a 1.5-wide `uiInk` line at 60%, sagging 8 in the middle; four pieces hanging from it (14 × 18, a shirt shape for two), `curtainA`, `curtainB`, `curtainC`, `uiCream`, each swaying ±3° at 0.8 Hz, out of phase. Reduce motion: still.
  - `standHeight`: 26 for every column.
  - Far skyline: flat-topped blocks 40–120 tall, 50–90 wide, with a grid of tiny windows (4 × 5, `glassLit` at 40%, on about a third).

#### 3. Office Tower (300 m, 80 floors)

- **Per floor:**
  - Wall `facadeGlass`. Pattern (also on the bare wall patch): a 2-tall `steel #8FA3B5` spandrel line at y 30, and one reflection streak per floor in a side span chosen by the floor's hash: a parallelogram 30 wide at 45°, `glassReflect`.
  - Pillars become steel mullions: 18 wide `steel`, no drainpipe.
  - Cornice: `steelLight #C9D4DE`.
  - Glass ("flush glass, cold light"): dark `glassOffice #22384D` (darker than the wall, so the windows read as openings), with the reflection; lit `glassCold #D6ECFF`, no curtains: on a third of the lit windows (hash % 3 == 0) office blinds, three `steel` lines 1.5 tall across the top third of the glass (y −44 to −14 from the window's centre, every 10).
  - No flower boxes.
- **Ground floor:** a lobby. Today's three framed openings, all `glassCold`; the door in column 1 is a revolving door (two 2-wide `steel` verticals at ±10). Instead of the awning a canopy slab, x 14–386, 10 tall at y 40, `steel` with a 2-tall `steelLight` top edge.
- **Street:** paved plaza: the sidewalk with vertical `brickLine` joints every 24.
  - A taxi on the road at x 20–140: body `warning`, cabin `glassDark`, a checker strip 6 tall of alternating 6-wide `uiInk`/`uiCream` squares along its middle, a roof sign 16 × 8 `uiCream`, wheels as the parked car.
  - A planter bench on the sidewalk at x 270–370: a box 100 × 20 `facadeConcrete`, three shrubs (`plant` circles r 10).
- **Rooftop:** flat.
  - Parapet 16 tall `steel` with a `steelLight` coping 4.
  - Antenna mast at x 300: two 3-wide `bracket` legs from 24 apart at the roof to 6 apart at 220 above it, X-bracing (1.5 wide) every 30; at the top a red light, `danger` r 5 with a glow (`danger` at 30%, r 12), on 0.6 s, off 0.6 s. Reduce motion: always on.
  - The TALLCO sign (Copy), centred at x 140: a board 150 × 46, radius 6, `uiInk`, on two 4-wide `bracket` legs from the coping to 30 above it; the word in 26 w900 `uiCream` with a `uiGold` up-chevron (20 wide) before it. Drawn into the world once (`TextPainter`, like the floor signs), excluded from semantics.
  - `standHeight`: 20.
  - Far skyline: towers 30–60 wide, 120–260 tall, with a grid of tiny `glassCold` windows at 50%.

#### 4. Grand Hotel (500 m, 133 floors and a frieze)

- **Per floor:**
  - Wall `facadeSandstone`, ashlar (also on the bare wall patch): courses 1.2 tall `brickLine` every 30, vertical joints 1.2 wide every 40, offset by 20 on every second course.
  - Pillars: the facade 6% darker, no drainpipe, with a gold capital at y 6–14: a block 26 × 8 `trimGold #C9962E`.
  - Cornice: `ledge` with a 2-tall `trimGold` line along its top.
  - **Gold accent** in the holds tile: the 2-wide ring inside the frame (as the Corner House's) in `trimGold`.
  - **Crown** (the "arched frames"): a fanlight arch in the crown band, a half-ellipse 60 wide and 11 tall (y 6–17), `sandstoneDeep #B8905F`, with a keystone 10 × 12 `trimGold` at its top.
  - Glass: `glassDark` with the reflection; lit `glassLit` with curtains in `hotelRed #B3262E` on both sides of every lit window, each with a `trimGold` tie-back dot (r 2) at the glass's mid-height.
  - Planters at hash % 5: the box in `sandstoneDeep`, three round topiaries (`plantDark` circles r 7).
- **Frieze** (50 tall, under the roof line): sandstone with a row of `trimGold` rosettes (r 5, a 2-wide `sandstoneDeep` ring) every 40, centred in the band.
- **Ground floor:** today's shop windows (lit) in columns 0 and 2, no awning; the door in column 1 a revolving door (`glassLit`, three 2-wide `trimGold` verticals). Over the door the **doorman canopy**: a trapezoid 120 wide at the top, 132 at the bottom, y 28–58, `hotelRed`, a 3-tall `trimGold` edge at the bottom, on two 3-wide `trimGold` poles down to the sidewalk at x 140 and 260.
- **Street:** a **red carpet** across the sidewalk, x 172–228, `hotelRed` with 2-wide `trimGold` edges; the climber stands on it on the menu. Two lamp posts at x 40 and 360: a pole 4 × 110 `uiInk`, a lamp r 8 `glassLit` with a glow r 20 (`glassLit` at 30%).
- **Rooftop:**
  - Balustrade: a base 4 and a rail 4 tall in `ledge`, balusters between them (8 wide, 16 tall, round-ended) every 14; 24 tall in all.
  - The GRAND sign (Copy), centred at x 200: a board 220 × 64, radius 6, `uiInk`, on two lattice legs (`bracket`, 60 tall); the word 44 w900 `glassLit` with a glow (the same word in `glassLit` at 35%, 4 wider stroke, under it); a border of bulbs (r 2.5, every 12) in `glassLit`, every third one dim (`glassLit` at 35%), the dim ones moving one bulb along every 150 ms (chasing lights). Reduce motion: all on. Excluded from semantics.
  - Flag at x 350: a 3 × 120 `bracket` pole, a flag 44 × 28 `uiAccent`, waving (its free edge a sine, amplitude 3, 1.2 Hz). Reduce motion: still.
  - `standHeight`: 24.
  - Far skyline: lower towers, 40–140 tall.

#### 5. Sky Palace (800 m, 213 floors and a frieze)

- **Per floor:**
  - Wall `facadePalace`, tinted glass: a hairline `glassReflect` every 50 (y 0, 50, 100) and Office Tower's reflection streak (also on the bare wall patch).
  - Pillars: white marble, `marble #E9E3D8`, with 2-wide `trimGold` lines on both edges and the Grand Hotel's gold capital. They sit under the night tint, so at dusk they dim while the cream frames (after the tint) stay bright: the frames remain the brightest thing on the wall.
  - Cornice: `marble` with the 2-tall `trimGold` line along its top.
  - **Gold accent** ring in the holds tile, `trimGold` ("gold frames").
  - Glass: `glassTinted #1B2A40` with the reflection; lit `glassLit`, no curtains; on a third of the lit windows a chandelier (a `trimGold` arc 12 wide, 2 wide, with three dots r 1.5 under it, at the top of the glass).
  - Planters at hash % 4: a `marble` box with two cone topiaries (`plantDark` triangles 10 wide, 16 tall) — they stand for the terraces.
- **Frieze:** a `marble` band with a 3-tall `trimGold` line 8 below its top and the Grand Hotel's rosettes.
- **Ground floor:** today's three framed openings, all `glassLit`, each also with the gold accent ring; a canopy slab x 14–386, 12 tall at y 40, `marble` with a 2-tall `trimGold` bottom edge.
- **Street:** a dusk plaza: the sidewalk with `brickLine` joints every 24, the two lamp posts of the Grand Hotel (lit), and a row of bollard lights at the road's edge (r 3 `glassLit`, every 40, a glow r 8 at 30%).
- **Rooftop:**
  - Deck: a `marble` slab x 14–386, 18 tall on the roof line, with a 2-tall `trimGold` top edge.
  - Helipad, x 40–200: a platform 160 × 10 `facadeConcrete` at 60–70 above the deck, on three 4-wide `bracket` struts; landing lights along its front edge (r 2.5 `warning`, every 16), alternate ones on, swapping every 0.5 s (reduce motion: all on); an `uiInk` plate 40 × 30, radius 4, hanging under its middle with a cream "H" drawn as three rects (no text).
  - Infinity pool, x 230–386: a box 156 × 36 standing on the deck, its front glass `pool #3FC1D9` at 70% over `glassTinted`; the water's surface a 2-tall `uiCream` line with a sine (amplitude 1.5, scrolling 20 u/s; reduce motion: still); at the right end the overflow, a 3-wide `pool` strip running 20 down the deck's edge.
  - A crescent moon top right of the sky: a `uiCream` circle r 18 minus a circle r 16 offset by (7, −4).
  - "The city lights far below": the far skyline is a low dark band (30 tall) right on the roof line with twinkling `glassLit` dots (r 1.2, about 40, twinkling like today's stars), with a haze above it (the sky's bottom colour at 60%, 20 tall).
  - `standHeight`: 18.

**The far skyline** (behind every rooftop, drawn once, from the roof line up, under the rooftop): its colour is the building's sky bottom colour lerped 35% toward `uiInk`; it sits only above the roof line (below it the building hides it). It moves with the world (no parallax) so it never slides against the roof.

### The last floors and the rooftop arrival

**Purpose:** "I made it to the top": the end of the building is seen coming, then celebrated, then paid.

**Approach.** The rooftop is part of the world, so it scrolls into view like any floor: with the climber at 74% of the screen, the roof line appears about 4 floors (about 15 m) before it is reached, during the last two calm floors. Nothing else announces it: the HUD's progress is near 100% and the roof itself is the cue. The roof line is at the exact roof height; nothing (hazards, pickups, floor signs) is generated or drawn above it, except the rooftop.

**Arrival** (t = 0 when the climber's height reaches the roof height; input is ignored from then on, and every coin in the air lands at once):

| Time | What happens |
|---|---|
| 0–250 ms | The world stops scrolling (the climb speed eases to 0, `easeOut`). The climber takes the Jump pose (both hands up, on the roof edge). |
| 250–600 ms | **Pull-up:** the climber rises from its height to the rooftop's `standHeight` for its column plus half its body (`easeOutCubic`), in the Jump pose, without leaving its column. The camera eases the climber from 74% to 60% of the screen height over 0–800 ms (`easeInOut`), so the whole rooftop and some sky are in view. |
| 600 ms | **Landing:** squash (1.1, 0.9) for 80 ms, then the new **Cheer** pose (hands (±18, −40), feet (±9, 28), in `ClimberArt` units). The `zone` sound and a heavy haptic. **ROOFTOP!** enters the `BannerQueue` (any other waiting banner is dropped). **Confetti** (below). |
| 1,100 ms | The **roof bonus flight**: `CoinFly` from the banner's `CoinIcon` into the HUD `CoinChip`, small tier (50–99) or medium (100–250), with the gain tag, as the zone bonus. |
| 2,600 ms | The banner has gone (2.0 s), the coins have landed. The HUD fades out (150 ms) and the building-cleared screen comes in. |

- **ROOFTOP! banner:** OutlinedText 48 `uiGold` (stroke 7), under it "Roof bonus · +250" (20, `uiGold`, with `CoinIcon` 20), as the zone banner; held 2.0 s in all. No NEW BEST! banner on a clear (the roof says it).
- **Confetti:** 40 rectangles 6 × 10 in `uiAccent`, `uiGold`, `success`, `skyDayTop` and `uiCream`, from above the top of the screen across the whole width, falling and turning for 1.6 s; drawn over the world, under the HUD, `IgnorePointer`.
- **The climber** is drawn in front of all rooftop art. Props may stand behind any column; nothing stands in front of the climber.
- **Skip:** a tap after the landing (600 ms) goes straight to the building-cleared screen: the banner goes, coins in the air land at once.
- **Reduce motion:** no confetti; the camera and the pull-up still move (they tell what happened) but without the squash; the banner fades (150 ms).
- **Accessibility:** the banner's announcement (Copy); the pull-up and confetti are not announced.

### Milestone banners (25%, 50%, 75%)

The zone banner's look and timing in the `BannerQueue`: the title (Copy: "25%", "HALFWAY", "75%") in OutlinedText 40 `uiCream`; under it "600m to go · +50" (20, `uiGold`, with `CoinIcon` 20); 1.6 s. The coins fly as the zone bonus's (from the banner's `CoinIcon`, 500 ms after the banner starts, with the gain tag). The 100 m pops stay as they are.

### HUD in a building climb

```
Left column (building climb)
[OutlinedText meters 44]                          (unchanged)
4
[Progress chip: StatChip: "42% climbed" 13 w900 cream, 4 under it a compact ProgressBar 8 tall, as wide as the text]
8
[BEST chip "BEST 62%" (hidden with no best on this building; gold "NEW BEST" once passed, as today)]
8
[Combo chip, as today]
```

- **Progress chip:** the `StatChip` shell; inside, the text, then under it a compact `ProgressBar` (track `creamDeep`, 2 px ink border, fill `uiGold`) as wide as the text. The text's width is fixed to the widest value ("99% climbed"), so the chip never changes width while climbing (about 110 wide, narrower than the meters above it). The bar moves continuously with the height (no 400 ms animation on each change). The chip stays in the left column under the meters, at the top of the screen, far above the climber (74%): in a building climb the left column has the same three items as a Weekly Climb's (meters, BEST, WEEKLY), so it covers no more of the wall than today.
- **When the percentage passes 25/50/75%** the chip bumps once (scale 1→1.12→1, 200 ms) as the milestone banner comes in.
- **Text scale** clamped to 1.3× as all the HUD.
- **During the rooftop arrival** the pause button is ignored with every other input (the climb is already won).
- **Accessibility:** the chip reads the Copy's label ("42 percent climbed, 35 meters to the roof"); it isn't a live region (it would talk all the time).
- **Weekly Climb:** the HUD is unchanged (meters, BEST in meters, WEEKLY chip).

### Game over in a building climb

The [[game-over-and-retry]] panel, with these changes only:

```
[Cause] 8 [Score OutlinedText 72 "30m"] 12
[Roof bar: ProgressBar, height 16, full width, fill = this climb's share of the roof;
   at its right end the gold flag (20) over "Roof 60m" (13 w900 ink)]
8
[Status: NEW BEST! chip, or "50% climbed · 30m to go" (15 w800 ink), or the first-climb line]
... (unchanged from here)
```

- The bar fills from 0 to this climb's share during the score's count-up (the same 600 ms). On a new best on this building it ends `uiGold` and the flag pops, as today; otherwise the fill stays `uiGold` too (it is progress, not a done state).
- The breakdown says "milestones" and never "zones" (Copy).
- Weekly Climb: unchanged.

### Building-cleared screen

**Purpose:** "I cleared it! Here's what I got, and here's what's next": celebrate, bank the coins, and lead to the next building in one tap.

A variant of the game-over panel (same scrim, scroll view, panel, balance `CoinChip` straddling the top edge, sequence, bank flight, rank-up popup and tap rules), so a clear and a fall feel like two endings of the same climb.

```
scrim, scrolling view, 24 padding
[Balance CoinChip, straddling the panel's top-right edge (as game over)]
Panel, at most 380 wide, 24 padding
[Title: OutlinedText 32 uiGold, stroke 5, centred, up to 2 lines: "Apartment Block cleared!"]
8
[Score: OutlinedText 72 uiAccent: "150m" (counts up)]
8
[Stage chip "STAGE 1 CLEARED!" (the NEW BEST! chip style) — Sky Palace only, after the stage-clear celebration (Stage cleared, below)]
16
[Coins row: CoinIcon 22 + "+280" (20 w900 ink, counting up)]
4
[Breakdown: 13 w700 ink 60%: "31 picked up, 100 roof bonus, 60 milestones"]
16
[Teaser well (on the Sky Palace: the next stage); under it the skills line ([[building-skills]])]
12
[Missions line: GoalPips · 8 · "2 of 3 missions done" 13 w800 ink 70%]
16
[NEXT BUILDING: ChunkyButton big, uiAccent, map icon, full width]  ("NEXT STAGE" on the Sky Palace)
16
[Row, centred, 32 gap: RoundIconButton 56 uiGold trophy "Scores" · RoundIconButton 56 uiInk home "Home"]
```

- **No cause line and no progress bar:** nobody fell, and the bar would always be full.
- **Teaser well** (`Well`: `creamDeep`, radius 18, padding 12), a row:
  - left: the next building's **map miniature** (the same painter as the city map, below), 40 wide, bottom-aligned, in colour;
  - 12 gap, then a column: "UP NEXT · Roof at 300m" (13 w900 ink 60%, letter spacing 1); the name (17 w900 ink); the flavour line (13 w800 ink 70%, up to 2 lines).
- **On the Sky Palace:** the well teases the next stage: its Corner House miniature in its season, "Stage 2 · Autumn" as the name (Stage cleared, below).
- **Missions:** a compact line instead of the well of three rows, so the panel fits an iPhone SE at the default text size without scrolling. The pips fill as the mission bars would (a finished mission's pip turns `success` with a pop, scale 1.4→1, `elasticOut` 400 ms, and `mission` plays). The full rows are one tap away on the menu.
- **Sequence** (as game over): panel in; at 280 ms the title stamps in (scale 1.4→1, `elasticOut`, 500 ms) with the game-over confetti over the top of the panel, and the score counts up (600 ms, tick haptics); then the coins count up and bank into the balance; then the pips; then the rank-up popup if any. Reduce motion: final values with a 150 ms fade, no confetti.
- **Main action:** NEXT BUILDING opens the city map with the clear animation; NEXT STAGE (Sky Palace) opens the new stage's map with its welcome. Home goes to the menu (already showing the next building); the clear animation then waits and plays the first time the map opens. Scores as on game over.
- **States:**
  - Large text (1.6×): the panel scrolls, as game over.
- **Accessibility:** the top of the panel is one summary (Copy); the balance chip, flights and count-ups are excluded, as on game over. The miniature is excluded (the teaser text says it).

### City map

**Purpose:** "Where am I in the city, what have I done, what's next": see the stage at a glance, and climb the current building in one tap.

A full-screen overlay like the shop and TROPHIES: the menu's world under the `scrim`, the same open and close motion.

```
SafeArea
[Top bar, 56: RoundIconButton 44 back "Back" · OutlinedText 32 "CITY MAP" (centred)]
[Season chip, centred: season icon + "Stage 2 · Autumn" (City map, every stage, below)]
12
[Map card: 24 side margins, radius 24, 3 px ink border, panel shadow 8, clipped; flexible height (fills the space, at least 300)]
   ┌──────────────────────────────────────────────────────────────┐
   │ sky (skyDay), sun, two clouds          [You are here]       │
   │                                             ▼        ▒▒      │
   │            ▲              ▓▓              ████      ▒▒▒▒     │  ← scrolls sideways
   │   ▲▲     ▓▓▓▓    ▓▓▓▓    ████    🔒    ▒▒▒▒   ...           │
   │  ████    ▓▓▓▓    ▓▓▓▓    ████          ▒▒▒▒                 │
   │══ road with a dotted path ══════════════════════════════════│
   │ Corner      Apartment   Office ...                          │  ← label strip, uiCream
   │ House ✓     Block       Tower                               │
   │ Cleared     Best 62%    Locked                              │
   └──────────────────────────────────────────────────────────────┘
16
[Info line, centred: the selected building's name 17 w900 cream, then its flavour line 15 w800 cream 80% (up to 2 lines)]
16
[CLIMB!: ChunkyButton big, uiAccent, play icon, full width]
24 + bottom safe area
```

**The scene** (a `CustomPainter` in `lib/ui/`, `CityMapPainter`, reusing the world's palette):
- **It scrolls sideways.** Each building has a slot 104 wide, so every name fits under it in two lines at 13; the scene is 16 + 5 × 104 + 16 = 552 wide, wider than the card on every phone. On opening, it scrolls so the current building is centred (clamped at the ends). The next building always peeks in at the edge, which tells the player there is more; no scroll bar, no arrows. Going right is going up in the city: the buildings grow left to right.
- **Bands from the bottom:** the label strip (64 tall, `uiCream`, a 3 px ink line on its top), the street (24: a 6-tall `sidewalk` band, then `road`, with the **path**: `uiCream` dots r 2 every 10 along the road's middle, from the first building to the last), then the sky (`skyDay` gradient) with a `uiGold` sun (r 22, a glow r 34 at 30%) at the scene's top right and two `uiCream` clouds (three overlapping circles each).
- **The buildings** stand on the sidewalk, centred in their slots; heights are a share of the space between the street and 48 under the scene's top (room for the marker): 0.28, 0.45, 0.62, 0.80, 1.0 (not true to scale: true scale would make the house a stub). Widths: 80, 70, 60, 74, 66. Each is outlined with a 2 px ink border (the chunky UI style, not the world's decoration rule), and drawn as a **miniature** of its look:
  - Corner House: `facadePlaster`, a `roofTile` gable (0.35 × its width tall) with the chimney, two rows of two windows;
  - Apartment Block: brick, the water tank on its flat top;
  - Office Tower: `facadeGlass` with `steel` verticals, the mast with its red dot;
  - Grand Hotel: sandstone, an ink sign with five `glassLit` dots, the flag;
  - Sky Palace: `facadePalace` with `marble` edges, two setbacks near the top, the helipad's line.
  - Windows: `windowFrame` rects 0.16 × 0.1 of the width, three columns, a row every 0.22 of the width (Corner House: two columns).
- **The three states, each with its own shape** (colour is never the only signal):
  - **Cleared:** in colour, with a **flag** on the roof (a 2-wide ink pole 22 tall, a 14 × 10 `success` pennant with a 1.5 ink outline); label: name, then a ✓ icon (14, `success` with ink outline) and "Cleared".
  - **Current:** in colour, with the **"You are here" marker** above the roof: a `uiCream` tag, radius 12, 2 px ink, padding 8/6, 13 w900 ink, a 10-wide pointer down to the roof's centre, bobbing ±3 over 1.2 s (reduce motion: still). It is clamped 8 inside the scene's edges (the pointer stays on the building). A best above 0 is drawn on the building as a 2-tall `uiGold` line with a 1 px ink edge across its facade at that share of its height. Label: name, then "Best 62%" or "Roof at 150m" (13 w800 ink 70%).
  - **Locked:** a **silhouette**: the same outline filled `uiInk` at 85%, no windows, no flag; a padlock badge (a 28 circle `creamDeep`, 2 px ink, an ink lock icon 16) centred at 60% of its height. Label: name at ink 60%, then a lock icon 14 and "Locked" (13 w800 ink 60%).
- **Labels:** name 13 w900 ink, up to 2 lines, 96 wide at most, centred under the slot; status 13 w800 under it. Text scale clamped to 1.3× inside the scene (the strip grows to fit).

**Interactions**
- **CLIMB!** (and a tap on the current building, as the Behavior says) closes the map and starts the current building's climb with the menu's start transition. The tutorial still comes first if it isn't done.
- **A cleared building:** selects it: the info line under the card cross-fades (150 ms) to its name and flavour line, and its label gets a 3 px ink underline under the name. Tapping the empty sky selects the current building again (tapping the current building climbs it). CLIMB! always climbs the current building.
- **A locked building:** its padlock shakes (±8°, two cycles, 300 ms), a light haptic, and a `Toast` "Clear the {previous} first", placed 16 above the map card's bottom edge (not over CLIMB!).
- **Tap targets:** a building's whole slot (104 wide, the scene's height, label included).
- **Back** (and the system back) returns to the menu.

**The clear animation** (opened from the building-cleared screen, or the first time the map opens after a clear; it starts from the old state):

| Time | What happens |
|---|---|
| 0 | The map opens (shop motion), scrolled to the building just cleared, which still has the marker. |
| 400 ms | **The flag goes up:** the pole grows from the roof (0→22, 250 ms `easeOut`), the pennant unfurls (scaleX 0→1, 300 ms `easeOutBack`); its label's status cross-fades to ✓ Cleared. `mission` sound, light haptic. |
| 1,000 ms | **The next building opens:** its padlock shakes (300 ms) and pops off (rises 12 and fades, 200 ms); the silhouette cross-fades to colour (400 ms) and its windows appear row by row from the bottom (30 ms apart). `buy` sound. |
| 1,600 ms | **The marker walks on:** the "You are here" tag lifts off and hops along the path to the next building (three hops of 200 ms, each an arc 14 high; `swipe` on the first); the scene scrolls with it so it stays centred. It lands with a small bounce (scale 1.15→1, 150 ms); the info line cross-fades to the new building; CLIMB! does one attention pulse. |
| 2,400 ms | Done. |

- **After the Sky Palace:** no clear animation on the old stage's map: the stage was celebrated on the stage-clear screen, and NEXT STAGE opens the new stage's map with its **welcome** (City map, every stage, below).
- **Skip:** any tap on the scene jumps to the end state; CLIMB! and Back work at any moment.
- **Reduce motion:** the end state with 150 ms fades; no hops, shakes, ribbon drop or confetti (the ribbon fades in); sounds still play.
- **Accessibility:** the Copy's announcement when it opens after a clear.

**States**
- **First launch:** the Corner House current with "Roof at 60m", four locked.
- **Loading:** none (the progress store is loaded before the first frame).
- **Large text (1.6×):** the top bar's title scales down to fit; the info line wraps; the map card shrinks to its 300 minimum and the screen scrolls if it must; CLIMB! stays at the bottom of the content.
- **Small phones:** on an iPhone SE the card is about 330 tall at the default text size; everything fits without scrolling.

**Accessibility**
- Reading order: Back, title, subtitle, the five buildings left to right, the info line, CLIMB!.
- Each building is one Semantics button with the Copy's label ("Apartment Block, 150 meters, you are here, best 62 percent"); the painted scene is otherwise excluded. Focusing a building scrolls it into view.
- The marker, flags and padlocks are not separate elements (the labels say them).
- CLIMB! reads "Climb the Apartment Block".

### Menu

Two changes; nothing else moves.

```
...
[Row: BEST chip · rank chip]  (unchanged)
8
[Building button: "Apartment Block · best 62%"  [map icon MAP] ]   (replaces the next-zone pill, same place)
[Flexible space: the climber, idle, on the current building's street]
[CLIMB!] 16 [WEEKLY · SHOP · MISSIONS · SCORES]   (unchanged)
```

- **Building button** (replaces the next-zone pill and is the **MAP** button): the pill's look (ink at 60%, radius 12, 15 w800 cream, the building line from Copy), now tappable: at least 44 tall, padding 12/8, and at its right end a **MAP tag**: `uiCream` fill, 2 px ink, radius 10, a 2-deep ink edge under it (a small chunky button), padding 8/4, a map icon 16 and "MAP" 13 w900 ink. The whole pill is the tap target and presses like a `ChunkyButton` (60 ms); it opens the city map.
  - A `NotificationDot` on the MAP tag while a clear animation is waiting (the player went Home from the building-cleared screen); opening the map clears it.
  - Large text: the line wraps to 2 lines, the tag stays at the right, vertically centred.
  - Screen reader: one button, the building line's label then the MAP label (Copy), e.g. "Apartment Block, best 62 percent. City map, Stage 1, 1 of 5 buildings cleared", plus ", something new" with the dot.
- **The world behind the menu** is the current building: its ground floor, street and sky, with the climber at the foot (the Corner House's garden path, the Grand Hotel's red carpet). On the Sky Palace at dusk the menu's status bar stays light, as today.
- **The first climb's tutorial** happens on the Corner House's street, as today on the brick.

### Seasons (Stage 2 and later)

**Purpose:** "This is a new stage" in the first second, and the route reads exactly as it did on Stage 1 every second after.

A season is laid over each of the five looks; it never replaces them. The shapes, ground floors, rooftops and props of the five buildings stay; a season changes the wall's colour, the sky, the night value, and adds its own decoration and light weather. **Summer** (Stage 1) is the Phase 1 look, unchanged. Stage 5, 8… are Autumn, 6, 9… Winter, 7, 10… Rainy night (Behavior); the art depends only on the season, the stage number is shown in the UI.

**The rules of a season** (on top of The rule for every building look):
- **The holds are never touched.** No season colour, leaf, snow, icicle, sheen or drop is drawn on a lintel, frame, sill, mullion or **cornice** (the cornice is a hold: [[building-skills]], long gaps), nor in a column's reach (x 54–122, 166–234, 278–346) anywhere on a floor. The holds are drawn after the night tint, as today, so they stay the brightest thing on every wall. Where the Behavior says "leaves on sills" and "snow caps on cornices", the leaves go into the flower boxes and up the pillars, and the snow onto rooftops, street and side-span props, with icicles under the cornice in the side spans: the sills and cornices stay clean.
- **Wall decoration lives only in the side spans, on the pillars and on the wall edges** (the slots of The rule for every building look), plus the flower-box slot under the sill as today.
- **Hazards keep their looks in every season** (no snow on AC units or cradles, no wet sheen on shutters). They are drawn over the night tint, so on a rainy night they stand out more, not less.
- **The bare wall** of a long gap takes the season's wall colour and its wall decoration; the tape, cracks, broken cornice and long-gap sign keep their looks.
- **Weather is light decoration** (falling leaves, snow, rain): it is drawn over the sky and the wall and **under** every hazard, pickup, warning, pop and the climber, so it never covers anything that matters. Every piece is at most 8 units, has no outline and no shadow, is at most 85% opaque, and drifts or slants: nothing in a season falls straight down like a flower pot. Reduce motion: no weather at all (the still decoration stays).
- **Contrast of the holds**, measured on the season's wall after its night tint (the rule: cream frame at least 1.6:1 with ink at least 6:1, or the frame alone at least 3:1):

| Wall | Summer (Phase 1) | Autumn | Winter | Rainy night |
|---|---|---|---|---|
| Corner House | `#E3926C` · 2.0 / 6.4 | `#E19167` · 2.1 / 6.3 | `#D49276` · 2.1 / 6.1 | `#B67C66` → `#885E58` at night · 4.6 (frame alone) |
| Apartment Block | `#C9694C` · 3.1 | `#CA6D4B` · 3.0 | `#BE6F5B` · 3.1 | `#A25D4E` → `#794846` · 6.2 |
| Office Tower | `#3E6A8A` · 4.8 | `#506E82` · 4.5 | `#48708F` · 4.4 | `#3A5E7D` → `#2D4869` · 7.8 |
| Grand Hotel | `#D8B48A` · 1.6 / 8.0 | `#D7AF82` · 2.1 / 6.2 (with its 0.25 night) | `#CBAF8F` · 2.2 / 6.0 | `#AE967D` → `#827169` · 3.9 |
| Sky Palace | `#2C3E5A` · 9.0 | `#404757` · 10.1 | `#384B66` · 9.7 | `#2C3D59` → `#202C4B` · 11.5 |

  The season's wall is the look's wall colour lerped toward the season tint (`autumnTint` 12%, `winterTint` 15%, `rainTint` 25%); the shade and the pillars follow it by today's rule (`FacadeColors.of`). Looks with their own pillar colour (the Office Tower's `steel`, the Sky Palace's `marble`) keep it; their cornices, trims, glass and lit colours are never tinted.

| | Autumn | Winter | Rainy night |
|---|---|---|---|
| Wall tint | `autumnTint #D08A45`, 12% | `winterTint #7F93AD`, 15% | `rainTint #2E3A55`, 25% |
| Sky (each building's own, top → bottom) | `skyAutumn`: Corner House `#8EBFD9 → #FFD2A1`, Apartment Block `#5FA3D6 → #F3DDB8`, Office Tower `#5389C2 → #F7CF8A`, Grand Hotel `#F06A45 → #FFC46A`, Sky Palace `#2A2152 → #D26A62` (warm haze) | `skyWinter`: `#9CC9E8 → #EAF0F6`, `#7FB3DE → #E3EEF7`, `#6E9FCF → #EDE6D6`, `#E68A7C → #F6D9C0`, `#232A5E → #A8749A` (pale, cold) | `skyRainNight #141A2E → #3A4560`, the same on all five |
| Night value | as Summer (0, 0, 0, 0.25, 0.7) | as Summer | 0.6 on the first four, 0.8 on the Sky Palace (more lit windows, `25 + 45 × night`%) |
| Stars | Sky Palace only, as Summer | Sky Palace only | none (overcast) |
| Far skyline | as Summer (the sky's bottom 35% toward ink) | as Summer, with a 3-tall `snow` line along every block's top | as Summer, and on every look its windows lit (`glassLit` at 40%, as the Apartment Block's) |
| Wall decoration (per floor, in the floor image) | **ivy** up the pillars on one floor in three (hash % 3): 6 leaves (the leaf shape, below) in `leafRust` and `leafOrange` along a 1.5-wide `woodTrim` stem, inside the pillar's 18 width; on the Office Tower and the Sky Palace (no plants on glass) a leaf caught on the wall edge instead, one floor in four | **icicles** under the cornice in the side spans, one floor in two: 3 triangles `ice #CDE7F5` at 80%, 3 wide, 6, 12 and 8 long, 5 apart, centred in the span; nothing on the cornice itself | **wet sheen**: one floor in two, two vertical streaks in a side span (by hash), 1.5 and 1 wide, 40 and 64 tall, `rainSheen`; and a row of 3 drops (r 1.5, `rainStreak` at 60%) under the cornice in that span |
| Flower boxes (same slot and rule) | the plant circles in `leafOrange`, `leafRust`, `leafGold` (the summer flower dots dropped) | evergreen: `plantDark` circles with two `hotelRed` berries (r 1.5); no snow (it would thicken the sill) | as Summer (the night tint dims them) |
| Street | leaf drifts (below) along the sidewalk's front edge, a few leaves on the road | a `snow` band 6 tall on the sidewalk's top, its back edge a soft scallop (arcs r 8), `snowShade` 2-tall line under it; a 4-tall snow cap on every street prop's top | the road `roadWet`; puddles (below) on the sidewalk; under every lit thing (lamps, lit shop windows, bollards) a reflection on the road: a vertical `glassLit` strip at 20%, 8 wide, 24 long, broken in three |
| Rooftop | leaves scattered on every flat surface, a leaf drift in front of the parapet | a 6-tall `snow` layer on every roof surface the climber stands on and on every prop's top (scallop edge, `snowShade` underline); `standHeight` unchanged (the feet sink into it) | puddles on the flat roofs; every rooftop light (the antenna, GRAND, the helipad) also gets its road-style reflection on the roof |
| Weather (below) | 10 falling leaves | 2 layers of snow | 2 layers of rain |

**Shapes** (each a `Path` built once, `static final`):
- **Leaf:** an almond 7 × 4 (two arcs), no vein, no outline. In weather at 85%; in ivy and drifts at 100%.
- **Leaf drift:** 5 leaves overlapping in a low heap, 24 wide, 6 tall, colours in turn.
- **Puddle:** a flat ellipse 40–70 × 6, `puddle`, with a 1-tall `rainSheen` highlight across its back third.

**Each building, the details that make the season** (only what is not in the table above):

| | Autumn | Winter | Rainy night |
|---|---|---|---|
| Corner House | the tree's canopy circles in `leafOrange`, `leafRust`, `leafGold`; a pumpkin on the sidewalk beside the door (x 132–152: two overlapping `leafOrange` ellipses 20 × 14 and a 3 × 4 `plantDark` stem); a leaf drift on the porch roof | snow along both slopes of the gable (a 10-tall band following the tiles' top edge) and on the chimney cap and porch roof; snow on the fence's top rail; the canopy `plantDark` with a `snow` cap on each circle's top third; a string of bulbs along the fascia (r 2, every 14, `curtainA`, `curtainB`, `glassLit`, `warning` in turn, no glow) | the porch lamp lit (`glassLit` r 4 at the door's left, glow r 14 at 30%); the cat sits under the porch roof (x 200, on the step) instead of on the fence |
| Apartment Block | leaves on the water tank's cone and on the bus shelter's roof | snow on the water tank, the shelter's roof, the car's roof; a small snowman on the roof at x 190 (circles r 10 and 7 `snow`, two `uiInk` dots, a `warning` nose triangle 4 long; no outline) | the laundry is taken in (empty line, the poles stay); the bus shelter lit (its back panel `glassLit` at 30%) |
| Office Tower | leaves on the planter bench (its shrubs in `leafRust`, `leafOrange`) | snow on the canopy slab, the planter, the taxi; snow on the parapet | the lobby's lit glass reflects on the plaza; the TALLCO board unchanged |
| Grand Hotel | the topiaries in `leafGold`; leaves on the red carpet's edges | snow on the canopy, the balustrade rail and the sign's top; the doorman canopy edge gets the bulb string | the GRAND sign and the lamps reflect on the wet street and roof; the flag hangs (no wave) |
| Sky Palace | the cone topiaries in `leafRust` | the pool frozen: its front glass `ice` at 70%, no surface sine, the overflow strip gone; snow on the helipad and deck | rings on the pool's surface (2 at a time, a `rainSheen` ellipse growing 0 → 20 wide over 0.8 s; reduce motion: none) |

**Weather**, one component (`Weather`, `lib/game/components/`) in screen space, between the world and the hazards:
- **Leaves (Autumn):** 10 leaves, each with a fixed base x, phase, size (0.8–1.2) and colour, set once at load. Each falls at 30–45 units/s, sways ±18 on a sine (period 2.6–4 s) and turns with the sway (±40°). Drawn with the one leaf `Path`, `save` / `translate` / `rotate` / `drawPath` / `restore` and one reused `Paint`.
- **Snow (Winter):** two tiles, recorded once into pictures (`PictureRecorder`, as the looks' still parts): far (40 flakes, r 1–1.5, `snow` at 50%) and near (24 flakes, r 2–3, `snow` at 75%), each a tile the screen's width and 600 tall, drawn twice to wrap. Far falls at 20 units/s, near at 40; both sway together ±8 (one sine, period 5 s).
- **Rain (Rainy night):** two tiles the same way: 30 streaks each, 1.5 wide, 12 (far, 25%) and 18 long (near, 40%), `rainStreak`, slanted 12° to the left; far falls at 380 units/s, near at 560.
- **Nothing allocated per frame:** positions are computed from the game's time; tiles are drawn with a translate. It pauses with the game, keeps falling during the rooftop arrival, and runs on the menu's idle world too. It is off with reduce motion, and in the Weekly Climb (seasons never apply there).
- **On screen:** it covers the whole screen, margins included; at the top of the screen the HUD is drawn over it.

**Still parts are recorded once**, as the Phase 1 looks: a seasonal look (`SeasonalLook(look, season)`) has its own `FacadeArt` (floor image, holds tile, bare-wall patches) and its own street, rooftop, frieze and skyline pictures; only one look exists in a climb. Only the moving parts (smoke, the bulbs that chase, the pool's rings, the weather) are drawn per frame, as today, with nothing allocated.

**Status bar:** light (white icons) on a Rainy night on every building, as on the Sky Palace.

**States**
- **The menu's idle world** wears the season (ground floor, street, sky, weather).
- **The first-run tutorial** is always on Stage 1 (Summer).
- **Debug** `STAGE=2/3/4` shows each season on any building (`BUILDING=n`).

### Season identity (UI)

Each season has one icon and one tint, used on the map's season chip, the teaser's miniature, the Buildings trophies and the stage badges, so a stage has a face (as a weekly twist does).

| Season | Icon (ink) | Chip tint (35% on cream) | Badge colour |
|---|---|---|---|
| Summer | `Icons.wb_sunny_rounded` | `seasonSummer #FFE5A7` | `uiGold` |
| Autumn | `Icons.eco_rounded` | `seasonAutumn #F4CAA0` | `leafOrange #E07B2A` |
| Winter | `Icons.ac_unit_rounded` | `seasonWinter #CFE2F2` | `snowBlue #7FB6E6` |
| Rainy night | `Icons.umbrella_rounded` | `seasonRain #CDD0EA` | `rainIndigo #5B6BA8` |

Ink on every chip tint is above 9:1. The season is never told by colour alone: the chip always carries the icon and the name.

### Stage cleared

**Purpose:** "I beat the whole city!": the biggest moment in the game, then what it gave me, then the new stage, in as few taps as the building clear.

**The flow:** the Sky Palace's ROOFTOP! arrival (unchanged) → the **stage-clear celebration** → the **stage reward card** on the same screen (one tap: COLLECT) → the **building-cleared screen**, Sky Palace variant (the climb's coins, missions, the next stage teased) → NEXT STAGE → the new stage's **city map** with its welcome. The celebration and the reward come first because they are the news; the cleared screen keeps every clear ending the same way (the climb's coins always bank there), so nothing new has to be learned.

```
Full screen over the frozen rooftop, scrim
SafeArea
[CoinChip, the balance, top right, 16 margins]            (the reward's coins fly here)
[The rest, 24 side margins and 16 above the safe area's bottom, the group centred in it:]
[Rays behind the title: 12 wedges, uiGold at 20%, 320 across, turning 8°/s; they overflow the title and take no room]
[Title: OutlinedText 48 uiGold, stroke 7, centred, up to 2 lines; its text grows at most 1.3× with large text]
12 (8 compact)
[Season chip of the stage just cleared (Season identity), "Stage 1 · Summer"]
28 (20 compact)
[Reward card, laid out from the start (so nothing moves when it comes in at 1.4 s), at most the room left]
```

- **It always fits, COLLECT always on screen:** under 620 of room for the group (an iPhone SE, or large text), the card is **compact**: a 64 tile (icon 32), the tighter gaps marked above and in the card. If the card still can't fit (the largest text on the smallest phone), its content above COLLECT scrolls inside the card and COLLECT stays at the card's bottom. Checked by widget tests on 390 × 844 (iPhone 17e) and 375 × 667 at text 1× and 1.6×, with and without the ×2 button: the coins row and COLLECT, pinned together, stay on screen.

**Celebration** (t = 0 when the arrival hands over, at 2,600 ms of the arrival):

| Time | What happens |
|---|---|
| 0 | The HUD fades (150 ms); the scrim fades in (200 ms) over the rooftop scene, which stays (the weather keeps falling behind the scrim). |
| 100 ms | The title stamps in (scale 1.6→1, `elasticOut`, 600 ms) with the rays fading in behind it; **big confetti**: 80 pieces (the rooftop confetti's colours and sizes) for 2.4 s over the whole screen; `new_best`, a heavy haptic; the announcement (Copy). |
| 500 ms | The season chip fades up (8, 200 ms). |
| 1,400 ms | The **reward card** pops in under the chip (scale 0→1, `elasticOut`, 500 ms). |
| 1,700 ms | The reward's tile bursts (the shop's unlock burst: 16 gold and cream pieces, scale 1→1.12→1, 400 ms); `buy`, a medium haptic; the card's announcement (Copy). |

- **Skip:** a tap before 1,400 ms brings the card in at once.
- **Reduce motion:** no rays, no confetti, no stamp or pop: the title, chip and card fade in together (150 ms); the sounds and haptics stay.
- **Large text (1.6×):** the title grows at most 1.3×; the card goes compact and, only if it must, its content scrolls with COLLECT pinned under it (above).

**Reward card** (the `Panel`: cream, 3 px ink, radius 24, panel shadow; at most 340 wide, padding 20 / 24 top, content centred):

```
[Label ribbon overlapping the top edge by 12: uiAccent pill, 2 px ink, 13 w900 cream: "NEW GEAR" / "NEW BADGE"]
[Gear: icon tile 88 circle (64 compact), 3 px ink, the gear's tint (GEAR tab), its icon half its size, ink · Stage 4 and later: the stage badge 88 (64 compact) (TROPHIES)]
12
[Name: 26 w900 ink, 1 line, scaled down to fit: "Rocket"]
4
[Line: 15 w800 ink 70%, up to 2 lines]
4
[Caption, gear only: 13 w800 ink 60%: "Yours for good, on every building."]
                                 (everything above scrolls inside the card only if it can't fit)
16 (10 compact)
[Coins row: CoinIcon 22 + "+1,000" 20 w900 ink · the ×2 button or badge]   pinned with COLLECT
20 (14 compact)
[COLLECT: ChunkyButton big, uiAccent, full width, always on screen]
```

- **The coins row is pinned in the card's footer with COLLECT** ([[rewarded-ads]], Stage reward ×2): it never scrolls; it holds the compact ×2 Video button (a video ready when the card opens) or, for a supporter, the automatic gold ×2 badge. With the button the row is 44 tall, without it 24.

- **COLLECT** (or a tap on the scrim, or Android back: nothing is ever lost): `CoinFly` from the coins row to the balance chip (big tier), the chip counts up, then the title, chip and card fade out (200 ms) as the coins land, and the building-cleared screen comes in under the same scrim (its own sequence, as on every building).
- **The reward is saved at the roof** (Behavior: paid once per stage); the card only shows it. If the app goes to the background or is closed before COLLECT, the coins are already in the balance, the card isn't shown again, and the next menu lights the SHOP dot for the new gear.
- **Accessibility:** the title's announcement, then the card's (Copy); focus moves to COLLECT. The rays, confetti and burst are excluded.

**Building-cleared screen, Sky Palace variant** (replaces the Phase 1 stage lines and SEE THE MAP; the rest of the screen is unchanged):
- The **stage chip** stays under the score.
- The **teaser well** shows the next stage: the miniature is the next stage's Corner House in its season (the map's miniature with its season, below); the column reads "UP NEXT · Roof at 75m", then the stage and season as the name ("Stage 2 · Autumn", 17 w900 ink, one line, scaled down to 15 to fit, 2 lines only at large text), then the teaser line. The skills line under it (Copy of [[building-skills]]).
- **NEXT STAGE** (ChunkyButton big, `uiAccent`, map icon) opens the new stage's map with the welcome.
- **Home:** the menu already shows the new stage's Corner House in its season; the welcome waits for the first map open (the MAP dot).
- **Fit:** an iPhone SE at the default text size without scrolling, as the Phase 1 Sky Palace variant (the teaser well is as tall as its stage lines were).

### City map, every stage

- **The season chip replaces the subtitle** under CITY MAP: a pill 28 tall, the season's chip tint, 2 px ink, radius 14, padding 12/4: the season icon 16 ink · 6 · "Stage 2 · Autumn" 15 w900 ink. Centred, 12 above the card. Large text: it grows and scales its text down to fit the width. Screen reader: the subtitle's label (Copy), which still says the count.
- **The scene wears the season** (`CityMapPainter` takes the season):

| | Sky (top → bottom) | Sun or sky detail | Miniatures | Street | Weather in the card |
|---|---|---|---|---|---|
| Summer | `skyDay` | the sun and two clouds (Phase 1) | as Phase 1 | as Phase 1 | none |
| Autumn | Apartment Block's autumn sky `#5FA3D6 → #F3DDB8` | the sun, its glow at 40% | walls with the autumn tint; a `leafOrange` dot cluster at each building's foot | leaf dots on the sidewalk (r 2, every 23, the three leaf colours) | 5 leaves |
| Winter | Apartment Block's winter sky `#7FB3DE → #E3EEF7` | a `uiCream` sun without glow | walls with the winter tint; a `snow` band 4 tall on every roof | the sidewalk `snow` | far snow tile |
| Rainy night | `skyRainMap #2B3556 → #7A86A8` (lighter at the bottom than the world's, so the ink silhouettes of locked buildings keep 3.5:1) | no sun; two clouds in `rainCloud #4A5478` | windows `glassLit` on every second row; walls with the rain tint | `roadWet`, the path's dots still `uiCream` | far rain tile |

  The cleared flag, the marker, the padlock badges and the locked silhouettes are the same in every season (state never depends on the season's colours). The weather in the card is clipped to the card, drawn under the marker and labels, off with reduce motion.
- **The welcome** (the first time a new stage's map opens; replaces the Phase 1 "After the Sky Palace" ribbon):

| Time | What happens |
|---|---|
| 0 | The map opens (shop motion) on the new stage: its season, five locked silhouettes, scrolled to the left end; the weather starts. |
| 300 ms | The **ribbon** drops across the card's top ("Welcome to Stage {stage}!", OutlinedText 26 `uiGold` on a `uiAccent` band with 3 px ink, scale 0→1 `elasticOut` 400 ms), the game-over confetti over the card, `zone`. |
| 900 ms | **The Corner House opens:** Phase 1's unlock (the padlock shakes and pops off, the silhouette cross-fades to colour, the windows appear row by row); `buy`. |
| 1,500 ms | **The marker drops in** from above the card onto its roof (falls 60, `easeIn` 250 ms, then scale 1.15→1, 150 ms); the info line shows the Corner House; CLIMB! does one attention pulse. |
| 2,100 ms | Done. The ribbon stays while the map is open this time. |

  Skip: a tap on the scene jumps to the end. Reduce motion: the end state with 150 ms fades, sounds still play. Accessibility: the Copy's announcement.
- **No more "Stage cleared" state:** the Sky Palace is never current with a flag; every map is one stage on its way.

### Menu, every stage

- **The building button holds two lines,** so the stage fits on an iPhone SE at the default text size: the Copy's line is split at its first " · ": "Stage 2" (13 w900 cream 70%) over "Apartment Block · best 62%" (15 w800 cream, wraps only at large text). Padding 12/6 (was 12/8), so it grows by about 14; the title group's room (`_fitAboveClimber`) absorbs it (on an SE about 9 pt are left above the rails). The MAP tag stays at the right, vertically centred. The screen reader label is unchanged (Copy).
- **The world behind** wears the stage's season.

### HUD and climber, gear

**Purpose:** the HUD shows only what this player has; each piece of gear tells, at the moment it acts, that it is working.

- **While the Rocket is locked, the boost meter isn't there:** the power-up badges row moves up into its place, 8 under the coin row. Nothing stands in for it (no teaser mid-climb: the GEAR tab and the stage reward say what's coming). The right column is then two rows high instead of three: less of the sky is covered. In a Weekly Climb the meter shows as today (the rocket always works there). The Phase 1 layout returns, with no animation, once the Rocket is unlocked.
- **Spare helmet:**
  - The menu's idle climber wears the helmet once the Spare helmet is unlocked (the world shows the gear).
  - **At the climb's start** (when the first row starts moving, after the start transition), the HUD helmet badge pops in (scale 0→1.2→1, `elasticOut`, 300 ms) with `helmet_get` and a light haptic; the climber's helmet gives one shine (a `uiCream` 45% arc sweeping across it, 300 ms). Reduce motion: the badge fades in.
  - **The first climb after the unlock** also shows a toast in the mission toast slot ([[missions-and-rank]]): the ink pill, a 24 `helmet` tile with the shield icon, the Copy's line. Only once.
  - It breaks as any helmet (SAVED!, the ring, the debris); a helmet picked up afterwards works as today.
- **Glider:**
  - **Ready badge:** while a glide is left, a badge in the power-up badges row (the existing `_Badge`, no ring): `Icons.paragliding_rounded` 18 in `uiAccent`. With two glides left (Glider level 2), a 16 ink circle with "2" (11 w900 cream) at its bottom-right. Used up: the badge shrinks away (scale 1→0, 200 ms).
  - **GLIDE!** (the hit that would end the climb; t = 0 at the hit):

| Time | What happens |
|---|---|
| 0 | An 80 ms hit-stop (as the shield break). The hazard bursts into debris (as a rocket smash) and is removed. |
| 80 ms | **The wing opens** above the climber: a hang-glider wing drawn with the climber (a flat triangle 72 wide, 20 tall, `uiAccent` with two `uiCream` stripes, the climber's ink outline), unfolding (scaleX 0→1, `easeOutBack`, 150 ms). The climber takes the **Glide** pose: both hands up on the bar (±12, −38), legs together trailing (±4, 30). `glide` (the leap's whoosh, danger priority: [[settings-and-sound]]) and a medium haptic. The **GLIDE!** pop: the `PopText` style, 26, white fill, 4 px ink stroke. |
| 80–700 ms | **The glide:** the world's speed eases to 40% and back (`easeInOut`); the climber swings out and back in its own column: scale 1→1.1→1 (it comes off the wall toward the camera and returns), a sway of ±6°. |
| 700–850 ms | The wing folds (scaleX 1→0); the climber grabs the wall: the landing squash (1.1, 0.9) for 80 ms; the Climb pose. |
| 850 ms–2.35 s | **Invulnerable** for 1.5 s, shown as Second Wind's: the climber blinks at 2.5 Hz (alpha 1↔0.5) with the shield ring in cream ([[climbing-run]]); the climb goes on. |

  - The grip bar is frozen during the glide (as during the 3-2-1). A glide never happens on Out of grip or Too far to jump (Behavior), and neither does a helmet break on Too far to jump: those falls look as today, the glide or helmet kept.
  - Reduce motion: the hit-stop, the wing and the pose stay (they tell what happened); no scale or sway, the world's speed still eases.
  - Accessibility: the badge reads the Copy's label; the glide itself isn't announced (the climb carrying on says it).
- **Rocket missions:** nothing to draw (there is no rocket trophy).

### Changes to existing screens

- **Menu** ([[menu]]): the next-zone pill becomes the building button with the MAP tag (the map's entry); the world behind is the current building's. The square-button row is unchanged.
- **HUD** ([[climbing-run]]): in building climbs, the progress chip is new and the BEST chip shows a percentage; the zone banner is replaced by the milestone banners and the ROOFTOP! banner. Weekly Climb unchanged.
- **World** ([[climbing-run]], World art rules): in building climbs the facade, glass, cornice, decoration, ground floor, street and sky come from the building, and there is a rooftop and a frieze; the zone facades and altitude sky stay for the Weekly Climb. The holds and every hazard are unchanged.
- **Game over** ([[game-over-and-retry]]): in building climbs the bar goes to the roof ("Roof 60m" under the flag) and the status line says the share climbed; the building-cleared screen is a new variant of the same panel.
- **Climber** ([[climbing-run]], Climber poses): a new **Cheer** pose for the rooftop.
- **Phase 3 (stages):**
  - **World** ([[climbing-run]]): seasons over the five looks, the `Weather` layer under the hazards; the Glide pose and the wing; the menu climber wears the Spare helmet once unlocked.
  - **HUD** ([[climbing-run]]): no boost meter while the Rocket is locked (the badges move up); the Spare helmet badge pops in at the start; the Glider's ready badge.
  - **Building-cleared screen, Sky Palace:** the stage-clear celebration and reward card come first; the well teases the next stage; SEE THE MAP became NEXT STAGE; the re-clear state is gone.
  - **City map:** the season chip replaces the subtitle; the scene wears the season; the welcome replaces the "Stage 1 cleared!" ribbon; no "stage done" state.
  - **Menu** ([[menu]]): the building button has two lines (stage over building).
  - **Mission toast** ([[missions-and-rank]]): its description may take 2 lines; the Spare helmet's one-time toast uses its slot.

### New tokens and components

New `Palette` entries (every one used above):

| Token | Hex | Use |
|---|---|---|
| `facadePlaster` | `#E3926C` | Corner House wall |
| `trimWhite` | `#FBF6EC` | Corner House quoins, cornice, fascia, picket fence |
| `woodTrim` | `#A0673F` | Corner House frame accent, flower boxes |
| `roofTile` | `#C4473A` | Corner House roof tiles, porch roof |
| `roofTileDark` | `#9E352B` | tile scallops |
| `doorBlue` | `#3F6FB5` | Corner House door |
| `iron` | `#3A3A44` | fire-escape railings, water tank hoops and legs |
| `steel` | `#8FA3B5` | Office Tower mullions, spandrels, blinds, canopy, parapet |
| `steelLight` | `#C9D4DE` | Office Tower cornice and copings |
| `glassOffice` | `#22384D` | Office Tower dark glass |
| `glassCold` | `#D6ECFF` | Office Tower lit glass, far towers' windows |
| `trimGold` | `#C9962E` | gold accents, capitals, keystones, rosettes, canopy edges |
| `sandstoneDeep` | `#B8905F` | Grand Hotel fanlights, planters, rosette rings |
| `hotelRed` | `#B3262E` | hotel curtains, doorman canopy, red carpet |
| `facadePalace` | `#2C3E5A` | Sky Palace wall |
| `marble` | `#E9E3D8` | Sky Palace pillars, cornice, frieze, deck, planters |
| `glassTinted` | `#1B2A40` | Sky Palace dark glass |
| `pool` | `#3FC1D9` | infinity pool |
| `skyMorning` | `[#7EC8F0, #FFE0BF]` | Corner House sky |
| `skyAfternoon` | `[#3E92D6, #F7E2A8]` | Office Tower sky |
| `skyDusk` | `[#1F2156, #C8637C]` | Sky Palace sky |

Phase 3, seasons:

| Token | Hex | Use |
|---|---|---|
| `autumnTint` | `#D08A45` | autumn walls (12%) |
| `winterTint` | `#7F93AD` | winter walls (15%) |
| `rainTint` | `#2E3A55` | rainy-night walls (25%) |
| `skyAutumn` | five gradients: `[#8EBFD9, #FFD2A1]`, `[#5FA3D6, #F3DDB8]`, `[#5389C2, #F7CF8A]`, `[#F06A45, #FFC46A]`, `[#2A2152, #D26A62]` | autumn skies, by building |
| `skyWinter` | `[#9CC9E8, #EAF0F6]`, `[#7FB3DE, #E3EEF7]`, `[#6E9FCF, #EDE6D6]`, `[#E68A7C, #F6D9C0]`, `[#232A5E, #A8749A]` | winter skies, by building |
| `skyRainNight` | `[#141A2E, #3A4560]` | rainy-night sky, every building |
| `skyRainMap` | `[#2B3556, #7A86A8]` | rainy-night sky on the city map only |
| `leafOrange` | `#E07B2A` | leaves, autumn badge colour |
| `leafRust` | `#B5532A` | leaves, ivy |
| `leafGold` | `#E8B33A` | leaves, autumn topiaries |
| `snow` | `#F7FAFF` | snow, snowflakes, snowman |
| `snowShade` | `#CFDCEB` | snow's underline |
| `ice` | `#CDE7F5` | icicles, the frozen pool |
| `rainStreak` | `#B8C8E8` | rain streaks (at 25–40%), drops |
| `rainSheen` | `#1FFFFFFF` (white 12%) | wet sheen, puddle highlights, pool rings |
| `puddle` | `#2B3A55` | puddles |
| `roadWet` | `#34343C` | the road on a rainy night |
| `rainCloud` | `#4A5478` | clouds on the rainy-night map |
| `seasonSummer` · `seasonAutumn` · `seasonWinter` · `seasonRain` | `#FFE5A7` · `#F4CAA0` · `#CFE2F2` · `#CDD0EA` | season chip tints |
| `snowBlue` | `#7FB6E6` | winter badge colour |
| `rainIndigo` | `#5B6BA8` | rainy-night badge colour |

- **`Season`** and **`SeasonalLook`** (`building_looks.dart`): a season over a `BuildingLook` (wall tint, sky, night, stars, skyline windows, wall and flower-box decoration, street, rooftop and per-building details), its own recorded pictures; Summer returns the look itself.
- **`Weather`** component (leaves, snow and rain tiles).
- **`SeasonChip`** (`lib/ui/widgets.dart`): the season pill (map, celebration).
- **Stage-clear overlay** with the reward card (`lib/ui/`).
- **Glide** pose and the glider wing in `ClimberArt`.

- **`BuildingLook`** (with `BuildingDef`): the wall colours and pattern, glass and lit colours, curtain set, frame accent, crown, flower-box rule and colours, cornice colour, night value, sky, and the ground floor, street, rooftop and frieze painters, with each rooftop's `standHeight` per column.
- **`CityMapPainter`** in `lib/ui/`: the map scene and the miniature used by the teaser well.
- **Building button** on the menu, from existing tokens (described above).
- **Cheer** pose in `ClimberArt`.

## Screens

![Menu on the Apartment Block](buildings-and-stages-screens/01-menu-apartment-block.png)

Menu on the Apartment Block. iPhone 17 Pro Max, iOS simulator.

![City map, first visit](buildings-and-stages-screens/02-city-map-fresh.png)

City map, first visit. iPhone 17 Pro Max, iOS simulator.

![Rooftop arrival, Corner House](buildings-and-stages-screens/03-rooftop-corner-house.png)

Rooftop arrival, Corner House. iPhone 17 Pro Max, iOS simulator.

![Building cleared](buildings-and-stages-screens/04-building-cleared.png)

Building cleared. iPhone 17 Pro Max, iOS simulator.

![City map after a clear](buildings-and-stages-screens/05-city-map-after-clear.png)

City map after a clear. iPhone 17 Pro Max, iOS simulator.

![Office Tower rooftop](buildings-and-stages-screens/06-rooftop-office-tower.png)

Office Tower rooftop. iPhone 17 Pro Max, iOS simulator.

![Grand Hotel rooftop](buildings-and-stages-screens/07-rooftop-grand-hotel.png)

Grand Hotel rooftop. iPhone 17 Pro Max, iOS simulator.

![Sky Palace rooftop](buildings-and-stages-screens/08-rooftop-sky-palace.png)

Sky Palace rooftop. iPhone 17 Pro Max, iOS simulator.

![Stage 1 cleared](buildings-and-stages-screens/09-stage-cleared-sky-palace.png)

Stage 1 cleared. iPhone 17 Pro Max, iOS simulator.

![Game over after a fall](buildings-and-stages-screens/10-game-over-fall.png)

Game over after a fall. iPhone 17 Pro Max, iOS simulator.

## How to test

- Unit: building heights; pace and speed equal to the Weekly Climb's at the same height; hazards at their heights; no hazard above the roof, in the last 2 floors or below its height; the roof ends the climb as a success once; save migration from `progress_v1` without the new fields (coins and upgrades kept, building 0); clearing a building moves to the next; after the Sky Palace it stays.
- Climb the Corner House to the roof (debug `START_METERS=50`): pull-up, ROOFTOP!, bonus coins fly in, building-cleared screen, map animates, menu now shows the Apartment Block with its look.
- Fall at 30 m on the Corner House: game over shows 50%, the menu "best 50%".
- Each building (debug `BUILDING=n`) shows its facade, rooftop, street and sky, and only its hazards.
- Weekly Climb is still endless with zones and submits to the leaderboard; a main climb does not.
- Quarter banners at 25/50/75% with their coins.
- Accessibility: the map reads each building's name and state; the HUD progress is read as "42 percent climbed, 35 meters to the roof".
- Design: each building (debug `BUILDING=n`) at its ground floor (menu), mid-climb and at the roof: the three columns of cream frames read at a glance on every facade, including the Corner House plaster and the Grand Hotel sandstone, and at dusk on the Sky Palace (frames brighter than the marble pillars); no decoration looks like a hold or a hazard; a bare wall shows that building's wall pattern.
- Design: the rooftop arrival in each of the three columns (the climber lands on the rooftop's surface, in front of every prop); with reduce motion on (no confetti, no squash, banner fades).
- Design: the building-cleared screen fits an iPhone SE at the default text size without scrolling, on the longest title ("Apartment Block cleared!", 2 lines) and on the Sky Palace (stage chip and the next-stage teaser, "Stage 10 · Rainy night"); at 1.6× it scrolls.
- Design: the city map on an iPhone SE and a Pro Max: it scrolls sideways with the current building centred and the next one peeking in; every name fits in 2 lines; the three states are told apart in greyscale (flag, marker, padlock silhouette); the clear animation (flag, unlock, walk) and its skip; the Stage 1 ribbon after the Sky Palace; a locked tap shakes the padlock and shows the toast above the card's bottom, not over CLIMB!.
- Design: the menu's building button at 1.6× (wraps, the MAP tag stays right) and its dot after going Home from the building-cleared screen; the HUD progress chip never changes width while climbing.
- Regression: Weekly Climb keeps the zone facades, altitude sky, zone banners and the BEST chip in meters.

- Design, seasons: with `STAGE=2/3/4` and `BUILDING=0…4` (15 looks), at the menu, mid-climb and at the roof: the three columns of cream frames read at a glance; no leaf, snow, icicle, sheen or drop on a sill, frame, lintel or cornice or inside a column's reach; falling weather passes under every hazard, pickup, pop and the climber; nothing in the weather looks like a falling pot (check a pot thrower in each season); the rainy night's hazards are as bright as by day; a bare wall shows the season's wall. Check the contrast table's walls by eye in greyscale.
- Design, weather: reduce motion removes it (the still decoration stays); no frame drops on the oldest supported phone in Winter and Rainy night ([[smooth-play]]); the Weekly Climb has no season.
- Design, stage clear: the full flow on the Sky Palace (`STAGE=1`, `BUILDING=4`, `START_METERS`): ROOFTOP!, STAGE 1 CLEARED! with rays and confetti, the season chip, the Rocket card with its burst, COLLECT flies the coins into the balance, the cleared screen with the Autumn teaser and NEXT STAGE, the autumn map's welcome (ribbon, the Corner House opens, the marker drops). Repeat for the Spare helmet (`STAGE=2`), the Glider (`STAGE=3`) and a badge (`STAGE=4`). Skip taps at each step; reduce motion (fades only); 1.6× text on an SE (the title wraps, COLLECT reachable); backgrounding the app before COLLECT keeps the coins and lights the SHOP dot.
- Design, map and menu: the season chip in each season, at 1.6×; the rainy-night map's locked silhouettes readable; the menu's two-line building button on an SE at the default text size with "Stage 10 · Apartment Block · roof at 375m" (nothing overlaps the rails).
- Design, HUD: with the Rocket locked no meter and the badges right under the coin row; Weekly Climb shows the meter; the Spare helmet badge pops in at the start (and the one-time toast); the Glider badge, its "2", GLIDE! (hit-stop, wing, glide, blink 1.5 s) on a pigeon, a pot and a cradle; no glide on Out of grip or Too far to jump.
- Phase 3, stages: unit — stage height formula, pace and hazards by height in every stage, seasons cycle, rewards paid once, stage clear moves to Stage 2's Corner House with skills at 0 and gear kept, save migration (existing saves on Stage 1), `STAGE` debug define. Play: clear the Sky Palace (`START_METERS`), see STAGE 1 CLEARED!, the Rocket reward card, the autumn map; climb Stage 2's Corner House (75 m) in autumn; check winter and rainy night looks with `STAGE=3` / `STAGE=4`.

---

## Context for agents

- **Two modes of the same climb:** `building` (finite, the default) and `endless` (the Weekly Climb). Keep the endless code paths (zones, `kZones`, zone coins, zone hazards by altitude) for the weekly; the building mode takes its pace and hazards from the endless course by the height on the building (`BuildingCourse` delegates to `EndlessCourse`), and its roof, long gaps and look from the building.
- Phase 2 ([[building-skills]]) adds Stamina, which ends a climb when empty, and long gaps that need Strength; Phase 3 adds stages, stage rewards and moves missions, trophies and leaderboards to buildings. Leave clear seams for them: a `BuildingDef` with its height and look; a `StageDef` holding buildings and a season.
- **Holds are the same on every building, on purpose:** only the wall, glass, cornice and decoration change. A cream frame must always mean "you can hold here"; never colour the frames, lintels or sills per building, and never add decoration that is cream inside a column, outlined, or shaped like a hazard.
- **The map scrolls sideways on purpose:** five slots wide enough for the names at the 13 pt minimum don't fit any phone width.
- **MAP lives on the menu's building button, not in the square-button row:** a fifth 72-wide tile doesn't fit an iPhone SE without shrinking labels under 13 pt.
- **Code map:** `lib/game/buildings.dart` (`BuildingDef`, `StageDef`, `kStage1`), `lib/game/course.dart` (`ClimbCourse`: `EndlessCourse` for the Weekly Climb, `BuildingCourse` for a building; the spawner and the game read pace, hazards and roof only through it), `lib/game/components/building_looks.dart` (the five looks: `FacadeStyle`, sky, night, street, frieze, skyline, rooftop, `standHeight`), `lib/ui/city_map.dart` (the map screen, `CityMapPainter`, `BuildingMiniature`). Stage 2 is a new `StageDef` in `kStages`; a sixth look is a new `BuildingStyle` and its `BuildingLook`.
- **Zones only in the Weekly Climb:** a building climb keeps `RunStats.zoneIndex` at 0, so zone missions, zone trophies and the free Astronaut count only there; height trophies above 800m are reachable only there too until Phase 3. Gust and neon missions are still gated by the best zone reached.
- **Tests that are about the climb itself** (zones, top speed, heights above any roof) climb `EndlessCourse` (`startRun(on: endless)` in the test harness); the settled test player climbs the Sky Palace so a test climb has room under the roof. Store screenshots climb the endless building too.
- **The rooftop arrival** is `GameStatus.rooftop`: every input but the tap-to-skip (after the landing) is ignored; going to the background on the rooftop finishes the climb as cleared, the roof bonus paid.
- **Seasons never touch the holds:** the cornice is a hold too (a long gap breaks it), so the Behavior's "leaves on sills" and "snow caps on cornices" became leaves in the flower boxes and up the pillars, icicles under the cornice in the side spans, and snow on rooftops and the street. Don't add season art on a sill, a cornice or inside a column's reach.
- **Season art lives in two places:** what every building shares (wall tint, sky, night, side decoration, flower boxes, street and rooftop overlays) in `SeasonalLook`; each building's own details (pumpkin, snowman, bulbs, frozen pool, rain rings, reflections, the cat on the step) in its look, which knows its season (`BuildingLook.of(style, season)`, one instance each so its pictures are recorded once). The ivy is drawn only in the two side spans that hold a pillar (`sideDecorOnPillars`).
- **Weather draws under the hazards** so it can never hide one; keep it under them and keep every piece small, drifting and unoutlined so it never reads as a falling pot.
- **The stage reward comes before the cleared screen:** the stage is the news; the cleared screen then banks the climb's coins as on every building. The reward is saved at the roof, so closing the app on the card loses nothing.
- **The menu's building button has two lines** because "Stage {n} · {building} · …" doesn't fit one line on an SE at 15 pt.
- **Decisions:** 2026-12-21, founder: building climbs use the old pace and hazard heights; grip and long gaps softened.
- **Pace and hazards by the height on the building, not per building.** The per-building pace (0.4 → 1.0 squeezed under the Sky Palace's roof), hazards from 20% of each building and one building earlier per stage, space junk from Stage 2 and the stage speed steps made the climb far harder than the endless one; they were removed. A building is never harder than the Weekly Climb at the same height; stages are harder only by being taller. Don't add per-building or per-stage pace back without the founder.
- **The first two buildings of Stage 1 have no pigeons and no cradles**, and the Corner House no bare wall: they start below those hazards' heights, as the endless climb's first 150 m always did. The tutorial teaches the jump and the duck with its own rows.
- **Pacing of the stages** (`dart run tool/pacing_sim.dart`, 400 simulated players, seed 2026, coins and stage rewards carried over; owned Spare helmet and Glider each forgive one fall per climb; the Rocket isn't simulated, so it errs slow). Targets per building as in [[building-skills]]:

  | Stage | Corner House | Apartment Block | Office Tower | Grand Hotel | Sky Palace | Climbs (≈ 23) | Minutes |
  |---|---|---|---|---|---|---|---|
  | 1 | 2.1 | 3.6 | 4.2 | 5.7 | 8.1 | 24 | 24 |
  | 2 | 2.1 | 2.2 | 4.0 | 6.3 | 9.9 | 24 | 28 |
  | 3 | 2.0 | 2.0 | 3.3 | 4.6 | 5.8 | 18 | 25 |

  Stage 3 is quicker on purpose: the Spare helmet from clearing Stage 2 forgives a hit every climb, and the gear doing its job is the reward. Retune `kStage*`, the skill prices and the grip in `config.dart` only if real players say otherwise.
- **The Weekly Climb keeps its layouts:** the rocket always works there at the levels bought, the Spare helmet and Glider apply as everywhere, and none of it draws a random number (the fingerprint test). A locked Rocket turns a rocket power-up into a helmet with the same draw, so building layouts don't shift either.
- Related: [[climbing-run]], [[zone-hazards]], [[menu]], [[game-over-and-retry]], [[weekly-climb]], [[missions-and-rank]], [[achievements]], [[leaderboards]].

![Stage reward card, the Rocket, COLLECT on screen](buildings-and-stages-screens/11-reward-card-collect-visible-17e.png)

Stage reward card, the Rocket, COLLECT on screen. iPhone 17e, iOS simulator.

![Stage reward card](buildings-and-stages-screens/12-reward-card-collect-visible-pro-max.png)

Stage reward card. iPhone 17 Pro Max, iOS simulator.

![Sky Palace cleared, Stage 2 up next](buildings-and-stages-screens/13-cleared-sky-palace-stage2-teaser.png)

Sky Palace cleared, Stage 2 up next. iPhone 17e, iOS simulator.

![City map welcome to Stage 2, Autumn](buildings-and-stages-screens/14-stage2-map-welcome-autumn.png)

City map welcome to Stage 2, Autumn. iPhone 17e, iOS simulator.

![Menu on Stage 2 after closing the app on the reward card](buildings-and-stages-screens/15-menu-stage2-autumn-after-kill.png)

Menu on Stage 2 after closing the app on the reward card. iPhone 17e, iOS simulator.

![GEAR tab with locked cards](buildings-and-stages-screens/16-shop-gear-locked-cards.png)

GEAR tab with locked cards. iPhone 17e, iOS simulator.

![GEAR tab, the Rocket owned and NEW](buildings-and-stages-screens/17-shop-gear-rocket-owned-new.png)

GEAR tab, the Rocket owned and NEW. iPhone 17e, iOS simulator.

![Winter, the Spare helmet toast](buildings-and-stages-screens/18-winter-spare-helmet-toast.png)

Winter, the Spare helmet toast. iPhone 17e, iOS simulator.

![Winter climb with the helmet badge and icicles](buildings-and-stages-screens/19-winter-climb-helmet-badge-icicles.png)

Winter climb with the helmet badge and icicles. iPhone 17e, iOS simulator.

![Menu on Stage 3, Winter](buildings-and-stages-screens/20-menu-winter-stage3.png)

Menu on Stage 3, Winter. iPhone 17e, iOS simulator.

![Rainy night climb, Stage 4](buildings-and-stages-screens/21-rainy-night-climb-stage4.png)

Rainy night climb, Stage 4. iPhone 17e, iOS simulator.

![Menu on Stage 4, Rainy night](buildings-and-stages-screens/22-menu-rainy-night-stage4.png)

Menu on Stage 4, Rainy night. iPhone 17e, iOS simulator.

![Office Tower cleared on Stage 4](buildings-and-stages-screens/23-office-tower-cleared-stage4.png)

Office Tower cleared on Stage 4. iPhone 17e, iOS simulator.

![Stage 1 climb, no Rocket meter](buildings-and-stages-screens/24-stage1-climb-no-rocket-meter.png)

Stage 1 climb, no Rocket meter. iPhone 17e, iOS simulator.

![Weekly Climb on Stage 1 with the Rocket meter](buildings-and-stages-screens/25-weekly-climb-stage1-rocket-meter.png)

Weekly Climb on Stage 1 with the Rocket meter. iPhone 17e, iOS simulator.

![Tutorial row 5, coins fill the grip](buildings-and-stages-screens/26-tutorial-grip-row-gold-ring.png)

Tutorial row 5, coins fill the grip. iPhone 17e, iOS simulator.

![Scores, MY BEST rows with building and stage](buildings-and-stages-screens/27-scores-three-line-rows-17e.png)

Scores, MY BEST rows with building and stage. iPhone 17e, iOS simulator.

![Stage reward card at the largest text size](buildings-and-stages-screens/28-reward-card-largest-text-17e.png)

Stage reward card at the largest text size. iPhone 17e, iOS simulator.
