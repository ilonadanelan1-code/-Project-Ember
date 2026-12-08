# Project Ember v0.52.25 — Corrective QA audit, pass 7

Date: 2026-12-07  
Source base: `Project-Ember-v0.52.24-Corrective-QA-Pass6.zip`  
Output: complete source project ZIP; not an APK.

## Findings and changes

### 1. Campaign winner IDs could be coerced into a real AI victory

`CampaignState._is_valid_campaign_save_dictionary()` now validates the saved `campaign_winner_id` against the known sentinel/value set before loading it. The valid values are `-2` (campaign has no winner), `-1` (player), and `0..KINGDOM_COUNT-1` (an AI kingdom). Negative values below the sentinels, IDs at or above the exclusive kingdom-count boundary, and string/fractional values are rejected. The loader no longer relies on clamping a corrupt value into an AI realm. The optional field remains backward-compatible when absent.

Regression assertions were added for too-low and too-high IDs, string IDs, the player sentinel and the last valid AI ID.

### 2. Campaign AI could retain a self-referential target

`KingdomAI.normalize_kingdom()` now rejects the current kingdom's own ID for both `target_kingdom_id` and `war_target_kingdom_id`. Invalid values resolve to `-99`; if the war target becomes invalid, the dependent target kind is cleared as well. This prevents a malformed saved order from directing an army at its own realm.

Regression coverage includes a self strategic target and a self city-war target.

### 3. A self-referential diplomatic war could survive normalization

Diplomatic records now clear both participant fields when a non-sentinel realm ID is stored as both `war_initiator_id` and `war_target_id`. Valid third-party war participants remain permitted: allied-entry records can legitimately describe a war whose original attacker is neither endpoint of the relationship pair.

Regression coverage verifies the invalid self-war is cleared.

### 4. Eliminating a third-party war participant left stale references

`DiplomacyCatalog.eliminate_kingdom()` already cleared all direct treaty records involving the eliminated realm, Casus Belli claims and coalition references. It did not clear `war_initiator_id` / `war_target_id` fields stored on other surviving relationship pairs to describe a third-party war that one side had joined. The elimination cleanup now clears those stale participant fields across surviving relation records. It deliberately preserves the surviving bilateral treaty itself.

Regression fixture: a player-vs-AI war record references another AI as the original initiator; eliminating that initiator clears the stale IDs while leaving the player-vs-target treaty at `war`.

## Static verification results

| Validator | Result |
|---|---:|
| Main static QA | 518/518 |
| GDScript cleanup | 27/27 |
| Android input/lifecycle | 57/57 |
| Persistence/structure | 36/36 |
| Simulation audit | 20/20 |
| Live World notifications | 41/41 |
| Memory/resource audit | 19/19 |
| Siege static validation | 61/61 |
| Visual assets | 145/145 |

Additional checks:
- `python -m compileall -q tools/qa`: passed.
- `bash -n tools/qa/*.sh`: passed.
- Base v0.52.24 ZIP integrity: passed with `unzip -t`.
- Final v0.52.25 ZIP integrity: checked after packaging.

These are static source/asset/QA-tool checks. The added GDScript regression tests have not been executed by Godot.

## Compatibility and scope

- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- No save key was removed or renamed.
- No public method signature was changed.
- No economy, combat, population-growth, siege-balance or other gameplay formula was intentionally changed.
- `scripts/live_world_cached_map_layer.gd` was not modified and retains its required four-space indentation.

## Runtime limitations

There is no `godot` or `godot4` executable in the current environment, and no GDScript parser package is installed. Therefore the following were not run:
- Godot project-context parsing / script compilation;
- headless GDScript smoke tests;
- scene/resource import validation inside Godot;
- Android export or APK generation;
- installation, lifecycle or gameplay testing on an Android device.

The archive is the full source project, not an APK. Android `versionCode=52025` is incremented from the previous candidate; it must still be checked against the actual Google Play Console history before publication.
