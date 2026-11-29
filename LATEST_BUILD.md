# Project Ember — latest build handoff

This file is the canonical handoff pointer for the latest user-supplied build. Check this file before relying on older GitHub Releases or earlier chat context.

## Latest build

- Archive filename: `Project-Ember-v0.41-rc1-Godot.zip`
- Version: `v0.41-rc1`
- File size: `36,091,354 bytes`
- SHA-256: `e354c21ab2bc736ef43d6394ad26b97ac888b76614c9bdc5ac8899e83abefddf`
- Archive integrity: ZIP test passed; 1,724 entries; `project.godot` is at the archive root.
- Engine: Godot 4.7.2-stable
- Renderer: GL Compatibility
- Target: Android landscape
- Save format: `SAVE_VERSION = 1`

## Source and verification recorded inside the archive

- Source branch at build time: `qa/campaign-balance-simulation`
- Source commit: `f68201d64811dd7906d30477bd19a6a444692832`
- Documentation follow-up: `af4866a8c7197656a591c35aab48b9c597afc1cf`
- CI run: [46218234765](https://github.com/ilonadanelan1-code/-Project-Ember/actions/runs/46218234765)
- CI results recorded in `BUILD_INFO.txt`: static QA 302/302, campaign balance 235/235, leyline placement 97/97, smoke tests 50/50, visual asset validation 145/145.
- User reported the build working in Godot.

## Repository status

The candidate's implementation has since been merged into `main` through PRs #14, #17, #19 and #21. At the time this handoff was written, the main branch head was `8ad0b37aad3560a2cf37fa7e1458f2110c6f0136`.

The archive's embedded `BUILD_INFO.txt` describes it as an unmerged test candidate because that text reflects its build-time status. Do not treat that historical status as the current PR merge state.

## Important publication limitation

This handoff file is committed to the repository so a future chat can discover the exact build identity and verify a re-upload by SHA-256. The 36 MB ZIP itself has **not** been uploaded as a GitHub Release asset: the available GitHub connection can commit text files but does not expose binary release-asset upload or release-creation actions. Do not claim that the archive is downloadable from GitHub until an actual release asset with this exact filename and SHA-256 appears.

The previous public release `v0.39.2` is older and is not this build.


## What the game contains — inspection guide

The ZIP supplied in the previous chat was inspected directly. It is a complete editable Godot project, not an APK. The project root contains `project.godot`, `scenes/`, `scripts/`, `assets/`, `tests/` and `ui/` (1,724 archive entries total).

Main project entry points and folders:
- `project_ember/project.godot` — Godot project configuration; main scene is `res://scenes/strategy_map.tscn`.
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

Useful design/feature documents in `project_ember/`: `DESIGN.md`, `TASKS.md`, `CHANGELOG.md`, `ART_BIBLE.md`, `VISUAL_OVERHAUL.md`, `WORLD_EXPLORATION.md`, `DIPLOMACY.md`, `SETTLEMENTS_AND_ECONOMY.md`, `ARMY_PROGRESSION.md`, `HERO_PROGRESSION.md`, `CITY_DEVELOPMENT.md`, `TACTICAL_CONTROLS.md` and `BALANCE_BASELINE_v0.41.md`.

A future chat can inspect the live source and assets on GitHub under `project_ember/` to review how the game is implemented. It can compare those files to the recorded ZIP SHA-256, but it cannot download or open the exact ZIP from GitHub until that binary is uploaded as a permanent release asset or repository-hosted file. The source branch `main` is the current code reference; the original supplied ZIP remains the exact user-verified build identified by the checksum above.
