# Project Ember — изменённые исходники TileMap

В папке `scripts/` находятся полные версии всех изменённых и новых GDScript-файлов.

Для применения к предыдущей сборке Project Ember заменяются файлы из `scripts/` одноимёнными файлами проекта. Новые `campaign_save_load_worker.gd` и `world_location_generation_worker.gd` нужно добавить в `res://scripts/`.

`live_world_cached_map_layer.gd` не изменён. Формат сохранений и `SAVE_VERSION` не менялись.

См. `LIVE_WORLD_TILEMAP_OPTIMIZATION_REPORT_RU.md` для списка правок, метрик и проверки на Android.
