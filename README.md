# Project Ember

Godot 4 fantasy 4X strategy with real-time tactical combat.

## Current primary version

- **Current mainline version:** Project Ember v0.39.1 + Conquest Stages 0–1b
- **Next candidate:** Project Ember v0.39.2 — Capital Defeat & Campaign End State (Stage 1c PR)
- **Primary source branch:** `main`
- **Engine:** Godot 4.7.2 stable
- **Platform target:** Android landscape
- **Campaign save format:** `SAVE_VERSION = 1`

The main branch now includes the complete Conquest Stages 0–1b: player and AI city garrisons, city capture, AI sieges, automatic/manual city defense and AI realm elimination. Stage 1b was merged after its Godot 4.7.2 QA and playable-package checks passed. Stage 1c adds capital-loss defeat and is being verified separately in its pull request.

The visual resources are packed into a 512×512 lossless WebP atlas. Individual sprites retain native pixel dimensions; the map uses nearest-neighbour filtering and fits buildings by their longest side so silhouettes are not stretched into identical squares. Asset credits and the supplied licence texts are kept under `project_ember/assets/faction_biomes/`. Source PNGs and original asset archives are not redistributed.

## Project guides

- [Design source of truth](project_ember/DESIGN.md)
- [Android import and play guide](project_ember/ANDROID_START.md)
- [Tactical controls](project_ember/TACTICAL_CONTROLS.md)
- [Hero progression and commander abilities](project_ember/HERO_PROGRESSION.md)
- [Combat pixel-art policy](project_ember/SPRITE_ART_POLICY.md)
- [Development changelog](project_ember/CHANGELOG.md)
- [Development task list](project_ember/TASKS.md)

## Validation and release notes

Godot 4.7.2 CI import, GDScript parsing, runtime smoke tests, static QA, playable ZIP packaging and in-engine visual captures are the authoritative publication checks. Android FPS, actual touch behavior, safe-area rendering and long-session stability still require verification on the target phone.

Android FPS, actual touch behavior, safe-area rendering and long-session stability still require verification on the target phone. The repository ZIP is a Godot source project, not an APK.
