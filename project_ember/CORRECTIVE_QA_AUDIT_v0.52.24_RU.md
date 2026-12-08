# Project Ember v0.52.24 — Corrective QA audit, pass 6

Date: 2026-12-07  
Source base: `v0.52.23 — Corrective QA Pass 5`  
Build type: complete Godot source project; not an APK

## Finding

`KingdomAI.normalize_kingdom()` in `scripts/kingdom_ai.gd` clamped every `target_kingdom_id` into `0..KINGDOM_COUNT-1`. This corrupted two legitimate state markers:

- `-99`: the kingdom has no strategic target;
- `DiplomacyCatalog.PLAYER_ID` (`-1`): the player is the target.

Both values became `0`, silently redirecting a kingdom with no target or a player target to AI realm 0 after normalization. The issue also contradicted the old headless regression report's diagnostic, which recorded the `-99` to `0` mutation during Campaign loading.

## Correction

Normalization now preserves `-99`, `PLAYER_ID` (`-1`) and all valid AI realm IDs (`0..KINGDOM_COUNT-1`). Any other negative or out-of-range value is cleared to `-99`; it is not clamped to a different realm. The default for a missing legacy field continues to come from the fallback kingdom record, preserving the existing initialization behavior.

The headless regression report generator was updated so that future failure reports describe the current three-state contract instead of repeating the historical mismatch as an active confirmed defect.

## Regression coverage added

`tests/strategic_ai_smoke_test.gd` now includes assertions for:

1. preserving `target_kingdom_id = -99`;
2. preserving `target_kingdom_id = PLAYER_ID`;
3. preserving `war_target_kingdom_id = PLAYER_ID`;
4. clearing an out-of-range strategic target to `-99`.

`tools/qa/static_validate.py` verifies that the implementation and regression assertions are present.

## Validation results

| Validation | Result |
|---|---:|
| Main static QA | 514/514 |
| GDScript cleanup | 27/27 |
| Android input / lifecycle | 57/57 |
| Persistence / structure | 34/34 |
| Simulation audit | 20/20 |
| Live World notifications | 41/41 |
| Memory / resources | 19/19 |
| Siege static validation | 61/61 |
| Visual assets | 145/145 |
| Python QA tool compilation | Passed |
| Bash syntax (`bash -n tools/qa/*.sh`) | Passed |
| Version / Android preset synchronization | Passed |

## Compatibility

- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- No save keys were removed or renamed.
- No public method signatures changed.
- No economy, combat, population-growth or siege-balance formulas changed.
- The persistent target markers are corrected without changing the save schema.

## Runtime limitations

No Godot executable (`godot` / `godot4`) is installed in this working environment. Therefore the GDScript regression tests were updated and statically inspected but not executed by Godot. Godot project-context parsing, headless scene execution, asset import validation, Android export and Android-device runtime acceptance were not run for this candidate. This ZIP contains the source project, not an APK.

The versionCode is `52024`; confirm it is greater than the last published value in the target Play Console before publishing.
