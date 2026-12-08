# Project Ember — TileMap precomputed patch

Это полный проект на базе `Project-Ember-v0.52.18-UiMetrics-Latest-Fixed.zip` с последней оптимизацией рельефа и обновлёнными smoke tests.

## Изменённые файлы

- `scripts/hex_terrain_tilemap_renderer.gd`
- `scripts/performance_benchmark.gd`
- `scripts/perf_overlay.gd`
- `tests/hex_tileset_renderer_smoke_test.gd`
- `tests/performance_benchmark_smoke_test.gd`

Подробности и результаты проверок: `TILEMAP_PRECOMPUTED_OPTIMIZATION_REPORT_RU.md`.

Сохранения и игровая логика не менялись; `SAVE_VERSION = 1`.

Godot 4.8-rc1 parser и Android-прогон в этой среде недоступны. Новые значения FPS не заявляются до замера на устройстве.
