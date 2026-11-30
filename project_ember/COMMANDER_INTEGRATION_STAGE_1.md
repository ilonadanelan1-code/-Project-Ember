# Project Ember — Commander Integration, Stage 1

## Scope

This local QA build adds the blue and red commander sprite packs to the existing tactical `BattleUnit` renderer. It does not replace the battle system or change campaign rules.

## Runtime behavior

- Player commander uses the blue 96x96 pixel-art strips.
- Enemy commander uses the red 96x96 pixel-art strips.
- Idle and run loop continuously according to movement state.
- Normal commander melee attacks use `strike`.
- Hold orders use the looping `guard` stance.
- Hero ability animation mapping:
  - `hero_rally` and `hero_heal` -> `magic_cast`.
  - `hero_breakthrough` and `hero_fear` -> `super_attack`.
- Existing nearest-neighbour filtering, fixed-Y billboard, alpha transparency, collision, selection ring, health bar, damage, death and corpse handling are retained.
- Other unit roles keep their existing art and runtime path.

## Test-mode note

The supplied v0.44-rc1 base project keeps the live hero-ability feature flag disabled by default. The animation mapping is wired into the existing successful ability activation callback, but the B1 ability HUD/activation remains behind the existing device test setting and feature gate. Enabling that test setting is optional; the default-off behavior and legacy Rally path are preserved.

## Files

- `assets/combat/commanders/` — twelve blue/red animation strips plus manifest and attribution.
- `scripts/commander_sprite_library.gd` — creates Godot `SpriteFrames` from the strips.
- `scripts/battle_unit.gd` — commander-only sprite selection and state/ability animation hooks.
- `scripts/combat_test.gd` — successful hero ability activations trigger the matching commander animation.
- `tests/commander_sprite_library_smoke_test.gd` — checks both factions, all six animations, transitions and ability mappings.

## Validation

Run in Godot 4.7.2:

```sh
godot --headless --editor --path . --import --quit
godot --headless --path . --script res://tests/commander_sprite_library_smoke_test.gd
python3 tools/qa/static_validate.py .
```

This is an editable Godot project ZIP, not an APK. Android device rendering, touch interaction and FPS still require verification on the target phone. The integration has not been merged into the public `main` branch or published as a GitHub Release.
