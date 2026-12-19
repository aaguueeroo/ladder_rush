---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Achievements

## Behavior

Long-term goals that last beyond missions, shown in a **TROPHIES** screen (from the menu's Scores dialog and from Settings → Stats) and mirrored to Game Center / Play Games achievements when they are configured.

- **24 achievements** in 4 groups, each with a coin reward (paid once, when unlocked):
  - **Height:** reach 100 m (50), 250 m (100), 500 m (200), 1,000 m (400), 2,000 m (800), 3,000 m (1,500).
  - **Zones:** reach DOWNTOWN (50), SKYLINE (100), SUNSET HEIGHTS (200), NIGHT TOWER (400), STRATOSPHERE (800).
  - **Skill:** 10 close calls in one climb (200), a ×5 combo (300), 500 m without a helmet (300), 1,000 m without picking up a power-up (500), duck 100 pigeons in total (200), jump 250 gaps in total (200).
  - **Dedication:** 10 climbs (50), 100 climbs (300), a 7-day daily streak (300), Rank 10 (500), own every coin climber (1,000), collect 10,000 coins in total (500), max an upgrade (300).
- Unlocking mid-climb: a small toast like the mission toast ("Trophy: Night owl"), and the coins go to the climb's breakdown under "Trophies".
- The TROPHIES screen: a grid of badges, locked ones as silhouettes with their goal and progress bar, unlocked ones in colour with the date.
- Achievements already earned by past progress (best height, rank, stats) unlock on first launch after the update, with one summary popup ("You already earned 6 trophies!") and their coins.
- Platform achievements: IDs in `lib/services/game_services_config.dart`; reported when signed in, with progress for the "in total" ones; empty IDs skip reporting.

## How to test

- Unit tests: each achievement's condition from RunStats / progress; paid once; backfill on update; platform report skipped without IDs.
- Simulator: `START_METERS=990` → cross 1,000 m → toast and coins; TROPHIES shows it unlocked with the date.

---

## Context for agents

- Pure Dart `lib/game/achievements.dart` (definitions + evaluator over `Progress` and `RunStats`); state in the progress store.
