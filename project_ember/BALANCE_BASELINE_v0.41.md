# Project Ember v0.41 — Campaign balance baseline

## Test setup

- Engine: Godot 4.7.2 stable, official CI runner.
- World generation version: 3.
- Deterministic world seed: 842173.
- AI kingdoms: 9 stable slots in every scenario.
- Matrix: 3 world sizes × 3 difficulty presets at 80 turns, plus 8 matched 180-turn Standard-difficulty seeds for each world size (33 scenarios total).
- Requested total: 5,040 turns. Actual simulated total: 4,780 turns because seven campaigns ended early with legitimate AI magical ascensions.
- No campaign balance constants were modified for this baseline.

## 80-turn comparison

| World | Difficulty | AI cities | Realms expanded | AI field units | AI food | AI gold | Player food | Player gold |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Compact (72) | Story | 9 | 0 | 36 | 5,612 | 217 | 10 | 380 |
| Compact (72) | Standard | 9 | 0 | 42 | 9,710 | 209 | 0 | 360 |
| Compact (72) | Veteran | 9 | 0 | 51 | 11,919 | 220 | 0 | 320 |
| Standard (81) | Story | 10 | 1 | 35 | 5,276 | 169 | 10 | 360 |
| Standard (81) | Standard | 9 | 0 | 44 | 9,707 | 218 | 0 | 360 |
| Standard (81) | Veteran | 10 | 1 | 56 | 11,794 | 300 | 0 | 320 |
| Large (89) | Story | 9 | 0 | 35 | 5,263 | 174 | 10 | 400 |
| Large (89) | Standard | 9 | 0 | 44 | 9,759 | 291 | 0 | 360 |
| Large (89) | Veteran | 9 | 0 | 53 | 11,927 | 239 | 0 | 320 |

The AI economy and field-force metrics separate consistently by difficulty at this horizon. On the standard map, Veteran has 56 field units versus 44 on Standard and 35 on Story. Story has lower AI food/gold stores and the player's +10 food reserve remains visible at turn 80.

## 180-turn Standard-difficulty comparison — eight matched seeds

The extended comparison uses the same eight seeds (842173, 1, 17, 1902407, 3, 42, 314159, 27182818) on compact, standard and large worlds.

| World | Seed | Played turns | End state | Winner / arcane progress | AI cities | AI field units | AI garrison | Leyline nexuses | Cleared nexuses |
|---|---:|---:|---|---|---:|---:|---:|---:|---|
| Compact (72) | 842173 | 150 | AI magic victory | Forest Throne (ID 5), 120 | 19 | 88 | 28 | 2 | 1 (ID 5) |
| Compact (72) | 1 | 180 | Ongoing | — | 27 | 107 | 36 | 2 | 0 |
| Compact (72) | 17 | 142 | AI magic victory | Western March (ID 3), 120 | 21 | 99 | 30 | 5 | 1 (ID 3) |
| Compact (72) | 1902407 | 180 | Ongoing | — | 22 | 94 | 31 | 2 | 0 |
| Compact (72) | 3 | 180 | Ongoing | — | 20 | 70 | 29 | 2 | 0 |
| Compact (72) | 42 | 180 | Ongoing | — | 25 | 103 | 34 | 2 | 0 |
| Compact (72) | 314159 | 124 | AI magic victory | Scarlet Sails (ID 0), 120 | 12 | 65 | 21 | 6 | 1 (ID 0) |
| Compact (72) | 27182818 | 172 | AI magic victory | Scarlet Sails (ID 0), 120 | 23 | 84 | 32 | 5 | 2 (IDs 0, 3) |
| Standard (81) | 842173 | 180 | Ongoing | — | 24 | 88 | 33 | 2 | 0 |
| Standard (81) | 1 | 180 | Ongoing | — | 30 | 117 | 39 | 3 | 0 |
| Standard (81) | 17 | 180 | Ongoing | ID 1 led at 40 | 27 | 107 | 36 | 5 | 1 (ID 1) |
| Standard (81) | 1902407 | 180 | Ongoing | — | 23 | 91 | 32 | 2 | 0 |
| Standard (81) | 3 | 180 | Ongoing | — | 21 | 84 | 30 | 2 | 0 |
| Standard (81) | 42 | 180 | Ongoing | — | 25 | 102 | 34 | 2 | 0 |
| Standard (81) | 314159 | 124 | AI magic victory | Scarlet Sails (ID 0), 120 | 14 | 71 | 23 | 4 | 1 (ID 0) |
| Standard (81) | 27182818 | 164 | AI magic victory | Western March (ID 3), 120 | 24 | 107 | 33 | 4 | 2 (IDs 0, 3) |
| Large (89) | 842173 | 180 | Ongoing | — | 24 | 96 | 33 | 2 | 0 |
| Large (89) | 1 | 180 | Ongoing | — | 30 | 118 | 39 | 3 | 0 |
| Large (89) | 17 | 180 | Ongoing | — | 26 | 110 | 35 | 5 | 1 (ID 1) |
| Large (89) | 1902407 | 180 | Ongoing | — | 24 | 91 | 33 | 2 | 0 |
| Large (89) | 3 | 180 | Ongoing | — | 20 | 83 | 29 | 2 | 0 |
| Large (89) | 42 | 180 | Ongoing | — | 25 | 102 | 34 | 4 | 0 |
| Large (89) | 314159 | 124 | AI magic victory | Scarlet Sails (ID 0), 120 | 13 | 67 | 22 | 4 | 1 (ID 0) |
| Large (89) | 27182818 | 180 | Ongoing | ID 6 led at 96 | 26 | 110 | 35 | 4 | 1 (ID 6) |

