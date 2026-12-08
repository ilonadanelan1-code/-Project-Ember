# Project Ember v0.52.80 — Final Corrective QA Pass 62

- Финальный аудит полного загруженного проекта выявил и исправил production-дефект размещения легенды Live World: теперь она не перекрывает navigation/event-feed панели на узких мобильных landscape viewport. Тест: 40/40.
- Добавлена защита lifecycle flush Live World audio от обращения к viewport карты после выхода карты из SceneTree.
- QA фикстуры исправлены по результатам полного smoke-прогона: аудиопул 10/10, Campaign save/load 33/33, battle panel 48/48, камера/Terrain LOD 129/129, visual layers 108/108, information panels 52/52, performance benchmark 106/106, UI metrics 18/18, RC3 UI 22/22.
- Все 145 уникальных smoke tests подтверждены: 142 прошли в агрегированном запуске; три lifecycle-теста после исправления ожидания startup worker tasks повторно прошли отдельно с exit code 0.
- Godot 4.7.2 headless project import/parser: exit 0, без parser/resource load errors. Main static QA 557/557; восемь дополнительных валидаторов 439/439.
- Инвентаризация: 1,499 literal `res://` references — 0 отсутствующих; 35 JSON, 621 images и 112 OGG signatures прошли проверки. Полный состав исходного архива был CRC-проверен.
- Синхронизированы все release metadata: 0.52.80 / Android versionCode 52080. Campaign и Live World `SAVE_VERSION = 1`.
- Известное ограничение: часть headless сцен сообщает ObjectDB/resource-in-use warnings при завершении процесса, хотя assertions успешны и exit code 0. APK не экспортировался; физическая Android-проверка и GitHub push не выполнялись.

---

---

# Project Ember v0.52.78 — Corrective QA Pass 60

- Исправлен тестовый набор Live World hero progression: каждый сценарий выкупа/плена получает независимую глубокую копию героя. Ранее успешный ransom менял общий словарь `prisoner`, из-за чего последующие тесты запускались на уже освобождённом герое.
- Добавлена явная проверка, что общий исходный captive fixture остаётся в статусе `captured` после теста выкупа.
- Полный Live World hero progression smoke test: до исправления 50 PASS / 3 ложных FAIL; после исправления 54 PASS / 0 FAIL. Производственные скрипты не менялись.
- Статический валидатор проверяет изоляцию изменяемых фикстур.
- Версия приложения и Android: 0.52.78 / versionCode 52078. Campaign и Live World `SAVE_VERSION` остаются 1.
- APK не экспортировался; полный smoke suite, длительная автономная симуляция и физическое Android-тестирование не выполнялись.

# Project Ember v0.52.77 — Corrective QA Pass 59

- Исправлено переназначение Live World героя AI после захвата города: при уплотнении массива городов ссылка на выживший город сдвигается вместе с городом; если захвачен назначенный герою город, герой переводится в полевую армию, в оставшийся город или в состояние без постоянного гарнизона при элиминации державы.
- Общая обработка удаления города покрывает оба пути: захват города AI-державой и захват AI-города игроком.
- Добавлен тест `tests/pass59_hero_city_assignment_capture_smoke_test.gd`; до исправления 5 PASS / 3 FAIL, после исправления 11 PASS / 0 FAIL.
- Campaign SAVE_VERSION = 1; Live World SAVE_VERSION = 1. Формулы экономики, дипломатии и боёв не менялись.

---

## v0.52.76 — Corrective QA Pass 58 (2026-12-08)

- Исправлен расчёт территориального влияния городов: столичный бонус теперь следует за сохранённым полем `is_capital`, а не за текущим индексом города в массиве. После захвата исторической столицы оставшийся город больше не получает лишний радиус только потому, что сместился на индекс `0`; настоящая столица сохраняет бонус даже после сдвига индекса.
- CampaignState записывает `is_capital` для городов игрока по исторической координате столицы; старые записи получают этот флаг при миграции.
- Добавлен `tests/pass58_territory_capital_flag_smoke_test.gd`: четыре регрессии для player/AI, потерянной исторической столицы и сдвинутого индекса города. До исправления все четыре проверки падали; после исправления проходят все четыре.
- `tools/qa/static_validate.py` проверяет, что влияние использует явный флаг столицы, CampaignState восстанавливает его по координате и новая регрессия присутствует.
- Не менялись формулы силы влияния, экономики, боя и населения; изменён только выбор того, какой город имеет уже существующий столичный бонус. Campaign и Live World `SAVE_VERSION = 1`.

## v0.52.75 — Corrective QA Pass 57 (2026-12-08)

- Fixed AI-turn early return while waiting for manual player-city defense: orphaned siege markers from a kingdom eliminated earlier in the same turn are now cleaned before pausing the remaining AI turns.
- The cleanup retains valid sieges maintained by living adjacent armies and preserves the pending player-defense request.
- Added `pass57_orphan_siege_manual_defense_return_smoke_test.gd` (7 checks). The pre-fix reproduction failed 1 of 7 assertions; the patched path passes all 7.
- Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas changed.
- Application and Android version synchronized to 0.52.75 / versionCode 52075.

## v0.52.74 — Corrective QA Pass 56 (2026-12-08)

- Fixed the manual player-city-defense defeat path: a city captured after the player's tactical defense now clears the former owner's `siege_state` instead of retaining a siege marker that belongs to the old ownership/war context.
- Preserved settlement loyalty, event growth/loyalty progress and active random-event state during the transfer; surviving attackers still split between the normal capped occupation garrison and field army.
- Added `pass56_manual_defense_capture_smoke_test.gd` (13 assertions). The pre-fix reproduction failed specifically on the stale siege marker; the patched path passes all 13 checks.
- Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas changed.
- Application and Android version synchronized to 0.52.74 / versionCode 52074.

## v0.52.73 — Corrective QA Pass 55 (2026-12-08)

- Fixed asymmetric player city capture: captured AI settlements now retain their settlement-owned loyalty value, pending growth/loyalty event progress, and active random events with remaining state.
- The transfer sanitizes loyalty/progress using the same bounds as campaign save/load. Garrison and siege state are deliberately reset because the previous owner's defense has ended.
- Added `campaign_capture_city_state_transfer_smoke_test.gd` (10 assertions). The pre-fix baseline reproduced four lost-state failures; all 10 assertions pass after the patch.
- Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas changed.
- Application and Android version synchronized to 0.52.73 / versionCode 52073.

## v0.52.72 — Corrective QA Pass 54 (2026-12-08)

- Fixed campaign-load normalization for realms already marked `alive = false`: stale cities, field armies, outposts and arcane victory progress are now discarded before the autonomous simulation resumes.
- Preserved living realms' city and army records while continuing the existing dead-realm order and diplomatic cleanup from Pass52–53.
- Added `pass54_eliminated_kingdom_owned_entities_load_cleanup_smoke_test.gd` with 10 focused assertions; baseline reproduction failed on all four stale-entity invariants before the patch.
- Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas were changed.
- Application and Android version synchronized to 0.52.72 / versionCode 52072.

## v0.52.71 — Corrective QA Pass 53 (2026-12-08)

- Fixed legacy campaign-load diplomacy normalization: a kingdom already marked `alive = false` now receives the same diplomatic cleanup as a realm eliminated during live conquest.
- Removes stale wars, treaties, vassal/overlord references, casus belli, war initiator/target IDs, and eliminated members/targets from containment coalitions.
- The loader now passes the current campaign turn into kingdom-reference normalization so diplomatic cleanup timestamps remain consistent.
- Restored pending diplomacy offers are filtered when their sender is eliminated or a call-to-war offer targets an eliminated realm; unrelated offers between living realms remain available.
- Added `pass53_dead_kingdom_diplomacy_load_cleanup_smoke_test.gd` (9 assertions) and extended main static validation for the new load path.
- Clean-exit focused runtime verification: 399 PASS / 0 FAIL across 9 processes. Live World diplomacy printed 22 PASS assertions but did not complete process teardown before timeout and is excluded from that total.
- Static QA: main 550/550; GDScript cleanup 27/27; persistence/structure 39/39; Android input/lifecycle 65/65; simulation audit 34/34; siege 69/69; memory/resources 19/19; Live World notifications 41/41; visual atlas 145/145.
- Application and Android version synchronized to 0.52.71 / versionCode 52071. Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas were changed.
- Full parser, full smoke suite, long-duration autonomous simulation, APK export and physical Android-device testing were not performed. Verify versionCode against Play Console history before publication.


## v0.52.70 — Corrective QA Pass 52 (2026-12-08)

- Added `KingdomAI.clear_eliminated_kingdom_orders()` and applied it to AI last-city elimination, CampaignState player capture, cityless turn cleanup and dead-kingdom save normalization.
- Eliminated kingdoms now drop their own outgoing war order, independent strategic target, neutral expedition target, cached route, siege retry state and pending player siege data.
- Preserved final history text and both Campaign / Live World `SAVE_VERSION = 1` schemas.
- Added `pass52_eliminated_kingdom_own_orders_smoke_test.gd` (79 assertions).
- Updated Android release-readiness version expectations to 0.52.70 / 52070.
- Refreshed `BUILD_INFO.txt` so the build passport matches project and Android export metadata.

## v0.52.69 — Corrective QA pass 51 (2026-12-08)

- Fixed player-led siege restoration for multi-army campaigns. Kingdom reference normalization now resolves the exact saved `attacker_army_id` against the loaded `player_armies` roster instead of validating only the currently selected army mirrored by `player_cell`.
- A player siege is retained when its identified army exists, has surviving combat strength, remains inside the world and is adjacent to the besieged city while the war treaty is active. A missing, depleted, distant or invalid identified army clears the stale siege marker.
- Legacy saves without `attacker_army_id` retain the selected-primary-army fallback; Campaign `SAVE_VERSION` remains 1.
- `CampaignState.load_campaign()` passes its already normalized player-army roster to kingdom-reference normalization.
- Expanded `campaign_ai_kingdom_reference_normalization_smoke_test.gd` to 35 assertions, including a real two-army save/load fixture where the primary army is selected and a different army maintains the siege.
- Focused Godot 4.7.2 verification: 475 PASS / 0 FAIL across 12 processes: kingdom reference normalization / real campaign load (35), player army (58), city siege (28), campaign capture and war-order remap (21), multi-front siege contention (17), save/load validation (79), AI war-order lifecycle (109), strategic AI (51), simultaneous settlement capture and army split (20), allied siege relief (10), campaign city-load remap (16), Android Release Readiness (31).
- Static checks: main source validator 547/547; GDScript cleanup 27/27; persistence structure 39/39; Android input/lifecycle 65/65; simulation audit 34/34; siege static validation 69/69; memory/resource audit 19/19; Live World notifications 41/41.
- Save/load validation retains an existing shutdown warning of 4 ObjectDB instances and 2 resources still in use; all 79 assertions pass and the process exits with code 0.
- Application and Android version synchronized to 0.52.69 / versionCode 52069. Campaign and Live World `SAVE_VERSION` remain 1. No gameplay balance, economy, combat or population formulas were changed.
- Full project parser, full smoke suite, long-duration autonomous simulation, APK export and physical Android-device testing were not performed. Verify versionCode against Play Console history before publication.

## v0.52.68 — Corrective QA pass 50 (2026-12-08)

- Fixed multi-front siege contention: an army no longer holds a strategic city target when another active attacker already owns the siege.
- The planner skips settlements held by another valid siege on both AI and player fronts, and releases stale locked city orders so another front can select a free settlement.
- Active foreign siege ownership and its accumulated progress remain intact; orphaned markers are cleared when the former siege owner is defeated, empty, combat-exhausted, outside the siege perimeter, or no longer at war.
- Added `ai_army_multi_front_siege_contention_smoke_test.gd` with 17 assertions covering AI/player city retargeting, active ownership, abandoned/defeated siege cleanup, and immediate replacement sieges.
- Updated two legacy static QA expectations to check the current world-radius-aware route decoder; renamed test-only `seed` locals/parameters to avoid shadowing the global `seed()` function. These are QA/tooling-only changes.
- Application and Android version synchronized to 0.52.68 / versionCode 52068. Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas were changed.

## v0.52.67 — Corrective QA pass 49 (2026-12-08)

- Fixed AI-versus-AI field-battle re-engagement: an attacker now checks whether the target defender has already participated in a field battle during the same turn. A second attacker waits without applying additional casualties or receiving a false battle marker; the engagement becomes available on the following turn. Empty defeated armies are still cleaned up before this guard.
- Added `ai_army_defender_single_battle_per_turn_smoke_test.gd` with 12 assertions. The test reproduces the former defect on v0.52.66 (3 FAIL / 10 checks), then verifies one battle per defender per turn, no duplicate casualty application, no attacker lock when the battle is blocked, and normal re-engagement on the next turn.
- Focused Godot 4.7.2 verification: defender re-engagement 12 PASS; field-battle turn lock 11 PASS; AI war-order lifecycle 109 PASS; army movement recovery 20 PASS; route-target revalidation 7 PASS; multi-army chokepoint contention 8 PASS; simultaneous settlement capture / army split 20 PASS; Live World AI conquest 25 PASS; campaign capture war-order remap 21 PASS. Total: 233 PASS / 0 FAIL across nine completed processes.
- The new defender-lock regression test shuts down AudioManager and exits without ObjectDB/resource teardown warnings. Existing warning status from older unrelated tests is not reclassified by this pass.
- Dependency-free static validation and Android input/lifecycle validation are recorded separately after release cache cleanup. Android Release Readiness validates project/export metadata and selected resources; it does not prove APK export.
- Application and Android version synchronized to 0.52.67 / versionCode 52067. Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population or balance formulas were changed.
- Full project parser/full smoke suite, long-duration autonomous simulation, APK export and physical-device validation were not performed. Android build-tools availability remains a blocker for APK export.

## v0.52.66 — Corrective QA pass 48 (2026-12-08)

- Fixed Live World lifecycle persistence: when the application is backgrounded or the Live World scene exits, pending turn-result items are now synchronously drained before the save snapshot is captured. This preserves delayed event messages, random-event records and battle reports from a turn whose simulation worker already completed.
- Lifecycle flushing uses the same turn-result item processor and finalization path as normal frame-budgeted commits. It clears audio-only motion state, suppresses UI refresh during teardown, and finalizes the completed turn exactly once. Repeated lifecycle flushes are idempotent.
- Added `live_world_lifecycle_result_flush_smoke_test.gd` and its runnable scene with 13 assertions covering queue drain, message/random-event/battle persistence, random-event identity/metadata, completion serial and repeated flush behavior.
- Focused Godot 4.7.2 verification: lifecycle result flush 13 PASS; autosave cadence 7 PASS; Live World simulation scene 46 PASS; save/load validation 77 PASS. Total: 143 PASS / 0 FAIL across four completed processes.
- Known teardown warnings remain in the autosave, Live World simulation and save/load test processes (ObjectDB/resource-in-use warnings); all assertions pass and each process exits with code 0. The new lifecycle regression process exits without these warnings.
- Dependency-free static validation: 535/535. Android input/lifecycle static validation: 65/65.
- Application and Android version synchronized to 0.52.66 / versionCode 52066. Campaign and Live World `SAVE_VERSION` remain 1. No gameplay, economy, combat, population or balance formulas were changed.
- Full project parser/full smoke suite, long-duration autonomous simulation, APK export and physical-device validation were not performed. Godot is 4.7.2 Stable; Godot import reports Android build-tools unavailable.

## v0.52.65 — Corrective QA pass 47 (2026-12-08)

- Fixed Live World autosave cadence when the world continues advancing during asynchronous disk IO. The scene now records the turn represented by the detached snapshot and, after a successful write, derives the pending-turn counter from the current turn minus that snapshot turn. This prevents turns accrued during a save from being discarded and delaying the next autosave.
- Added `live_world_autosave_cadence_smoke_test.gd` and its scene with seven regression assertions covering same-turn saves, one/nine/ten/more post-snapshot turns, a lower restored turn and a missing snapshot marker.
- Focused Godot 4.7.2 verification: autosave cadence 7 PASS / 0 FAIL; Live World simulation scene 46 PASS / 0 FAIL; save/load validation 77 PASS / 0 FAIL. Android Release Readiness is checked separately and validates export-preset configuration only.
- Static source checks were extended to enforce the saved-snapshot turn marker, cadence restoration and regression cases. Android input/lifecycle checks remain separately scoped.
- Application and Android version synchronized to 0.52.65 / versionCode 52065. Campaign and Live World `SAVE_VERSION` remain 1. No gameplay, economy, combat, population or balance formulas were changed.
- Full project parser/full smoke suite, long-duration autonomous simulation, APK export and physical-device validation were not performed. Godot is 4.7.2 Stable; the Android build-tools limitation from Pass46 remains unverified for this pass.

## v0.52.64 — Corrective QA pass 46 (2026-12-08)

- Hardened `LiveWorldSimulator.is_valid_save_data()`: map bounds are now derived from the `world_size_id` stored in the save payload, not the mutable global active-world radius. This prevents stale process state from validating a coordinate against the wrong map size.
- Validated kingdom capital and army positions, war targets, city/outpost cells, neutral-location cells, observer-realm cells, cached route steps and cached route targets. Invalid numeric types, malformed arrays and out-of-world coordinates are rejected before restore or save.
- Restricted the empty-array `[]` sentinel to the optional `war_target_cell`. Present army, capital, city and neutral-location coordinates cannot use an empty array to bypass validation. Missing optional legacy fields remain compatible with `SAVE_VERSION = 1`.
- The Live World save worker is regression-tested to reject an invalid snapshot before creating or replacing primary, temporary or backup save files.
- Fixed a CampaignState startup-shutdown task join issue: startup worker IDs are claimed and cleared before waiting, so node-exit cleanup cannot wait twice on the same task. The Live World integration log no longer reports `Invalid Task ID`.
- Stabilized the Live World integration test: it waits for CampaignState's asynchronous startup and Live World's map/HUD bootstrap before checking scene nodes. Speed arithmetic is isolated from the adaptive interval floor.
- Added `live_world_save_coordinate_validation_smoke_test.gd` (23 assertions) and expanded `campaign_startup_lifecycle_smoke_test.gd` (9 assertions). Updated static lifecycle checks and Android release metadata.
- Focused Godot 4.7.2 verification: 186 PASS / 0 FAIL across five processes: Live World save-coordinate validation (23), save/load validation (77), Live World simulation scene (46), Android Release Readiness (31), and CampaignState startup lifecycle (9).
- Dependency-free static validation: 529/529 checks. Android input/lifecycle static validation: 65/65 checks.
- Known test-shutdown warnings: save/load validation exits with 4 ObjectDB instances / 2 resources still in use; Live World simulation exits with 6 ObjectDB instances / 2 resources still in use. The Live World run passes all assertions and exits with code 0; `Invalid Task ID` was not present after the shutdown fix.
- Application and Android version synchronized to 0.52.64 / versionCode 52064. Campaign and Live World `SAVE_VERSION` remain 1. No gameplay, economy, combat, population or balance formulas were changed.
- Full project parser and full smoke suite were not run. The separate `world_location_smoke_test.gd` attempt timed out without usable results and is not included in pass totals. Long-duration autonomous simulation, APK export and physical Android-device testing were not performed. Godot editor import reported that Android build-tools are unavailable; versionCode must be checked against Play Console history before publication.

