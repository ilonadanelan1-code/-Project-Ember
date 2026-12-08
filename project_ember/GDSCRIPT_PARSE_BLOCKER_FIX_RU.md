# Исправление GDScript Parse Error — 2026-12-07

## Причина

В нескольких GDScript-функциях использовалось отдельное выражение вида `_ = parameter` для подавления предупреждения о неиспользуемом параметре. GDScript не допускает такое выражение как самостоятельный оператор. В Godot 4.8-rc1 это приводит к `Expected statement, found "_" instead`.

## Исправлено

- `scripts/campaign_state.gd`: `prepare_new_campaign()`.
- `scripts/strategy_map.gd`: `_draw_neutral_location_marker()` (два неиспользуемых параметра).
- `scripts/kingdom_ai.gd`: `_should_recall_siege_for_rear_threat()`.
- `scripts/hex_map_batch_renderer.gd`: `surface_variant_for_cell()`.

Вместо недопустимых `_ = ...` используются аннотации `@warning_ignore("unused_parameter")` непосредственно перед соответствующими функциями. Имена, типы, порядок параметров и возвращаемые типы функций сохранены. Игровая логика и вычисления не менялись.

## QA

Пройдены статические проверки:

| Проверка | Результат |
|---|---:|
| Основной Static QA | 503/503 |
| GDScript cleanup | 27/27 |
| Android input/lifecycle | 57/57 |
| Persistence/structure | 33/33 |
| Simulation audit | 20/20 |
| Live World notifications | 40/40 |
| Memory/resource audit | 19/19 |
| Visual assets | 145/145 |
| Siege static validation | 61/61 |
| **Всего** | **905/905** |

Дополнительно проверено: в проекте нет строк, начинающихся самостоятельным `_ =`; сигнатуры четырёх затронутых функций не изменились; `SAVE_VERSION` остаётся 1; `live_world_cached_map_layer.gd` побайтно не менялся.

`tools/qa/gdscript_cleanup_validate.py` теперь содержит регрессионную проверку на отсутствие самостоятельного `_ =` и проверяет корректные аннотации. `tools/qa/static_validate_siege.py` обновлён так, чтобы проверять фактический многострочный вызов `_resolve_ai_siege_battle()` с `wall_level`, а не старую однострочную форму.

## Ограничение запуска

`tools/qa/run_smoke_tests.sh` запущен. Проверка визуальных ресурсов прошла 145/145, затем runner остановился с `Godot executable not found: godot`. Поэтому настоящий Godot 4.8-rc1 parser, загрузка сцен и smoke tests в этой среде не запускались. Статические проверки не подменяют запуск движка.

Для проверки в Android Editor можно открыть `res://tools/qa/parse_all_scripts.tscn` и запустить текущую сцену: она загружает GDScript из `scripts`, `tests` и `tools/qa` в контексте проекта и выводит `GDScript parser: checked / failed`.

## Ограничения изменений

- `SAVE_VERSION = 1`.
- Игровая логика, баланс и формулы не менялись.
- Публичные сигнатуры не менялись.
- `live_world_cached_map_layer.gd` не менялся.