AI magical ascension occurred in 4/8 compact-world seeds (turns 124, 142, 150 and 172), 2/8 standard-world seeds (turns 124 and 164), and 1/8 large-world seeds (turn 124). The same seed 314159 won at turn 124 on all three map sizes; seed 27182818 won on compact and standard but not large by turn 180.

The higher compact-world win frequency is now measurable over eight matched seeds. It is not explained by a higher average nexus count: the eight-seed placement diagnostic found 3.25 / 3.00 / 3.25 nexuses per map on compact / standard / large worlds. Instead, nexus sites are closer to the AI capitals on smaller maps. No global victory threshold or gameplay coefficients were changed.

## Leyline placement diagnostic — 24 matched generator cases

The new Godot smoke test generated all 72 allowed points of interest for each of 24 combinations (8 seeds × 3 world sizes), for 1,728 points and 76 leyline nexuses total. Every case retained at least two nexuses, kept locations inside the active world, and respected uniqueness and five-hex minimum spacing (97/97 checks passed).

| World | Average nexuses per map | Mean distance from a nexus to its nearest AI capital | Closest observed nexus-to-capital distance |
|---|---:|---:|---:|
| Compact (72) | 3.25 | 19.4 hexes | 3 hexes |
| Standard (81) | 3.00 | 25.7 hexes | 8 hexes |
| Large (89) | 3.25 | 29.0 hexes | 14 hexes |

The location catalog caps every map at 72 POIs while the kingdom capital coordinates are scaled with the active map radius. The nexus candidate coordinates are not scaled with those capitals. This is consistent with the shorter capital-to-nexus distances and the higher compact-world magical-win frequency. It points to size-aware objective placement as the next balance experiment; it does not justify changing the global 120-point threshold.

## Invariants and CI results

Across all 33 campaign scenarios:

- All 9 AI kingdom slots remained present.
- No living AI kingdom was left without a city.
- Player and AI armies, cities and outposts stayed inside the selected active world radius.
- Field army and city-garrison capacity limits were respected.
- Resource balances and force counts remained non-negative.

Latest GitHub Actions run: [Run 46218234765](https://github.com/ilonadanelan1-code/-Project-Ember/actions/runs/46218234765).

- Static QA: 302/302 passed.
- Campaign balance simulation: 235/235 passed across 33 scenarios and 4,780 actual turns.
- Leyline placement diagnostic: 97/97 passed across 24 generator cases.
- Full smoke suite: 50 passed / 0 failed / 50 total.
- Visual asset validation: 145/145 passed.
- Complete playable Godot ZIP assembled and uploaded as a GitHub Actions artifact.

## Interpretation and follow-up

The current difficulty coefficients are measurably distinct and pass the campaign invariants. No coefficients were changed for this baseline.

Across eight matched seeds, magic victories were observed on all three map sizes, but became more frequent as the world shrank (4/8, 2/8 and 1/8). The generator diagnostic shows comparable nexus counts but progressively shorter distances to AI capitals on smaller maps. Keep the existing 120-point victory threshold unchanged.

Recommended next balance experiment: make neutral objective placement relative to the selected world size and scaled capital layout, then rerun the same deterministic 8-seed matrix. Do not change global magic-victory power or economy coefficients unless the size-aware placement experiment shows that it is still necessary.
