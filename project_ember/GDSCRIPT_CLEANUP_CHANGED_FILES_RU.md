# Project Ember v0.52.15 — список изменённых файлов

Изменённые и новые файлы приведены целиком в `Project-Ember-v0.52.15-GDScript-Cleanup-Changed-Files.zip` с сохранением путей проекта.

## Метаданные проекта

- `VERSION.txt` — версия candidate v0.52.15; оба значения `SAVE_VERSION` остаются 1.
- `BUILD_INFO.txt` — описаны технические изменения и фактический статус QA.
- `PACKAGE_INFO.txt` — описание исходного пакета и состава проекта.
- `CHANGELOG.md` — запись о чистке GDScript.

## Производственные скрипты

| Файл | Изменение |
|---|---|
| `scripts/live_world.gd` | Тип ToastManager, typed Signal.connect с guard, прямые вызовы известных методов, типизация hot-path locals, проверки после await, переименование `seed` в `world_seed`. |
| `scripts/live_world_simulator.gd` | Явные типы локальных значений в цикле хода; `seed` переименован в `world_seed`, алгоритм/seed не изменён. |
| `scripts/live_world_hero_progression_catalog.gd` | Устранено затенение `seed`; явно потреблены сохранённые для совместимости, но неиспользуемые параметры. |
| `scripts/kingdom_ai.gd` | Явная типизация параметров экономики/счётчиков; `_ =` для неиспользуемых совместимых параметров. |
| `scripts/diplomacy_catalog.gd` | Удалены два подтверждённо неиспользуемых локальных ID личности. |
| `scripts/campaign_state.gd` | Устранено затенение `city_cell`; сохранён параметр совместимости с явным `_ =`. |
| `scripts/strategy_map.gd` | Явные типы в `_draw`/`_process`; `scale` → `draw_scale`; удалены неиспользуемые локальные значения; guards у сигналов жестов; проверки после await. |
| `scripts/hex_terrain_tilemap_renderer.gd` | Проверка `is_instance_valid(self)` после четырёх await в sliced build. |
| `scripts/touch_gesture_router.gd` | Явные типы событий ввода, frame delta и временных значений в горячем пути. |
| `scripts/toast_manager.gd` | `visible` → `card_is_visible`, без изменения условия отображения. |
| `scripts/safe_area_container.gd` | Типизированный доступ к `UiMetricsService` и прямой вызов `dp()`. |
| `scripts/ui_metrics.gd` | Типизированная работа с сигналом `GameSettings` через `Signal`, после `has_signal()`. |
| `scripts/ui_theme.gd` | Явно отмечен сохранённый неиспользуемый параметр `_ = scale`. |
| `scripts/hex_map_batch_renderer.gd` | Явно отмечен совместимый неиспользуемый параметр; GDScript отступы — tabs. |
| `scripts/world_detail_batch_renderer.gd` | Нормализованы GDScript-отступы; встроенный shader source оставлен без изменения. |
| `scripts/combat_test.gd` | Локальная `scale` переименована в `camera_scale`. |

## Тесты

- `tests/strategic_ai_smoke_test.gd` — локальное имя seed уточнено как `world_seed`.
- `tests/leyline_nexus_garrison_smoke_test.gd` — локальное имя seed уточнено как `world_seed`.
- `tests/leyline_nexus_retake_smoke_test.gd` — локальное имя seed уточнено как `world_seed`.
- `tests/hero_ability_catalog_smoke_test.gd`
- `tests/hero_ability_combat_smoke_test.gd`
- `tests/hero_ability_feature_flag_smoke_test.gd`
- `tests/hero_ability_layout_smoke_test.gd`
- `tests/hero_ability_save_compatibility_smoke_test.gd`
- `tests/hero_ability_system_smoke_test.gd`
- `tests/map_batch_renderer_smoke_test.gd`
- `tests/world_detail_batch_smoke_test.gd`

Для перечисленных тестов нормализованы GDScript-отступы к табам. Поведение тестов не переписывалось.

## QA инструменты

- `tools/qa/gdscript_cleanup_validate.py` — новый валидатор: затенения, типизация горячих путей, guards сигналов, async validity, устаревший API, сигнатуры и отступы.
- `tools/qa/static_validate.py` — обновлён контрактный чек touch router под Callable + is_connected.
- `tools/qa/visual_capture.gd` — GDScript отступы нормализованы к табам.

## Документы аудита

- `GDSCRIPT_CLEANUP_AUDIT_RU.md` — таблица находок, потокобезопасность, сигналы, API, dead code и ограничения.
- `GDSCRIPT_CLEANUP_DECISIONS_RU.md` — возможные улучшения, требующие отдельного решения.
- `GDSCRIPT_CLEANUP_QA_RU.md` — фактические результаты проверок и Android/Godot checklist.
- `GDSCRIPT_CLEANUP_CHANGED_FILES_RU.md` — этот перечень.

`SAVE_VERSION` не менялся. `scripts/live_world_cached_map_layer.gd` не изменялся вообще, сохранён исходный четырёхпробельный стиль.