## v0.52.63 — Corrective QA pass 45 (2026-12-08)

- Hardened range-based campaign interactions against out-of-world coordinates: `move_selected_player_army()`, `capture_kingdom_city()`, `begin_location_battle()`, `get_leyline_nexus_assault_block_reason()`, `can_manage_active_city_garrison()` and `can_manage_leyline_garrison()` now validate the relevant army and target cells before accepting adjacency.
- Missing neutral-location / leyline-node cell arrays now use an explicit invalid fallback instead of silently resolving to the world origin. Invalid coordinates cannot start a neutral battle, trigger a leyline war declaration, or authorize garrison transfers.
- Added `campaign_location_battle_bounds_smoke_test.gd` with 52 assertions covering invalid player positions, invalid/missing target coordinates, failed attack side effects, direct city capture, army movement, both garrison transfer directions, and valid in-world positive controls.
- Focused Godot 4.7.2 validation: 342 PASS / 0 FAIL across nine processes: location-boundary regression (52), world location (63), leyline retake (38), city capture / war-order remap (21), player army (58), city-assault bounds (15), battle-entry guards (33), repeated city attack after peace (31), Android Release Readiness (31). The full project smoke suite and full parser suite remain deferred.
- Dependency-free static validation: 525/525 checks. The validator's outdated source expectations for campaign city loading, save-time trade-route index remapping and the Stage 1b siege fixture were aligned with current code; three new Pass45 map-bounds assertions were added.
- The existing `leyline_nexus_retake_smoke_test` exits with 4 ObjectDB instances / 2 resources still in use in both this patched copy and a clean, unmodified v0.52.62 extraction; all 38 assertions pass. This shutdown warning predates Pass45 and was not introduced by these changes.
- Application and Android version synchronized to 0.52.63 / versionCode 52063. Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, population, or balance formulas were changed. APK was not exported; versionCode must be checked against Play Console history before publication.

## v0.52.62 — Corrective QA pass 44 (2026-12-08)

- Hardened `CampaignState.begin_city_battle()` so the player's selected army must be inside the active world before a city siege can start. An invalid off-map army cell can no longer pass the adjacency-distance check, declare war, or create siege progress.
- Hardened delayed `_begin_player_city_assault_battle()` entry: invalid target-city coordinates are rejected before selecting/activating the besieging army, and the activated army position is revalidated before the battle starts. Rejected malformed siege targets no longer switch the selected player army.
- Added `campaign_city_assault_world_bounds_smoke_test.gd` with off-map player-position rejection, no-war/no-siege assertions, a valid adjacent siege positive control, and invalid delayed-target army-selection regression coverage.
- Focused Godot 4.7.2 checks: 220 PASS / 0 FAIL across seven processes, including Android Release Readiness 31/31. Full project smoke suite, full project-context parser, long-duration Live World simulation, APK export and physical-device validation remain deferred.
- Campaign and Live World `SAVE_VERSION` remain 1. Android versionCode 52062 is a local release candidate and must be checked against Play Console history before publication. APK was not exported.

## v0.52.60 — Corrective QA pass 42 (2026-12-08)

- Hardened `CampaignState.begin_battle()` so direct tactical entry revalidates the target kingdom's alive state, non-empty field army, valid on-map army coordinates, player position and adjacency before it can declare war or enter battle state.
- Hardened `get_battle_estimate()` to reject saved enemy army coordinates outside the world; the automatic-battle path now rejects the same invalid state before calculating a battle.
- Kept the existing vassal and truce protections at the battle-entry boundary. A valid adjacent attack after peace still begins war only when the battle is actually started.
- Manual player-city defense now requires an active war. Peace cleanup independently removes stale `pending_player_siege` handoffs even when a damaged legacy record no longer contains its matching detailed war order; resuming a stale pending siege during peace drops the marker instead of opening combat.
- Added `campaign_battle_entry_guards_smoke_test.gd` (31 checks) and aligned legacy battle / manual-defense test fixtures with real adjacency and wartime preconditions. Added clean AudioManager teardown to related tests.
- Focused Godot 4.7.2 checks: 353 PASS / 0 FAIL across 12 runtime test processes; Android Release Readiness: 31/31. Combined focused result: 384 PASS / 0 FAIL across 13 processes. Full project suite, full parser suite and long-duration Live World simulation remain deferred.
- Campaign and Live World `SAVE_VERSION` remain 1. Android versionCode 52060 is a local release candidate and must be checked against Play Console history before publication. APK was not exported.

## v0.52.59 — Corrective QA pass 41 (2026-12-08)

- Fixed city-assault validation order: CampaignState now verifies truce, range, player army availability, and siege ownership before declaring war.
- Failed out-of-range assaults and attempts to replace another besieger no longer trigger an unintended new war.
- Added an integration smoke test for peace acceptance, active truce, truce expiry, repeat assault, and city transfer to a new owner.
- Verified former-owner siege retry cooldown is cleared when its city is captured by another realm.
- Campaign and Live World `SAVE_VERSION` remain 1. Android versionCode 52059 is a local release candidate and must be checked against Play Console history before publication. APK was not exported.

## v0.52.58 — Corrective QA pass 40 (2026-12-08)

- Fixed player-accepted and AI-accepted peace handling: clear the AI field-war order, AI siege markers on player cities, and player siege markers on the AI realm immediately.
- Added `CampaignState._clear_player_ai_peace_siege_state()` as the shared peace-finalization path for both diplomacy entry points.
- Added `campaign_player_peace_clears_ai_siege_smoke_test.gd` to cover both offer directions and both siege ownership directions.
- Campaign and Live World `SAVE_VERSION` remain 1. Android versionCode 52058 is a local release candidate and must be checked against Play Console history before publication. APK was not exported.

## v0.52.57 — Corrective QA pass 39 (2026-12-08)

- Fixed `KingdomAI.remap_war_city_orders_after_city_removal()` so `siege_retry_target_key` follows the same surviving city when a defender city before it is removed.
- If the removed city is itself the retry target, the key and `siege_retry_after_turn` are cleared. The existing cooldown expiry is preserved for surviving targets.
- Applies to AI defender cities and player defender cities (`defender_id = -1`).
- Added `campaign_siege_retry_index_remap_smoke_test.gd` and extended the real `CampaignState.capture_kingdom_city()` integration test.
- Focused Godot 4.7.2 checks: 236 PASS / 0 FAIL across 10 focused test processes; project-context parser 238 scripts checked / 0 failed.
- Campaign and Live World `SAVE_VERSION` remain 1. Android versionCode 52057 is a local release candidate and must be checked against Play Console history before publishing. APK was not exported.
- Full project smoke suite, long-duration autonomous simulation and physical-device validation remain deferred until requested.

## v0.52.55 — Corrective QA pass 37 (2026-12-08)

- Extended `tests/ai_last_city_rear_threat_siege_recall_smoke_test.gd` to cover the full post-recall target cycle through production `_move_army()`: the AI switches to the first live rear-front army, switches to the second after the first is removed, and resumes the original city siege only after both rear threats are gone.
- The new integration sequence verifies that a defensive recall does not immediately cause the same siege objective to restart while hostile rear-front armies remain active, and that the resumed objective points to the original surviving city cell.
- No production gameplay code, combat, economy, unit-balance, movement scheduler, or save-schema logic changed in this pass. The cycle was already handled by normal strategic target selection; this pass adds regression coverage.
- Focused Godot 4.7.2 checks: siege-recall cycle 29 PASS; multi-city loss/recovery 23; multi-front threat assessment 12; Strategic AI 51; city siege 28; simultaneous settlement capture / army split 20; Live World AI Conquest 25; Android Release Readiness 31. Total: 219 PASS / 0 FAIL across eight focused smoke-test processes. All eight exited with code 0; logs contain no script/parse errors, ObjectDB leak warnings or resources-still-in-use warnings.
- Project-context parser: 236 GDScript scripts checked / 0 failed. Parser process exited cleanly.
- Application version synchronized to 0.52.55 and Android versionCode to 52055. Campaign and Live World `SAVE_VERSION` remain 1. APK was not exported.
- Full project smoke suite, long-duration autonomous world simulation, APK export and physical-device validation were not run; the full run remains deferred until explicitly requested.
- Production GDScript under `scripts/`: 90 files, 44,081 nonblank/non-comment lines and 49,600 physical lines. Test code is excluded from this count.

## v0.52.54 — Corrective QA pass 36 (2026-12-08)

- Fixed rear-threat siege recall after the historic capital has been captured. If the capital is still owned, the existing capital-focused threat rule remains unchanged.
- After capital loss, the remaining owned cities become defensive anchors. Active war field armies within the established threat radius are considered against those anchors; qualifying forces on multiple fronts are combined against the existing siege-recall ratio.
- Empty enemy armies, eliminated realms, distant armies and peace relations do not contribute false rear-threat strength.
- When recall occurs after capital loss, the besieging army retreats toward its nearest remaining owned city instead of moving toward the lost capital.
- Confirmed that siege recall does not consume or rewrite the garrison in either the besieged target city or the defender's final surviving city.
- Added `ai_last_city_rear_threat_siege_recall_smoke_test.gd` with 23 integration checks, including two individually sub-threshold rear armies whose combined strength exceeds the existing threshold, garrison preservation, empty-army and peace exclusions, eliminated-enemy exclusion, and unchanged behavior while the capital is still owned.
- Fixed `city_siege_smoke_test.gd` teardown and `tools/qa/parse_all_scripts.gd` teardown to stop menu audio and wait for the mixer; both now exit without ObjectDB/resource-leak warnings.
- Project-context parser: 236 scripts checked / 0 failed, clean exit. Targeted Godot 4.7.2 tests: 313 PASS / 0 FAIL across 8 processes. Android Release Readiness: 31/31. Full smoke suite and APK export were not run.
- Production GDScript under `scripts/`: 90 files, 44,081 nonblank/non-comment lines and 49,600 physical lines. Campaign and Live World `SAVE_VERSION` remain 1.
- Application version synchronized to 0.52.54 and Android versionCode to 52054. No combat, economy, unit-balance or save-version formulas changed; APK not exported.

## v0.52.53 — Corrective QA pass 35 (2026-12-08)

- Fixed a multi-front threat-assessment defect in `strategic_ai_planner.gd`: the expansion gate now compares the realm's field army with the strongest valid nearby hostile field army, not just the nearest hostile army. Nearest-threat distance/strength remains separately reported.
- Prevented empty enemy field-army arrays from being counted as physical threats while retaining the correct active-war flag.
- Added `strategic_ai_multi_front_threat_strength_smoke_test.gd` covering weak-nearest/stronger-farther enemies in opposite record orders and empty-field-army handling.
- Added `ai_multi_city_loss_recovery_smoke_test.gd`, an integration simulation of two settlement losses, historical-capital loss without false capital promotion, correct city-array reindexing, final-city/garrison preservation, defensive recruitment priority, and field-army recovery.
- Focused Godot 4.7.2 checks: multi-front threat 12 PASS; multi-city loss/recovery 23; Strategic AI 51; AI settlement cap 5; simultaneous capture/army split 20; settlement economy 35; Live World AI conquest 25; Android Release Readiness 31. Total 202 PASS / 0 FAIL across eight focused processes. All exited with code 0 and final logs were checked for parser errors and resource leaks.
- No combat, economy or unit-balance formulas changed. Campaign and Live World `SAVE_VERSION` remain 1.
- Application version synchronized to 0.52.53 and Android versionCode to 52053; APK not exported.
- Full project parser/smoke suite, long-duration world simulation, APK export, and physical-device validation were not run; full run remains deferred until requested.

## v0.52.52 — Corrective QA pass 34 (2026-12-08)

- Added `ai_simultaneous_settlement_capture_army_split_smoke_test.gd`, an integration simulation in which two different AI attackers capture two cities of the same defender during the same campaign turn. The test verifies city-index remapping after the first capture, both captured map cells, and the 12-unit garrison / 4-unit remaining field-army split for each 16-survivor force.
- Verified that every surviving unit is preserved exactly once between the captured city garrison and the attacker's remaining field army; no unit is lost or duplicated.
- Verified that elimination of the former defender clears obsolete orders and that a surviving attacker selects a different active enemy front while retaining its remaining field units.
- No production gameplay code, army AI, economy, siege, combat, or balance formulas were changed in this pass; this is a focused integration-test and release-metadata update.
- Focused Godot 4.7.2 checks: simultaneous settlement capture / army split 20 PASS; CampaignState capture / war-order remap 17; Live World AI conquest 25; Strategic AI 51; settlement economy 35; AI settlement cap 5; Player Army 58; Conquest Stage 1b 36; Android Release Readiness 31. Total: 278 PASS / 0 FAIL across nine focused processes.
- All focused processes exited with code 0. Final logs were checked for parser errors, failed tests, ObjectDB leak warnings, and resources-still-in-use warnings.
- Application version synchronized to 0.52.52 and Android versionCode to 52052. Campaign and Live World `SAVE_VERSION` remain 1. APK was not exported.
- Full project parser/smoke suite, long-duration simulation, APK export, and physical-device validation were not run; the full run remains deferred until requested.

## v0.52.51 — Corrective QA pass 33 (2026-12-08)

- Added `ai_army_multi_chokepoint_fairness_smoke_test.gd` to exercise four, five, and six peaceful AI armies sharing a narrow corridor under ascending, reverse, and rotated processing orders.
- The test mirrors the production 2–4-turn movement cooldown schedule and verifies that every army reaches its own assigned neutral target, that no cells overlap, and that processing order does not reassign any destination.
- Across the tested layouts, processing-order changes produced a maximum 10-turn completion-time difference (test bound: 12 turns, equal to three maximum movement intervals). This records a bounded timing variance rather than claiming perfectly order-independent scheduling.
- No production gameplay code, economy, combat, pathfinding, or balance formulas were changed in this pass; this is a focused test and release-metadata update.
- Focused Godot 4.7.2 checks: fairness 57 PASS; two-army chokepoint 20; three-army chokepoint 8; movement recovery 20; route target revalidation 7; war-order lifecycle 109; kingdom pathfinding 22; strategic AI 51; Live World AI conquest 25; Android Release Readiness 31. Total: 350 PASS / 0 FAIL across ten focused processes.
- All focused processes exited with code 0; final logs were checked for parser errors, failed tests, ObjectDB leaks, and resources still in use.
- Application version synchronized to 0.52.51 and Android versionCode to 52051. Campaign and Live World `SAVE_VERSION` remain 1. APK was not exported.
- Full project parser/smoke suite, long-duration simulation, APK export, and physical-device validation were not run.

## v0.52.50 — Corrective QA pass 32 (2026-12-08)

- Added `ai_army_multi_chokepoint_contention_smoke_test.gd`, an integration simulation with three peaceful AI armies sharing one one-cell-wide corridor. The test verifies repeated reciprocal crossings, independent destination completion, unique cell occupancy, and exclusion of the peaceful swap mechanism during war.
- The first draft of the fixture exposed a test setup issue: neutral expeditions need at least three units to qualify for neutral-location selection. The fixture now uses a valid four-unit force per army; no production movement behavior or balance values were changed.
- Focused Godot 4.7.2 checks: multi-army chokepoint 8 PASS; two-army chokepoint 20; movement recovery 20; route target revalidation 7; war-order lifecycle 109; strategic AI 51; Live World AI conquest 25; Android Release Readiness 31. Total: 271 PASS / 0 FAIL across eight focused processes.
- All focused processes exited with code 0. No ObjectDB leak or resource-in-use warnings were present in final logs.
- Application version synchronized to 0.52.50 and Android versionCode to 52050. Campaign and Live World `SAVE_VERSION` remain 1. APK was not exported.
- Full project parser/smoke suite, long-duration simulation, APK export, and physical-device validation were not run.

## v0.52.49 — Corrective QA pass 31 (2026-12-08)

- Fixed a reproducible mutual deadlock between two peaceful AI armies facing each other in a one-cell-wide passage. When normal movement cannot produce a legal next step, adjacent peaceful armies with distinct valid targets may atomically exchange their current cells only when each reciprocal move reduces distance to its own target.
- Cleared both cached routes after the crossing while retaining each army's own strategic target; rescheduled the yielding army's next movement delay. No unit stacking is introduced. Armies at war and same-direction traffic are excluded.
- Added `ai_army_chokepoint_contention_smoke_test.gd` with real `_move_army()` integration coverage for mutual crossing, target retention, no stacking, war exclusion, and same-direction behavior.
- Corrected `kingdom_pathfinding_smoke_test.gd` fixture to serialize the current army cell and the complete legal BFS route; production route validation was not weakened.
- Focused Godot 4.7.2 checks: chokepoint contention 20 PASS; movement recovery 20; route target revalidation 7; war-order lifecycle 109; kingdom pathfinding 22; strategic AI 51; Live World AI conquest 25; Android Release Readiness 31. Total 285 PASS / 0 FAIL across eight focused processes.
- Campaign and Live World `SAVE_VERSION` remain 1. No economy, combat, or balance formulas were changed.
- Synchronized application version to 0.52.49 and Android versionCode to 52049; APK not exported.
- Full project suite, long-duration simulation, APK export, and physical-device validation were not run.

## v0.52.48 — Corrective QA pass 30 (2026-12-08)

- Added a focused AI army movement recovery regression test covering cached-route completion, temporary blockers, fully blocked corridors, BFS recovery after a passage opens, and destroyed/reappearing enemy field-army targets.
- Confirmed the tested movement-recovery paths were already correct; no production gameplay logic or balance formulas were changed in this pass.
- Focused Godot 4.7.2 checks: movement recovery 20 PASS; route target revalidation 7; war-order lifecycle 109; strategic AI 51; Android Release Readiness 31. Total 218 PASS / 0 FAIL across five focused processes.
- Campaign and Live World `SAVE_VERSION` remain 1. APK not exported.

## v0.52.47 — Corrective QA pass 29 (2026-12-08)

