# Commander Integration — Stage 4: Integration QA and Packaging

## Scope

Stage 4 preserves the complete B2 regression suite and adds commander checks to the source validation and automatic smoke-test discovery.

## Checks included

- Commander art manifest, all twelve strip dimensions, RGBA format, animation frame counts and timing.
- Stage 2 gameplay-participant smoke test.
- Stage 3 live decision-policy test for Rally, Fear, Breakthrough and Heal.
- Stage 3 production-scene enemy commander activation test.
- Existing B2 auto-battle calibration (`1.10`), real-scene comparison, v0.43 parity, and Standard 180-turn campaign reports.
- Package ZIP integrity and presence of both faction art strips and B2 reports.

## Execution note

The dependency-free static validation and archive checks are run when this package is assembled. Godot 4.7.2 runtime smoke tests and Android-device validation must still be executed before merging or publishing the integrated branch. A static pass is not represented as a runtime pass.
