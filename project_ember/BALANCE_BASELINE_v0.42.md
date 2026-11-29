# Project Ember v0.42-rc1 — Leyline placement and arcane victory diagnostics

## Test setup

- Engine: Godot 4.7.2 stable.
- World generation version: 4 for the after cohort; the before cohort is pinned to v3.
- Difficulty: Standard. Requested horizon: 180 turns per campaign.
- Map profiles: compact radius 72, standard radius 81, large radius 89.
- Seeds: sixteen total — the original eight matched seeds plus eight held-out validation seeds.
- Matrix: 16 seeds × 3 map sizes = 48 campaigns per cohort.
- No magic-victory or income constants were changed for this experiment.
- The player is passive in these simulations. Results measure AI-vs-AI pacing without active player interference.

## Combined sixteen-seed result

| Map | v0.41 before (v3) | v0.42 after (v4, 0.20) | v0.42 share | Revised target | Status |
|---|---:|---:|---:|---:|---|
| Compact (72) | 9/16 | 6/16 | 37.5% | no more than 5/16 (~31.25%) | One victory above target |
| Standard (81) | 9/16 | 3/16 | 18.75% | at least 1/16 | Met |
| Large (89) | 5/16 | 1/16 | 6.25% | Non-zero not required | Magic victory remains possible |

Across the three sizes the number of AI magical victories fell from 23/48 to 10/48. The compact result is close but does not yet satisfy the revised upper bound. Because the player did not actively contest nodes, an actual campaign may suppress more of these AI victories; that effect is not quantified.

## Candidate availability and selected clearance

The placement rule measures hex distance to the nearest of ten capitals: nine scaled AI capitals plus the player capital.

The selected formula is: minimum distance = ceil(active world radius × 0.20).

| Map | Radius | Minimum distance |
|---|---:|---:|
| Compact | 72 | 15 hexes |
| Standard | 81 | 17 hexes |
| Large | 89 | 18 hexes |

The candidate-capacity test considered the existing deterministic POI pool across sixteen seeds. The smallest number of eligible cells seen for each coefficient was:

| Coefficient | Compact | Standard | Large |
|---:|---:|---:|---:|
| 0.15 | 49 | 49 | 51 |
| 0.20 | 34 | 41 | 41 |
| 0.25 | 29 | 30 | 30 |

All values remain well above the minimum of two required nexus positions. The reserve placement path scans deterministic passable land cells if normal promotion yields fewer than two nodes; it preserves the same clearance threshold, minimum five-hex POI spacing, the first four protected local POIs and the maximum of 72 locations.

## Arcane sources at AI magic victory

Ten AI magical victories occurred in the v0.42 / 0.20 sixteen-seed run.

- Every winner owned exactly one leyline nexus at the victory snapshot: +4 arcane power per turn.
- Three of the ten winners also had one arcane conduit: +2 per turn.
- Six of the ten winners received +1 per turn from their dominant affinity.
- Recorded raw source totals were 4–7 arcane power per turn; the mean was 5.2. The global maximum of 18 was never reached in these victory snapshots.

| Map | Victories | Nexus nodes per winner | Victories with a conduit | Victories with affinity power | Mean raw power / turn |
|---|---:|---:|---:|---:|---:|
| Compact | 6 | 1 | 1/6 | 3/6 | 4.83 |
| Standard | 3 | 1 | 2/3 | 2/3 | 6.00 |
| Large | 1 | 1 | 0/1 | 1/1 | 5.00 |
| **Total** | **10** | **1 each** | **3/10** | **6/10** | **5.20** |

### Individual victory snapshots and city-to-node routes

The city route column lists the shortest-land-path estimate, in campaign turns, from each winning realm city to its nearest nexus (in the city order emitted by the campaign state). The final column gives the nearest still-uncleared nexus path from any of those cities.

| Map | Seed | Winner (victory turn) | Arcane sources at victory | City-to-any-nexus paths (campaign turns) | Nearest uncleared path |
|---|---:|---|---|---|---:|
| Compact | 17 | Western March (142) | 1 node (+4), no conduit, affinity +0; total 4 | 46 | 98 |
| Compact | 27182818 | Scarlet Sails (172) | 1 node (+4), 1 conduit (+2), affinity +0; total 6 | 46, 36, 38, 34 | 134 |
| Compact | 20261129 | Western March (146) | 1 node (+4), no conduit, affinity +0; total 4 | 46 | 180 |
| Compact | 987654321 | Western March (142) | 1 node (+4), no conduit, Materium +1; total 5 | 38, 50 | 62 |
| Compact | 42424242 | Northern Crown (151) | 1 node (+4), no conduit, Nature +1; total 5 | 54, 33, 60 | 60 |
| Compact | 654321 | Scarlet Sails (134) | 1 node (+4), no conduit, Order +1; total 5 | 38, 38 | 38 |
| Standard | 27182818 | Scarlet Sails (173) | 1 node (+4), 1 conduit (+2), affinity +0; total 6 | 44, 32, 38, 34 | 146 |
| Standard | 31415926 | Three Rivers (150) | 1 node (+4), 1 conduit (+2), Nature +1; total 7 | 63, 78, 51, 78 | 84 |
| Standard | 654321 | Scarlet Sails (136) | 1 node (+4), no conduit, Order +1; total 5 | 44, 56 | 166 |
| Large | 42424242 | Western March (170) | 1 node (+4), no conduit, Order +1; total 5 | 38, 46, 30, 40 | 82 |

