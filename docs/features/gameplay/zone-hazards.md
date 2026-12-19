---
type: feature
project: Ladder Rush
tags: [feature, project/ladder-rush]
status: in-progress
updated: 2026-12-19
---

# Zone hazards

## Behavior

Each altitude zone after STREET brings **one new hazard**, so climbing higher feels new, not just faster. A zone's hazard appears from its start height and keeps appearing higher up (mixed with the earlier ones). The first time a player meets one, a small hint pill names it (first 3 meetings only, like the tutorial coaching).

| Zone | From | Hazard | How it works | How to beat it |
|---|---|---|---|---|
| DOWNTOWN | 150 m | **Window-washer cradle** | a platform on two ropes, one ladder wide, sliding slowly sideways across the facade (90 u/s), reversing at the edges; blocks the ladder it's over | change ladder around it; it never moves faster than a lane change |
| SKYLINE | 400 m | **Gust** | leaves streak across one side of the screen for 0.9 s (warning), then the wind pushes the climber one ladder toward the other side, unless already at that edge | swipe against it during the warning: the climber leans in and holds; or use the push |
| SUNSET HEIGHTS | 900 m | **Neon sign** | a sign on two ladders that flickers on and off (on 0.8 s, off 0.8 s); it hurts only when lit | pass it while it's dark, or change to the free ladder |
| NIGHT TOWER | 1,600 m | **Power line** | a cable across all three ladders at hand height, with sparks | jump over it (like missing rungs on all ladders, but shown as a cable) |
| STRATOSPHERE | 2,600 m | **Space junk** | a falling satellite part with a shadow ring on the target ladder 1.0 s before it arrives (time-to-impact, like the pot) | change ladder |

- Fairness rules from the spawner still hold: never all three ladders blocked in a row, and every hazard is warned at least **0.85 s** ahead at top speed.
- A gust never pushes the climber into a hazard less than 1 floor away (it's skipped then).
- New hazards count as "dodges" for close calls and missions; new mission types: "Ride out 3 gusts", "Pass 5 neon signs while they're dark".
- Each hazard has its own fall cause and stats line.

## How to test

- Unit tests: the spawner only places a zone's hazard at or above the zone start; fairness tests with the new hazards; the gust never pushes into a hazard closer than 1 floor; space junk warning ≥ 0.85 s at 760 u/s.
- `START_METERS` at each zone start: the hazard appears, its hint shows, it can be beaten as described.

---

## Context for agents

- New `SpawnKind`s and entities in `lib/game/components/obstacles.dart` (or one file per hazard if it grows), drawn with the ink-outline + shadow hazard style, static paints.
