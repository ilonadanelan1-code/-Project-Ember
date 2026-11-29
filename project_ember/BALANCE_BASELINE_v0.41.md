# Project Ember v0.41 — Campaign balance baseline

## Test setup

- Engine: Godot 4.7.2 stable, official CI runner.
- World generation version: 3.
- Deterministic world seed: 842173.
- AI kingdoms: 9 stable slots in every scenario.
- Matrix: 3 world sizes × 3 difficulty presets at 80 turns, plus 4 matched 180-turn Standard-difficulty seeds for each world size (21 scenarios total).
- Requested total: 2,880 turns. Actual simulated total: 2,812 turns because two compact-world Standard scenarios ended by legitimate AI victories at turns 142 and 150.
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

## 180-turn Standard-difficulty comparison — four matched seeds

The extended comparison uses the same four seeds (842173, 1, 17, 1902407) on compact, standard and large worlds.

| World | Seed | Played turns | End state | Winner / arcane progress | AI cities | AI field units | AI garrison | Leyline nexuses | Cleared nexuses |
|---|---:|---:|---|---|---:|---:|---:|---:|---|
| Compact (72) | 842173 | 150 | AI magic victory | Forest Throne (ID 5), 120 | 19 | 88 | 28 | 2 | 1 (ID 5) |
| Compact (72) | 1 | 180 | Ongoing | — | 27 | 107 | 36 | 2 | 0 |
| Compact (72) | 17 | 142 | AI magic victory | Western March (ID 3), 120 | 21 | 99 | 30 | 5 | 1 (ID 3) |
| Compact (72) | 1902407 | 180 | Ongoing | — | 22 | 94 | 31 | 2 | 0 |
| Standard (81) | 842173 | 180 | Ongoing | — | 24 | 88 | 33 | 2 | 0 |
| Standard (81) | 1 | 180 | Ongoing | — | 30 | 117 | 39 | 3 | 0 |
| Standard (81) | 17 | 180 | Ongoing | ID 1 led at 40 | 27 | 107 | 36 | 5 | 1 (ID 1) |
| Standard (81) | 1902407 | 180 | Ongoing | — | 23 | 91 | 32 | 2 | 0 |
| Large (89) | 842173 | 180 | Ongoing | — | 24 | 96 | 33 | 2 | 0 |
| Large (89) | 1 | 180 | Ongoing | — | 30 | 118 | 39 | 3 | 0 |
| Large (89) | 17 | 180 | Ongoing | — | 26 | 110 | 35 | 5 | 1 (ID 1) |
| Large (89) | 1902407 | 180 | Ongoing | — | 24 | 91 | 33 | 2 | 0 |

Compact worlds produced AI magical ascension in 2/4 seeds (turns 142 and 150). Standard and large worlds produced no victory in these four seeds by turn 180. One standard-world and one large-world scenario had an AI at 40 arcane progress and one cleared nexus; neither approached the 120-point threshold.

The signal is now repeatable across two compact seeds, but this is still a small sample. It supports a targeted investigation of leyline availability/placement on compact maps, not an arbitrary global increase to the 120-point victory threshold. No gameplay coefficients were changed.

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

The compact world reaches AI magic ascension in 2/4 matched seeds, while standard and large worlds do not reach victory by turn 180 in any of the four seeds. This supports investigating compact-world leyline placement/availability. It is not enough evidence to change the global victory threshold or broadly nerf the compact-world profile.

Recommended next balance experiment: inspect compact-world nexus generation density and placement rules, then repeat with at least four more matched seeds. Prefer a map-size-specific objective distribution fix over a global victory threshold change. Keep the existing 120-point victory threshold unchanged until then.
