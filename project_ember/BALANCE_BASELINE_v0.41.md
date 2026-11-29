# Project Ember v0.41 — Campaign balance baseline

## Test setup

- Engine: Godot 4.7.2 stable, official CI runner.
- World generation version: 3.
- Deterministic world seed: 842173.
- AI kingdoms: 9 stable slots in every scenario.
- Matrix: 3 world sizes × 3 difficulty presets at 80 turns, plus an additional 180-turn Standard-difficulty scenario for each world size.
- Requested total: 1,260 turns. Actual simulated total: 1,230 turns because the compact-world Standard scenario ended by a legitimate AI victory at turn 150.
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

## 180-turn Standard-difficulty comparison

| World | Played turns | End state | Winner | AI cities | Expanded realms | AI field units | AI garrison units | AI food | AI gold |
|---|---:|---|---|---:|---:|---:|---:|---:|---:|
| Compact (72) | 150 | AI magic victory | Forest Throne (ID 5) | 19 | 5 | 88 | 28 | 26,189 | 393 |
| Standard (81) | 180 | Ongoing | — | 24 | 6 | 88 | 33 | 37,566 | 1,748 |
| Large (89) | 180 | Ongoing | — | 24 | 6 | 96 | 33 | 37,225 | 1,685 |

The compact world ended at turn 150 with `opponent_magic_ascension`. This is a legitimate victory state, not a cityless-realm, map-boundary or capacity failure. The standard and large worlds both reached turn 180 without a winner.

## Invariants and CI results

Across all 12 scenarios:

- All 9 AI kingdom slots remained present.
- No living AI kingdom was left without a city.
- Player and AI armies, cities and outposts stayed inside the selected active world radius.
- Field army and city-garrison capacity limits were respected.
- Resource balances and force counts remained non-negative.

Latest GitHub Actions run: [Run 46212630212](https://github.com/ilonadanelan1-code/-Project-Ember/actions/runs/46212630212).

- Static QA: 302/302 passed.
- Campaign balance simulation: 86 checks passed.
- Full smoke suite: 49 passed / 0 failed / 49 total.
- Visual asset validation: 147/147 passed.

## Interpretation and follow-up

The current difficulty coefficients are measurably distinct and pass the campaign invariants. No coefficients were changed for this baseline.

The compact world reaches AI magic ascension earlier than the other two maps in this single deterministic run. The likely design pressure is shorter travel between magical race objectives, but this run does not capture per-kingdom nexus ownership/progress histories or multiple seeds. It is not enough evidence to change the victory threshold or to nerf the compact-world profile.

Recommended next balance experiment: repeat the compact Standard 180-turn scenario over at least three additional fixed seeds and log per-kingdom arcane progress plus controlled leyline nexuses. Only tune race-objective placement or power if the early-victory tendency reproduces. Keep the existing 120-point victory threshold unchanged until then.
