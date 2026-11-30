# Project Ember

Godot 4 fantasy 4X strategy with real-time tactical combat.

## Current primary version

- **Current main branch:** Project Ember v0.45-rc1 — Commander Integration Stages 1–4.
- **Release status:** development baseline; v0.45-rc1 is not a published GitHub Release.
- **Primary source branch:** `main`.
- **Engine:** Godot 4.7.2 stable.
- **Platform target:** Android landscape.
- **Campaign save format:** `SAVE_VERSION = 1`.

The mainline includes city capture and garrisons, AI sieges and realm elimination, campaign victory/defeat states, automatic battle resolution, world setup and generation, diplomacy, economy and events, Standard/Veteran difficulty, persistent commanders, and optional live commander abilities. The abilities-OFF path retains the v0.43 compatibility baseline. The playable archive is a Godot project ZIP, not an APK.

The visual resources are packed into a 512×512 lossless WebP atlas. Individual sprites retain native pixel dimensions; the map uses nearest-neighbour filtering and fits buildings by their longest side so silhouettes are not stretched into identical squares. Asset credits and supplied licence texts are kept under `project_ember/assets/faction_biomes/`. Source PNGs and original asset archives are not redistributed.

## Project guides

- [Design source of truth](project_ember/DESIGN.md)
- [Android import and play guide](project_ember/ANDROID_START.md)
- [Tactical controls](project_ember/TACTICAL_CONTROLS.md)
- [Hero progression and commander abilities](project_ember/HERO_PROGRESSION.md)
- [Combat pixel-art policy](project_ember/SPRITE_ART_POLICY.md)
- [Development changelog](project_ember/CHANGELOG.md)
- [Development task list](project_ember/TASKS.md)

## Validation and release notes

Godot 4.7.2 CI import, GDScript parsing, runtime smoke tests, static QA, battle regressions, package validation and in-engine visual captures are the authoritative automated checks. CI uses Linux headless Godot and software rendering; it does not replace testing on a physical Android device.

Android FPS, actual touch behavior, safe-area rendering, GPU performance and long-session stability still require verification on the target phone.
