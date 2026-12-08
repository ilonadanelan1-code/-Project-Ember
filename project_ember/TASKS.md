## v0.52.19 — корректирующий QA-проход
- [x] Сохранить результат захвата города AI в приоритетной части сводки действий и записи Live World.
- [x] Заполнять в battle report признак захваченной столицы и уровень захваченного города при поражении в защите города.
- [x] Перевести тесты осады на многоходовой сценарий и отделить проверку штурма от выплаты дани.
- [x] Исправить распознавание успешных итоговых строк в smoke-test runner.
- [x] Синхронизировать версию проекта, Android export preset и release smoke test на 0.52.19 / 52019.
- [ ] Запустить parser и полный smoke suite в Godot 4.7.2 и/или 4.8; повторить проблемные тесты.
- [ ] Проверить захват города, отчёт боя и событие на реальном Android-устройстве.

## v0.52.18 — аудит сохранений и структуры кода
- [x] Добавить общий рекурсивный валидатор JSON-дерева: finite numbers, вложенность, лимит элементов и типы необязательных полей.
- [x] Проверять типы всех сериализуемых корневых полей Campaign и обязательные координаты без изменения SAVE_VERSION.
- [x] Усилить Live World синхронную и WorkerThreadPool проверку исходного payload и временного JSON.
- [x] Сохранить резервную копию, атомарное переименование, откат и defaults для отсутствующих необязательных полей.
- [x] Проверить нормализацию ссылок на отсутствующие города, героев, державы и цели AI.
- [x] Добавить GDScript smoke tests для round-trip, 20 одинаковых ходов на одном seed, пустого мира и восстановления `.bak`.
- [x] Добавить CLI runner и статическую проверку контракта сохранений/структуры.
- [x] Описать поэтапное разбиение `strategy_map.gd`, `campaign_state.gd` и `kingdom_ai.gd` без выполнения переноса.
- [ ] Запустить `./tools/qa/run_persistence_smoke_tests.sh` в Godot 4.7.2 и повторить в Godot 4.8.
- [ ] Проверить на копии старых Campaign и Live World сохранений на Android; сверить восстановление `.bak`.
- [ ] Снять размеры реальных Campaign и Live World JSON до/после длинной сессии и только затем принимать решение о дополнительном лимите размера.

## v0.52.13 — Уведомления Live World
- [x] Добавить уровни критичных, важных и фоновых уведомлений.
- [x] Вывести счётчик и пул из трёх переиспользуемых карточек; объединять одинаковые события.
- [x] Оставлять критичные уведомления до нажатия; скрытые некритичные записи также истекают через шесть секунд с момента события.
- [x] Добавить фильтры категорий и переключатель вибрации для критичных событий; сохранять настройки без изменения SAVE_VERSION.
- [x] Переиспользовать ToastManager, отключать покадровую работу при пустом списке и не выполнять idle-relayout.
- [x] Добавить Godot smoke test и статические контрактные проверки.
- [ ] На Android проверить критичные атаки, осады и гибель героя; переход камеры и открытие правильной карточки.
- [ ] Проверить объединение повторов, ограничение в три видимые карточки, истечение очереди и сохранение критичных до нажатия.
- [ ] Проверить настройки категорий/вибрации, загрузку старого сохранения и повторное сохранение.
- [ ] Снять Performance Report: прирост draw calls не более 5% от базовых ~2626; сравнить FPS/frame time.


## v0.52.13 — Live World Notifications (integration candidate)

- [x] Add critical, important and background priority classification for Live World events.
- [x] Add a count badge and a maximum of three reusable visible notification cards.
- [x] Merge identical events, expire non-critical alerts after six seconds and keep critical alerts until user acknowledgement.
- [x] Navigate to the event location and open the matching detail card; report missing targets.
- [x] Add per-category filters and critical vibration preference; persist optional settings with safe defaults.
- [x] Reuse ToastManager and stop idle `_process`/relayout work.
- [x] Keep Campaign and Live World SAVE_VERSION = 1.
- [ ] Run Godot parser/import and the Live World notification smoke test in Godot 4.x.
- [ ] Verify on Android: tap routing, three-card cap, duplicate counters, six-second expiry, critical persistence, vibration and old-save recovery.
- [ ] Measure draw-call delta and FPS on the target phone; confirm <= +5% draw calls against the same baseline/settings.

## v0.52.7 — Events, kingdoms and background saves (integration candidate)

- [x] Add a collapsible event feed with unread count, war/diplomacy/economy/growth filters and event-to-map navigation.
- [x] Add a kingdom overview with population/cities/army/treasury sorting, faction colors, treaty relations, recent events and capital navigation.
- [x] Add procedural population and city history charts capped at 100 turns.
- [x] Add City/Metropolis milestone events based on existing development levels.
- [x] Render faction-colored military routes, directional arrows, blocked marches, pulsing war fronts and battle markers in a detached motion layer.
- [x] Keep visual army interpolation separate from authoritative army cell positions.
- [x] Autosave every 10 committed turns and on application pause/close/scene exit; retain manual save and last-save status.
- [x] Move snapshot detachment, JSON parsing/serialization, file writes and verification to WorkerThreadPool; use temporary file, rename and backup fallback.
- [x] Keep Campaign and Live World SAVE_VERSION = 1; new observer save fields are optional.
- [x] Static QA 457/457 and visual asset validation 145/145.
- [ ] Review Godot 4.7.2 import/parser and smoke-test results in the integration CI report.
- [ ] Verify on the Android phone: event interactions, overview scrolling, map centering, battle reporting and old-save recovery.
- [ ] Measure FPS/frame-time/draw-call delta and save/load frame impact on the target device; CI/Mesa results are not Android performance measurements.

## v0.52.6 — Frame budget and settlement progress (base)

The complete baseline changelog and validation history are retained below.

## v0.52.6 — Frame budget and settlement progress (candidate)

- [x] Stop accumulating a simulation backlog while the worker is active; restart the selected x1/x2/x4 interval after each committed turn.
- [x] Increase terrain TileMap batch size to 256 cells while retaining camera-window terrain caches.
- [x] Record diplomacy, kingdom AI and finalization time separately for every worker turn.
- [x] Announce City and Metropolis promotions at the existing population thresholds.
- [x] Visualize developed settlements with subtle rings while preserving faction buildings and banners.
- [x] Add static and smoke-test contracts for simulation phases, city milestone events and visual tiers.
- [x] Static QA 456/456; visual asset validation 145/145; Python QA compilation passed.
- [ ] Run Godot parser/import and the production Live World smoke scenes against the full candidate ZIP.
- [ ] Measure Android FPS/frame-time at maximum zoom and verify the 256-cell TileMap batch tradeoff.
- [ ] Confirm that WorkerThreadPool no longer causes back-to-back frame drops and review the new per-phase timings if a long turn remains.
- [ ] Confirm City/Metropolis notifications and map rings appear only when population crosses the existing thresholds.

## v0.52.5 — Terrain LOD visibility fix (candidate)