### Route interpretation

The movement estimate uses the shortest BFS path over passable land to a tile adjacent to a nexus. It converts one hex of army movement into campaign time using the AI's observed move interval: 2, 3 or 4 campaign turns based on kingdom ID. The route report distinguishes any nexus (including one already owned) from the nearest uncleared nexus.

Across all ten winning snapshots:
- Nearest city-to-any-nexus lower bound: mean 39.2 campaign turns, median 38, range 30–51.
- Nearest city-to-uncleared-nexus lower bound: mean 105 campaign turns, median 91, range 38–180.

These are theoretical lower bounds, not recorded army travel times. The BFS does not model occupied hexes, battle interruptions, enemy territory or the AI's greedy target selection. City-to-node distance does not prove which army captured the winner's already-owned node or how long that capture took.

## Balance levers — proposals only, not implemented

| Lever | Relevant constant(s) | Likely effect | Risk |
|---|---|---|---|
| Map-size-specific victory threshold | ArcaneVictoryCatalog.VICTORY_THRESHOLD = 120 | Raise the compact-world threshold slightly while retaining the current standard/large threshold. Directly slows the compact race without changing node placement. | Medium–high: all progress checks, victory labels, containment logic and UI progress text must use the same derived threshold. Existing saved progress near 120 needs clear semantics. Applies to the player as well as AI. |
| Map-size-specific source income | NEXUS_POWER_PER_TURN = 4, CONDUIT_POWER_PER_TURN = 2; MAX_TURN_POWER = 18 | Reduce nexus or conduit income only on compact maps. The diagnostic suggests the +4 node source is the dominant baseline; the +2 conduit source accelerates three victories. | Medium: affects both player and AI, changes the value of captured objectives and may slow all factions in compact campaigns. The global cap of 18 is not a useful lever for these samples because no winner was near it. |
| Per-kingdom cap on counted nodes | New catalog constant such as MAX_COUNTED_NEXUSES_PER_KINGDOM | Prevents a kingdom from stacking power from many nodes while still allowing ownership and denial. | Low effectiveness for this specific sample: all ten winners had only one node, so a cap of one would not change any recorded victory. A cap also reduces the value of taking additional nodes and affects the player. |
| Minimum approach distance in path turns | New placement constant such as MIN_LEYLINE_PATH_TURNS_TO_CAPITAL in the location catalog | Places nodes beyond a minimum shortest-land-route time from scaled capital positions, targeting accessibility rather than radial hex distance. | Medium–high: adds BFS work to deterministic generation, can reduce eligible POIs on compact maps and needs a robust fallback. The route measure is only a lower bound and ignores later city expansion and occupied tiles. |

A sensible next experiment is to test one compact-only lever at a time—first a small threshold change versus a small nexus-income change—on the same sixteen seeds. Do not combine them before measuring each effect. The per-kingdom node cap is not the first choice for the current data; path-turn placement is a separate follow-up if accessibility is confirmed as the cause in more active AI movement traces.

## Invariants and compatibility

- Magic victory threshold remained 120.
- Nexus income remained +4 per turn.
- Conduit income remained +2 per turn.
- Maximum turn power remained 18.
- SAVE_VERSION = 1; no required save fields were added.
- New campaigns use world-generation v4. Existing saves with generation v3 continue using their original neutral placement and location IDs.
- The rule measures all ten capitals and retains at least two nexuses in every tested world.

## Final CI results

- Static QA: 309/309.
- GDScript parser: 121 checked / 0 failed.
- Ordinary smoke suite: 51 passed / 0 failed / 51 total.
- Candidate capacity: 289/289.
- v0.42 leyline diagnostics: 48/48 scenarios, 8,356 actual turns.
- Visual asset checks: 147/147.
- Full playable pixel-art Godot ZIP and project artifact assembled successfully by GitHub Actions.

Workflow: https://github.com/ilonadanelan1-code/-Project-Ember/actions/runs/46275494568.

## Follow-up — challenging an AI-cleared nexus (plan only)

1. Permit a challenge only during an active war or valid victory_race casus belli, with the player army adjacent to the cleared nexus.
2. Start a dedicated nexus-challenge battle with a guardian force derived from the location's guard tier and the defending realm. Do not recycle the original first-clear reward.
3. On player victory, transfer cleared_by to the player and update cleared_turn; the new owner begins receiving the node's normal +4 power on the next applicable campaign tick. On defeat, ownership remains unchanged.
4. Prevent repeated farming with a cooldown derived from the last ownership-change turn (or a small optional timestamp if derivation proves insufficient). Award no repeatable gold/resources/XP for a recapture.
5. Add a contextual map-panel action that shows owner, power per turn, war/claim requirement and cooldown. Keep the action disabled when the player is not adjacent or the diplomatic condition is absent.
6. Add tests for peace-time rejection, war/claim acceptance, adjacency, successful transfer, failed attack, cooldown, no repeat reward, next-turn power accounting and v3/v4 save compatibility.

This is a proposed next minor stage only. No recapture battle, UI control or recapture-save field was implemented in v0.42-rc1.
