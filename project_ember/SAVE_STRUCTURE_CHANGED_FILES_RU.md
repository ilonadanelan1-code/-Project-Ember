# Project Ember v0.52.18 — список изменённых файлов

Всего: **30 файлов** — 19 изменённых и 11 новых. Архив содержит полные версии файлов с сохранением их относительных путей, а не patch/diff.

## Изменённые файлы

| Файл | Что изменено |
|---|---|
| `scripts/campaign_state.gd` | Общий валидатор JSON, типы корневых полей и элементов массивов, pre-serialization validation, сохранение lone backup, алиасы ролей из UnitCatalog. |
| `scripts/live_world_simulator.gd` | Полная проверка Live World схемы, вложенных контейнеров, ID держав и истории; единственный источник SAVE_VERSION=1. |
| `scripts/live_world_save_worker.gd` | Проверка фиксированной версии и схемы исходного/temp payload; сохранение lone backup при отсутствии primary. |
| `scripts/live_world.gd` | SAVE_VERSION сохранён как публичный alias на `LiveWorldSimulator.SAVE_VERSION`. |
| `scripts/strategy_map.gd` | HEX_SIZE подключён к общему каталогу; прежняя локальная константа сохранена как alias. |
| `scripts/hex_map_batch_renderer.gd` | Общий источник HEX_SIZE; ShaderLanguage source остался без изменений. |
| `scripts/hex_terrain_tilemap_renderer.gd` | Общий источник HEX_SIZE; локальный API сохранён. |
| `tests/atomic_save_smoke_test.gd` | Тест сохраняет и восстанавливает исходный `.tmp` файл, если он существовал до теста. |
| `tools/qa/static_validate.py` | Обновлён статический контракт под shared SAVE_VERSION alias. |
| `tools/qa/static_validate_siege.py` | Обновлён контракт версии/структуры без изменения тестируемой логики боя. |
| `tools/qa/simulation_audit_validate.py` | Проверка единого источника SAVE_VERSION. |
| `tools/qa/android_input_lifecycle_validate.py` | Обновлён контракт версии. |
| `tools/qa/gdscript_cleanup_validate.py` | Проверка алиаса роли и сохранения публичного API. |
| `tools/qa/live_world_notifications_validate.py` | Проверка единого источника версии схемы. |
| `BUILD_INFO.txt` | Версия, аудит схемы и инструкции проверки. |
| `CHANGELOG.md` | Запись v0.52.18. |
| `PACKAGE_INFO.txt` | Версия и команда запуска QA. |
| `TASKS.md` | Состояние задач аудита. |
| `VERSION.txt` | Candidate version v0.52.18; обе версии сохранений равны 1. |

## Новые файлы

| Файл | Назначение |
|---|---|
| `scripts/save_data_validator.gd` | Общая проверка JSON-дерева, finite numbers, string keys, depth/value caps, координат и typed arrays. |
| `scripts/map_geometry_catalog.gd` | Единственный источник HEX_SIZE=30.0. |
| `tests/save_load_validation_smoke_test.gd` | Campaign/Live World round-trip, legacy defaults, повреждённые типы, NaN/Inf, dangling references, backup fallback и сохранение lone backup. |
| `tests/campaign_determinism_100_turns_smoke_test.gd` | Два независимых прогона одного seed на 100 ходов и сравнение детерминированного snapshot. |
| `tests/empty_world_simulation_smoke_test.gd` | Проверка пустого Live World, AI без держав и пустого списка городов. |
| `tools/qa/persistence_structure_validate.py` | 33 статических контракта аудита схемы/сохранений. |
| `tools/qa/run_persistence_smoke_tests.sh` | Изолированный runner: temp project, отдельное user data, headless import и 4 GDScript tests. |
| `SAVE_STRUCTURE_AUDIT_RU.md` | Таблица находок, совместимость, размер данных и решение по каждому дефекту. |
| `CODEBASE_SPLIT_PLAN_RU.md` | Фазовый план будущего разбиения трёх крупных файлов; разбиение не выполнялось. |
| `SAVE_STRUCTURE_AUDIT_QA_RU.md` | Результаты всех статических проверок, базовые сбои и ограничения runtime. |
| `SAVE_STRUCTURE_CHANGED_FILES_RU.md` | Подробный перечень файлов комплекта. |

## Не удалялось

Ни один файл не удалён. JSON-ключи не удалялись и не переименовывались. `SAVE_VERSION` не повышался. Публичные GDScript-сигнатуры не менялись.