- [x] Diagnose the v0.52.4 zoom-out defect: retained cached TileMapLayer nodes could remain visible using stale transforms after a different LOD was activated.
- [x] Add one active-layer visibility synchronizer and apply it on camera updates, cached LOD activation and completed terrain-window swaps.
- [x] Keep inactive 1x/2x/4x windows resident but hidden; allow only one ground layer and its matching close-zoom feature layer to render.
- [x] Add report metrics for visible ground/feature/total layers and active/requested LOD.
- [x] Add regression assertions for 4x, 2x, 1x and cached-tier reactivation.
- [ ] Run Godot parser/import and the production camera/terrain smoke test on the candidate archive.
- [ ] Confirm on Android that zooming out no longer leaves a frozen enlarged terrain backdrop, and record FPS/draw calls at all three zoom tiers.

## v0.52.4 — Terrain viewport streaming hotfix (candidate)

- [x] Replace full-world TileMap terrain bakes with a camera-window source cache plus a 10% pan margin, five-hex edge buffer and existing ocean padding.
- [x] Keep campaign world generation, ownership, diplomacy, AI and simulation full-world; window only the visual terrain TileMap.
- [x] Retain the completed 1x/2x/4x terrain layers independently and reuse them on repeated zoom-tier changes when the camera remains inside the cached window.
- [x] Populate terrain layers in 32-cell batches with a 1.5 ms slice budget; cancel stale sliced bakes when the player changes zoom tier or moves outside the requested build coverage.
- [x] Allow the sampled 4x startup preview to install even when the initial requested tier is 1x or 2x.
- [x] Add profiler fields for local source cells, ground tiles, view coverage and retained LOD windows; correct the full-world overlay metric label.
- [x] Add static regression contracts for terrain-window bounds, tier reuse and cache coverage.
- [x] Static QA 452/452; visual asset validation 145/145; Python validator compilation passed.
- [ ] Run Godot 4.7.2 parser/import, production smoke tests and in-engine visual captures.
- [ ] Measure Android FPS, draw calls, frame time and terrain bake duration at overview, medium and maximum zoom; verify repeat zoom-in does not rebake the same window.
- [ ] If FPS remains poor after terrain streaming, profile visible terrain TileMap draw submission and Live World overlay rendering separately.

## v0.52.3 — Performance & Loading Hotfix (candidate; superseded by v0.52.4)

- [x] Remove the previous-turn-duration multiplier from Live World turn scheduling; derive the interval from ×1/×2/×4 only.
- [x] Keep only one in-flight worker turn while accumulating requested simulation time; commit an already-running atomic turn on pause but do not schedule another.
- [x] Make AI battle summaries informational and non-blocking; resume saved observer worlds without waiting for report acknowledgement.
- [x] Preserve the user's pause/running state around optional tactical battle replay.
- [x] Show a sampled complete 4× terrain overview before building the exact requested LOD; keep the prior layer until atomic replacement.
- [x] Add smooth visual interpolation for AI and player army markers without modifying authoritative hex positions.
- [x] Add report metrics for campaign-state bootstrap, first terrain preview, requested LOD readiness and active army transitions.
- [x] Verify the existing separate Live World HUD registration with TouchGestureRouter; keep battle-card taps in UI and map input active outside the card.
- [x] Static QA 452/452; visual asset validation 145/145; Python validator compilation passed.
- [ ] Run Godot 4.7.2 import/parser, production smoke tests and visual captures on the candidate archive.
- [ ] Verify first-map appearance, FPS, zoom/pan, continuous army movement, non-blocking battles and ×1/×2/×4 timing on the target Android phone.
- [ ] If turn processing still starves rendering, profile and optimize worker AI-turn cost without reducing off-screen simulation fidelity.

## v0.46 — PR B: contest AI-controlled leyline nexuses

- [x] Require an adjacent field army before a player can assault an AI-owned nexus.
- [x] Require an active war with the owner or a valid victory-race casus belli; consuming that temporary claim declares a war with the correct reason.
- [x] Protect a newly captured nexus for three full campaign turns using the existing cleared_turn field.
- [x] Reuse the production tactical scene, stored nexus garrison and the owning kingdom's commander.
- [x] On victory, transfer cleared_by to the player and clear the defeated garrison; do not grant the neutral-site reward or repeatable equipment loot.
- [x] On defeat, keep the original owner and store the surviving defender records, health, experience and ruler health.
- [x] Keep SAVE_VERSION = 1; do not introduce new required save fields.
- [x] Add smoke coverage for adjacency, protection, peace rejection, war and claim entry, defender survivors, owner transfer and reward suppression.
- [x] Run Godot 4.7.2 import/parser and the full smoke suite; CI #481 passed 71 smoke tests, 288 autobattle scenarios, tactical benchmark, 180-turn campaign, Veteran comparison and four visual captures.
- [ ] Verify assault messaging, defender roster and battle-result presentation on the Android device.

## v0.47 — Stage 1: Live World observer mode

- [x] Add an independent Live World scene and enter it from the campaign start menu.
- [x] Run all ten realms autonomously through the existing economic, diplomatic, neutral-site and strategic army systems.
- [x] Keep the observer realm as an AI kingdom during simulation turns while preserving the map's separate blue player marker and city rendering.
- [x] Add full-world visibility, a zoomed-out read-only map, turn counter, war count, event feed, pause and x1/x2/x4 speed controls.
- [x] Store observer simulations in a separate `live_world_save.json`; never write them to the ordinary campaign save.
- [x] Snapshot and restore the active CampaignState when entering and leaving the observer scene.
- [x] Add smoke tests for the tenth realm, diplomacy, turn progression, map-state sync and save protection.
- [x] Add a blocking battle-summary card for autonomous AI encounters with result, both sides, casualties and survivors.
- [x] Queue multiple battles and preserve the active card plus pending queue in the independent observer save.
- [x] Expand observer zoom to 0.56; show settlement art and capital names at detail zoom while retaining an Overview reset.
- [x] Add production-scene regression for battle reports, card content, queue order, save/restore, visibility and zoom (19 assertions).
- [ ] Verify map readability, battle-card layout, touch zoom and frame rate on Android portrait and landscape.
- [ ] Full tactical battlefield playback and divine intervention remain future stages; Live World currently presents strategic battle summaries.

## v0.47.2 — Live World battle reports and map detail

- [x] Collect structured reports from autonomous AI field battles, sieges and neutral-site encounters.
- [x] Pause Live World on a blocking battle summary and resume according to the pre-battle simulation state.
- [x] Queue consecutive encounters and persist/restore the active card and pending battle queue.
- [x] Improve observer map readability with detailed settlement markers and capital labels at closer zoom.
- [x] Preserve normal campaign SAVE_VERSION = 1 and leave the campaign save's fog-of-war data untouched.
- [x] Validate 19 focused battle/map assertions and the Godot 4.7.2 parser.
- [ ] Complete Android device acceptance for FPS, touch response and portrait/landscape layout.

## v0.46 — PR C: Arcane victory race overview

- [x] Add a computed campaign status for the current magical-race leader, leader progress, player progress, containment threshold and active player containment claim.
- [x] Add a dedicated card to the Kingdoms overview panel with leader identity, progress to 120, player progress and contextual containment guidance.
- [x] Explain the 72/120 containment activation point and the 18-point lead required for a containment casus belli without implying that a coalition is guaranteed.
- [x] Keep the top mobile HUD height unchanged; do not add save fields or change magical victory / containment balance.
- [x] Add regression coverage for player leader, AI leader, progress, active containment claim and completed victory.
- [ ] Verify card readability, text wrapping and touch layout on Android in portrait and landscape.

