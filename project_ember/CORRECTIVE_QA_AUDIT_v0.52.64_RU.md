# Project Ember v0.52.64 — Corrective QA Pass 46

Дата: 8 декабря 2026 г.
Движок: Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)
Платформа проекта: Android, landscape, GL Compatibility
Базовый архив: `Project-Ember-v0.52.63-Corrective-QA-Pass45.zip`

## 1. Результат прохода

<badge>186 PASS / 0 FAIL</badge> в пяти целевых процессах Godot. Дополнительно: статическая проверка проекта 529/529 и Android input/lifecycle validation 65/65.

Основной дефект был в валидаторе сохранений Live World: некорректные и выходящие за границы мира координаты могли приниматься из JSON. В рамках того же прохода исправлено завершение фоновых startup-задач CampaignState и устранена гонка в интеграционном тесте Live World.

## 2. Исправление валидатора Live World

Файл: `scripts/live_world_simulator.gd`.

До исправления `LiveWorldSimulator.is_valid_save_data()` принимал сохранения с нечисловой координатой армии и координатами города/нейтрального объекта вне активной карты. Репродуктор на исходной v0.52.63 подтвердил принятие трёх повреждённых примеров при валидном базовом снимке.

Теперь валидатор получает радиус через `world_size_id` из самого payload:

- `small` — радиус 72;
- `standard` — радиус 81;
- `large` — радиус 89.

Это устраняет зависимость от `WorldGenerator.active_world_radius`, который может отражать другой мир в том же процессе. Проверяются координаты столицы и армии каждой AI-державы, цели войны, города, заставы, нейтральные объекты и армия/город наблюдателя. Проверяются закэшированный маршрут и его цель: целочисленная кодировка декодируется в стабильной геометрической рамке `WORLD_RADIUS`, после чего проверяется против радиуса сохранённого мира.

Пустой массив `[]` разрешён только как прежний sentinel «цели войны нет» для `war_target_cell`. Если координатное поле присутствует для армии, столицы, города или нейтрального объекта, пустой массив отклоняется. Полное отсутствие необязательных legacy-полей по-прежнему совместимо с `SAVE_VERSION = 1`.

`LiveWorldSaveWorker.write_save_snapshot()` отдельно проверен: некорректный снимок отклоняется до создания primary/temp/backup; частичные файлы не остаются.

## 3. Startup task join в CampaignState

Файл: `scripts/campaign_state.gd`.

В журнале интеграционного теста до исправления появлялся `Invalid Task ID` из `CampaignState._exit_tree()` при завершении автозагрузки. Исправлен порядок владения task ID: общий идентификатор копируется в локальную переменную и сразу сбрасывается в `-1`, после чего вызывается `WorkerThreadPool.wait_for_task_completion()`. Это применено к обоим startup worker ID и к продолжениям чтения сохранения/предварительной подготовки мира.

Дополнительный ранний shutdown probe увидел активный task чтения кампании и отсоединил CampaignState во время startup. Повторного join с `Invalid Task ID` не произошло. Из-за принудительного удаления UI-автозагрузки probe оставляет дополнительные RID/resource warnings; он информационный и не включён в сумму 186 проверок.

## 4. Исправление интеграционного теста

Файл: `tests/live_world_simulation_smoke_test.gd`.

Исходный тест начинал проверки после трёх кадров, хотя CampaignState и Live World выполняют асинхронный read/prewarm в WorkerThreadPool. На v0.52.63 тот же тест воспроизводил 10 ложных FAIL, прежде чем карта и UI были созданы.

Тест теперь ожидает исчезновения `CampaignStartupLoadingOverlay`, затем ждёт `_live_world_initialized`, `StrategyMap` и `LiveWorldOverlay`. Интервал скорости проверяется с базой 1.15 с и сброшенным `_adaptive_turn_interval_seconds`, поэтому x4-тест измеряет формулу скорости, а не случайный адаптивный нижний предел.

Также расширен `tests/campaign_startup_lifecycle_smoke_test.gd` до девяти проверок порядка join/сброса task ID.

## 5. Результаты проверок

| Процесс | Результат |
|---|---:|
| `live_world_save_coordinate_validation_smoke_test.gd` | 23/23 |
| `save_load_validation_smoke_test.gd` | 77/77 |
| `live_world_simulation_smoke_test.tscn` | 46/46 |
| `android_release_readiness_smoke_test.tscn` | 31/31 |
| `campaign_startup_lifecycle_smoke_test.gd` | 9/9 |
| **Всего** | **186/186** |

Отдельная статическая проверка `tools/qa/static_validate.py`: **529/529**. Android input/lifecycle static validation: **65/65**.

### Замечания по завершению тестов

- `save_load_validation_smoke_test`: после всех 77 PASS процесс сообщает о 4 ObjectDB instances и 2 resources still in use.
- `live_world_simulation_smoke_test`: после всех 46 PASS процесс сообщает о 6 ObjectDB instances и 2 resources still in use. Код завершения процесса — 0. Предыдущий `Invalid Task ID` после изменения CampaignState не повторился.
- Отдельный `world_location_smoke_test.gd` превысил лимит выполнения без полезных результатов; в pass totals не засчитывается.

## 6. Версия и совместимость

- Application version: `0.52.64`.
- Android versionName: `0.52.64`.
- Android versionCode: `52064` (перед публикацией сверить с историей Play Console).
- Путь APK в export preset: `build/Project-Ember-v0.52.64-arm64.apk`.
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Экономические, боевые, популяционные и балансные формулы не изменялись.

APK не экспортирован: Godot editor import сообщил об отсутствии каталога Android build-tools. Проверка Android Release Readiness подтверждает конфигурацию export preset, но не факт успешной сборки APK.

Полный проектный GDScript parser, полный smoke suite, длительная автономная симуляция и проверка на физическом Android-устройстве не выполнялись.

## 7. Объём кода

Подсчёт выполнен по физическим файлам `.gd`; «непустые строки без комментариев» исключают пустые строки и строки, целиком начинающиеся с `#`.

| Область | Файлов | Непустых строк без комментариев | Физических строк |
|---|---:|---:|---:|
| Производственный код `scripts/` | 90 | **44 190** | 49 732 |
| Весь проектный GDScript, без `.godot` и `.git` | 246 | **65 419** | 73 738 |

Второй показатель включает тесты и QA GDScript.

## 8. Изменённые файлы

- `scripts/live_world_simulator.gd` — координатная валидация сохранений по радиусу из payload.
- `scripts/campaign_state.gd` — безопасное присвоение task ID до ожидания завершения worker.
- `tests/live_world_save_coordinate_validation_smoke_test.gd` — новый тест на 23 проверки.
- `tests/live_world_simulation_smoke_test.gd` — синхронизация с асинхронной готовностью CampaignState/Live World и детерминированная проверка скоростей.
- `tests/campaign_startup_lifecycle_smoke_test.gd` — дополнительные проверки task join.
- `tests/android_release_readiness_smoke_test.gd`, `project.godot`, `export_presets.cfg`, `VERSION.txt` — версия 0.52.64 / code 52064.
- `tools/qa/static_validate.py`, `tools/qa/android_input_lifecycle_validate.py` — новые статические контракты.
- `CHANGELOG.md`, `BUILD_INFO.txt`, `reports/pass46/` — документация и отчёты.