- Clear both sides' saved AI war orders and movement-route caches when autonomous AI-AI diplomacy resolves a war through peace; the same cleanup remains in the forced-truce path.
- Remap all surviving AI city-target orders and player-city siege references after an AI city is captured, regardless of whether the capture occurs through the AI conquest resolver, the player's manual capture path, or a battle-side city removal.
- Clear orders targeting a captured city, and clear all city/army references when the former realm loses its final city or its field army is destroyed.
- Hardened realm-reference cleanup for stale `target_kingdom_id` pointers that remain after detailed `war_target_*` data has already been cleared. The cleanup preserves any unrelated active war order.
- Added real integration coverage for `CampaignState.capture_kingdom_city()` both when a realm retains a city and when its final city is captured; added a Live World diplomacy simulation that verifies active saved orders are cleared when AI-AI peace actually occurs.
- Updated affected test teardown so AudioManager and streamed OGG resources are released before process exit.
- Targeted Godot 4.7.2 checks: AI army war-order lifecycle 109 PASS; CampaignState capture/index remapping 17 PASS; Live World diplomacy/automatic AI-AI peace 22 PASS; AI army route validation 7 PASS; commander city references 12 PASS; AI kingdom reference normalization 30 PASS; campaign runtime 19 PASS; diplomacy 109 PASS; player army 58 PASS; strategic AI 51 PASS; Live World conquest 25 PASS; forced truce 22 PASS. Total 481 PASS / 0 FAIL across 12 focused processes; all exited cleanly without ObjectDB/resource leak warnings.
- Campaign and Live World `SAVE_VERSION` remain 1. No economy/balance formulas or combat values were changed. Android Release Readiness is checked separately; APK not exported.
- Synchronized application version to 0.52.47 and Android versionCode to 52047; APK not exported.

## v0.52.46 — Corrective QA pass 28 (2026-12-07)

- Remapped AI commander city-location references when invalid kingdom cities are filtered during load.
- Hardened saved AI army routes: reject repeated cells, invalid/non-contiguous paths, stale endpoints, and route targets that no longer match their strategic target.
- Revalidate cached war-target routes against the normalized target position; preserve pathfinding so stale paths can be recalculated.
- Added targeted regression coverage for commander city remapping, army route validation, and stale enemy-army target movement.
- Fixed teardown in affected hero, army, commander, and campaign smoke tests so AudioManager and streamed audio resources are released before test exit.
- Fixed a duplicate local declaration in hero save compatibility test; run the commander ability integration test through its project scene/autoload context.
- Synchronized application version to 0.52.46 and Android versionCode to 52046; APK not exported.
- SAVE_VERSION remains 1.
- Full project suite intentionally deferred; only listed targeted smoke groups were run.

## v0.52.45 — Corrective QA pass 27 (2026-12-07)

- Hardened AI kingdom city normalization. Malformed/fractional, out-of-world, water/void and duplicate-cell city records are rejected, and original saved city indexes are mapped to normalized indexes.
- Added cross-kingdom reference normalization during the real CampaignState load path. AI war targets to cities, player-city war targets and pending manual sieges now follow index compaction; references to discarded cities are cleared rather than redirected.
- Replaced silent war-target index clamping with strict integer/range validation. Validated target kingdom liveness, active war treaty, target army/city presence, target-cell identity and stale movement-route cache.
- Validated siege-attacker links against living kingdoms, active war treaties, available armies and adjacency. Player-attacked AI cities now require the player army to remain adjacent for the saved siege state to persist.
- Added direct normalization checks plus an end-to-end save/load fixture for a filtered AI water-city and its cross-kingdom war target. Added a negative fixture proving a reference to the discarded old index is cleared.
- Fixed audio teardown in the Live World AI conquest, diplomacy, city-development, Conquest Stage 1a/1b and kingdom-pathfinding smoke tests; these tests now shut down the auto-playing menu OGG stream before exit.
- Refreshed two stale test expectations uncovered by adjacent checks: city building-upgrade catalog count is seven (including walls), and the expected siege message now uses the correct Russian phrase “ручной штурм”. No gameplay balance or runtime behavior was changed by these test-only corrections.
- Focused Godot 4.7.2 checks: AI kingdom reference normalization/load integration 30 PASS; strategic AI 51 PASS; Live World AI conquest 25 PASS; campaign runtime 19 PASS; legacy city migration 16 PASS; player city-load remapping 16 PASS; diplomacy 109 PASS; Android Release Readiness 31 PASS; Conquest Stage 1a 33 PASS; Kingdom pathfinding 22 PASS; City development 65 PASS; Conquest Stage 1b 36 PASS. Total 453 PASS / 0 FAIL across twelve focused processes. All processes exited cleanly without ObjectDB/resource leak warnings.
- Campaign and Live World `SAVE_VERSION` remain 1. No gameplay formulas, combat/economy balance constants or public gameplay APIs changed. Full project tests, long simulation and Android APK export were not run.
- Synchronized application version to 0.52.45 and Android versionCode to 52045; APK not exported.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.45_RU.md`.

## v0.52.44 — Corrective QA pass 26 (2026-12-07)

- Hardened player-city restoration in `CampaignState`: malformed/fractional coordinate pairs, cells outside the active world, water cells and duplicate city cells are rejected before records enter the runtime city list.
- Added source-index to normalized-index mapping. Active city, settler origin, settler queue ownership and both endpoints of trade routes now follow the correct city after invalid records are removed; invalid or collapsed routes are dropped.
- Preserved legacy single-city migration when the `cities` key is absent and explicit empty-city saves when the key is present. If a non-empty city list is wholly corrupt, restore from the legacy active city only when its cell is founded, in-bounds land; otherwise abort before automatic save to protect the source save.
- AI kingdom city-list compaction was intentionally left for a separate audit because cross-kingdom war-target references use those indices and must be remapped together.
- Focused Godot 4.7.2 checks: city-cell normalization 13 PASS; city-load reference remapping 16 PASS; legacy city migration 16 PASS; campaign runtime 19 PASS; settlement links 12 PASS; trade routes 27 PASS; settlement economy 35 PASS; strategic AI 51 PASS; AI settlement cap 5 PASS; Android Release Readiness 31 PASS. Total 225 PASS / 0 FAIL across ten focused processes.
- Campaign and Live World `SAVE_VERSION` remain 1. No gameplay formulas, combat/economy balance constants or public gameplay APIs changed. Full project tests, long simulation and Android APK export were not run.
- Production GDScript under `scripts/`: 90 files, 43,478 nonblank/non-comment lines and 48,944 physical lines.
- Synchronized application version to 0.52.44 and Android versionCode to 52044; APK not exported.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.44_RU.md`.
## v0.52.43 — Corrective QA pass 25 (2026-12-07)

- Hardened `CampaignState._read_trade_routes()` so loaded routes obey `MAX_TRADE_ROUTES_PER_CITY` at both endpoints. Routes with invalid/fractional city references, self-links, out-of-range references, duplicate undirected pairs, impossible distances or invalid land corridors remain rejected; a city cannot receive more than two restored routes even if a save was edited or produced by an older buggy build.
- Hardened `_read_outposts()` to reject non-integer/malformed cell coordinates, out-of-world cells, water cells, exact city/outpost overlaps and outposts that violate the configured minimum spacing from previously accepted player outposts. Existing close city/outpost positions are not distance-pruned because a later city capture can legitimately change spacing after the outpost was founded.
- Added `tests/campaign_settlement_links_smoke_test.gd` (12 assertions). On the unpatched source it reproduced five failures, including three routes on one city and invalid outposts on water / adjacent sites / fractional coordinates. After the patch all 12 assertions pass.
- Focused Godot 4.7.2 checks: settlement-link normalization 12 PASS; trade routes, settlement economy, campaign runtime and Android release-readiness are recorded in the pass report. Full project tests and Android APK export are not part of this pass.
- Campaign and Live World `SAVE_VERSION` remain 1. No gameplay formulas, combat/economy balance constants or public gameplay APIs changed.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.43_RU.md`.

## v0.52.42 — Corrective QA pass 24 (2026-12-07)

- Fixed duplicate-ID normalization in `CampaignState`: collision-generated `army_legacy_N` and `hero_legacy_N` IDs now advance until an unused identifier is found, preventing invalid saves from retaining duplicate entity IDs after repair. Existing first-seen IDs and `army_primary` are preserved.
- Added `tests/campaign_entity_id_normalization_smoke_test.gd` to reproduce collisions where a raw ID already occupies the fallback ID that the loader would otherwise generate. It covers both army IDs and hero roster IDs (9 assertions).
- Fixed teardown in `tests/hero_ability_save_compatibility_smoke_test.gd`: the test now shuts down the automatically-started AudioManager and waits for OGG playback resources to retire before exiting. Its prior successful assertions were accompanied by 4 leaked ObjectDB instances and 2 live audio resources; the repeated verbose run is now clean.
- Godot 4.7.2 focused checks: entity ID normalization 9 PASS; player army 58 PASS; legacy city migration 16 PASS; campaign economy 19 PASS; hero ability save compatibility 9 PASS; Android release readiness 31 PASS. Total 142 PASS / 0 FAIL across six focused processes.
- Production GDScript under `scripts/`: 90 files, 43,355 nonblank/non-comment lines and 48,808 physical lines. `CampaignState.SAVE_VERSION` and `LiveWorldSimulator.SAVE_VERSION` remain 1.
- Full project parser/smoke suite, full simulation run, APK export and physical-device verification remain deferred until requested.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.42_RU.md`.

## v0.52.38 — Corrective QA pass 20 (2026-12-07)

- Fixed AudioManager shutdown with in-flight threaded music requests: each unique tracked path is now consumed through `ResourceLoader.load_threaded_get()` before request bookkeeping is cleared. This closes a real shutdown lifecycle gap because ResourceLoader does not expose request cancellation.
- Added a focused regression test that starts two menu-track loads and verifies shutdown clears outstanding requests and loaded music references.
- Tightened headless audio-test teardown: audio smoke and SFX-pool concurrency tests explicitly shut down the audio service and allow the audio mixer to retire playback objects before exit.
- Updated Android release version metadata and assertions to 0.52.38 / versionCode 52038.
- Godot 4.7.2 focused tests: shutdown 4 PASS; bootstrap 18 PASS; audio smoke 26 PASS; pool concurrency 8 PASS; music lazy loading 13 PASS; Android release readiness 31 PASS. Total 100 PASS / 0 FAIL. The full project suite was not run.
- Production GDScript under `scripts/`: 90 files, 43,349 nonblank/non-comment lines and 48,795 physical lines. `SAVE_VERSION` remains 1.
- Full project parser/smoke suite, APK export and device verification remain deferred until requested.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.38_RU.md`.

## v0.52.37 — Corrective QA pass 19 (2026-12-07)

- Fixed SFX pool saturation state drift: AudioManager checks for an available player before choosing a random audio variant. A rejected request no longer advances per-event anti-repeat state; playback can start immediately after a voice becomes free.
- Added a focused concurrency regression test covering eight occupied voices, rejection of the ninth request, unchanged variant state, and successful playback after release.
- Synchronized Android export version/name to 0.52.37 and versionCode to 52037; updated stale release-readiness assertions from 0.52.33 / 52033.
- Godot 4.7.2 focused checks: pool concurrency 8 PASS; audio bootstrap 18 PASS; SFX smoke 26 PASS; Android release readiness 31 PASS. Total 83 PASS, 0 FAIL. Audio smoke and release-readiness processes still report ObjectDB/resources in use at exit; this remains unresolved.
- The first Android release-readiness run also exposed a stale `0.52.33` project-version assertion. The test expectation was corrected to `0.52.37`; the repeated run passed 31/31.
- Production GDScript under `scripts/`: 90 files, 43,333 nonblank/non-comment lines and 48,774 physical lines. `SAVE_VERSION` remains 1.
- Full project parser/smoke suite, APK export and device verification remain deferred until requested.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.37_RU.md`.

## v0.52.36 — Corrective QA pass 18 (2026-12-07)

- AudioManager records ownership of the Music-bus low-pass filter. Shutdown removes only a filter it created; a shared existing filter is preserved and its original cutoff frequency restored.
- `AudioManager.play()` rejects zero/negligible volume before choosing a variant or acquiring an SFX pool player.
- Bootstrap regression coverage verifies zero-volume calls leave the SFX player pool unchanged and verifies ownership-aware Music-bus filter cleanup.
- Focused Godot 4.7.2 tests: audio runtime bootstrap 18 PASS; SFX/audio smoke 26 PASS; music lazy-loading regression 13 PASS. Previous report logs show one generic ObjectDB warning in bootstrap; current Pass 19 direct rerun also found OGG playback resources in use during audio smoke shutdown.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.36_RU.md`.
## v0.52.35 — Corrective QA pass 17 (2026-12-07)

- SFX catalog audit: 53 events contain 124 variant references to 101 unique audio resources (1.824 MiB compressed); all declared paths exist.
- AudioManager now calls ResourceLoader.load() once per unique SFX path during catalog construction and reuses the loaded AudioStream for events that share the same asset. SFX remain available synchronously on first use; no first-event delay was introduced.
- Strengthened audio smoke coverage: each event must define variants, every unique path must load as AudioStream, and all 124 event-variant references must be present in AudioManager.
- Audio smoke test now explicitly shuts down AudioManager and waits one frame before exit; its verbose run no longer reports OGG/ObjectDB/resource leaks.
- Audio bootstrap test now performs explicit audio shutdown and allows a short drain period; resource-in-use warnings were cleared, though one generic RefCounted ObjectDB warning remains unidentified.
- Godot 4.7.2 focused tests: audio smoke 26 PASS; audio bootstrap 12 PASS; music lazy-loading regression 13 PASS. Total 51 PASS, 0 FAIL. The full parser/smoke suite was not run and remains deferred until requested.
- Production runtime GDScript: 43,308 nonblank non-comment code lines across 90 files under scripts/ (48,745 physical lines including comments/blanks). QA tests/tools are excluded.
- Campaign and Live World SAVE_VERSION remain 1. No gameplay formulas, balance values, save schemas or public gameplay APIs were changed.
- Synchronized application version to 0.52.35 and Android versionCode to 52035. No APK export or Android device verification was performed.
- Detailed findings: CORRECTIVE_QA_AUDIT_v0.52.35_RU.md.

## v0.52.32 — Corrective QA pass 14 (2026-12-07)

- Closed startup-worker lifecycle gaps in `CampaignState`: campaign-save read and default world-location prewarm task IDs are retained, joined on node exit, and their worker references are released only after completion.
- Closed Live World bootstrap-worker lifecycle gaps: campaign snapshot, world-location generation and save-load tasks now have retained IDs and are joined at the beginning of `_exit_tree()` before campaign restoration.
- Prevented lifecycle notifications and `_exit_tree()` from writing a Live World save until loading or new-world initialization has completed. An interrupted startup can no longer serialize a partial observer/world state over an existing save.
- Added a CampaignState source-presence check and seven lifecycle contracts to the Android input/lifecycle validator (65/65 total).
- Static QA: main audit 522/522; GDScript cleanup 27/27; Android input/lifecycle 65/65; persistence/structure 39/39; simulation audit 34/34; notifications 41/41; memory/resources 19/19; siege 69/69; visual assets 145/145. Python QA compilation and Bash syntax checks passed.
- Godot parser/runtime was not available in this pass, so the GDScript parser, runtime smoke suites and headless lifecycle reproduction were not rerun. Android export/device runtime were not run; no APK is included.
- Campaign SAVE_VERSION and Live World SAVE_VERSION remain 1. No save keys, economy/combat/population formulas, balance values or public gameplay APIs were changed.
- Synchronized application version to 0.52.32 and Android versionCode to 52032. Verify the actual Play Console versionCode history before publication.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.32_RU.md`.

## v0.52.31 — Corrective QA pass 13 (2026-12-07)

- Used the uploaded Godot 4.7.2 stable Linux x86_64 executable to run project-context GDScript parsing and headless tests; the project's `config/features` tag is `4.7`, matching this engine line.
- Fixed GDScript warning-as-error type inference in `hex_terrain_tilemap_renderer.gd`, `live_world.gd`, `tests/diplomacy_smoke_test.gd` and `tests/player_army_smoke_test.gd` by declaring the concrete `bool`, `Vector2i`, `Dictionary` and `int` types at Variant-returning expressions.
- Corrected the diplomacy smoke fixture to explicitly declare `treaty = "tribute"` when asserting preservation of `overlord_id`; the normalization rule correctly clears overlord metadata for treaties that are not tribute or vassalage.
- Strengthened `tools/qa/parse_all_scripts.gd` to require `GDScript.can_instantiate()`; a ResourceLoader returning a GDScript resource is not sufficient proof that the script compiled.
- Godot 4.7.2 project-context parse: 213 scripts checked, 0 parser failures.
- Executed persistence runner: save/load validation, 100-turn campaign determinism, empty-world simulation and atomic-save tests all passed (98 PASS assertions in runner logs).
- Executed targeted runtime tests: diplomacy 109 checks; player armies 58; pathfinding 22; field-battle turn lock 11; city sieges 28; Live World diplomacy 20; Live World conquest 25. All passed after correcting the diplomacy test fixture.
- Main scene headless startup completed five frames with exit code 0 and no script/parse errors. Forced shutdown emitted ObjectDB/resource-in-use cleanup warnings; these are recorded for follow-up rather than treated as a clean leak-free shutdown.
- Android export was not performed: Godot reports that the Android `build-tools` directory is unavailable in this environment. No APK or device-runtime result is claimed.
- Both Campaign and Live World `SAVE_VERSION` values remain 1. No gameplay formulas or balance values were changed.
- Synchronized application version to 0.52.31 and Android export versionCode to 52031; verify the actual Play Console versionCode history before publishing.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.31_RU.md`.

## v0.52.30 — Corrective QA pass 12 (2026-12-07)

- Fixed Live World save validation for valid empty cached routes. The validator now reads `army_route_path[0]` only when a cached next step exists; normal no-detour and blocked-detour empty-cache states are accepted without an out-of-bounds access.
- Added save regression cases for both an ordinary empty route cache and an empty cache while detour mode is active but no currently reachable next step is cached.
- Cleared a city's old `siege_state` when ownership changes. Siege progress is tied to the previous owner/war context and is not inherited by the conquering realm.
- Rebuilt the campaign's parallel player-city cell snapshot after an AI capture removes and reindexes a player city during the same `process_turns()` call. Later AI realms in that turn therefore plan against the current city list.
- Added conquest regression coverage that invokes the real city-capture transfer function, checks that the remaining player city is reindexed, and verifies the rebuilt cell snapshot.
- Static QA: main audit 522/522; GDScript Cleanup 27/27; Android input/lifecycle 57/57; Persistence/structure 39/39; Simulation Audit 34/34; Notifications 41/41; Memory/resources 19/19; Siege 69/69; Visual assets 145/145; Python QA compilation and Bash syntax checks passed.
- Godot executable was not available. Project-context parsing and GDScript smoke execution were not run; Android runtime and APK export were not run. The archive is source code only.
- Both Campaign and Live World `SAVE_VERSION` values remain 1. No economy, combat, population-growth or balance formulas were changed.
- Synchronized application version to 0.52.30 and Android export versionCode to 52030. Verify the actual Play Console versionCode history before publication.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.30_RU.md`.

