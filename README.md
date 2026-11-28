# Project Ember

Godot 4 fantasy 4X strategy with real-time tactical combat.

## Current primary version

- **Current version:** Project Ember v0.39.1 — Faction Graphics Update
- **Primary source branch:** `main`
- **Engine:** Godot 4.7.2 stable
- **Platform target:** Android landscape
- **Campaign save format:** `SAVE_VERSION = 1`

v0.39.1 is the current mainline baseline. It preserves the v0.39 gameplay work and adds faction-specific pixel graphics: four unique building families for Riverfolk, Stoneborn, Steppe Clans and Woodland Kin; four player-culture standards; nine unique AI kingdom standards; six neutral-location icons; six province-improvement icons; and neutral guardian portraits.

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

Local validation for v0.39.1: static QA **408/408** and visual-asset validation **145/145**. Godot 4.7.2 CI import, GDScript parsing, runtime smoke tests and in-engine visual captures are the authoritative publication checks; their results are linked from the Actions tab after the workflow completes.

Android FPS, actual touch behavior, safe-area rendering and long-session stability still require verification on the target phone. The repository ZIP is a Godot source project, not an APK.
