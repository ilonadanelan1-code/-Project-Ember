# Project Ember

Godot 4 fantasy 4X strategy with real-time tactical combat.

## Current primary version

- **Current mainline version:** Project Ember v0.39.2 — Conquest Stages 0–1c
- **Current development:** Campaign victory/defeat completion, normal-battle auto-resolve and world setup remain in the next development queue.
- **Primary source branch:** `main`
- **Engine:** Godot 4.7.2 stable
- **Platform target:** Android landscape
- **Campaign save format:** `SAVE_VERSION = 1`

The main branch includes Conquest Stages 0–1c: player and AI city garrisons, player city capture, AI sieges, automatic/manual city defense, AI realm elimination and defeat on loss of the original capital. The current published source baseline is v0.39.2. The playable archive is a Godot project ZIP, not an APK.

The visual resources are packed into a 512×512 lossless WebP atlas. Individual sprites retain native pixel dimensions; the map uses nearest-neighbour filtering and fits buildings by their longest side so silhouettes are not stretched into identical squares. Asset credits and the supplied licence texts are kept under `project_ember/assets/faction_biomes/`. Source PNGs and original asset archives are not redistributed.

## Project guides

- [EMBER SYNC — cross-chat development handoff protocol](project_ember/EMBER_SYNC_HANDOFF_RU.md)
- [Living world core requirements — autonomous simulation and continuous real-time visualization](project_ember/LIVING_WORLD_CORE_REQUIREMENTS_RU.md)
- [Design source of truth](project_ember/DESIGN.md)
- [Android import and play guide](project_ember/ANDROID_START.md)
- [Tactical controls](project_ember/TACTICAL_CONTROLS.md)
- [Hero progression and commander abilities](project_ember/HERO_PROGRESSION.md)
- [Combat pixel-art policy](project_ember/SPRITE_ART_POLICY.md)
- [Development changelog](project_ember/CHANGELOG.md)
- [Development task list](project_ember/TASKS.md)

## Validation and release notes

Godot 4.7.2 CI import, GDScript parsing, runtime smoke tests, static QA, playable ZIP packaging and in-engine visual captures are the authoritative publication checks. Android FPS, actual touch behavior, safe-area rendering and long-session stability still require verification on the target phone.

Android FPS, actual touch behavior, safe-area rendering and long-session stability still require verification on the target phone.