## v0.52.29 — Corrective QA pass 11 (2026-12-07)

- Fixed AI army route oscillation after greedy movement reaches a local dead end: once a BFS detour is selected, the army continues along the route instead of re-entering the same dead end.
- Cached the remaining BFS route as validated encoded cell IDs. Valid cached next steps are reused across turns; pathfinding is recalculated only when the target changes or the next cell becomes blocked/invalid.
- Route cache is additive and backward-compatible; legacy saves default to normal greedy movement and build a route only when a detour is needed. Both save schema versions remain 1.
- Empty army records no longer reserve their stale army_cell for movement or expansion occupancy; a non-empty deployed army continues to reserve its cell.
- Added regression coverage for detour persistence, cached route reuse, moving-target invalidation, blocked-step replanning, save normalization and empty-army occupancy.
- Static QA: main audit 522/522; GDScript Cleanup 27/27; Android input/lifecycle 57/57; Persistence/structure 39/39; Persistence/structure 39/39; Simulation Audit 30/30; Notifications 41/41; Memory/resources 19/19; Siege 67/67; Visual assets 145/145; Python QA compilation and Bash syntax checks passed.
- Godot parser/runtime and Android device runtime were not available; GDScript smoke tests were not executed and no APK was built.
- Synchronized application version to 0.52.29 and Android versionCode to 52029. Verify the actual Play Console versionCode history before publication.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.29_RU.md`.

## v0.52.28 — Corrective QA pass 10 (2026-12-07)
- Fixed same-turn double resolution of AI field battles: the first engagement already applies losses to both forces, so both attacker and defender now receive a `last_field_battle_turn` marker and cannot initiate or resolve another field battle before the next turn.
- Added a safe compatibility default (`-1`) and bounded validation for the optional battle-turn marker; `SAVE_VERSION` stays unchanged.
- Added `tests/kingdom_field_battle_turn_lock_smoke_test.gd` for attacker/defender lock symmetry, next-turn expiry, legacy saves and invalid marker values.
- Static verification for this pass: main QA 520/520; GDScript cleanup 27/27; Android input/lifecycle 57/57; persistence/structure 36/36; simulation audit 24/24; notifications 41/41; memory/resources 19/19; siege static 67/67; visual assets 145/145. Python compilation and Bash syntax checks passed.
- Active city sieges are now owner-locked. A different attacking realm receives a `contested` result and cannot replace the existing siege state or reset its progress; the competing AI army waits for the approaches to become free.
- Player-led sieges now persist the stable ID of the specific player army that started them. Campaign turn processing resolves the owning army from the full player army roster instead of relying on whichever army is currently selected.
- Switching the selected player army no longer pauses or cancels an active siege. A siege is cancelled only when its recorded besieging army no longer exists, has no troops, or has left the city's adjacent hexes.
- Legacy player siege records without an army ID are migrated by resolving an actual adjacent player army. The final assault activates the army that owns the siege so the correct troops, cell and commander enter the tactical battle.
- AI orphan-siege cleanup no longer compares a player siege against only the selected legacy `player_cell`; CampaignState performs validation using the complete player army roster.
- Both accepted-peace diplomacy paths now remove player-led sieges immediately. A treaty check at each campaign siege tick also prevents stale or externally changed peace records from advancing a siege.
- Added regression coverage for contested siege ownership, progress preservation, non-selected player besieging armies, loss of the besieging force, legacy siege migration, final assault handoff and peace cancellation.
- Static verification: main QA 519/519; GDScript cleanup 27/27; Android input/lifecycle 57/57; persistence/structure 36/36; simulation 20/20; notifications 41/41; memory/resources 19/19; siege static 67/67; visual assets 145/145.
- Synchronized application version to 0.52.28 and Android versionCode to 52028. Verify the actual Play Console versionCode history before publication.
- Campaign SAVE_VERSION and Live World SAVE_VERSION remain 1. No economy, combat-damage, population-growth or siege-balance formulas were changed; siege ownership/turn orchestration was corrected.
- Godot Parser, GDScript smoke execution and Android runtime remain unverified because no Godot executable is available in this environment.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.28_RU.md`.

