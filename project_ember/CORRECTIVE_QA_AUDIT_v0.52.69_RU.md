# Project Ember v0.52.69 — Corrective QA Pass51

Дата: 8 декабря 2026 г.  
Движок: Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)  
Целевая платформа: Android, landscape, GL Compatibility  
Предыдущая версия: v0.52.68 — Pass50

## 1. Подтверждённый дефект

Загрузочная нормализация осад игрока проверяла координату `player_cell`, которая зеркалирует текущую выбранную армию. В кампании с несколькими армиями осаду может поддерживать другая армия, явно указанная в `siege_state.attacker_army_id`.

Воспроизведение: `army_siege` находится рядом с осаждаемым городом (дистанция 1), но выбрана `army_primary`, находящаяся в трёх гексах. До исправления диагностический запуск показывал `EXPLICIT_ARMY_EXISTS=true`, `SELECTED_ARMY_DISTANCE=3`, `SIEGE_ARMY_DISTANCE=1`, `SIEGE_RETAINED=false`: нормализатор очищал действующую осаду, так как смотрел только на позицию выбранной армии.

## 2. Исправление

Изменён `scripts/kingdom_ai.gd`:

- `_normalize_loaded_city_siege_state()` и `normalize_loaded_kingdom_references()` получают необязательный параметр `player_armies: Array[Dictionary] = []`.
- Если `attacker_army_id` сохранён, нормализатор ищет строго эту армию в загруженном реестре.
- Проверяются наличие записи, массив войск, ненулевая боевая сила, координата внутри мира и соседство с осаждаемым городом.
- При отсутствующей, небоеспособной, удалённой или некорректной армии осадная запись очищается.
- При пустом/отсутствующем `attacker_army_id` сохраняется прежний путь совместимости с legacy-сохранениями: используется `player_army_cell` выбранной армии.

В `scripts/campaign_state.gd` загрузчик передаёт `player_armies` в `normalize_loaded_kingdom_references()` после вызова `_read_player_armies()`. Это гарантирует, что проверяется уже нормализованный фактический состав армий.

## 3. Регрессионное покрытие

Расширен `tests/campaign_ai_kingdom_reference_normalization_smoke_test.gd` до 35 проверок. Добавлены сценарии:

1. Выбрана другая армия, но сохранённая осадная армия существует, имеет войска и соседствует с целью — осада и прогресс сохраняются.
2. В сохранённом составе отсутствует армия с указанным `attacker_army_id` — устаревшая осада очищается.
3. Армия присутствует, но её список войск пуст — осада очищается.
4. Реальный `CampaignState.load_campaign()` восстанавливает две разные армии: первичная остаётся выбранной, а вторая сохраняет владение осадой и исходный прогресс.
5. Старые тестовые сценарии без `attacker_army_id` продолжают работать через legacy fallback.

## 4. Runtime-проверки Godot 4.7.2

| Тест | PASS |
|---|---:|
| `campaign_ai_kingdom_reference_normalization_smoke_test.gd` | 35 |
| `player_army_smoke_test.gd` | 58 |
| `city_siege_smoke_test.gd` | 28 |
| `campaign_capture_war_order_remap_smoke_test.gd` | 21 |
| `ai_army_multi_front_siege_contention_smoke_test.gd` | 17 |
| `save_load_validation_smoke_test.gd` | 79 |
| `ai_army_war_order_lifecycle_smoke_test.gd` | 109 |
| `strategic_ai_smoke_test.gd` | 51 |
| `ai_simultaneous_settlement_capture_army_split_smoke_test.gd` | 20 |
| `ai_siege_relief_live_allies_smoke_test.gd` | 10 |
| `campaign_city_load_remap_smoke_test.gd` | 16 |
| `android_release_readiness_smoke_test.tscn` | 31 |
| **Итого** | **475 PASS / 0 FAIL, 12 процессов** |

## 5. Статические проверки

| Валидатор | Результат |
|---|---:|
| Основной статический QA | 547/547 |
| GDScript cleanup | 27/27 |
| Persistence/structure | 39/39 |
| Android input/lifecycle | 65/65 |
| Simulation audit | 34/34 |
| Siege static validation | 69/69 |
| Memory/resource audit | 19/19 |
| Live World notifications | 41/41 |

## 6. Изменённые файлы

- `scripts/kingdom_ai.gd` — валидация осад игрока по точному ID армии.
- `scripts/campaign_state.gd` — передача нормализованного реестра армий в загрузочную нормализацию.
- `tests/campaign_ai_kingdom_reference_normalization_smoke_test.gd` — расширенное runtime-покрытие, включая реальную загрузку двух армий.
- `tests/android_release_readiness_smoke_test.gd` — ожидаемая версия обновлена на 0.52.69 / 52069.
- `tools/qa/static_validate.py` — добавлены проверки передачи и использования реестра армий, проверки силы и сценариев загрузки.
- `project.godot`, `export_presets.cfg`, `VERSION.txt` — синхронизированы метаданные версии.
- `CHANGELOG.md` — запись Pass51.
- `CORRECTIVE_QA_AUDIT_v0.52.69_RU.md`, `reports/pass51/*` — отчётность прохода.

## 7. Совместимость и ограничения

- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Legacy-сохранения без `attacker_army_id` поддерживаются прежним fallback.
- Экономические, боевые, популяционные и балансные формулы не менялись.
- В `save_load_validation_smoke_test.gd` сохраняется известное предупреждение при завершении процесса: 4 ObjectDB instances и 2 resources still in use. Все 79 утверждений проходят, код завершения 0.
- Полный проектный парсер и полный smoke suite не запускались.
- Длительная автономная симуляция, APK export и физический Android-тест не выполнялись.
- Android Release Readiness проверяет конфигурацию проекта и export preset, но не означает, что APK был собран.
- Android versionCode `52069` следует сверить с историей Play Console до публикации.
