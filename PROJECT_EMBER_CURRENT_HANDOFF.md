# Project Ember — current handoff

Current published baseline: **main / Conquest Stage 1b**.
Current development candidate: **v0.39.2 — Conquest Stage 1c**.

## Repository
- Repository: https://github.com/ilonadanelan1-code/-Project-Ember
- Default branch: `main`
- Published Stage 1b merge commit: `1192fae9601899be45159e83d1641f5cb4910b3c`
- Stage 1b pull request: https://github.com/ilonadanelan1-code/-Project-Ember/pull/12
- Stage 1c working branch: `feature/conquest-stage-1c`

## Current gameplay state
- Stage 0: shared city-garrison catalog and transfer rules.
- Stage 1a: persistent player/AI city garrisons, mobile transfer controls, upkeep and player city capture.
- Stage 1b: AI city sieges, automatic/manual city defense, AI-versus-AI siege resolution, AI kingdom elimination and diplomatic cleanup.
- Stage 1c candidate: defeat when the original player capital is captured; mobile defeat overlay; no turn progression/actions after defeat; Stage 1b save migration.

## Compatibility and art
- Godot target: 4.7.2 stable, GL Compatibility, Android landscape.
- Campaign save schema remains `SAVE_VERSION = 1`.
- Public source excludes the licensed Tiny Swords runtime atlas and manifest; CI restores the hash-verified assets in its temporary workspace before validation and packaging.
- The complete playable archive is a Godot project ZIP, not an APK.

## Verification
- Stage 1b PR #12 passed Godot 4.7.2 import/parser, the complete smoke suite, static QA, visual capture and playable ZIP packaging workflows before merge.
- Stage 1c must pass the same gates plus the new capital-defeat regression test before it is considered a verified build.
- The 180-turn peaceful AI expansion regression remains required.
- Android FPS, touch behavior, safe-area rendering and long-session stability still require on-device testing.

## Development rules
- Keep the conquest rollout staged and preserve old campaign saves.
- Do not change `SAVE_VERSION = 1` for optional/defaulted conquest fields.
- Deliver complete playable project ZIPs for verified milestones, not scattered patches.
- Keep this handoff, README, changelog, task list and package metadata synchronized with the current source branch.
