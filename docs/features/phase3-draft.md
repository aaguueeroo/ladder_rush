### Stages (Phase 3) — goes into buildings-and-stages Behavior

**Stage clear.** Clearing the Sky Palace clears the stage: after the ROOFTOP! arrival, a **STAGE {n} CLEARED!** celebration (big confetti, the `rank_up` sound, a heavy haptic), then the **stage reward** card, then the map of the next stage, starting at its Corner House. Skills start again as on any new building; gear is kept.

**Stage rewards** (once per stage):
| Stage cleared | Reward |
|---|---|
| 1 | **Rocket** unlocked (gear), + 1,000 coins |
| 2 | **Spare helmet** unlocked (gear): every climb starts with a helmet, + 2,000 coins |
| 3 | **Glider** unlocked (gear): once per climb, a fall (not out of grip, not too far to jump) turns into a glide back to the wall, like a free Second Wind with 1 s invulnerability, + 3,000 coins |
| 4 and later | 1,000 × stage coins and a stage badge in TROPHIES ("Stage 5") |

**Stages after the first.** The same five buildings, in a new season (looks keep their shapes; the palette, sky and street details change): Stage 2 autumn (orange leaves, warm sky), Stage 3 winter (snow on sills, rooftops and street, cold sky), Stage 4 rain at night (wet sheen, puddles, a dark sky), then the cycle repeats from autumn with the stage number shown. Colours from new Palette entries; holds keep their contrast.
- **Taller:** height × (1 + 0.25 × (stage − 1)), capped at × 2.5 (Stage 2: 75, 188, 375, 625, 1,000 m).
- **Faster:** start and roof difficulty + 0.08 × (stage − 1), capped at 1.0, and above 1.0 the slow creep of the endless climb applies (an extra 4% top speed per stage, capped at `kMaxClimbSpeed`).
- **More hazards:** each building's hazard list starts one building earlier per stage (Stage 2 Corner House has pigeons and the cradle…), and Space junk joins the Grand Hotel and Sky Palace from Stage 2.
- **Prices:** skill prices × (1 + 0.5 × (stage − 1)), and coins per climb grow with the height, so the pace per building stays near Phase 2's targets (the pacing sim covers Stage 2 and 3).
- The map shows the stage number and its season.

**Save:** `stage` (1…), the stage rewards claimed. A save that cleared Stage 1 before this version… (none exist: Stage 2 comes with this version).

### Gear (Phase 3) — shop spec
GEAR tab (was UPGRADES), kept for ever:
- **Rocket** (locked until Stage 1 is cleared: a padlock card "Clear Stage 1 to unlock"). While locked: no boost meter in the HUD, coins don't charge it, rocket missions and the rocket trophy aren't offered / are weekly-only. Rocket time and Rocket recharge (the old Rocket fuel) cards appear once unlocked. Existing players who bought Rocket levels keep them; they apply once unlocked.
- **Magnet time**, **Lucky finds**: as today, from the start.
- **Spare helmet** (from Stage 2): a card that upgrades it: 1 → 2 helmets? No: levels raise the helmet's grace after a hit (1.2 → 2.2 s) — keep simple: no levels, just "Unlocked".
- **Glider** (from Stage 3): levels: glides per climb 1 → 2 (level 1, 6,000 coins).
- Locked gear shows what unlocks it.
- Weekly Climb: all gear applies (rocket included only once unlocked) — the weekly stays "same building for everyone", gear is the player's own.

### Meta (Phase 3)
- Missions: "Reach a zone you've never reached" → "Clear a building" (building-mode only) and "Reach {n}% of the building in one climb"; height mission stays capped; rocket missions only once unlocked; new "Clear the {building}" while one is current.
- Achievements: zone group → "Buildings": clear the Corner House … Sky Palace (same coins as the zones), "Clear Stage 1/2/3"; height trophies above 800 m stay weekly-only.
- Leaderboards: world leaderboard keeps weekly endless; MY BEST shows main climbs as "{building} · {n} m"; a second optional platform leaderboard "Highest stage" (stage×5 + buildings cleared) if an ID is configured.
- Menu: "Stage 2 · Apartment Block · best 62%".
