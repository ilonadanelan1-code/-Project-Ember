# Commander Integration — Stage 2: Gameplay Participant

## Scope

Stage 2 treats the commander as a full production `BattleUnit`, not as a decorative overlay.

## Verified in source and smoke-test coverage

- Both player and enemy commanders are spawned by the production `combat_test.tscn`.
- Both use `UnitRole.COMMANDER` and `CommanderStats.calculate()` for health, damage, movement, armor and attack timing.
- The existing selection ring, target marker, health bar, command orders, attack targeting, damage and kill statistics are retained.
- Commander death follows the ordinary `BattleUnit.take_damage()` / `_begin_death()` corpse pipeline.
- Commanders stay outside ordinary troop survivor arrays; their health is read separately by the battle-result and campaign persistence path.
- Smoke coverage includes spawn, stats, selection, movement, Hold, attack order, damage, result accounting and defeat.

No new campaign save fields or unit role IDs are introduced. `SAVE_VERSION` stays at 1.