## v0.52.26 — Corrective QA pass 8 (2026-12-07)
- Added stable attacker and defender kingdom IDs to all five production AI battle-report paths; display names are no longer used as the primary identity for new battle reports.
- Live World battle experience and hero-fate processing validate and use participant IDs, with a legacy fallback only when the ID fields are absent.
- Prevented malformed self-captor metadata from placing a hero in their own realm's prison.
- Added duplicate-hero-name regression coverage for report identity, XP attribution and captive ownership.
- Strengthened the static validator to inspect each battle-report invocation independently.
- Static verification: 519/519 main checks; GDScript cleanup 27/27; Android lifecycle 57/57; persistence 36/36; simulation 20/20; notifications 41/41; memory 19/19; siege 61/61; visual assets 145/145.
- Synchronized application version to 0.52.26 and Android versionCode to 52026. Verify the actual Play Console versionCode history before publication.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.26_RU.md`.

## v0.52.25 — Corrective QA pass 7 (2026-12-07)
- Campaign save validation now rejects non-integer and out-of-range `campaign_winner_id` values instead of coercing malformed values into a real AI winner. Valid values remain `-2` (no winner), `-1` (player), and `0..KINGDOM_COUNT-1` (AI winner).
- Campaign AI normalization now rejects self-referential strategic and war targets as well as malformed, non-integer and out-of-range target IDs.
- Diplomacy normalization clears self-referential war metadata where the same realm is recorded as both initiator and target.
- Kingdom elimination now removes references to the eliminated faction from surviving relationship records' third-party war metadata. An unrelated surviving bilateral war treaty is preserved.
- Added regression coverage for string and out-of-range campaign winner IDs, AI self-targets, self-referential war metadata and cleanup of a third-party war participant.
- Static QA: 518/518; GDScript cleanup: 27/27; Android input/lifecycle: 57/57; persistence/structure: 36/36; simulation: 20/20; notifications: 41/41; memory/resource: 19/19; siege static: 61/61; visual assets: 145/145. Python QA compilation and Bash syntax checks passed.
- Synchronized application version to 0.52.25 and Android versionCode to 52025. Verify the actual Play Console versionCode history before publication.
- Campaign and Live World `SAVE_VERSION` remain 1. No gameplay formulas or balance values were intentionally changed. Godot parser, GDScript smoke execution and Android runtime remain unverified because no Godot executable is available in this environment.
- Detailed findings: `CORRECTIVE_QA_AUDIT_v0.52.25_RU.md`.

## v0.52.24 — Corrective QA pass 6 (2026-12-07)
- Fixed `KingdomAI.normalize_kingdom()` so `target_kingdom_id` preserves all valid strategic target states: `-99` (no target), `PLAYER_ID` (`-1`, player) and AI realm IDs (`0..KINGDOM_COUNT-1`).
- Invalid or dangling strategic target IDs are now cleared to `-99` instead of being clamped to realm `0` or another unrelated realm.
- Added regression coverage for no-target, player-target, war-target and invalid-reference normalization.
- Updated the headless regression report generator so it no longer describes the now-fixed `-99` to `0` normalization defect as a current confirmed failure.
- Synchronized application version to 0.52.24 and Android versionCode to 52024. Verify the actual Play Console versionCode history before publication.
- Campaign SAVE_VERSION and Live World SAVE_VERSION remain 1. No gameplay formulas or balance values were changed.
- Static QA results and runtime limitations are recorded in `CORRECTIVE_QA_AUDIT_v0.52.24_RU.md`.

## v0.52.23 — Corrective QA pass 5 (2026-12-07)
- Fixed Live World ransom routing to credit the saved capital coordinate after city-array reindexing; surviving settlements are used when the historic capital is lost.
- Captive heroes from eliminated realms now retain the deterministic escape path instead of becoming permanently stuck without a ransom treasury.
- Added regression fixtures for a non-zero capital index, fallback after capital loss, stale capital flags, eliminated-home captivity and invalid self-captor references.

## v0.52.22 — Corrective QA pass 4 (2026-12-07)

- Fixed AI capital identity after city-array reindexing: normalized city records now use the realm's persistent `capital_cell`, repair duplicate legacy `is_capital` flags and reject malformed settlement coordinates.
- Added strict world-coordinate normalization for AI `capital_cell` and `army_cell`. Non-integer, non-finite, wrong-type or out-of-world coordinates fall back only to validated template coordinates instead of being silently coerced through `int()`.
- Fixed AI city transfer so the attacker never inherits a defeated realm's capital marker. A captured city is a capital only when its coordinate matches the attacker's own saved capital; recapture of that original coordinate restores the marker.
- Applied the same owner-aware transfer rule to manual defense of player cities. Observer capital-loss detection now relies on the stable player capital coordinate, not a potentially foreign stale flag.
- Corrected Live World capital markers, labels, kingdom directory/detail cards, navigation targets and road/diplomacy anchors. After capital loss, the UI marks the capital as lost and centers on a surviving owned settlement or army.
- Added regression cases for reordered legacy city arrays, duplicate flags, foreign capital capture, recapture, player capital loss, malformed city/capital/army coordinates and fallback map anchors.
- Synchronized application version to 0.52.22 and Android versionCode to 52022. Verify the actual Play Console versionCode history before publication.
- Campaign SAVE_VERSION and Live World SAVE_VERSION remain 1. No gameplay formulas or balance values were changed.
- Static QA: 512/512; GDScript cleanup: 27/27; Android input/lifecycle: 57/57; persistence/structure: 34/34; simulation: 20/20; notifications: 41/41; memory/resource: 19/19; siege static: 61/61; visual assets: 145/145. Godot parser/runtime and Android execution remain unverified because no Godot executable is available.

## v0.52.21 — Corrective QA pass 3 (2026-12-07)

- Added one shared supported turn-number range (1..100,000,000) to save validation. Campaign and Live World reject present save values outside the range; missing optional legacy fields remain compatible and default safely.
- Campaign turn advancement now stops before crossing the supported limit; the loaded counter is also defensively clamped after validation.
- Live World simulation worker now refuses invalid/out-of-range turn counters before passing the next turn to diplomacy, AI and deterministic event systems.
- Added regression assertions for zero and oversized turn numbers in both save schemas, plus campaign and worker advancement guards.
- Synchronized application version to 0.52.21 and Android versionCode to 52021. Check the actual Play Console history before publication.
- Campaign SAVE_VERSION and Live World SAVE_VERSION remain 1. No economy, combat, population-growth or siege-balance formulas were changed.
- Static verification results are recorded in `CORRECTIVE_QA_AUDIT_RU.md`; Godot parser/headless execution and Android runtime remain pending because no Godot executable is available in this environment.

## v0.52.20 — Corrective QA pass 2 (2026-12-07)

- Fixed city-capture prioritization for the alternate `захватил незащищённый город` action wording. The short kingdom action summary now recognizes a capture by the combined presence of a capture verb and a city reference, so it remains ahead of build/recruit events.
- Fixed Live World notification classification: both spellings of an undefended player-city capture are included in explicit-player-target classification and receive persistent critical priority. A follow-up audit moved the regression assertion into the exact condition block, preventing a false-positive static check.
- Fixed the Campaign HUD's supplemental event line so an undefended player-city capture is surfaced even when it is not the first kingdom event.
- Added regression assertions for ordinary, unguarded and failed-assault wording, notification priority and the Campaign/Live World event paths. Conquest and autonomous-conflict tests now use capture-aware matching instead of the brittle exact phrase `захватил город`.
- Static QA: 508/508; GDScript cleanup: 27/27; Android input/lifecycle: 57/57; persistence/structure: 33/33; simulation: 20/20; notifications: 41/41; memory/resource: 19/19; siege static validation: 61/61; visual assets: 145/145. Godot project parser, headless smoke tests, resource import and Android runtime remain unverified because no Godot executable is available in this environment.
- Campaign SAVE_VERSION and Live World SAVE_VERSION remain 1. Gameplay formulas and public method signatures are unchanged.

## v0.52.19 — Corrective QA pass (2026-12-07)

- Fixed AI conquest reporting: a successful city capture is now prioritized in the two-entry kingdom action summary, so earlier build/recruit events cannot hide the conquest from `last_action` and the Live World event feed. Multi-turn siege surrender and assault messages now explicitly report the captured city.
- Fixed the player city-defense defeat report: captured-capital status and development level are now populated before `last_battle_result` is written.
- Corrected Stage 1b regression fixtures to progress the siege over multiple turns and disable tribute in tests specifically checking manual/automatic assault.
- Fixed smoke-test runner false negatives: it recognizes audio bootstrap status, audio `PASS/FAIL` summaries, mobile readability's `passed / failed` summary and benchmark summaries ending in parenthesized totals.
- Synchronized `project.godot`, `VERSION.txt`, Android export preset and release-readiness test on application version 0.52.19 / Android versionCode 52019. Check Play Console history before publication.
- Added static regression assertions for these fixes. Campaign and Live World SAVE_VERSION remain 1. No economy, combat, growth or siege-balance formulas were changed.
- Static QA: 508/508; GDScript cleanup: 27/27; Android input/lifecycle: 57/57; persistence/structure: 33/33; simulation: 20/20; notifications: 40/40; memory/resource: 19/19; siege static validation: 61/61; visual assets: 145/145. Godot parser, headless smoke tests and Android device runtime were not run because no Godot executable is available in this environment.

## v0.52.18 — Save integrity and code structure audit (integration candidate)

## v0.52.18 — Live World terrain coverage and startup audit (2026-12-07)

- Fixed the async TileSet startup race: initial Live World camera requests submitted before TileMapLayer creation are replayed after the TileSet finishes loading; ordinary campaign `set_map_tiles()` requests are queued and replayed as well.
- Kept a persistent full-world 4x overview while camera-local LOD windows are rebuilt. Camera movement immediately switches to the retained overview when the active local cache does not cover the viewport; the overview is not pruned with ordinary local LOD windows.
- Live World loading now waits for a valid world overview, non-zero rendered tile count and exactly one visible ground layer. A 30-second failure leaves the progress/retry screen visible instead of exposing an empty blue map.
- Fixed the observer LOD visibility path so ordinary campaign maps keep their ground layer visible; added a regression assertion for the asynchronous campaign-map startup request.
- Merged UiMetrics autoload checks into the existing UI metrics smoke test and removed the redundant stale test; corrected smoke-test declaration order and strict UiMetricsService typing.
- Added missing GDScript UID sidecars, removed an orphan UID, made `tools/qa/run_smoke_tests.sh` executable, and tightened the await-continuation static validator.
- Kept Campaign and Live World SAVE_VERSION at 1. `live_world_cached_map_layer.gd` remains unchanged with its required four-space indentation. No economy, combat or simulation formulas were changed.
- Static QA: 503/503; GDScript cleanup: 27/27; Android input/lifecycle: 57/57; persistence: 33/33; simulation: 20/20; notifications: 40/40; memory/resource: 19/19; visual assets: 145/145 (844 total checks). Godot parser, scene tests and Android runtime acceptance remain pending because the Godot executable is not present in the build environment.

- Added `SaveDataValidator` to reject non-JSON values, non-finite floats, unsupported nested values, non-string dictionary keys, oversized/deep object trees and wrong types in present optional save fields.
- Campaign loading now validates every serialized top-level field family, nested record-array element types, player/enemy and optional settlement coordinate arrays; absent legacy-optional keys remain accepted with existing defaults.
- Live World validation now applies the recursive validator, validates optional root field types, nested kingdom/diplomacy/history shapes and integral observer/version identifiers.
- Live World save worker now validates the source payload against the fixed LiveWorldSimulator SAVE_VERSION and validates the parsed temporary file before backup rotation/rename.
- Kept the existing campaign and Live World temp/backup/rename/rollback flows; lone `.bak` files are no longer deleted when the primary file is absent. SAVE_VERSION remains 1 and no JSON keys were removed or renamed.
- Added CLI smoke tests for campaign round-trip and legacy defaults, damaged types/NaN/Inf, dangling city/hero/kingdom references, Live World payload validation (including the valid `PLAYER_ID = -1` target sentinel), lone-backup preservation, same-seed 20-turn determinism and empty-world simulation. Existing atomic recovery smoke test is included in the runner.
- Centralized the duplicate Live World SAVE_VERSION source in `LiveWorldSimulator.SAVE_VERSION`; `LiveWorld.SAVE_VERSION` remains a value-preserving alias. Existing `MapGeometryCatalog` and `UnitCatalog` aliases are retained.
- Added `SAVE_STRUCTURE_AUDIT_RU.md` and `CODEBASE_SPLIT_PLAN_RU.md`. The three largest files were not split; the plan lists extraction boundaries and staged tests.
- No gameplay formulas, balance, simulation ordering or visual appearance were changed.
- Static persistence/structure QA added. Godot CLI is unavailable in this environment, so parser/import and headless GDScript runtime tests remain to be run with Godot 4.7/4.8.

## v0.52.17 — Android input, UI and lifecycle audit (integration candidate)

- TouchGestureRouter now clears canceled contacts and stale pending gestures, and emits drag end before entering multi-touch mode. BottomSheet tracks the initiating touch and resets on cancellation/background.
- Prevented battlefield camera pan from competing with UI-origin fingers. PerfOverlay CanvasLayer controls are registered with Campaign and Battle touch routers.
- Added safe-area handling to Live World and orientation/resume refreshes to SafeAreaContainer.
- Added predictable Android Back routing across Campaign, Live World and Battle; application pause saves Campaign once, pauses Live World simulation and flushes its pending write, and pauses tactical combat.
- Added transparent input shields for SettingsPanel and ConfirmDialog; destructive confirm holds cancel on interruption. Closing battle settings can no longer undo an OS background pause.
- Increased small Live World navigation and PerfOverlay targets to 48 dp, kept common touch-target helper at a 48 dp floor, and added ellipsis for long Russian button captions.
- Kept sensor-landscape orientation, aspect=expand, gameplay behavior and visual style; Campaign and Live World SAVE_VERSION remain 1.
- Static Android input/lifecycle validation 57/57. Godot parser/runtime and Android device testing remain pending.

## v0.52.16 — Memory and resource audit (integration candidate)

- Added bounded memory/resource checkpoints at 1, 5 and 10 minutes to PerfOverlay and copied performance reports. Samples include engine RAM, renderer video/texture/buffer memory, object/resource/node/orphan-node counts.
- Added current/start/peak and orphan-node start counters to the overlay. Late samples after a prolonged app pause are marked missed, not mislabelled as on-time checkpoints.
- Removed the unused `CITY_MARKER_ATLAS` preload from `strategy_map.gd`; there were no call sites or resource uses.
- Confirmed reuse of the Live World fill `ImageTexture` through `update()` for unchanged dimensions. Kept texture import settings, pixel filtering and visual assets unchanged.
- Audited node/resource lifetimes, runtime loads, finite caches, histories, pools and manually allocated RIDs. No additional confirmed leak or unbounded growth required a code change.
- Campaign and Live World SAVE_VERSION remain 1. No gameplay behavior, visual appearance, public signatures or formulas changed.
- Static memory audit checks are added; Godot parser/runtime and Android soak measurements remain device-side acceptance items.

## v0.52.15 — GDScript technical cleanup (integration candidate)

- Removed local-name shadowing and unused locals; kept intentionally unused compatibility parameters without changing method arity or types.
- Added explicit scalar and known-container types in Live World, strategy-map rendering, AI simulation and touch-input hot paths.
- Replaced Live World string-based signal hookups with guarded typed `Signal.connect()` calls; converted ToastManager access to its concrete type.
- Added `is_instance_valid(self)` checks after asynchronous frame waits before resumed Node access.
- Normalized GDScript indentation to tabs while preserving the cached map layer's four-space convention and original embedded shader source whitespace.
- Kept save schema versions at 1 and preserved existing method names, argument counts/types/defaults and return types. No gameplay formulas or intended state transitions changed.
- New cleanup validation 30/30; inherited main/siege static QA failures remain; Godot parser/runtime and Android checks are pending.

## v0.52.14 — Simulation robustness audit (integration candidate)

- Capped queued Live World tactical battle reports at 24 and applied the same cap when loading older saves with a larger backlog.
- Cleared stale AI war destination, movement and siege retry state when a realm has no surviving field-army units.
- Added a shared nested Live World save validator for synchronous and WorkerThreadPool readers; missing optional fields remain compatible and malformed typed containers are rejected before simulation processing.
- Hardened validation of diplomacy records and their nested history/claim/coalition containers.
- Campaign SAVE_VERSION and Live World observer SAVE_VERSION remain 1. No gameplay balance or formulas changed.
- Simulation audit checks 19/19; inherited baseline static QA failures remain unchanged. Godot 4.5.7 parser/runtime and Android performance checks are pending.

# Project Ember v0.52.13 — Live World Notifications

- Added prioritized Live World notifications with three visible cards, duplicate aggregation, timed dismissal and persistent critical alerts.
- Added notification category and critical vibration preferences; old saves default safely and SAVE_VERSION remains 1.
- Reused ToastManager and disabled its idle frame processing/relayout work.
- Kept the v0.52.12 map navigation/bookmark system intact.

# Changelog

## v0.52.8 — Deterministic Random Events (integration candidate)

- Adds a data-driven catalogue of twelve Russian-language world events with city/biome/population/loyalty/diplomacy conditions, weighted selection, 1–10 turn durations and separate food, gold, growth, loyalty and army-speed modifiers.
- Event selection is deterministic from the simulation seed, turn, sequence and event token; no global RNG is used.
- Event chance rises after eventless turns. The world creates no more than three new events per turn; each city may hold at most one negative and two positive active events.
- Plague propagates over a distance-attenuated trade-link proxy; border epidemic propagates over nearby political frontiers. Disease type now selects its own connection channel.
- Fractional loyalty modifiers accumulate in a separate saved field; city event state and the event-growth accumulator migrate with safe defaults.
- Integrates with the detached WorkerThreadPool turn snapshot/result. The director does not access scene nodes or autoloads.
- Adds city badges, active-event details and event feed entries. The retained map renderer draws at most 48 visible badges; event feed records from this mechanic are capped at four per turn.
- Campaign SAVE_VERSION and Live World observer SAVE_VERSION remain 1. Existing economy, population-growth and combat formulas are not rewritten.
- Static QA 473/473 and visual atlas validation 145/145 pass. Godot parser/runtime and Android performance acceptance remain pending.

## v0.52.7 — Events, Kingdoms & Background Saves (integration candidate)

- Added a collapsible, filterable event feed with unread count and event-to-map navigation.
- Added kingdom overview sorting, faction/treaty indicators, recent events, capital navigation and procedural 100-turn history charts.
- Added City/Metropolis milestone events using the existing settlement-development thresholds.
- Added a detached army-motion layer for faction-colored war routes, directional arrows, blocked march cues, pulsing front provinces and battle markers.
- Added visual-only AI/player army interpolation without changing authoritative movement cells.
- Added autosave every ten applied turns and on application pause/close/scene exit; manual save and last-save status.
- Moved snapshot detachment, JSON work and disk IO to background tasks, with temp-file validation, rename and backup fallback.
- Preserved both save version markers at 1 and retained compatibility with older observer v1 saves that lack new optional fields.
- Preserved economy, diplomacy and battle formulas and the existing art assets.

## v0.52.6 — Frame budget and settlement progress (candidate)

- Live World no longer accumulates requested simulation time while a WorkerThreadPool turn is active. Each committed result is followed by a fresh x1/x2/x4 interval, preventing an overdue-turn backlog from immediately starting another expensive worker task.
- Ground and close-zoom feature TileMapLayers now use 256-cell rendering quadrants. The terrain renderer remains viewport-windowed; larger quadrants are intended to reduce CanvasItem/canvas batch submissions while keeping batches scoped to the cached view window.
- Worker results expose separate diplomacy, kingdom AI and finalization timings. PerfOverlay records each phase alongside total worker and result-application cost, so a rare 1.5-second turn can be traced to its actual subsystem.
- Live World now announces settlement promotions at the existing population thresholds: 8 for City and 14 for Metropolis. The map shows a bronze City ring and an additional cool-toned Metropolis ring around the existing faction-specific settlement art.
- The settlement tier feature is additive presentation/feedback. Existing population growth, province-slot unlocks, specialization and income formulas are unchanged. No save schema fields were added.
- Static QA 456/456; visual asset validation 145/145; Python QA compilation passed. Godot parser/runtime and Android FPS acceptance remain pending.
- Campaign SAVE_VERSION and Live World observer SAVE_VERSION remain 1.

## v0.52.3 — Performance & Loading Hotfix (candidate)

- Live World turn cadence now follows the selected x1/x2/x4 speed and no longer adds an artificial cooldown derived from the previous turn processing duration.
- A single worker turn may be active at a time; game time accumulates while it runs, and the next turn can start as soon as the requested interval has elapsed and the prior result has been committed.
- AI battle reports are non-blocking notifications. Reading/dismissing them does not pause or reset the simulation; a loaded observer world resumes running by default.
- The optional tactical replay preserves the user's prior pause choice and does not silently pause a running observer world.
- The first terrain layer uses a sampled full-map 4x preview, then atomically replaces it with the requested zoom LOD without modifying terrain art or source textures.
- AI and player army markers interpolate smoothly between committed hex positions; authoritative campaign coordinates and navigation remain unchanged.
- Performance diagnostics separately report first terrain preview, requested-LOD readiness and active army visual transitions.
- SAVE_VERSION values remain 1. No art assets or texture files were changed. Godot runtime and Android acceptance are pending for this candidate.

# Changelog

## v0.52.5 — Terrain LOD visibility fix (candidate)

- Fixes stale terrain backdrops when switching camera zoom tiers. The retained LOD cache previously kept some old TileMapLayers visible after a replacement tier was activated; their frozen transforms caused the terrain to appear detached from the camera.
- Adds one visibility synchronizer used during camera updates, cached-tier activation and completed terrain-window swaps. Only the active ground layer is rendered; its matching feature layer is rendered only at close zoom. Other cached LOD windows remain hidden but reusable.
- Adds profiler values for visible ground/feature/total TileMapLayers and active/requested LOD, making duplicate terrain layers immediately detectable.
- Extends camera regression coverage across 4x, 2x, 1x and cache reactivation to assert that stale layers are hidden.
- Does not change terrain sampling, zoom thresholds, world generation, texture assets, political borders, campaign logic or save schemas.
- Static QA and visual asset results are recorded in STAGE_V0525_QA_RU.txt. Godot parser/runtime and Android visual/FPS checks remain pending.
- `SAVE_VERSION` values remain 1.


## v0.52.4 — Terrain viewport streaming hotfix (candidate)

- Live World terrain now builds only the camera's visible terrain window plus a 10% movement margin, a five-hex edge buffer and the existing ocean padding instead of baking all 24,031 source cells for every zoom change.
- The full strategic world remains intact: CampaignState, terrain generation, ownership, diplomacy, AI, armies, borders, economy and save data are not cropped or reduced. Only the disposable TileMap rendering cache is windowed.
- Completed 1x, 2x and 4x terrain windows are retained independently. Returning to an already built zoom tier and camera location reuses its TileMap layers without a second terrain bake.
- Terrain layers are populated in 32-cell batches under a 1.5 ms slice budget. Obsolete builds are invalidated when the player changes zoom tier or moves outside the requested window; previous terrain remains on screen until an appropriate replacement is ready.
- The sampled 4x startup preview is now allowed to appear even when the initial camera requests 1x or 2x detail.
- Performance diagnostics report the number of source cells in the terrain window, rendered ground tiles, whether the current viewport is covered and how many LOD windows are cached. The full-world political overlay metric is no longer mislabeled as viewport cells.
- Added regression assertions for window coverage, bounded 1x terrain cells, cached LOD reuse, camera movement inside the pre-baked margin and terrain-cache diagnostics.
- Static QA **452/452** and visual asset validation **145/145** pass. Godot parser/runtime and Android FPS checks remain pending; this remains a candidate build.
- `SAVE_VERSION` values remain 1. No art assets or texture files changed.

## v0.52.2 — National borders visual pass (Stage II)

- Reworked retained political boundary styling into two batched passes: a dark under-stroke and a realm-coloured foreground stroke.
- Adjacent hex-edge segments overlap slightly at vertices so rasterisation does not leave tiny gaps that read as disconnected dots.
- Player-owned borders now use a cool blue accent rather than the generic gold settlement-marker colour; disputed borders use amber and unclaimed frontiers use a restrained neutral grey.
- Antialiasing is enabled only for the two political-border batches. Roads, coastlines and diplomacy retain their non-antialiased batching to avoid adding unnecessary GPU work.
- The legacy non-Live-World border helper uses the same palette and corner-join treatment.
- Added regression checks for the two retained batches, antialiasing, absence of border circle markers, player/disputed colours and segment overlap.
- The copyable performance report now includes border vertices, batch count, antialiased batch count and border circle-marker count.
- No territory ownership, diplomacy, combat, simulation, balance or save schema changes. `SAVE_VERSION` remains 1. Static QA 444/444; visual asset validation 145/145. Godot parser/runtime and Android visual/FPS checks remain pending.

## v0.52.2 — Android Live World terrain LOD hotfix

- Adds 4x, 2x and 1x terrain TileMap levels selected by zoom; coarse layers aggregate visual terrain from 4×4 or 2×2 source-cell blocks without changing CampaignState terrain or world generation.
- Builds replacement LOD layers in hidden staging TileMapLayers and swaps only after the sliced bake completes; camera pan does not trigger a world rebuild.
- Raises ground/feature TileMap rendering quadrants from 16 to 64 and suppresses small terrain feature tiles at strategic and medium zoom.
- Defers province improvements until zoom 0.38 and neutral POIs until zoom 0.30; cities, outposts and armies remain on their dynamic map path.
- Extends the copyable performance summary with source cells, rendered ground cells, feature cells, active LOD, quadrant size and LOD rebuild count.
- Adds regression coverage for 4x/2x/1x transitions and verifies that the full-resolution layer is restored at close zoom.
- No simulation, combat, diplomacy, balance or save schema changes. Static QA 442/442; visual asset validation 145/145. Godot runtime and Android FPS checks remain pending.

## Live World autonomous map updates — hotfix 3
- Live World now redraws mobile army markers, target arrows and movement status after every committed simulation turn, even when the static settlement/ownership signature is unchanged.
- Added `notify_live_world_state_changed()`; the former `notify_live_world_ownership_changed()` remains as a compatibility alias.
- Simulation turns are submitted and committed independently of camera pan/zoom. Camera motion no longer pauses turn scheduling or worker-result application.
- Autosaves remain deferred during camera gestures; static ownership/detail caches continue to rebuild only when their source signatures change and remain time-sliced.
- Added a dynamic map redraw revision to the copyable performance report and regression coverage for turn commits during camera motion.
- Campaign and Live World save schemas remain at version 1. No gameplay balance or battle formulas changed.

## v0.52.2 — Military navigation safety hotfix (Stage I)

- War target selection now scores enemy cities separately from enemy field armies. An outmatched army no longer prioritizes repeated attacks against a much stronger field force when a city objective remains available.
- Field-army attacks require an estimated strength ratio of at least 0.72; the threshold is 0.45 when the enemy force is within three hexes of one of the realm's own settlements so nearby threats can still be engaged defensively. Unit stats, combat resolution and battle balance are unchanged.
- Selected war objectives are stored as additive kingdom fields and retained for up to six turns, then re-evaluated. Moving field-army targets are followed by their current cell; a replaced/captured city invalidates the stale cell/index pair.
- Military arrows now point to the actual selected field army, player army or exact city index instead of always pointing to the first city. Blocked marches are amber and report a reason in the army information panel and event log.
- Adds regression coverage for one-versus-seven target selection, valid field-army engagement, target retention, stale city invalidation, blocked paths and legacy no-target normalization.
- Keeps campaign save schema version 1. Static QA passes 440/440; Python QA script compilation passes. Godot parser/runtime smoke tests and Android gameplay checks remain pending because the engine/device is not available in the build environment.

## v0.52.2 — Live World pixel-art reference pass (visual only)

- Activates the existing 64px pointy-top Hex Terrain Bundle in Live World; the terrain map is baked in frame-budgeted slices and camera pan/zoom changes only its retained transform.
- Adds a blue ocean field, shallow-water transitions and a narrow sand shoreline using the existing TileSet terrain id 9.
- Keeps the political ownership texture above the terrain with 0.30 opacity so biome art remains readable beneath realm colours and borders.
- Adds cached realm nameplates with each realm's standard/banner icon, positioned near its territory centroid; larger realms reserve label space first.
- Uses a zoom-aware presentation: country labels and capitals at overview/medium zoom, coast/roads and settlement details at medium zoom, and terrain feature sprites/province improvements at close zoom.
- Reduces the landscape event feed to a compact upper-left panel so it covers less of the map; portrait layout remains unchanged.
- Keeps all terrain simulation values, diplomacy, territory ownership, combat, AI, balance and save schema version 1 unchanged. No new external art assets were added.
- Static QA passes 433/433; visual asset validation passes 145/145. Godot parser/runtime and Android visual/FPS checks remain pending because the engine/device is not available in the build environment.

## v0.52.0 — Live World UI and ownership texture hotfix 2

- Fixes profiler touch routing: the PerfOverlay panel and FPS restore button are registered with TouchGestureRouter as UI roots; the panel and actionable controls use `MOUSE_FILTER_STOP` and hidden controls are ignored.
- Adds direct regression coverage for Copy Report, Hide and FPS restore touch targets while the profiler is expanded and collapsed.
- Measures the complete Live World turn update and displays the last turn duration plus the rolling maximum over five seconds.
- Renames the misleading CPU display to `Время кадра движка (TIME_PROCESS)`. The report clarifies that TIME_PROCESS is a per-frame engine time monitor, not CPU utilization, and may be updated with a delay of up to one second.
- Replaces the full-world per-cell political fill geometry with one RGBA8 axial ownership texture rendered by a nearest-filtered Sprite2D shader. Water and out-of-world texture cells remain transparent; the fill layer uses one draw call by construction.
- Rebuilds the fill texture only when the owner source, selected information layer, or relevant diplomatic/economic color data changes.
- Clips territory borders, roads/trade routes and coastlines to the current camera coverage plus a safety margin; caches are not invalidated by no-op ownership notifications.
- Adds profiler/report fields for texture dimensions, painted cells, fill draw calls, visible line-cache cells and turn timing.
- Static QA passes 425/425; visual asset validation passes 145/145. Godot parser/runtime tests and post-change Infinix measurements remain NOT RUN. The global target below 500 draw calls is not yet verified.
- No assets, art style, save schemas, diplomacy, autobattle or tactical-combat rules are changed.

## v0.52.0 — Live World retained camera layers (API hotfix 1)

- Fixes the political fill renderer to use `RenderingServer.canvas_item_add_triangle_array()`, the supported Godot CanvasItem triangle-array API; removes the invalid `draw_triangle_array()` call.
- Builds the sequential triangle index buffer once when the retained fill geometry changes and reuses it on redraw.
- Extends the camera performance smoke test to check triangle grouping, vertex-color alignment and retained indices.
- Static QA passes 422/422; visual asset validation passes 145/145. Godot parser/runtime smoke tests and Infinix device measurements remain unverified in this environment.

- Adds a visible, collapsible Live World performance overlay with FPS, frame milliseconds, five-second min/max frame time, last full map `_draw`, cached polygon/cell counts, fast-motion draws and visible-cell count.
- Coalesces drag, pinch and double-tap input; camera state and retained-layer transforms are applied once per `_process` frame instead of queuing redraw from every gesture callback.
- Moves political fill, territory borders, roads, coastlines and diplomacy links into retained child layers transformed with the camera.
- Caches display-only ownership across the full active world. Geometry is rebuilt only when its ownership/source signature or information layer changes; diplomacy lines use their own signature.
- Removes `_cells` iteration and political cell polygon drawing from the fast-motion Live World `_draw` path.
- Updates camera, layer and performance-report smoke tests for the retained architecture, four information layers, ownership changes, gestures and post-movement selection.
- Keeps visual assets, terrain textures, buildings, markers, save schemas, diplomacy, autobattle and tactical combat unchanged. No chunks, new LOD, worker threads or graphics presets added.
- Static QA passes 421/421. Godot runtime tests and Infinix measurements remain pending; this release does not claim that phone lag is resolved.

## v0.51.2 — Live World camera performance hotfix

- Replaces per-input full-map scanning with a fast camera-motion draw path.
- Reuses the last stable viewport sample and cached visual ownership while the camera is moving; political/layer fills remain visible during drags.
- Adds a viewport margin to reduce temporary gaps while panning; full visible-region cache refresh occurs after camera motion settles.
- Adds adaptive cartographic LOD: overview zoom samples a bounded subset of map cells; close zoom keeps the base terrain TileMap full-detail while strategic tint and borders use a 2-cell sample.
- Keeps the full terrain TileMap built once and changes its transform during pan/pinch instead of rebuilding terrain.
- Caches display-only nearest-capital region ownership for the current viewport and adjacent border cells.
- Caches relative economic overlay colours by realm resource/population/garrison signature.
- Adds a production-scene regression for viewport bounds, cached fill retention and fast redraw during camera motion.
- Keeps all strategic gameplay, battle viewing, map layers, touch gestures and save schemas unchanged.

## v0.51.1 — Live World map layer readability overhaul
- Replaces weak map tint with saturated realm colours and bright, dual-stroke political borders.
- Builds a complete display-only nearest-capital partition over dry map cells; true territory ownership, conquest and save state are untouched.
- Reworks diplomatic map connections: neutral relations no longer draw cluttering spokes; war, alliance, trade and strong relations receive distinct links.
- Changes the economic heatmap to a relative rank scale so similar starting economies receive visibly distinct bands.
- Strengthens the economic heatmap and expands the on-map legends to explain each visual layer.
- Adds regression coverage for display/gameplay ownership isolation, diplomatic link filtering, economic rank contrast and legend data.
- Preserves SAVE_VERSION = 1 and all Stage A/B/C gameplay behavior.

## v0.51.0 — Live World information system

- Adds a ten-realm directory with live existence status, capitals, settlement counts, field armies, population and active-war counts.
- Adds detailed realm cards with ruler and faction identity, resource totals, field-army composition, settlement/garrison summaries and bilateral diplomatic relations.
- Adds tap-to-inspect cards for settlements, field armies, owned territory and special locations; selected hexes receive a map highlight and can be centered.
- Settlement cards show resources, population, garrison, specialization, building levels, province improvements and current construction queue. The first settlement in each realm is correctly identified as its capital.
- Army cards show the owning realm, commander, troop composition, summed health and strategic target/treaty.
- Adds four observer map layers: political ownership, military target directions, diplomacy relative to the observer and a relative economic composite index.
- Adds legend text clarifying that military lines indicate strategic direction rather than exact pathfinding routes, and that economic color is relative rather than an absolute valuation.
- Adds a touch-blocking scrollable information modal and a two-row portrait top bar so the new controls fit narrow screens without crowding the turn status.
- Preserves Stage A autonomous diplomacy/conquest, Stage B map gestures, the production tactical battle viewer and both save schema versions at 1.
- Adds a 49-assertion information-panel test, run at both 1280×720 and 720×1280.

## v0.49.0 — Live World diplomacy and autonomous wars

- Enables broad autonomous rivalry only inside the Live World observer simulation; normal player campaigns retain their existing local-border diplomacy rules.
- Aggressive and expansionist realms evaluate strategic rivals within 58 hexes. Deterministic rivalry pressure is applied every four turns according to ruler militarism and proximity.
- Creates border-encroachment claims at relation -30 and allows autonomous AI-AI declarations at -48 when the claim is active and both realms are free of another war front.
- Limits each autonomous realm to one active war front to prevent uncontrolled multi-front conflicts.
- Records war start turn and initial distance. AI-AI wars gain exhaustion by one point per turn and cannot settle before a distance-based minimum duration of 48–180 turns.
- Makes AI-AI declarations respect the post-peace truce, preventing an active claim from immediately restarting a settled conflict.
- Adds a land-route BFS fallback when an army cannot make direct progress, avoiding water, occupied cells, neutral locations, cities and outposts.
- Reuses the established AI siege/city-capture and realm-elimination systems after a successful attack.
- Keeps SAVE_VERSION = 1; new war timing fields are optional diplomacy-pair data with safe defaults for legacy saves.
- Adds five-seed war-onset tests, a 120-turn ten-realm Live World integration test and pathfinding regression coverage.
- Adds an AI-vs-AI route-and-conquest integration test: an army starts at least eight hexes away, advances via the normal turn processor, wins the capital siege, captures the enemy city, emits a casualty report, and triggers cityless-realm elimination and treaty cleanup (11/11).

## v0.48.0 — Live World tactical battle viewer

- Adds exact pre-battle army snapshots to AI-generated Live World battle reports: attacker/defender troop roles, current health, experience, commanders and army upgrades.
- Adds “ПОСМОТРЕТЬ БОЙ” beside “ПРОПУСТИТЬ” on the strategic battle card. The watch option launches the existing production 3D tactical battle scene rather than a separate mockup.
- Reconstructs both sides from the stored roster and runs the existing autonomous tactical BattleUnit AI, with regular sprites, animations, ranged attacks, projectiles and terrain.
- Adds observer-only battle controls: pause, speed, camera zoom and a direct return-to-world action. Manual army commands are hidden while watching.
- Preserves neutral-site guardian/monster visuals and guardian health in the tactical reconstruction.
- Returning early restores the same paused Live World report. The authoritative strategic result and casualties remain unchanged.
- Stores the force snapshots in the independent Live World autosave so encounters can still be watched after the observer world is reloaded.
- Notes explicitly that the 3D battle is a live reconstruction from the pre-battle snapshot, not a frame-by-frame recording of the strategic resolver; strategic results remain authoritative if the two simulations diverge.
- Keeps normal campaign SAVE_VERSION = 1 and adds regression tests for exact roster capture, save persistence, tactical scene launch, AI movement, return flow and campaign-state isolation.

## v0.47.2 — Live World battle reports and map visibility

- Captures structured battle reports from autonomous AI engagements, including combatants, encounter type, outcome, pre/post strength and casualties.
- Pauses the Live World observer on detected battles and presents a separate battle-summary modal with both sides, losses and survivors.
- Queues simultaneous/overlapping encounters and advances through each report without losing later battles.
- Persists the active battle card and pending queue in the independent observer save; restores them when the observer session is loaded.
- Renders all strategic terrain and markers in observer mode without mutating normal campaign fog-of-war exploration data.
- Improves orientation-aware map framing, expands observer pinch zoom to 0.56 for settlement art and capital names, and adds an Overview framing reset.
- Keeps normal campaign SAVE_VERSION = 1 and leaves campaign combat flow unchanged.
- Adds production-scene smoke coverage for AI battle capture, modal content, queue sequencing, save/restore, observer map visibility and zoom bounds.

## v0.47.1 — Live World terrain and zoom hotfix

- Fixes a mismatch between observer fog visibility and the TileMap terrain renderer: Live World now renders every cell in the active world even though normal saved explored-cell data remains untouched.
- Skips decorative feature tiles in Live World because the observer zoom range keeps that layer hidden.
- Routes Live World zoom changes through the reduced-detail camera-motion path to defer expensive ownership and cartographic overlays until zooming settles.
- Adds smoke assertions for full-world terrain rendering, read-only fog data and the reduced-detail zoom path.
- Keeps the normal campaign save schema at SAVE_VERSION = 1.

## Unreleased — v0.47 Stage 1: Live World

- Adds a separate read-only observer scene launched from the campaign start menu.
- Runs all ten kingdoms autonomously using the existing economy, diplomacy, expansion, neutral-site and strategic army systems.
- Adds full-map visibility, a zoomed-out strategy view, turn/war status, event feed, pause, speed controls and map zoom.
- Saves observer simulations separately in `user://live_world_save.json`; the normal campaign save is protected and restored when leaving the mode.
- Live tactical battle playback and divine intervention controls remain later stages.

