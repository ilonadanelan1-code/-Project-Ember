# Project Ember

Godot 4 fantasy 4X strategy with real-time tactical combat.

## Current primary version

- Version: Project Ember v0.52.80 — Final Audit Pass62
- Primary source branch: `main`
- Engine: Godot 4.7.2 Stable
- Android versionCode: 52080
- Campaign SAVE_VERSION: 1
- Live World SAVE_VERSION: 1
- Archive: Project-Ember-v0.52.80-Final-Audit-Pass62.zip

The complete project source is stored in `project_ember/`.
Physical Android acceptance and APK export remain separate checks.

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

Godot 4.7.2 CI import, GDScript parsing, runtime smoke tests, static QA, tactical/campaign regressions and in-engine visual captures passed for the public source checkout. The public Git source intentionally excludes the owner-supplied licensed Tiny Swords runtime atlas, so CI produces a source-only ZIP rather than a playable archive. The complete playable v0.52.80 archive is distributed separately through the GitHub Release and passed the project's playable-release asset packager checks.

APK export and physical Android-device acceptance have not been performed. Android FPS, actual touch behavior, safe-area rendering and long-session stability still require verification on the target phone.
