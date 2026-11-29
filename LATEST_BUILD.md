# Project Ember — latest published build

This is the canonical pointer to the latest user-verified and publicly released Godot project archive. Check this file before relying on older chat context or older GitHub Releases.

## Latest build

- Version: `v0.41-rc1`
- Release: https://github.com/ilonadanelan1-code/-Project-Ember/releases/tag/v0.41-rc1
- Direct archive: https://github.com/ilonadanelan1-code/-Project-Ember/releases/download/v0.41-rc1/Project-Ember-v0.41-rc1-Godot.zip
- Archive filename: `Project-Ember-v0.41-rc1-Godot.zip`
- File size: `36,091,354 bytes`
- SHA-256: `e354c21ab2bc736ef43d6394ad26b97ac888b76614c9bdc5ac8899e83abefddf`
- GitHub Release asset ID: `806985743`
- ZIP integrity: verified in the supplied archive; 1,724 entries and `project.godot` at the project root.
- Engine: Godot 4.7.2-stable
- Renderer: GL Compatibility
- Target: Android landscape
- Save format: `SAVE_VERSION = 1`

The SHA-256 and exact byte size above were checked against the uploaded GitHub Release asset and match the archive supplied and tested by the user.

## Source and verification recorded inside the archive

- Source branch at build time: `qa/campaign-balance-simulation`
- Source commit: `f68201d64811dd7906d30477bd19a6a444692832`
- Documentation follow-up noted in the archive: `af4866a8c7197656a591c35aab48b9c597afc1cf`
- CI run: https://github.com/ilonadanelan1-code/-Project-Ember/actions/runs/46218234765
- CI results recorded in `BUILD_INFO.txt`: static QA 302/302, campaign balance 235/235, leyline placement 97/97, smoke tests 50/50, visual asset validation 145/145.
- User personally opened the ZIP in Godot and reported that it works.

## Repository status

The candidate implementation has since been integrated into `main` through PRs #14, #17, #19 and #21. The release tag `v0.41-rc1` is published and has the exact archive checksum above.

The archive's embedded `BUILD_INFO.txt` describes it as an unmerged test candidate because that text reflects its build-time status. Do not treat that historical status as the current PR merge state.

## Project inspection guide

The ZIP is a complete editable Godot project, not an APK. The project root contains the Godot project directory `project_ember/`, with `project.godot`, scenes, scripts, assets, tests and UI resources.

Main entry points:
- `project_ember/project.godot` — project configuration; main scene is `res://scenes/strategy_map.tscn`.
- `project_ember/scenes/strategy_map.tscn` and `project_ember/scripts/strategy_map.gd` — strategic campaign/map screen.
- `project_ember/scenes/combat_test.tscn` and `project_ember/scripts/combat_test.gd` — tactical combat scene.
- `project_ember/scripts/campaign_state.gd` — campaign rules/state and persistence.
- `project_ember/scripts/kingdom_ai.gd` and `project_ember/scripts/strategic_ai_planner.gd` — AI kingdom behaviour/planning.
- `project_ember/scripts/world_generator.gd`, `hex_map_batch_renderer.gd`, `world_detail_batch_renderer.gd` — world generation and strategic map rendering.
- `project_ember/scripts/battle_auto_resolver.gd`, `battle_estimator.gd`, `battle_ai_tactics.gd` — automatic battle resolution and battle logic.
- `project_ember/scripts/campaign_setup_catalog.gd`, `conquest_catalog.gd`, `arcane_victory_catalog.gd` — campaign setup and victory rules.
- `project_ember/tests/` — automated campaign, combat, AI, rendering, UI and mobile interaction smoke tests.
- `project_ember/assets/` — map, settlement, faction, interface and tactical combat art/audio resources.

Gameplay systems documented in the archive:
- Nine AI kingdoms; diplomacy, trade and territorial expansion.
- Cities, outposts, settlement economy, construction and development.
- Player armies, garrisons, heroes, commanders, equipment and unit progression.
- Tactical combat, flanking, battlefield terrain/effects and optional automatic field-battle resolution.
- Campaign setup with compact, standard and large worlds; Story, Standard and Veteran difficulty; a first-run tutorial.
- Conquest and arcane victory conditions; a shared victory/defeat result flow and terminal campaign state.
- Mobile landscape interface with touch input, safe-area handling, settings and performance reporting.

Useful project documents include `DESIGN.md`, `TASKS.md`, `CHANGELOG.md`, `ART_BIBLE.md`, `VISUAL_OVERHAUL.md`, `WORLD_EXPLORATION.md`, `DIPLOMACY.md`, `SETTLEMENTS_AND_ECONOMY.md`, `ARMY_PROGRESSION.md`, `HERO_PROGRESSION.md`, `CITY_DEVELOPMENT.md`, `TACTICAL_CONTROLS.md` and `BALANCE_BASELINE_v0.41.md`.

A future chat should first read this file, then download the exact ZIP from the release link above when direct inspection of the tested package is needed. Verify the SHA-256 before treating any separately obtained archive as the same build.