## Unreleased — v0.46 PR C Arcane Victory Race Overview

- Adds a dedicated magical-race card to the Kingdoms overview panel with the current leader, leader progress toward 120 points and the player's own progress.
- Explains containment activation at 72/120 and the 18-point lead required before a rival can receive a victory-race casus belli.
- Shows when the player has an active containment claim against an AI leader and changes the hint after the victory threshold is reached.
- Keeps the compact top mobile HUD height, magical-race balance constants and campaign SAVE_VERSION unchanged; race status is derived from existing campaign data.
- Adds smoke coverage for player/AI leadership, leader progress, containment threshold, the active claim and completed victory.

## Unreleased — v0.46 PR B Leyline Nexus Recapture

- Allows a player army adjacent to an AI-controlled leyline nexus to contest it during an active war or under a valid victory-race casus belli.
- A newly captured nexus receives a three-turn protection window derived from its existing cleared_turn value; no new campaign-save field is added.
- Starts the existing tactical battle with the owner's stored nexus garrison and ruler commander. A failed assault preserves the original owner and surviving garrison; a victory transfers ownership to the player.
- Nexus recapture does not replay the neutral-site reward path or grant repeatable deterministic equipment loot.
- Retains SAVE_VERSION = 1 and adds regression coverage for assault eligibility, claims, protection, battle outcomes and reward suppression.

## Unreleased — v0.45-rc1 Commander Integration (Stages 1–4)

- Integrates twelve faction-specific commander animation strips (blue and red): Idle, Run, Strike, Super Attack, Guard and Magic Cast, using the shared 96×96 frame layout and runtime SpriteFrames library.
- Connects the commander visual to the production BattleUnit, preserving commander stats, selection, movement and attack orders, damage, death handling and separate battle-result accounting.
- Adds live enemy commander ability decisions for Rally, Fear, Breakthrough and Heal, reusing the B2 policy, unlock rules, target checks, resource costs, cooldowns and use limits.
- Keeps direct player activation on the existing ability dock. The device test setting remains disabled by default; enabling it during an active battle initializes both player and enemy ability systems.
- Adds production-scene smoke tests for commander participation, sprite animation selection, live ability decisions and enemy activation.
- Preserves B2 calibration (AUTO_BATTLE_LOSS_MULTIPLIER = 1.10), v0.43 feature-off parity, the asymmetric tactical benchmark, the Standard 180-turn campaign regression, and SAVE_VERSION = 1.
- Dependency-free validation for the integration package: static QA 696/696 and visual asset validation 145/145. Godot 4.7.2 CI and Android acceptance are tracked separately for this candidate.

## Unreleased — v0.43-rc1 Hero Abilities B1 (feature-gated)

- Adds a shared catalog for Battle Cry, Army Heal, Breakthrough and Fear. Costs are 30 / 50 / 35 / 40 respectively; battle resource starts at 80, caps at 100 and regenerates by 3 per second.
- Battle Cry grants all living allies +25% damage and +20% attack speed for 5 seconds. Breakthrough grants eligible foot units and cavalry +25% movement and damage for 4 seconds. Fear applies -25% movement and -20% attack speed to living enemies for 5 seconds. Army Heal restores up to 25% maximum health to living allies, never revives and can be used once per battle.
- Adds adaptive tactical ability controls: a right-edge vertical column in landscape and a 2×2 grid in portrait, both above the original four-button lower dock. Buttons are translucent, at least 48 dp, use icon + one-line caption and show cooldown / unavailable overlays.
- Adds a strategic hero ability overview. Unlocks derive from existing Leadership / Tactics / Might ranks; battle resource and cooldowns remain transient. Campaign SAVE_VERSION stays 1.
- Adds five B1 ability smoke tests plus a separate feature-off regression test. The ember_features/hero_abilities_enabled flag defaults to false. With the flag off, the ability HUD and system remain absent and the v0.42-rc3 Rally route stays active.
- B2 battle forecast / auto-battle and B3 AI commander decisions are not included.

## Unreleased — v0.42-rc3 Veteran capital garrison, battle UX and tactical framing

- Adds a catalog-owned starting capital garrison profile: Veteran AI capitals receive a swordsman, spearman and archer; Story and Standard retain the original swordsman + spearman. Field armies remain separate and AI field movement does not draw from city garrisons.
- Adds smoke tests for the three difficulty profiles, full-health Veteran defenders, garrison persistence during ordinary AI turns and a four-stage test-only diagnostic trace (new campaign, before field battle, before siege and after capture).
- Runs a paired 180-turn regression on the same sixteen seeds and all three world sizes for Standard and Veteran at coefficient 0.20. Reports AI magical victories, aggregate AI treasury, average treasury per living AI realm and AI-cleared leyline nexuses / POIs.
- Renames the city-panel commander section to “КОМАНДИР ВЫБРАННОЙ АРМИИ” and explicitly identifies the selected field army, so the commander is not presented as the ruler of the open city.
- Replaces the long battle-result wall with a three-line summary, exact player/enemy casualty wording, expandable detailed statistics and the “НА КАРТУ” action.
- Adds a contextual food-growth hint below the 12-food threshold. It reports the current food balance and actual income without introducing starvation, resource penalties or changes to the economy rules.
- Fits the tactical orthographic camera to the projected bounds of both deployed armies after spawn, respecting the viewport aspect ratio and retaining manual zoom controls.
- Leaves early-rush balance, leyline placement, magic-victory constants, Story and Standard garrison counts and SAVE_VERSION = 1 unchanged. The early-rush telemetry remains a proposal only.

## Unreleased — v0.42-rc2 Process-session start menu and battle return

- Adds the `AppSession` autoload with an in-memory, process-only flag for the initial start menu; no campaign save fields are added and `SAVE_VERSION = 1` is unchanged.
- Shows the New Campaign / Continue / Exit menu on the first strategic scene only. Tactical battle return and later strategy-scene recreation skip it.
- Preserves the forced `_show_start_menu(true)` path for an explicitly confirmed New Campaign action.
- Restores the selected player-army interaction state when the strategy scene is recreated after battle. The selected army ID and active city ID remain in the existing `CampaignState` autoload.
- Adds AppSession smoke coverage for cold launch, battle return, independent test-state resets, tutorial non-reopening, and selected army / active city retention.
- Leaves battle-result layout, tactical camera auto-fit and the low-food hint unchanged; these remain separate follow-up tasks.

## Unreleased — v0.42-rc1 Size-aware leyline placement and arcane diagnostics

- Adds world-generation v4, applying a 0.20 radius-based minimum distance for new leyline nexus placement from all nine AI capitals and the player capital. The thresholds are 15 / 17 / 18 hexes on compact / standard / large worlds.
- Keeps terrain generation identical to v3, preserves v3 neutral locations for old campaigns, leaves stable location ID encoding unchanged and keeps SAVE_VERSION = 1.
- Adds a deterministic full-map fallback that maintains at least two nexuses, the 72-POI cap and five-hex POI spacing without relaxing capital clearance.
- Tests three candidate coefficients (0.15 / 0.20 / 0.25) against sixteen seeds and all three map sizes; the minimum eligible POI counts are 49 / 34 / 29.
- Separates 180-turn coefficient experiments from the ordinary smoke runner and adds a selected 16-seed v4 diagnostic.
- Records arcane source types, number of nodes owned at victory, and the shortest land-path estimate from each winning realm city to any and to the nearest uncleared nexus.
- Combined sixteen-seed magical victories with coefficient 0.20: compact 6/16, standard 3/16, large 1/16, compared with v0.41's 9/16, 9/16 and 5/16. The compact result remains one victory above the requested 5/16 ceiling; the simulation has a passive player.
- Keeps the magic threshold (120), nexus power (+4/turn), conduit power (+2/turn) and maximum turn power (18) unchanged.
- Final CI on the v0.42-rc1 branch: static QA 309/309, GDScript parser 121/121, smoke tests 51/51, leyline diagnostics 48/48; full playable pixel-art Godot package assembled and uploaded as a workflow artifact.
- PR #22 remains a draft; Android device validation and selection of any further balance lever are still pending.

## Unreleased — Campaign balance and leyline placement QA

- Adds a deterministic 33-scenario campaign balance matrix: all three world sizes × all three difficulty presets at 80 turns, plus eight matched Standard-difficulty seeds × all three world sizes at up to 180 turns.
- Simulates 4,780 actual turns under Godot 4.7.2, preserving all nine AI kingdoms and validating world bounds, army/garrison limits and non-negative resources.
- Measures AI magical victories across eight matched seeds: 4/8 compact, 2/8 standard and 1/8 large worlds. No gameplay coefficients or the 120-point victory threshold were changed.
- Adds 24 matched world-size/seed checks for neutral-site placement: 1,728 points of interest, 76 leyline nexuses and 97/97 placement assertions passed.
- Records the full matrix, placement distances and recommended size-aware follow-up in `BALANCE_BASELINE_v0.41.md`.

## Unreleased — Campaign setup, world sizes and first-run tutorial

- Adds a dedicated mobile start menu with Continue, New Campaign and Exit; replacing an existing campaign still requires confirmation.
- Adds compact, standard and large world profiles with radii 72, 81 and 89 hexes. All nine AI kingdoms remain present; their capital coordinates scale into the selected boundary.
- Makes the terrain renderer and world-detail renderer share the maximum radius from WorldGenerator. Runtime world bounds and neutral-site generation follow the selected campaign radius while fog-save cell encoding stays on the stable maximum grid.
- Adds Story, Standard and Veteran difficulty presets. Story grants extra player food/gold and weakens AI income while raising AI army upkeep; Veteran strengthens AI income and lowers its upkeep.
- Adds a five-step introductory tutorial after faction founding. Completion is stored in the campaign so it is not shown again.
- Persists world size, difficulty and tutorial completion as optional fields. `SAVE_VERSION = 1` remains unchanged; legacy saves default to the original large world and standard difficulty.
- Adds campaign-setup smoke tests for all world bounds, scaled capitals, starting bonuses, difficulty modifiers and save/load compatibility. Physical Android UI and balance QA remain pending.

## Unreleased — Automatic player-versus-AI field battles

- Adds a deterministic auto-resolution option beside the existing manual tactical battle action in the field-battle forecast.
- Resolves projected survivor health, unit experience, commander health and battle statistics from the same role-, veterancy-, upgrade-, terrain- and commander-aware forecast.
- Applies results through the existing campaign battle completion path so diplomacy, campaign statistics, deterministic rewards, movement and endgame checks remain shared.
- Makes equal-strength simultaneous wipeouts explicit as mutual destruction; the manual tactical scene remains available.
- Keeps SAVE_VERSION = 1 and adds no persistent campaign fields. Android touch, balance and long-session QA remain pending.

## Unreleased — Campaign victory, defeat and end-of-campaign report

- Corrects defeat to trigger only when the original capital is lost, or when the player has neither cities nor field-army units. Remaining cities (with or without garrisons) and surviving field armies prevent realm-elimination defeat.
- Adds conquest victory when the player captures every AI capital or controls at least 75% of all currently existing world cities. The percentage is a catalog constant for later balance tuning.
- Makes every winner ID and player defeat a terminal campaign state. Map taps, touch gestures, command buttons, city/army controls, diplomacy, world-event choices and turn advancement are blocked after completion.
- Adds a shared victory/defeat screen with campaign summary statistics: turns, current cities, cities captured/lost, battle results and unit losses.
- Persists end reason and campaign statistics as optional fields. `SAVE_VERSION = 1` remains unchanged; legacy false-defeat saves are re-evaluated using the corrected rule.
- Adds regression coverage for capital loss, city/army survival, cityless defeat, conquest thresholds, terminal action locks and save migration.

## v0.39.2 — Conquest Stage 1c: capital defeat and campaign end state

