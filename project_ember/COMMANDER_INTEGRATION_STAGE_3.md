# Commander Integration — Stage 3: Live Tactical Ability AI

## Scope

Stage 3 adds actual tactical ability decisions for the AI-controlled enemy commander when the existing device test setting **Способности героев (тест)** is enabled.

## Decision policy

- Uses the B2 `HeroAbilityBattlePolicy` priority, ability unlock requirements, target checks, resource costs, cooldowns and per-battle use limits.
- Adds contact-aware triggers: Rally after the allied front engages, Fear when at least three enemy units pressure the front, Breakthrough when at least two friendly combatants are engaged, and Heal when multiple allies are meaningfully wounded.
- Uses a separate `HeroAbilitySystem` for the enemy hero. The player retains direct control through the existing four-button ability dock.
- Fresh kingdom rulers receive a battle-only AI unlock curve: Rally from turn 1, Breakthrough/Fear from turn 16, and Heal from turn 31. Existing enemy skill ranks are preserved; the profile does not modify campaign saves or commander combat stats.
- Enemy activations apply the same live effects and play the corresponding commander animation. If the test setting is enabled after the battle has already started, both sides receive their ability systems without restarting the scene.
- The old automatic enemy Rally path is retained only while the feature flag is disabled; it cannot double-fire alongside the new live system.

The policy is evaluated on a small fixed interval rather than every physics tick. No benchmark-only control mode or direct unit-order mutation has been added.
