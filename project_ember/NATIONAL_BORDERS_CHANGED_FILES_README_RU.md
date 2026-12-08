# Изменённые файлы — National Borders Stage II

Архив содержит полные файлы, не diff:

- `scripts/strategy_map.gd` — построение границ, палитра, join-overlap, статистика.
- `scripts/live_world_cached_map_layer.gd` — antialias по отдельным группам и метрики групп.
- `scripts/perf_overlay.gd` — передача метрик в отчёт.
- `scripts/performance_report.gd` — строка диагностики границ.
- `tests/live_world_layer_visuals_smoke_test.gd` — регрессионные проверки оформления границ.
- `tools/qa/static_validate.py` — проверки исходного кода.
- `CHANGELOG.md` — запись об этапе.
- `NATIONAL_BORDERS_STAGE2_RU.md` — полный отчёт и тест-план.
- `BOUNDARY_STATIC_QA.txt`, `BOUNDARY_VISUAL_QA.txt` — результаты статической QA.

`strategy_map.gd` использует табы. `live_world_cached_map_layer.gd` сохраняет четыре пробела.