- Losing the original player capital now ends the campaign whether the capital falls in an automatic AI siege or a manually played city-defense battle.
- Losing a non-capital settlement does not trigger defeat while the original capital remains held.
- Adds a dedicated mobile-friendly defeat overlay with a map-view action and a confirmed new-campaign restart flow.
- Stops strategic turn advancement, map selection/actions and pending world-event choices after defeat.
- Existing Stage 1b saves that already record capital loss are migrated to a completed defeat on load.
- Retains `SAVE_VERSION = 1`; no new saved fields or gameplay IDs are introduced.
- Adds dedicated Stage 1c regression coverage and updates the Stage 1b capital-loss expectation. The 180-turn peaceful AI expansion regression remains part of the full smoke-test suite.

## Unreleased — Conquest foundation (Stage 0)

- Adds a dedicated `EmberConquestCatalog` with a 12-squad city-garrison capacity and full-rate garrison upkeep.
- Adds safe normalization plus non-mutating squad-transfer helpers for future city-panel deployment and withdrawal.
- Adds isolated smoke coverage for legacy defaults, capacity, upkeep, unit-record preservation, transfer order and rejected transfers.
- Extends static QA to guard the conquest catalog and retain the existing 180-turn peaceful AI expansion regression.
- Does not connect the new catalog to campaign gameplay; city behaviour and `SAVE_VERSION = 1` remain unchanged.
- Verified on GitHub Actions with Godot 4.7.2: 42/42 smoke suites passed (26/26 conquest catalog checks; 34/34 strategic AI checks including the 180-turn peaceful expansion regression), static QA 273/273, and strategic-map visual captures 4/4. `SAVE_VERSION = 1` is unchanged.

## v0.39 — Block 11: Adaptive world-event director

- Replaces fixed every-fifth-turn event delivery with a deterministic campaign-aware storyteller.
- Calculates campaign pressure from treasury, food, production, army size, active wars and settlement footprint; tighter cooldowns and higher trigger odds apply during crises.
- Weights the existing event catalogue toward the realm's needs and avoids repeating the last three event types.
- Persists the director cooldown and short event history as an optional save field; old campaigns receive a safe fresh cooldown and `SAVE_VERSION = 1` is unchanged.
- Adds deterministic cadence, event variety, CampaignState integration and save/load regression coverage.

## v0.39 — Visual Integration: medieval atlas, monster factions and heraldry

- Integrates five owner-supplied licensed packs into one 1024×960 lossless WebP runtime atlas. The atlas is decoded once by Godot and individual sprite regions are cached for mobile use.
- Replaces the generic map city button with the Pixel Castle castle sprite, uses castle and cottage sprites for capitals/towns, and displays faction-coloured heraldic standards on player and AI settlements.
- Replaces neutral-site glyphs with medieval location icons and connects the city building/recruitment buttons to the supplied medieval visual set.
- Adds all 30 indexed Pixel Fantasy monster appearances with idle/attack SpriteFrames, plus the Medieval RTS red knight's idle, run and attack animations.
- Neutral sites now select themed guard and guardian appearances based on encounter type. Combat rules, unit roles, economy and campaign state remain unchanged.
- Adds asset-catalog smoke tests and a standalone QA validator for atlas integrity, frame metadata, references and licence notes.
- Campaign save schema remains SAVE_VERSION = 1. The original archives are not redistributed as standalone packs; the two heraldry archives without a usage licence are excluded pending permission.
- Android device inspection and final visual-scale tuning remain pending.

## v0.39 — Block 9: diplomatic border threat assessment

- Adds deterministic peace-time threat scoring for nearby rival kingdoms using diplomatic hostility, active incoming casus belli, distance to the realm's settlements and relative army strength.
- Threatened AI kingdoms enter a defensive alert posture, may recruit before war begins and delay expansion when their field force is too weak against the nearby rival.
- Existing war-only target selection remains unchanged: a warning does not start a war or send an army against a peaceful neighbor.
- The plan is transient; no new campaign save fields, resources or IDs are introduced. `SAVE_VERSION = 1` remains unchanged.
- Adds regression coverage for hostile neighbors, formal incoming claims, pre-war recruitment, defensive expansion holds, neutral-neighbor false positives and the absence of surprise war.

## v0.39 — Block 8: roads and internal trade routes

- Adds player-built roads between founded cities along deterministic axial hex paths. Routes can only use explored land in player or unclaimed territory; water, disputed and enemy-controlled cells are rejected.
- Road costs scale with distance and are paid from the active source city's gold and stored production. Each city can support up to two trade connections.
- Each connected city receives +1 gold per turn while the road remains operational. A hostile or disputed corridor suspends the trade income without deleting the road record.
- The city panel provides destination selection, route cost and status; completed roads appear as highlighted paths on the strategic map.
- Route endpoints, hex paths and creation turn are stored as optional save fields. Legacy saves receive an empty route list; SAVE_VERSION = 1 remains unchanged.
- Adds regression tests for path legality, costs, connection limits, city income, save/load and hostile interruption.

## v0.39 — Block 7: founded city list and quick switching

- Adds a compact two-column founded-city selector to the mobile city panel. Each entry shows the city name, population and treasury, with the active city clearly marked.
- Allows direct switching between player cities without returning to the strategic map.
- Saves the outgoing city's current fields before loading the selected city's resources, queue, buildings, specialization and province improvements.
- Rejects invalid city indices and routes existing map-cell city selection through the same validated switching method.
- Adds regression coverage for separate city treasuries, selection persistence, invalid indices and map-selection compatibility.
- Keeps the existing city records and `SAVE_VERSION = 1` unchanged.

## v0.38.2 — Godot Audit Hotfix

- Fixes an actual GDScript parse error in `kingdom_ai.gd` caused by a missing comment marker.
- Adds an explicit type to the campaign's fallback kingdom array to prevent type-inference failure.
- Repairs three smoke-test fixtures: campaign foundation reserve, save-enabled economy round-trip and AI kingdom ownership index.
- Replaces stale v0.31.0 package/import metadata with current release details.
- Godot 4.7.2 audit: 91/91 parser checks, 37/37 smoke suites, 1,452 passing assertions, 4/4 visual map captures and 233/233 static checks.
- `SAVE_VERSION` remains 1. Android device performance and touch validation remain pending.

## v0.38.1 — AI Expansion Stability Fix

- Fixes an early-game strategic deadlock where AI realms grew their armies toward ten units before founding another settlement; the resulting upkeep consumed the income needed to save for expansion.
- Lowers the early army target to the existing starting force, then scales army growth with additional cities and population. War and nearby threats still increase desired force size.
- Reserves the foundation budget and processes a due city/outpost foundation before city upgrades, building orders or recruitment can spend the treasury.
- Allows a controlled temporary net-gold deficit when the total treasury can cover the foundation and several turns of upkeep.
- Centralizes AI city foundation cost, population requirement and the four-city cap; removes the previous undocumented five-hex spacing restriction in favor of the configured three-hex city spacing.
- Adds a 180-turn peaceful multi-kingdom regression simulation to verify that AI actually expands across several realms instead of merely retaining its starting capitals.
- Retains cities, outposts, annexation, collection, territorial influence, economy and SAVE_VERSION 1.
- Static QA: 233/233 checks passed. Godot 4.7.2 parser and runtime smoke tests still require execution in Godot.

## v0.38.0 — Settlement Economy & Frontier Outposts

- Adds outposts as a separate low-development settlement type with their own treasury, passive income and upkeep; cities retain population growth, specializations and production queues.
- Adds a city/outpost foundation chooser, cheaper outpost foundation, dynamic settler cost scaling and a configurable soft city-upkeep threshold.
- Adds the city → outpost → field-army territorial influence hierarchy for player and AI kingdoms. Ownership remains calculated on demand without a saved owner grid.
- Adds outpost resource collection, nearby-city annexation and conversion into a full city; stored gold, food, production and valid province improvements are transferred.
- Adds a realm economy summary covering combined treasuries, resource income, army upkeep, settlement upkeep and net gold flow.
- AI kingdoms can found frontier outposts subject to gold reserves, production, nearby threat and cell scoring, and can merge nearby outposts when reserve conditions allow.
- Adds settlement-aware diplomacy sources, neutral-site occupancy checks, map markers and a mobile outpost detail panel.
- Adds regression sources for player and AI outpost economy, annexation, save/load and legacy records. `SAVE_VERSION` remains 1; old saves receive safe defaults.
- Static QA: 230/230 checks passed locally. Godot parser and runtime smoke execution for this integrated build still require Godot 4.7.2.

## v0.36.1 — Map Motion Performance Hotfix

- Adds a temporary low-cost map rendering mode while the camera is panning or zooming.
- Keeps terrain, fog-of-war visibility, city markers, army markers and the selected-army movement indicators responsive during movement.
- Defers territory ownership lookup, borders, roads, coastlines, province improvements, neutral-site details and city labels until 160 ms after the last camera input.
- Restores full map detail automatically after the camera settles; no game rules, campaign data or save schema are changed.
- Adds static QA guards for the motion rendering policy. Physical Android FPS validation remains pending.

## v0.34.0 — Hero Roster & Recruitable Lords

- Adds a stable player hero roster containing the ruler and up to three recruitable lords.
- Adds three specialist lords: Leadership, Tactics and Might; each costs 100 gold and starts with its matching skill at rank 1.
- Adds recruitment and active-commander selection to the city panel. The selected hero commands the existing player army in the next battle.
- Preserves each hero's individual level, experience, skill ranks, health and wounds across commander switching.
- Migrates legacy saves from the single player_hero record into the additive hero_roster structure; SAVE_VERSION remains 1 and the legacy active-hero field remains supported.
- Adds smoke coverage for recruitment costs, duplicate recruitment, commander changes, individual progression and old-save migration.
- Independent player armies and per-army commander assignment remain Stage V; no movement or troop roster split is introduced in this release.

## v0.33.1 — Pixel Art Restoration & Release Guard

- Restores the supplied Tiny Swords 1152×2304 combat sprite atlas and matching animation manifest in playable release archives. The generated atlas matches the previously working restored-sprite build pixel-for-pixel.
- Keeps the existing blue/red infantry, archer, lancer and commander SpriteFrames, mounted cavalry animation sheets, nearest-neighbour filtering, alpha cut and unshaded billboard rendering.
- Removes the procedural low-poly 3D model as an active BattleUnit fallback. Source-only Git checkouts report the missing licensed asset rather than silently changing the game's visual style.
- Adds a permanent combat pixel-art policy and a release packager that refuses to create a playable ZIP without the atlas, manifest, correct dimensions and pixel-sprite runtime.
- Keeps licensed PNGs out of the public source repository and prevents source-only CI from uploading a misleading playable archive.
- Leaves battlefield terrain art, combat gameplay, unit statistics, animations, combat timing, territory rules and SAVE_VERSION unchanged.

## v0.33.0 — Territorial Control & Frontier Fortifications

- Replaces fixed city-adjacency ownership rings with deterministic territorial influence from settlements, field armies and frontier watchtowers.
- Cities project control according to population, capital status and military specialization; field armies add a smaller temporary influence zone that moves with their position.
- Resolves overlap as contested land rather than assigning arbitrary ownership. Disputed borders are highlighted in amber; ownership is calculated from current campaign records without saving a second world-sized owner grid.
- Adds the watchtower province improvement on forest and hill hexes. It costs 55 gold and 12 production, adds one production per turn, projects influence up to eight hexes from its site and grants +1 armour to player troops fighting within three hexes in friendly territory.
- AI kingdoms can prioritize a frontier watchtower when their cities are threatened. Watchtower markers are drawn for both player and AI kingdoms.
- Settlers cannot found cities inside a rival kingdom's territory or on contested land; neutral and friendly territory remain valid.
- Keeps territory derived from existing city/army records and province-improvement lists. `SAVE_VERSION` remains 1.
- Adds territorial-control smoke tests and static QA guards for ownership, disputed borders, army projection, outpost influence and tactical armour.

## v0.32.0 — Strategic Kingdom AI

- Adds a shared strategic planner that evaluates each AI kingdom's treasury, three-resource income, army upkeep, population, current force strength and active wars every turn.
- Replaces the fixed recruitment pattern with doctrine-aware force composition and counters to enemy cavalry/ranged-heavy armies using existing unit roles and unlock buildings.
- Makes city orders react to economic pressure: markets protect gold income, farms protect food growth, workshops support production, and recruitment pauses when the realm cannot sustain its army.
- Gates new settlements on treasury reserves, net income and nearby military threats; chooses expansion hexes by terrain yield, local resources, neutral-site proximity and distance from rival cities.
- Selects active war destinations by distance, relative force strength and threats to the kingdom's own cities; armies do not abandon an active war to pursue neutral sites.
- Keeps AI plans transient, existing role/building/resource IDs unchanged and `SAVE_VERSION` at 1.
- Adds strategic planner smoke coverage and static QA guards. Godot 4.7.2 import, parser, smoke tests and visual map captures run in GitHub Actions.

## v0.31.0 — AI Neutral Site Expeditions

- Gives each living AI kingdom a peaceful-world objective: it can reserve a nearby neutral site and move its army toward it when no active war target takes priority.
- Prevents living AI kingdoms from selecting the same reserved target; army size and estimated force strength gate expeditions against stronger guard tiers.
- Resolves AI-vs-neutral encounters through a deterministic, bounded strategic skirmish using unit role damage, veterancy, current health and armor. Defeated guards and guardian health persist for a later expedition.
- AI victories record the capturing kingdom and campaign turn, transfer the existing resource reward to the nearest AI city and apply location-specific effects to surviving troops.
- Gives AI-owned abandoned mines +2 stored production per turn for the nearest city; player mine income is restricted to player-owned sites.
- Shows the capturing kingdom when the player taps an explored, AI-cleared location.
- Adds regression coverage for AI target assignment, movement, victory, reward payment and ownership normalization. `SAVE_VERSION` remains 1; legacy cleared sites default to player ownership.
- Static project validation: 169/169 checks passed locally; Godot 4.7.2 import, parser, smoke tests and map captures run in GitHub Actions for the release branch.

## v0.30.0 — Neutral Sites & Exploration Expansion

- Gives all five existing neutral location types a distinct post-victory effect while retaining their original resource rewards and stable location IDs.
- Ancient ruins reveal a remote five-hex survey centered twelve hexes from the ruin; monster lairs grant +12 XP to each surviving troop; shrines restore the ruler; mercenary camps recruit one swordsman when army capacity allows or grant 25 gold when full.
- Cleared abandoned mines become persistent economic sites, granting +2 stored production per campaign turn to the nearest player city.
- Changes the scout-report event to reveal a deterministic remote radius-four area centered twelve hexes from the army, beyond normal army vision.
- Keeps neutral-site state in the existing location records and reuses the existing three resources; no save-schema version bump or new campaign resource is introduced.
- Fixes Godot 4.7.2 smoke-test regressions involving typed empty arrays, typed faction building lists, updated AI war-only movement, current animated-sprite rendering, the faction-founding restart flow and the current mobile HUD layout.
- Updates H regression coverage and static QA guards. Full Godot 4.7.2 runtime results are recorded in `QA_REPORT_v0.30.0.txt` after the branch run.

## v0.29.0 — Diplomacy & AI Kingdoms
- Adds five deterministic diplomatic personalities for the nine existing AI kingdoms.
- Adds a 45-pair player/AI relationship matrix with canonical keys and bounded relationship values.
- Adds peace, war, trade, alliance, tribute and vassal treaties with defined durations, income and capped gold transfers.
- Adds explainable deterministic acceptance weights, incoming proposals, stale-offer validation and negotiation cooldowns.
- Adds player/AI declarations of war, border tension, war causes, war exhaustion, AI-AI conflict resolution and four-turn truces.
- AI armies select only realms with an active war treaty as strategic targets.
- Adds the mobile diplomacy panel and relationship/treaty/war information.
- Adds optional `diplomacy_relations` and `pending_diplomacy_offers` save fields; `SAVE_VERSION` remains 1 and legacy saves receive defaults.
- Adds `DIPLOMACY.md`, `diplomacy_smoke_test.gd` and static QA guards.
- Static validation: 162/162. Godot parser/import, runtime smoke tests and Android validation remain pending because the Godot executable is unavailable in the build environment.

## v0.28.0 — Faction Founding & Kingdom Identity
- Adds a new-campaign founding panel with four peoples, four cultures, exactly two different traits and an editable kingdom name.
- Adds data-driven faction bonuses to the existing three-resource economy, recruitment costs, army upkeep, scouting radius and province capacity; no new resources or role IDs are introduced.
- Adds one-time starting resource/experience bonuses for the player and all nine AI kingdoms.
- AI kingdoms receive deterministic faction identities and use matching income, recruitment and upkeep modifiers.
- Adds a scrollable faction setup surface with a fixed 56 dp confirmation button and blocks map commands until founding is confirmed.
- Adds optional `player_faction` and `kingdoms[].faction` save fields; `SAVE_VERSION` remains 1 and legacy saves receive neutral/stable faction identities without retroactive starting bonuses.
- Adds `faction_setup_smoke_test.gd` and static QA guards for faction choices, modifiers, AI starting bonuses, save fallback and mobile setup behavior.
- Static validation: 140/140. Godot parser/import, runtime smoke tests and Android validation remain pending because the Godot executable is unavailable in the build environment.

## v0.27.2 — GDScript Typing & Warning Hotfix
- Fixes the `valid_province` type-inference error by explicitly typing the source cell value, validated array and boolean result.
- Renames `_make_city_record()`'s `name` parameter to `city_display_name`, avoiding `Node.name` shadowing.
- Renames `get_world_owner_at()` city-cell locals to `player_city_hex` and `kingdom_city_hex`.
- Replaces two city-distance integer-division expressions with the existing typed `WorldGeneratorScript.hex_distance()` helper.
- Adds regression checks for each reported error/warning.
- No gameplay values, persistent JSON fields, unit/building/resource IDs or save schema changed; save schema remains version 1.
- Static validation: 117/117. Godot parser/import and Android runtime checks remain pending.

## v0.27.1 — Campaign Loading Hotfix
- Fixes the GDScript parse error in `CampaignState.load_campaign()`: the per-city buildings array is now named `city_buildings_data`, avoiding a second declaration of `loaded_buildings` in the same function scope.
- No gameplay values, save fields, city data, building IDs, resource IDs or serialization behavior are changed.
- Adds a static QA regression guard for the exact duplicate-local declaration.
- Keeps campaign save schema version 1.
- Static validation: 113/113. Godot parser/import and Android runtime checks remain pending.