## Current release status — v0.42-rc3 candidate (2026-11-29)

- `main` contains Conquest Stages 0–1c. The original-capital defeat flow is implemented and published.
- The current core includes nine AI kingdoms, diplomacy, city development, garrisons, AI sieges, multiple player armies, recruitable lords, hero equipment, loot, neutral sites, world events and pixel-art tactical combat.
- SAVE_VERSION remains 1. Old campaign records must continue to load through optional-field defaults and migrations.
- Priority 1 campaign end-state work (PR #14) and normal field-battle auto-resolution (PR #17) are implemented and await Android device validation. This branch adds the new-campaign menu, world-size/difficulty selection and first-run tutorial while preserving the original save schema.
- Feature implementation is ahead of physical device QA. Map readability, touch feel, safe areas, long-session stability, animation scale and Android FPS still require testing on the target phone.
- CI is the technical gate for Godot import/parser, smoke tests, static validation, visual captures and playable packaging. Android testing remains a separate release gate.
- The v0.41 baseline is preserved in `BALANCE_BASELINE_v0.41.md`; the v0.42 placement experiment and 16-seed victory diagnostics are recorded in `BALANCE_BASELINE_v0.42.md`.
- PR #22 remains a draft. The v0.42 branch is not merged or published; Android device validation is still required. No release publication is authorized.

## v0.42-rc2 — Process-session menu lifecycle and battle return

- [x] Add `AppSession` as a Godot autoload; keep the initial-menu flag in process memory only.
- [x] Show the start menu only once per process; keep the explicit `_show_start_menu(true)` New Campaign flow.
- [x] Skip the start menu when returning from tactical combat or recreating the strategy scene.
- [x] Restore the selected player-army interaction state after tactical return; retain the selected army and active city in `CampaignState`.
- [x] Add smoke tests for cold launch, battle return, tutorial non-reopening, army/city selection retention and explicit test-state resets between scenarios.
- [x] Keep `SAVE_VERSION = 1`; add no campaign save fields.
- [x] v0.42-rc3: compact battle-result summary, expandable detail and the `НА КАРТУ` button with unambiguous casualty labels.
- [x] v0.42-rc3: calculate tactical camera framing from both armies after spawn.
- [x] v0.42-rc3: show an accurate low-food / population-growth hint without adding food penalties.

## v0.42-rc3 — Veteran capital garrison, battle UX and diagnostics

- [x] Add the Veteran-only third capital defender (archer) in the conquest catalog. Keep Story and Standard at the original two-unit composition; keep garrisons separate from field armies.
- [x] Add tests for Story / Standard / Veteran capital garrison profiles and persistence after an ordinary AI turn.
- [x] Add test-mode-only trace output for the four capital-garrison checkpoints: new campaign, before field battle, before siege and after capture. No gameplay HUD or save field is added.
- [ ] Run the paired 180-turn Standard vs Veteran regression on the same sixteen seeds and compact / standard / large worlds. Compare AI magic wins, total AI gold, gold per living AI realm and AI-cleared nexuses / POIs.
- [x] Rename and clarify the city-panel commander block as `КОМАНДИР ВЫБРАННОЙ АРМИИ`, including the selected army name.
- [x] Add a three-line battle result summary, expandable detailed statistics and `НА КАРТУ` return action.
- [x] Add the conditional 12-food population-growth hint. Do not add starvation, penalties or economic balance changes.
- [x] Fit tactical camera framing to both armies after spawn; preserve manual zoom.
- [x] Keep SAVE_VERSION = 1 and existing Story / Standard starting garrisons unchanged.
- [ ] Physical Android validation: battle result panel height, details scrolling, food hint legibility and tactical framing at the device aspect ratio.

### Early-rush data collection — proposal only, not implemented

- [ ] For each simulated campaign, record the turn of the first AI city/capital captured by the player; separately record the first field-army defeat and the first city-siege start.
- [ ] Capture cumulative player unit losses immediately before the first capture and the losses in the siege itself.
- [ ] Snapshot the player's total treasury across all cities, the capital treasury and the selected army size immediately before the capture is applied.
- [ ] Include seed, world size, difficulty, target kingdom/city, hex distance, enemy field-army count and target garrison count in the same record.
- [ ] Emit one structured `EARLY_RUSH` log row per campaign, then summarize median / p90 first-capture turn, average player losses and average pre-capture treasury by world size and difficulty. Do not change rush balance until these traces exist.


## v0.42-rc1 — Size-aware leyline placement and diagnostics

- [x] Add world-generation v4 for new campaigns; keep terrain generation identical to v3.
- [x] Use the tested 0.20 radius coefficient for nexus clearance from all nine AI capitals and the player capital: 15 / 17 / 18 hexes on radii 72 / 81 / 89.
- [x] Verify candidate availability for all three coefficients, sixteen seeds and all map sizes; minimum candidate pools are 49 / 34 / 29 for 0.15 / 0.20 / 0.25 respectively.
- [x] Keep at least two nexuses through a deterministic land-cell fallback without exceeding 72 POIs or relaxing capital clearance.
- [x] Preserve v3 placement and node IDs for old saves; keep SAVE_VERSION = 1 and add no required save fields.
- [x] Move the long coefficient matrices and held-out baseline into tests/experiments/; keep normal smoke focused on fast regression tests.
- [x] Record arcane sources, owned nexus count and city-to-node land-path estimates at every AI magic victory.
- [x] Run the v4 / coefficient 0.20 Standard-difficulty comparison for sixteen seeds across all three sizes (48 scenarios, 8,356 actual turns).
- [x] Fix the smoke-test folder separation and POI-cap assertions. Final CI: 309/309 static QA, 121/121 GDScript parser checks, 51/51 smoke tests, 48/48 leyline diagnostic scenarios.
- [ ] Bring compact-map AI magic victories below or at 5/16. Current passive-player result is 6/16; assess the next balance lever separately before changing any magic constants.
- [ ] Validate the v0.42-rc1 build on the target Android device before merging PR #22.

### Deferred ideas — not implemented in v0.42

- [x] UI idea: show the current arcane-race leader, progress to the threshold and a brief containment hint in the leader panel (implemented in v0.46 PR C).
- [ ] Next minor gameplay stage: allow the player to challenge an AI-cleared leyline nexus under a war / victory-race claim, with an adjacent-army battle, ownership transfer on victory, no repeatable resource reward and a derived cooldown. Preserve existing node IDs and reuse cleared_by / cleared_turn where possible; keep SAVE_VERSION = 1. Add tests for peace-time rejection, adjacency, wins, losses, cooldown, reward farming and save/load compatibility.

## v0.42-rc1 — Size-aware leyline placement and diagnostics

- [x] Add world-generation v4 for new campaigns; keep terrain generation identical to v3.
- [x] Use the tested 0.20 radius coefficient for nexus clearance from all nine AI capitals and the player capital: 15 / 17 / 18 hexes on radii 72 / 81 / 89.
- [x] Verify candidate availability for all three coefficients, sixteen seeds and all map sizes; minimum candidate pools are 49 / 34 / 29 for 0.15 / 0.20 / 0.25 respectively.
- [x] Keep at least two nexuses through a deterministic land-cell fallback without exceeding 72 POIs or relaxing capital clearance.
- [x] Preserve v3 placement and node IDs for old saves; keep SAVE_VERSION = 1 and add no required save fields.
- [x] Move the long coefficient matrices and held-out baseline into tests/experiments/; keep normal smoke focused on fast regression tests.
- [x] Record arcane sources, owned nexus count and city-to-node land-path estimates at every AI magic victory.
- [x] Run the v4 / coefficient 0.20 Standard-difficulty comparison for sixteen seeds across all three sizes (48 scenarios, 8,356 actual turns).
- [x] Fix the smoke-test folder separation and POI-cap assertions. Final CI: 309/309 static QA, 121/121 GDScript parser checks, 51/51 smoke tests, 48/48 leyline diagnostic scenarios.
- [ ] Bring compact-map AI magic victories below or at 5/16. Current passive-player result is 6/16; assess the next balance lever separately before changing any magic constants.
- [ ] Validate the v0.42-rc1 build on the target Android device before merging PR #22.

### Deferred ideas — not implemented in v0.42

- [x] UI idea: show the current arcane-race leader, progress to the threshold and a brief containment hint in the leader panel (implemented in v0.46 PR C).
- [ ] Next minor gameplay stage: allow the player to challenge an AI-cleared leyline nexus under a war / victory-race claim, with an adjacent-army battle, ownership transfer on victory, no repeatable resource reward and a derived cooldown. Preserve existing node IDs and reuse cleared_by / cleared_turn where possible; keep SAVE_VERSION = 1. Add tests for peace-time rejection, adjacency, wins, losses, cooldown, reward farming and save/load compatibility.

## v0.41 — Campaign balance baseline

- [x] Run all 9 world-size/difficulty combinations for 80 turns with a fixed seed.
- [x] Run the Standard difficulty to 180 turns on compact, standard and large worlds.
- [x] Validate world bounds, all 9 AI slots, field-army/garrison capacities and non-negative stores.
- [x] Record AI expansion, treasury, food, army sizes and end states in `BALANCE_BASELINE_v0.41.md`.
- [x] Repeat Standard 180-turn tests over eight matched seeds across all three world sizes and log per-kingdom leyline ownership.
- [x] Compare leyline placement on 24 world-size/seed combinations; record nexus counts and distances to AI capitals.
- [x] Keep the global magic-victory threshold unchanged pending a size-aware objective-placement experiment.

## v0.41 — Campaign setup, world sizes and first-run tutorial

- [x] Add a mobile start menu with Continue, New Campaign and Exit actions.
- [x] Add compact, standard and large world profiles with radii 72, 81 and 89; keep all nine AI kingdoms in each profile.
- [x] Make the terrain and detail renderers share the radius constant from WorldGenerator.
- [x] Scale AI capital positions to the selected world and bound neutral-site generation to that world.
- [x] Add Story, Standard and Veteran difficulties with player starting reserves and AI economy/upkeep modifiers.
- [x] Add a guided five-step first-campaign tutorial with a saved completion flag.
- [x] Persist world size, difficulty and tutorial completion as optional fields; keep SAVE_VERSION = 1 and default old saves to the original large world and standard difficulty.
- [ ] Verify menu flow, safe areas, world readability, performance and tutorial progression on the target Android device.

## v0.40 — Automatic field-battle resolution

- [x] Add deterministic automatic resolution for ordinary player-versus-AI field battles using forecast health ratios.
- [x] Retain the manual tactical battle button in the same forecast panel.
- [x] Apply troop survivors, experience, commander health, diplomacy, campaign statistics and rewards through the existing shared battle completion path.
- [x] Handle equal-strength mutual destruction explicitly and preserve source army records during calculation.
- [x] Keep SAVE_VERSION and persistent campaign schema unchanged.
- [ ] Verify forecast presentation, touch targets, automatic results and long-session behaviour on the target Android device.

## Conquest system — staged rollout

### Stage 0 — shared catalog foundation
- [x] Add `scripts/conquest_catalog.gd` with a central 12-squad garrison cap and full-rate upkeep.
- [x] Add safe garrison normalization and non-mutating squad-transfer helpers.
- [x] Add dedicated conquest-catalog smoke coverage and static QA guards.
- [x] Preserve the 180-turn peaceful AI expansion regression.
- [x] Verify Stage 0 in GitHub Actions.

### Stage 1a — player garrisons and city capture
- [x] Add persistent optional garrison records to player and AI cities; legacy saves receive safe defaults.
- [x] Add mobile city-panel controls to transfer squads between the selected field army and city garrison.
- [x] Include garrison upkeep in the economy summary and turn payment.
- [x] Let the player capture an AI city after defeating its field army and city garrison.
- [x] Verify Stage 1a in GitHub Actions.

### Stage 1b — AI sieges and realm elimination
- [x] Let AI armies target player cities and resolve automatic AI-versus-AI field battles and sieges.
- [x] Add automatic or manually played city defense using the existing tactical battle scene.
- [x] Eliminate an AI realm after its final city is captured and clear its remaining diplomatic state.
- [x] Verify Stage 1b in GitHub Actions.

### Stage 1c — capital defeat
- [x] Trigger defeat when the original player capital is captured, in both automatic and manual siege modes.
- [x] Keep the campaign active when a non-capital settlement is lost and the capital remains held.
- [x] Add a mobile defeat screen with map viewing and a confirmed restart action.
- [x] Block turn advancement, map selection/actions and world-event choices after defeat.
- [x] Migrate Stage 1b capital-loss saves to the completed defeat state without changing `SAVE_VERSION = 1`.
- [x] Add Stage 1c regression coverage and retain the 180-turn peaceful AI expansion regression.

## v0.39 — Block 11: Adaptive world-event director

- [x] Replace fixed event cadence with deterministic pressure-aware cooldowns and trigger probability.
- [x] Score the player realm's economy, army, active wars and settlement footprint without adding resources.
- [x] Weight existing story events by current campaign needs and prevent immediate/recent repeats.
- [x] Persist optional director cooldown/history while keeping `SAVE_VERSION = 1`.
- [x] Add deterministic crisis pacing, scheduler integration, event variety and save/load smoke coverage.
- [ ] Tune event frequency and story-event balance in long Android campaigns.

## v0.39 — Block 10: Integrated visual asset packs

- [x] Pack the five licensed owner-supplied visual resources into one lossless mobile runtime atlas with cached texture regions.
- [x] Use castle, cottage and heraldic faction-banner sprites for player and AI settlements.
- [x] Add Pixel Castle props and unit portraits to map points of interest, city building buttons and recruitment controls.
- [x] Add animated idle/attack visuals for 30 monsters and idle/run/attack visuals for the medieval red knight.
- [x] Give neutral encounter guard rosters and guardians type-specific sprite appearances.
- [x] Add runtime smoke coverage for sprite frames, building props, banners, neutral guards and guardians.
- [x] Add QA validation for packed image data, atlas regions, source references and asset credits.
- [x] Keep campaign unit IDs, game rules and SAVE_VERSION = 1 unchanged.
- [x] Exclude the two heraldry archives that do not include a licence granting use in this game.
- [ ] Verify all new sprites and animation scales in the Android build and tune mobile readability.

## v0.39 — Block 9: Strategic AI defensive readiness

- [x] Score nearby peace-time threats using relationship hostility, incoming formal claims, distance and relative army strength.
- [x] Give threatened kingdoms a defensive alert posture before war begins.
- [x] Allow affordable pre-war recruitment and delay expansion when the realm is militarily exposed.
- [x] Keep alliances, trade treaties and vassal agreements outside the peace-time hostile-neighbor warning.
- [x] Preserve war-only target selection; defensive warnings never declare war or create an attack target.
- [x] Add deterministic regression coverage for hostile borders, incoming claims, neutral neighbors and expansion readiness.
- [x] Preserve existing resources, IDs and `SAVE_VERSION = 1`.
- [ ] Balance warning thresholds during multi-dozen-turn campaigns and verify AI behavior on Android.

## v0.34.0 — Stage IV: Hero Roster & Recruitable Lords

- [x] Add stable hero IDs and a persistent player hero roster while retaining the legacy player_hero save field.
- [x] Migrate existing single-hero campaigns into a one-entry roster without changing SAVE_VERSION.
- [x] Add three recruitable lords with distinct commander specializations and a 100-gold hire cost.
- [x] Add city-panel recruitment, roster display and active-commander selection for the existing player army.
- [x] Preserve each hero's level, experience, skill ranks, health and wounds when switching commanders.
- [x] Add recruitment, duplicate-hire, roster-cap, commander-switch and legacy-save smoke coverage.
- [ ] On-device QA: verify the commander roster UI, recruitment and battle handoff on Android.

## v0.35.0 — Stage V: Multiple Armies & Hero Assignments

- [x] Introduce stable player army records with independent unit rosters and strategic map positions.
- [x] Allow creation by splitting the selected army, map selection and independent movement for multiple player armies.
- [x] Assign one available hero to each army and prevent assigning the same hero twice.
- [x] Migrate legacy player_units and player_cell into the original primary army while retaining legacy save fields.
- [x] Preserve existing unit records, role IDs, per-army upgrades, movement allowance and campaign save version.
- [x] Add smoke coverage for army creation, assignment, recruitment targeting, movement, combat handoff/results, legacy migration and save/load.
- [ ] On-device QA: validate map readability, touch selection and performance on Android.

## v0.36.0 — Stage VI: Hero Equipment & Loot

- [x] Add persistent weapon, armor and relic slots with data-driven item definitions and per-hero inventory.
- [x] Add deterministic battle rewards using campaign seed, turn, reward sequence and encounter identity without adding a new campaign resource.
- [x] Apply equipment modifiers through one shared commander-stat calculator used by campaign and tactical combat.
- [x] Add mobile inventory/equipment UI with item comparison and equip/unequip actions.
- [x] Preserve old hero records and normalize missing equipment/inventory fields safely without changing SAVE_VERSION.
- [x] Add smoke coverage for item definitions, inventory, equip/unequip, deterministic rewards, commander stats and save/load.
- [ ] On-device QA: verify equipment UI and battle-stat feedback on Android.

## v0.33.1 — Pixel Art Restoration & Release Guard

- [x] Restore the owner-provided Tiny Swords blue/red pixel infantry atlas and matching animation manifest in playable release archives.
- [x] Keep nearest-neighbour, unshaded animated pixel sprites as the only production unit renderer.
- [x] Disable the procedural low-poly BattleUnit fallback.
- [x] Add a permanent sprite-art policy and static regression checks.
- [x] Add a playable-release packager that refuses to emit a sprite-less archive.
- [x] Prevent source-only GitHub CI from uploading a misleading game archive when required art is absent.
- [ ] Verify restored pixel soldiers and pixel-isometric battlefield on the target Android device.

# Project Ember — Tasks

## v0.33.0 — Territorial Control & Frontier Fortifications

- [x] Derive territorial influence from cities, armies and watchtowers instead of fixed city-adjacency rings.
- [x] Resolve equal rival influence as disputed land and render it with a distinct border.
- [x] Add watchtower province construction, persistent influence and nearby tactical armour.
- [x] Let threatened AI kingdoms prioritize frontier watchtowers.
- [x] Restrict new settlements in rival-owned and contested territory.
- [x] Add deterministic ownership, fortification and save-compatibility smoke tests.
- [ ] Balance border pressure, tower placement and expansion pacing in long campaign playthroughs.
- [ ] Verify map rendering cost and tactical armour feedback on the target Android device.


## v0.32.0 — Strategic Kingdom AI

- [x] Evaluate treasury, resource income, army upkeep, population and current military pressure for every living AI kingdom.
- [x] Set an economy focus and a sustainable army-size target instead of using a fixed troop-count script.
- [x] Choose recruitment roles by doctrine and active enemy composition, with valid unlock-building decisions.
- [x] Prioritize market, farm or workshop development according to the kingdom's economic needs.
- [x] Gate settlement founding on reserves, net income and nearby threats.
- [x] Score expansion sites by terrain yield, local resources, neutral-site proximity and rival-city spacing.
- [x] Select war targets by distance, relative army strength and danger to the kingdom's own cities.
- [x] Add deterministic strategic AI smoke tests and static QA guards.
- [ ] Balance long campaigns and AI decision quality using real multi-dozen-turn Android playthroughs.
- [ ] Verify CPU/FPS and player-facing outcomes on the target Android device.


## v0.24.1 — Tactical Combat Expansion

- [x] Add four symmetric, deterministic terrain zones to woodland, highlands and marsh battles; keep grassland neutral.
- [x] Add forest, high-ground and marsh movement/ranged/charge modifiers without physics or pathfinding changes.
- [x] Add side/rear melee flanking and the non-stacking exposed status.
- [x] Add the +1 frontal armour bonus for the existing HOLD order.
- [x] Add role-aware target scoring while preserving direct player attack orders and stable current targets.
- [x] Add flank-hit totals to the battle result and existing result dictionary.
- [x] Add three smoke-test source files and static validation guards.
- [x] Keep campaign unit IDs and save schema unchanged.
- [ ] Import and parse with Godot 4.7.2, run all smoke tests and inspect the four biomes.
- [ ] Verify mobile zone readability, touch interaction and GPU/FPS on the target Android phone.
- [ ] Verify an old campaign save loads and a new campaign can complete a battle and return to the map.

## v0.22.0 — Strategy & UI Icon Integration

- [x] Add both supplied icon packs with their licences and original PNG variants.
- [x] Replace generic strategic city stamps with player/AI settlement sprites.
- [x] Use map-pack army/settler markers and Gridwright resource/unit/command icons.
- [x] Add contextual building and recruitment button icons without changing their callbacks or costs.
- [x] Show only gold, food and stored production; do not invent wood/stone campaign stocks.
- [x] Add icon-catalog smoke coverage and static local-resource validation.
- [ ] Import v0.22.0 in Godot 4.7.2 Android Editor and verify the new textures and GDScript parser.
- [ ] Check icon readability, touch targets and visual density on the target phone.
- [ ] Confirm a v0.21.1 save loads and that the new HUD values update after advancing a turn.

## v0.21.1 — Pixel Terrain Type Fix

- [x] Replace the invalid CanvasItem texture-filter enum on both Sprite3D props with BaseMaterial3D.TEXTURE_FILTER_NEAREST.
- [x] Add a smoke-test assertion for SpriteBase3D nearest-neighbour filtering.
- [x] Add a static QA guard for the corrected enum type.
- [x] Preserve all battlefield artwork, units, cavalry, combat and campaign systems.
- [x] Run static validation (49/49) and verify the final ZIP archive.
- [ ] Confirm Godot 4.7.2 import and runtime smoke tests in the Android Editor.


## v0.21.0 — Mythryl Pixel Terrain Battlefield

- [x] Replace only the tactical battlefield ground with the supplied 64px isometric grass, dirt, transition and shallow-water tiles.
- [x] Batch the battlefield surface into one mesh and one atlas material with nearest-neighbour filtering.
- [x] Add pack-native trees, pines, bushes, rocks, flower patches and grass cliff sprites.
- [x] Give grassland, woodland, highlands and marsh distinct road, clearing, shoreline and decoration layouts.
- [x] Preserve the original flat movement plane, collider, camera, combat systems, every unit sprite and the cavalry assets.
- [x] Validate the source package and asset paths with 48/48 static checks.
- [ ] Import with Godot 4.7.2 Android Editor and run all runtime smoke tests.
- [ ] Inspect all four biomes at close/far zoom on the target phone and measure GPU/FPS impact.

## v0.10.2 — Fog of War & Chunked Map Streaming

- [x] Add current vision around the player army, cities and active settler.
- [x] Persist explored cells as sparse encoded IDs in campaign saves.
- [x] Keep explored terrain dimmed when outside current vision; hide unknown terrain.
- [x] Hide enemy field armies outside current vision and retain remembered enemy city markers.
- [x] Stream only explored cells that intersect the viewport instead of scanning all 24,031 world coordinates.
- [x] Aggregate discovered terrain into 6×6 chunks at continent zoom.
- [x] Add fog discovery, persistence, save/load and LOD regression checks.
- [ ] Validate fog edge quality and map readability on Android.
- [ ] Measure actual FPS, CPU time and terrain instance count while zoomed out on the target device.

## v0.10.1 — Render Batch Performance Hotfix

- [x] Replace thousands of per-hex terrain draw commands with one MultiMeshInstance2D batch.
- [x] Preserve terrain colors and faction territory tinting through per-instance colors.
- [x] Replace repeated city-ownership scans with a compact claim lookup.
- [x] Extend the FPS overlay with CPU time, visible hexes and terrain batch count.
- [x] Add CI coverage for 1,024 hex instances in one batch.
- [ ] Confirm Android draw calls fall sharply on the target device.
- [ ] Measure FPS and CPU time at default, close and continent-wide zoom.
- [ ] Verify visual tile edges and faction tints on device.

## v0.10.0 — Living World & Nine AI Kingdoms

- [x] Expand the map to a radius-89 world with exactly 24,031 hexes.
- [x] Generate terrain deterministically by coordinate and world seed; avoid per-hex scene nodes and save records.
- [x] Render viewport-visible tiles only and add pan/zoom navigation for mobile and desktop.
- [x] Add nine independent AI kingdoms with capitals, rulers, cities, resources and field armies.
- [x] Advance AI economy, building queues, recruitment, population and expansion every player turn.
- [x] Give AI armies strategic movement objectives and block army/city cell overlap.
- [x] Add faction markers and the scrollable Kingdoms overview panel.
- [x] Allow tactical battles against any selected AI kingdom and save its post-battle survivors.
- [x] Preserve v0.9.x campaigns through additive world/kingdom save migration.
- [x] Add CI tests for world size, terrain determinism, AI turns and save/load.
- [ ] Verify large-map pan/zoom performance on the target Android phone.
- [ ] Verify kingdom panel readability and enemy army selection on device.
- [ ] Balance AI expansion, army sizes and movement aggression through longer campaigns.

## v0.9.5 — Compact Mobile HUD Fix

- [x] Replace the permanent strategic command grid with a compact quick dock.
- [x] Move secondary strategic actions into a collapsed-by-default drawer.
- [x] Replace the permanent tactical command grid with a compact quick dock.
- [x] Move tactical orders, control groups and settings into a scrollable command drawer.
- [x] Make Android Back close the open command drawer.
- [x] Add CI coverage for drawer default state, expand/collapse and central play-area space.
- [ ] Verify map and battlefield visibility on the target Android phone.
- [ ] Verify command drawer scrolling and one-handed access in both screen orientations.

## v0.9.4 — Mobile UX Foundation (UI-1)

- [x] Add dp conversion from screen DPI and reference viewport/window ratio; clamp DPI and support UI scale 0.8–1.6.
- [x] Refresh UI metrics on window/viewport resize and settings scale changes.
- [x] Add SafeAreaContainer with live inset recalculation and use it for strategy, battle and FPS HUD roots.
- [x] Add TouchGestureRouter with indexed multitouch, tap/double/long/drag/pinch/two-finger pan and UI input exclusion.
- [x] Retain Control-based button input and suppress duplicate emulated mouse world input in the router.
- [x] Add Haptics, Toast/ToastManager, ConfirmDialog, BottomSheet and IconButton base components.
- [x] Add initial menu, settings, confirmation and cancel SVG icons.
- [x] Handle Android Back on strategy and battle screens; handle background pause/save without writing an unfinished battle.
- [x] Set Sensor Landscape and disable automatic quit on Back.
- [x] Protect New Campaign behind a one-second destructive hold.
- [x] Add atomic .tmp/.bak campaign save replacement and backup recovery without changing JSON v1 keys.
- [x] Extend UI scale to 0.8–1.6 and migrate shared theme, SettingsPanel, legacy HUD geometry and FPS overlay dimensions to dp.
- [x] Add CI tests for dp calculation, gesture routing, UI components, destructive reset and atomic backup recovery.
- [ ] Import v0.9.4 in Godot Android Editor and verify landscape + reverse-landscape rotation.
- [ ] Verify real safe-area insets on a notched device and actual 48 dp targets at each UI scale.
- [ ] Verify one-hand right/left interaction; full left-handed mirroring is scheduled for UI-2.
- [ ] Test Back in battle/map/city, app background during battle, haptic feedback and backup recovery on device.
- [ ] Inspect UI screenshots and FPS overlay on 2400×1080, 1280×720 and 800×480 physical/emulated layouts.
- [ ] Capture and share a screenshot of battle with selected units and FPS readings.

## v0.9.3 — Combat Effects & Sound

- [x] Connect impact feedback to melee, spear, cavalry and ranged damage events.
- [x] Add cavalry charge, commander rally, muzzle flash, death dust and projectile trail effects.
- [x] Generate original short combat sound cues at runtime and route them through the existing SFX bus.
- [x] Scale fixed visual and audio pools across Low / Medium / High graphics profiles.
- [x] Cache bolt meshes/materials and reuse effect slots instead of allocating nodes for every hit.
- [x] Add CI tests for audio sample data, pool sizing, effect reuse and node budgets.
- [ ] Import v0.9.3 in Godot Android Editor and listen to the combat sound cues.
- [ ] Verify effect readability and audio balance during 20–50 unit battles on the phone.
- [ ] Measure Low / Medium FPS during large engagements.

## v0.9.2 — Battlefield Biomes & Terrain

- [x] Add grassland, woodland, highlands and marsh tactical biome profiles.
- [x] Derive the battle biome from the six neighboring strategic hexes without changing the campaign save schema.
- [x] Generate deterministic biome dressing from the battle's strategic origin cell.
- [x] Add distinct ground palettes/textures, vegetation density, woodland logs, highland rock shelves and marsh pools/reeds.
- [x] Display the selected terrain name in the tactical HUD.
- [x] Keep the original flat battlefield collider and unit movement plane; biome props are visual-only.
- [x] Add CI coverage for biome selection, deterministic seeds, profile variation, collision bounds and decoration budgets.
- [ ] Import v0.9.2 in Godot Android Editor and compare all four biomes on the phone.
- [ ] Verify marsh pool transparency and highland/woodland contrast at tactical camera zoom levels.
- [ ] Measure Low/Medium FPS with 20–50 units in each biome.

## v0.9.1 — Units

- [x] Merge each team/role static silhouette into one vertex-coloured ArrayMesh.
- [x] Merge each role's weapon/arm/banner into one animated ArrayMesh; keep a shared vertex-colour material.
- [x] Cache the ten team/role static and action mesh combinations.
- [x] Add larger readable headgear, shoulder armour, role-specific weapons, horse/rider details and commander banner.
- [x] Add idle breathing and movement sway; add sword, spear, bow, cavalry and commander-ability motion.
- [x] Add cached hit flash without a unique material per unit.
- [x] Add death fall and capped 8–10 second corpses, with lower corpse limits on Low quality.
- [x] Keep one selection/target ring and show the health bar only when selected, targeted or wounded.
- [x] Add distance/zoom-based animation LOD.
- [x] Add CI checks for two core mesh instances, shared resources and the eight-node limit with 50 units.
- [ ] Import v0.9.1 in Godot Android Editor and verify each role's silhouette and attack animation.
- [ ] Measure FPS, Draw Calls, objects, primitives and nodes with 20–50 units on Low and Medium.
- [ ] Confirm selected/wounded health bars and death corpses remain readable on the phone.

## v0.9.0 — Foundation

- [x] Add central `ArtPalette` and `ART_BIBLE.md`.
- [x] Add shared runtime `UiTheme` for strategic and tactical interfaces.
- [x] Add separate `GameSettings` persistence at `user://settings.cfg`.
- [x] Add quality presets, audio levels, interface scale, overlay, vibration and camera speed controls.
- [x] Add first-run mobile-aware quality selection.
- [x] Add `PerfOverlay` with FPS, draw calls, objects, primitives, node count and available memory counters.
- [x] Add `VisualCache` for materials, meshes and battlefield ground texture.
- [x] Route existing soldier/environment builders through cached resources.
- [x] Add Foundation smoke tests for settings persistence, Theme and resource cache.
- [ ] Import v0.9.0 into Godot Android Editor and verify both scenes.
- [ ] Check touch targets and safe-area placement on the phone.
- [ ] Record FPS/draw calls/objects/primitives for 20–50 units on Low and Medium quality.

## v0.7.0 — Hero Commanders and Progression

- [x] Add persistent ruler and enemy commander records to campaign state and save/load.
- [x] Spawn commanders as separate tactical combat units outside the 24-troop army cap.
- [x] Add commander level-scaled health, damage, armor and battlefield visuals.
- [x] Add passive leadership aura to nearby allies.
- [x] Add Battle Cry with local healing, temporary buffs, cooldown and enemy AI use.
- [x] Award hero experience from kills, damage and battle victory/defeat.
- [x] Add Leadership, Tactics and Might skill branches with five ranks each.
- [x] Add skill-point spending UI to the city panel and cooldown control to the tactical UI.
- [x] Preserve hero wounds and recover defeated commanders over campaign turns.
- [x] Add automated progression, aura, Battle Cry and persistence smoke tests.
- [ ] Import and test v0.7.0 in Godot Android Editor.
- [ ] Validate new hero UI and Battle Cry button fit/touch response on the phone.
- [ ] Balance hero aura strength, experience rewards and ability cooldowns in live battles.

## Next gameplay targets

- [x] Stage IV: recruitable lords and a persistent hero roster (implemented in v0.34.0; Android verification remains open).
- [x] Stage V: assign heroes to independent player armies (implemented in v0.35.0; Android verification remains open).
- [x] Stage VI: hero equipment slots and loot rewards (implemented in v0.36.0; Android verification remains open).
- [x] Gameplay terrain modifiers for forest cover, high ground, marsh movement and flanking (v0.24.1).
- [x] Neutral camps, resource sites and exploration rewards (v0.27.0–v0.30.0).
- [x] AI kingdom settlement expansion and strategic target planning (v0.32.0).
- [x] Add a non-mutating battle estimate before kingdom engagements using unit stats, veterancy, upgrades, role counters, commander stats and terrain; keep the actual tactical battle unchanged.
- [x] Add city list and quick switching between founded cities.
- [x] Add roads and trade routes.

## Previous v0.6.0 roster and command status

- [x] Centralized unit role data for city, save validation and tactical combat.
- [x] Added spearmen and cavalry; archery range and stable recruitment unlocks.
- [x] Expanded army capacity to 24; preserved old role IDs and saves.
- [x] Added role-aware formations, drag-box selection, four control groups and tactical camera pan/zoom.
- [x] Added roster, recruitment and role combat profile tests.

## v0.5.3 audit status

- [x] Fixed GDScript parser error in the city production queue summary.
- [x] Fixed recruitment queue message referencing an undefined variable.
- [x] Added explicit GDScript types for Godot 4.3 inference failures.
- [x] Matched the tactical scene root type to its Node3D script.
- [x] Preserved unreadable saves before creating replacement data.
- [x] Added in-bounds settler spawn selection for cities founded near the map edge.
- [x] Made Godot log errors fail CI validation.
- [x] Added automated campaign logic smoke tests.


## v0.28.0 completed — faction founding
- [x] Data-driven peoples, cultures and two-trait selection.
- [x] Faction effects on the existing three-resource economy and army.
- [x] Nine AI faction identities and matching one-time starting bonuses.
- [x] Mobile founding panel and legacy-save fallback (schema v1 retained).
- [ ] Run Godot 4.7.2 parser/import and smoke tests.
- [ ] Verify founding UI and a new campaign on Android landscape.

## Next: G — diplomacy and AI kingdoms
- [ ] Relationship scale and nine AI personality profiles.
- [ ] Weighted AI decisions for peace, trade, alliance, tribute and war.
- [ ] War reasons, proposals and war-weariness.
- [ ] Save/load regression tests and Android panel UX.

  
## v0.39 — Block 6: tactical battle forecast

- [x] Add a read-only forecast before entering a kingdom battle.
- [x] Use existing unit catalogue values, current health, veterancy, army upgrades, anti-cavalry and charge modifiers, role-target preferences, commander stats and a bounded average of battlefield-biome effects.
- [x] Show estimated victory chance with an uncertainty interval, estimated survivors/losses and the battlefield biome.
- [x] Require explicit confirmation before entering the existing tactical battle scene; do not auto-resolve or mutate the campaign from the forecast.
- [x] Preserve the existing save schema at version 1 and leave neutral-location encounters unchanged.
- [x] Add regression tests for symmetry, force size, health, veterancy, upgrades, counters, terrain, commanders, deterministic output and non-mutation.

## v0.39 — Block 7: founded city list and quick switching

- [x] Add a compact two-column list of all founded player cities to the mobile city panel.
- [x] Show each city's name, population and treasury; mark the currently active city.
- [x] Switch the active city directly from the list without returning to the strategy map.
- [x] Save the outgoing city's full record before loading the selected city's economy, queue, specialization, buildings and province improvements.
- [x] Reject invalid city indices without changing the current selection; preserve map-cell city selection through the same validated API.
- [x] Add regression tests for switching, independent treasuries, invalid indices and map-selection compatibility.
- [x] Keep `SAVE_VERSION = 1` and all existing city record fields unchanged.


## v0.39 — Block 8: roads and internal trade routes

- [x] Allow a city to build a road to another founded player city using a deterministic axial hex path.
- [x] Require every road hex to be explored, passable land and either player-owned or unclaimed; reject water, disputed and enemy-controlled cells.
- [x] Scale gold and production costs by road length and cap each city at two active route connections.
- [x] Give each connected city +1 gold per turn while the corridor remains open; suspend income if hostile/disputed ownership interrupts the road.
- [x] Persist endpoint IDs, route path and creation turn as optional campaign fields; keep SAVE_VERSION = 1.
- [x] Add mobile route construction controls and draw built routes as highlighted roads on the strategic map.
- [x] Add smoke coverage for path legality, costs, route capacity, income, persistence and hostile interruption.


## Conquest roadmap — Stage 1a

- [x] Add an optional garrison roster to player and AI city records without changing `SAVE_VERSION = 1`.
- [x] Give newly generated AI cities defensive garrisons; migrate older AI city records safely.
- [x] Add mobile city-panel controls to move existing squads between the selected field army and the active city's garrison.
- [x] Keep at least one squad in the field army when assigning troops to a garrison; allow recalling troops into an empty field army.
- [x] Include player and AI garrison maintenance in existing military upkeep.
- [x] Allow the player to assault an AI city only after its field army is defeated, using the existing tactical battle scene against the city's separate garrison.
- [x] Transfer a captured city to the player's settlement list after victory; do not restore it to the former kingdom.
- [x] Stage 1b: add AI city sieges, automated/manual city-defense resolution setting, and kingdom elimination.
- [x] Stage 1c: add defeat handling when the original capital is lost; publish the end-of-campaign defeat flow (v0.39.2).


## Conquest roadmap — Stage 1b

- [x] Make AI armies select specific enemy city targets after the defending field army is destroyed.
- [x] Add deterministic field-army and city-garrison resolution for AI-vs-AI wars.
- [x] Add AI city sieges against the player with an independently saved `Автобой / Ручной бой` campaign setting (default: Автобой).
- [x] In manual mode, pause turn resolution at the siege and launch the existing tactical battle using only the city's garrison as defenders.
- [x] On a successful manual defense, keep surviving defenders in the city and leave the field army unchanged; on defeat, transfer the city and surviving attackers to the enemy realm.
- [x] Transfer cities between AI kingdoms after deterministic siege victories; place surviving attackers in the captured city's garrison up to its capacity.
- [x] Eliminate kingdoms that lose their final city, clear their armies/outposts, treaties, war references, claims, coalition memberships and pending diplomatic offers.
- [x] Exclude eliminated kingdoms from the magic-victory race and show their status in the diplomacy panel.
- [x] Keep `SAVE_VERSION = 1`; missing defense settings in old saves default to automatic defense.
- [x] Add regression coverage for automatic/manual sieges, garrison persistence, capital-loss tracking and kingdom elimination.
- [x] Stage 1c: add defeat handling when the original capital is lost, including the end-of-campaign screen and safe save state (v0.39.2).


## v0.52.10 — Проверить на Android
- [ ] Открыть старое сохранение, сохранить и загрузить повторно; обе SAVE_VERSION остаются 1.
- [ ] Довести город до уровня 2, проверить строительство стен 1 уровня и улучшения до уровней 2–3.
- [ ] Проверить, что AI и игрок начинают осаду города вместо мгновенного захвата.
- [ ] Проверить ход за ходом прогресс, влияние силы гарнизона и стен; пустой гарнизон тоже должен ждать завершения осады.
- [ ] Проверить снижение дохода/роста и расход провизии во время осады.
- [ ] Проверить помощь союзной армии, выплату дани с временным соглашением, капитуляцию и штатный тактический штурм.
- [ ] Проверить ручную оборону города со стенами и отдельный бонус брони защитников.
- [ ] Проверить отзыв AI-армии при угрозе в тылу и очистку осады при отходе.
- [ ] Проверить ленту: не более четырёх siege-сообщений за ход.
- [ ] Снять Performance Report: draw calls должны оставаться в пределах +5% от базовых ~2626; сравнить FPS/frame time при зуме.
- [ ] Проверить видимость стен и линии осады сразу после начала (0%), на среднем и близком зуме, а также карточку города.


## v0.52.11 — Развитие героев Live World
- [x] Хранить развитие Live World отдельно от кампанийных полей героя; сохранить SAVE_VERSION = 1.
- [x] Начислять опыт за полевые победы/поражения, прогресс осады, завершение строительства и дипломатические события.
- [x] Ограничить уровень десятым; на каждом чётном уровне давать три детерминированных варианта навыка и выполнять ситуационный выбор AI.
- [x] Подключить реальные эффекты военной, экономической, дипломатической и разведывательной веток.
- [x] Добавить детерминированные гибель/плен, оплату выкупа и побег пленника.
- [x] Показать карточку героя, навыки, расположение и последние пять подвигов в существующей панели державы.
- [x] Ограничить уведомления развития героев четырьмя за ход; не добавлять новые объекты карты.
- [x] Добавить Live World hero progression smoke test и статические контрактные проверки.
- [ ] На Android открыть старое сохранение Live World, прокрутить карточки держав и проверить сохранение статуса/опыта после перезапуска.
- [ ] Дождаться двух чётных уровней и проверить выбор AI в мирное время и во время войны.
- [ ] Сверить реальные изменения урона, дохода/производства, отношений и интервала перемещения при повышении навыков.
- [ ] Проверить события боя: плен/гибель проигравшего героя, выкуп с уменьшением казны пленника и увеличением казны захватчика, побег после десяти ходов.
- [ ] Снять Performance Report и убедиться, что draw calls не превышают базовые ~2626 более чем на 5%; визуально проверить отсутствие новых маркеров и артефактов.
