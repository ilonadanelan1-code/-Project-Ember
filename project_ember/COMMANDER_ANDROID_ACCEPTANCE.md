# Commander Integration — Android Acceptance Checklist

Run this checklist with Godot 4.7.2 on the target Android device after importing the combined ZIP.

## Stage 1 — visual presentation
- Open a new battle and confirm the player commander uses the blue animation set.
- Confirm the enemy commander uses the red animation set.
- Observe Idle, Run, Strike and Guard during normal battle behavior.
- Activate each unlocked player ability and confirm the matching Magic Cast or Super Attack animation.

## Stage 2 — gameplay participant
- Tap the commander and confirm the selection ring and health bar appear.
- Use Select All and confirm the commander can receive the same Move, Hold, Stop and Retreat orders as other selected units.
- Select the commander and issue an attack order against a nearby enemy.
- Confirm incoming damage reduces commander health and death produces the normal defeat presentation.
- Complete a battle and confirm the commander is counted separately from ordinary troop survivor records.

## Stage 3 — enemy commander AI
- Open battle settings and enable **Способности героев (тест)** during an already-running battle.
- Confirm the ability dock appears for the player without restarting the battle.
- Ensure the enemy commander has at least one ability unlocked in its hero skill record.
- Let the front lines engage. Observe whether the enemy commander uses an eligible ability when the resource, cooldown, target and contact conditions are satisfied.
- Disable the feature and confirm legacy enemy Rally behavior is restored; re-enable it and confirm the shared ability system is active again.

## Stage 4 — regression safety
- Confirm the B2 auto-battle calibration remains 1.10 in the build report.
- Re-run the B2 real-scene comparison and Standard 180-turn campaign tests in Godot CI before merging.
- Record device model, viewport orientation, FPS, and any rendering or touch regressions.

This checklist is a manual acceptance aid. Static validation and ZIP integrity do not imply that these runtime or Android checks have passed.