## v0.27.0 — World Exploration & Neutral Sites
- Adds up to 72 deterministic neutral points of interest with five terrain-compatible types and minimum five-hex spacing.
- Ensures at least four opening exploration targets in the start ring through a deterministic fallback candidate pool.
- Adds three guard tiers (3/5/8 troops), veteran experience, separate guardian commanders and persistent retreat damage.
- Victory clears a site and transfers its existing-resource reward to the nearest player city; cleared map history persists under the player's army marker.
- Adds six deterministic campaign events every five turns, each with two choices and cost/population validation.
- Reuses only gold, food, stored production, population, fog-of-war reveal and existing troop experience; no fourth resource is added.
- AI city founding and next-step army movement avoid neutral site hexes; AI neutral battles remain deferred.
- Keeps save schema version 1 with deterministic defaults for legacy saves.
- Static validation: 112/112. Godot parser/import and Android runtime checks remain pending.

## v0.25.0 — Army Veterancy & Upgrades
- Gives each surviving non-commander troop individual battle XP using `clamp(6 + kills × 8 + floor(damage / 30), 6, 30)`.
- Adds Recruit, Trained, Veteran and Elite ranks at 0/40/100/180 cumulative XP.
- Adds modest veteran bonuses to attack damage and armour without increasing max HP or healing.
- Adds two city-purchased upgrade ranks for all four stable unit role IDs, gated by existing buildings.
- Adds survivor XP and promotions to the tactical battle report.
- Preserves enemy survivors' veterancy through AI kingdom normalization.
- Keeps save schema version 1; old unit records default to 0 XP and missing army upgrade data defaults to rank 0.
- Static validation: 78/78. Godot runtime/parser and Android tests remain pending.

# Changelog

## v0.52.4 — Terrain viewport streaming hotfix (candidate)

- Live World terrain now builds only the camera's visible terrain window plus a 10% movement margin, a five-hex edge buffer and the existing ocean padding instead of baking all 24,031 source cells for every zoom change.
- The full strategic world remains intact: CampaignState, terrain generation, ownership, diplomacy, AI, armies, borders, economy and save data are not cropped or reduced. Only the disposable TileMap rendering cache is windowed.
- Completed 1x, 2x and 4x terrain windows are retained independently. Returning to an already built zoom tier and camera location reuses its TileMap layers without a second terrain bake.
- Terrain layers are populated in 32-cell batches under a 1.5 ms slice budget. Obsolete builds are invalidated when the player changes zoom tier or moves outside the requested window; previous terrain remains on screen until an appropriate replacement is ready.
- The sampled 4x startup preview is now allowed to appear even when the initial camera requests 1x or 2x detail.
- Performance diagnostics report the number of source cells in the terrain window, rendered ground tiles, whether the current viewport is covered and how many LOD windows are cached. The full-world political overlay metric is no longer mislabeled as viewport cells.
- Added regression assertions for window coverage, bounded 1x terrain cells, cached LOD reuse, camera movement inside the pre-baked margin and terrain-cache diagnostics.
- Static QA **452/452** and visual asset validation **145/145** pass. Godot parser/runtime and Android FPS checks remain pending; this remains a candidate build.
- `SAVE_VERSION` values remain 1. No art assets or texture files changed.

## v0.24.1 — Tactical Combat Expansion
- Completes the planned tactical-combat batch: terrain gameplay, flanking/status effects, role-aware target selection and battle-result statistics.
- Adds four symmetric seed-derived gameplay zones for woodland, highlands and marsh battles; grassland remains neutral.
- Adds forest cover (−10% movement, −18% incoming ranged damage), high ground (archer +10% ranged damage, −8% incoming ranged damage, −5% movement), and marsh (infantry −18% speed, cavalry −35% speed and no charge).
- Adds side/rear melee damage bonuses (+10%/+20%), a 1.8-second exposed status (+10% incoming damage), and +1 frontal armour under HOLD.
- Adds a light temporary status marker, role-aware target scoring and flank-hit statistics.
- Preserves the flat collider, current unit IDs, unit base catalog values, army cap, commander data and save-schema version.
- Adds terrain, flanking/status and AI target scoring smoke-test sources.
- Static validation: 70/70. Godot runtime/parser and Android tests remain pending.

## v0.24.0 — Tactical Flanking & Status (merged into v0.24.1 package)
- Adds the flank arc classification, side/rear modifiers, exposed status and HOLD frontal armour bonus.

## v0.23.0 — Tactical Terrain Zones (merged into v0.24.1 package)
- Adds deterministic non-colliding forest, high-ground and marsh zones to existing battle biomes.

## v0.21.1 — Pixel Terrain Type Fix
- Fixes the Sprite3D pixel-filter assignments to use `BaseMaterial3D.TEXTURE_FILTER_NEAREST`, matching the property enum expected by Godot 4.7.2.
- Adds a battlefield smoke-test assertion for nearest-neighbour filtering on billboard terrain props.
- Adds a static QA guard against reintroducing the CanvasItem/BaseMaterial3D enum mismatch.
- No changes to terrain art, units, cavalry, combat, AI, input, collision or save data.
- Static validation and ZIP integrity are re-run for this hotfix. Godot runtime and Android testing remain separate checks.


## v0.21.0 — Mythryl Pixel Terrain Battlefield
- Replaces the previous tactical ground texture and Tactics Terrain dressing with the user-supplied Mythryl Studio 2D Pixel Terrain 64px Free Edition.
- Builds the battle surface from true isometric 64x32 diamond tiles: varied grass, dirt roads, grass/dirt corner blends, shallow water and shoreline transitions.
- Batches the complete ground surface into one mesh and one atlas material to avoid a draw call per tile.
- Adds pack-native trees, pines, bushes, rocks, flowers and grass-cliff sprites across the four tactical biomes.
- Keeps props visual-only; no terrain collision, height rules or pathfinding changes are introduced.
- Preserves the original battlefield dimensions, movement plane, ground collider, camera, all unit sprites/animations (including cavalry), combat logic, AI, orders, projectiles, strategic map, campaign and save schema.
- Static validation: 48/48. Godot runtime and physical Android validation remain pending.

## v0.20.0 — Pixel Cavalry & 2.5D Battlefield
- Replaces the procedural low-poly cavalry with mounted pixel-art sheets for both factions.
- Adds mounted idle, gallop/run, rearing attack and jump/charge animations.
- Adds a nearest-filtered pixel-style ground surface and biome-aware battlefield dressing.
- Preserves the original movement plane, ground collider and combat simulation.

## v0.19.3 — Attack Command Reliability
- Makes a direct attack order clear stale cooldowns and immediately activate the unit.
- Prevents ally-separation steering from pushing units away from an ordered enemy.
- Directly ordered archers fire inside attack range instead of retreating due to preferred spacing.
- Adds regression coverage for attack orders, pursuit, stale cooldown and close-range ranged fire.
- Preserves gameplay stats, damage, AI and saves.

## v0.19.2 — Melee Contact Hotfix
- Restores the original melee reach when starting an attack.
- Commits a melee strike through its visible contact frame rather than rechecking a smaller radius after the wind-up.
- Prevents small target movement from cancelling a valid hit.
- Adds a regression test for a moving target.
- Preserves combat stats, AI, ranged timing, animations and save data.

## v0.19.1 — Combat Readability Pass
- Applies melee damage at the weapon-contact frame rather than at swing start.
- Delays arrow creation until the bow release frame.
- Turns sprites toward active targets during movement and combat.
- Ignores dead/corpse targets and cancels unfinished hits/projectiles when new orders arrive.
- Adds guard and lancer defence recovery poses, with more proportional lancer scaling.
- Adds smoke tests for hit timing, arrow release, corpses and order cancellation.
- Preserves unit stats, damage, cooldowns, AI and save data.

## v0.22.0 — Strategy & UI Icon Integration
- Integrates both supplied icon sets while retaining their source licences and original variants in the project.
- Gives strategic capitals and towns distinct player/AI pixel-art settlement markers; uses crossed swords for armies and a worker sprite for settlers.
- Adds compact gold, food and stored-production indicators to the mobile HUD and city panel.
- Adds contextual icons to city buildings, troop recruitment, attack, army and city actions.
- Keeps only implemented resources visible; wood and stone are not added to campaign economy or saves.
- Does not change campaign balance, combat, AI, tactical battlefield, controls or save format.
- Static validation and archive integrity are checked; Godot runtime and Android checks remain pending.

## UI skin
- Panels, buttons and focus frame now use 9-slice textures from Pixel UI Fantasy Free (CC BY 4.0), recoloured to the game palette. Flat styles remain as fallback. Not runtime-tested; open in Godot to import the PNGs.

## v0.26.0 — City Development & Economy
- Adds three population-based city levels (Settlement 1–7, City 8–13, Metropolis 14–20) and province capacities of 1/3/5.
- Adds four one-time specializations: +20% food, +20% gold, +20% production, or −10% gold recruitment cost.
- Adds four terrain-bound adjacent province improvements, each producing +2 of one existing resource per turn.
- Adds level-two and level-three upgrades for all six existing building IDs.
- Adds per-troop gold upkeep: melee 0.8, ranged 0.8, spear 0.9, cavalry 1.4; total is rounded up and paid from city treasuries after income.
- Adds a mobile city panel section for specialization, province improvements, building upgrades and army upkeep.
- Extends the AI economy with specializations, province projects, building upgrades and upkeep; capital AI prioritizes a market before repeated recruitment.
- Preserves the three-resource economy, stable resource/building/unit IDs, 24-troop cap and save schema version 1.
- Static validation: 93/93. Godot parser/import/runtime and Android tests remain pending.

  
## v0.39 — Block 6: tactical battle forecast

- Adds a non-mutating strategic forecast before kingdom battles, showing estimated victory chance, uncertainty range, force counts and projected losses.
- Reuses unit catalogue statistics, current health, veterancy, army upgrades, anti-cavalry/charge modifiers, role-target preferences, commander stats and average biome modifiers.
- Requires a separate confirmation to enter the existing tactical scene. The forecast never auto-resolves a battle and never changes campaign state.
- Documents the limits: formations, flanking, real-time orders and ability timing can change the actual result. Save schema remains version 1.
- Adds `battle_estimator_smoke_test.gd` for deterministic calculations, matchups, terrain, commanders and non-mutation.

## v0.39.1 — Faction-native pixel graphics

- Replaces the generic map capital/town markers with four faction-specific architecture families: Riverfolk, Stoneborn, Steppe Clans and Woodland Kin. Capital and ordinary town sprites use different silhouettes.
- Gives the four playable peoples their own 16×32 standard and assigns nine additional unique standards to the nine AI kingdoms. Owner banners are visible on cities, outposts and moving army markers.
- Replaces placeholder neutral-site symbols with separate ruins, lair, mine, shrine, mercenary camp and leyline icons. Uncleared sites also show a type-specific guardian portrait.
- Gives farms, trade posts, forest camps, quarries, watchtowers and arcane conduits separate strategic-map icons.
- Packs 33 selected source sprites at their native dimensions into a 512×512 lossless WebP atlas; the runtime caches AtlasTexture regions. The strategic map uses nearest filtering and fits buildings by their longest side without squashing their proportions.
- Includes both supplied source licences and credits. The source archives and individual sprite files are not redistributed.
- Does not change gameplay IDs, combat logic or campaign save version 1.
- Local validation: Python static QA **408/408**; visual-asset validator **145/145**. Godot 4.7.2 import, parser, runtime smoke tests and in-engine map captures remain tracked in CI; Android performance requires device testing.


## Project Ember v0.39.1 — Conquest Stage 1a

- Adds separate saved garrison rosters to player and AI cities while preserving campaign save version 1 and loading old records with safe defaults.
- Newly generated AI capitals receive a two-squad defensive garrison; other AI cities receive one squad.
- Adds a mobile city-panel garrison section with touch-sized controls to transfer existing squads into and out of the selected city's garrison.
- Prevents transferring the final field squad into a garrison, but still allows troops to be recalled into an empty field army.
- Charges full-rate maintenance for player and AI garrisons in the existing military upkeep calculation.
- Enables city assaults only after the defending kingdom's field army has been defeated. The existing tactical battle scene then fights the city's garrison as a separate force.
- On victory, transfers the city to the player's settlement list with an empty garrison and removes it from the former kingdom. Empty-garrison cities are captured without launching an empty battle.
- A kingdom that loses its final city remains dormant until Stage 1b adds full kingdom elimination.
- AI sieges, the automated/manual city-defense setting, kingdom elimination and player-capital defeat remain in the next stages.
- Adds Stage 1a smoke coverage for army/garrison transfers, upkeep, battle gating, city capture and legacy AI city defaults.


## Project Ember v0.39.1 — Conquest Stage 1b

- Gives AI war planners concrete city targets: armies first engage the defending field force, then besiege city garrisons as separate forces.
- Adds deterministic AI-vs-AI field battles and city sieges. Surviving attackers occupy a captured city as its new garrison, up to the 12-squad capacity.
- Adds a campaign setting under Settings → City Defense: **Автобой** (default) or **Ручной бой**. The choice is saved with the campaign; older saves default safely to automatic defense.
- In automatic mode, AI attacks resolve during the turn without opening a manual battle. In manual mode, the turn pauses at the siege and launches the existing tactical scene with the city's garrison as the defending player force.
- A successful manual defense keeps surviving defenders in the city and does not replace or move the separate field army. If defense fails, the city transfers to the attacker together with surviving attackers.
- When a realm loses its final city, it is marked eliminated, its field army and outposts are removed, and bilateral treaties, war references, casus belli, containment coalitions and pending offers are cleaned.
- Eliminated realms no longer count toward the magic-victory race and are identified in the diplomacy panel. The UI shows the number of surviving kingdoms.
- The player's original capital cell and capital-loss state are persisted separately. Losing the capital is detected and recorded for Stage 1c; the final defeat screen and end-of-campaign handling remain deferred.
- AI garrison maintenance is included in both turn payments and strategic economy planning.
- Keeps `SAVE_VERSION = 1`; missing defense settings in legacy saves resolve to automatic defense.
- Adds Stage 1b smoke tests for war target selection, auto/manual sieges, city garrison preservation, kingdom elimination and diplomacy cleanup.


## v0.50.0 — Live World mobile map controls

- One-finger drag pans the Live World map.
- Two-finger pinch zooms around the pinch midpoint and two-finger translation pans.
- Double tap focuses and zooms toward the tapped position in Live World.
- Live World HUD controls and overlays are excluded from map gestures.
- Camera movement is clamped to generated world bounds.
- Desktop QA supports left-drag panning and mouse-wheel zoom in Live World.
- Existing diplomacy, conquest, battle viewing and save behavior are preserved.


## v0.52.10 — Городские стены и многоходовые осады
- Добавлен единый каталог баланса стен и осад; уровни стен 0–3 зависят от уровня города и построек.
- AI-войска и армия игрока начинают многоходовую осаду вместо мгновенного захвата города.
- Прогресс осады зависит от силы осаждающих, гарнизона, стен и союзной помощи рядом.
- Осаждённый город теряет часть дохода, приостанавливает рост населения и расходует провизию.
- Добавлены помощь союзной армии, дань с временным соглашением, капитуляция и штатный тактический штурм/захват после осады.
- Стены снижают скорость осады, урон гарнизону в AI-штурме и дают отдельную броню в ручном бою.
- AI отзывает осаждающую армию при угрозе в тылу и очищает устаревшие состояния осад.
- Карточка города показывает уровень стен и осаду; карта рисует ограниченные кольца в существующем CanvasItem, включая 0% сразу после начала осады.
- Записи ленты от механики осад ограничены четырьмя за ход.
- SAVE_VERSION остаётся 1.
- В текущем архиве сохранена доступная исходная база v0.52.8. Ранее описанная реализация специализаций v0.52.9 недоступна как исходный код и не заявляется как включённая.


## v0.52.11 — Развитие героев в Live World
- Добавлена отдельная прокачка героев Live World с уровнями 1–10 и опытом за бои, осады, строительство и дипломатию.
- Каждый чётный уровень предлагает три детерминированных навыка; AI выбирает их с учётом положения державы.
- Военное дело влияет на урон армии; хозяйственность — на доход назначенного города с накоплением дробного остатка; дипломатия — на отношения с мирными державами; разведка — на задержку стратегического марша.
- После поражения герой может погибнуть или попасть в плен; выкуп переводит золото между державами, а длительно удерживаемые пленники могут сбежать.
- В карточке державы показаны прогресс героя, навыки, расположение и последние пять подвигов. Лента развития героев ограничена четырьмя сообщениями за ход.
- Новые поля находятся в `hero.live_world_progression`; тактическая прокачка и её формулы не изменены. SAVE_VERSION остаётся 1.
- Баланс новой системы находится в `scripts/live_world_hero_progression_catalog.gd`. Новые маркеры карты не добавлены.


## v0.52.12 — Навигация Live World и закладки
- Добавлена компактная панель быстрой навигации к столице наблюдателя, самой горячей точке действующего фронта, герою и последнему событию с координатами.
- Добавлены до восьми пользовательских закладок с названием и цветом; создание — долгим тапом по карте, поддерживаются переход, переименование, смена цвета и удаление.
- Закладки сохраняются в дополнительном поле `navigation_bookmarks`; старые Live World сохранения без него загружаются с пустым списком. `SAVE_VERSION` остаётся 1.
- Камера плавно перемещается за 0,45 с (ограничение 0,30–0,60 с), зум ограничен существующими границами Live World. Во время перелёта обновляются только трансформации уже созданных слоёв; перестройка LOD/видимости отложена до прибытия.
- Панель сворачивается в небольшую кнопку; все элементы управления зарегистрированы в `TouchGestureRouter` и не перехватывают жесты карты за пределами панели.
- Удалён повторный вызов навигации при нажатии быстрой кнопки; цель фронта проверяется на существование державы.
- Новые объекты карты и отдельные маркеры не создаются; фактическое Android измерение FPS/draw calls остаётся обязательным.


## v0.52.15 — Техническая чистка GDScript
- Устранено затенение имён `seed`, `scale`, `visible` и `city_cell`; удалены подтверждённо неиспользуемые локальные переменные.
- Добавлены явные типы в горячих участках симуляции, карты, отрисовки и сенсорного ввода там, где тип однозначен.
- Строковые подключения сигналов заменены на `Signal.connect()` с проверкой `is_connected()`; известные вызовы ToastManager и UiMetrics сделаны типизированными.
- В асинхронных участках добавлена проверка `is_instance_valid(self)` после `await`.
- Сохранены публичные сигнатуры, поведение, формулы, совместимость старых сохранений и оба `SAVE_VERSION = 1`.
- GDScript-отступы приведены к табам; `live_world_cached_map_layer.gd` оставлен без изменений с четырьмя пробелами.
- Добавлен статический валидатор чистки; Godot parser/runtime требует отдельного прогона на Godot 4.7.2 и 4.8.
