# Полные изменённые файлы — Project Ember v0.52.8

Полное содержимое каждого файла находится в архиве `Project-Ember-v0.52.8-Random-Events-Changed-Files.zip` в его исходном относительном пути. Изменённые файлы даны целиком, не в виде diff/патча.

## Новые файлы

- `scripts/world_random_event_catalog.gd`
- `scripts/world_random_event_director.gd`
- `tests/world_random_event_smoke_test.gd`
- `RANDOM_EVENTS_QA_RU.md`
- `RANDOM_EVENTS_CHANGED_FILES_RU.md`

## Изменённые файлы

- `scripts/campaign_state.gd`
- `scripts/kingdom_ai.gd`
- `scripts/live_world.gd`
- `scripts/live_world_simulator.gd`
- `scripts/strategy_map.gd`
- `tools/qa/static_validate.py`
- `VERSION.txt`
- `BUILD_INFO.txt`
- `PACKAGE_INFO.txt`
- `CHANGELOG.md`

Дополнительно в пакете находятся `reports/ember-v0528-static-validation.txt` и `reports/ember-v0528-visual-validation.txt`.

## Как применить на телефоне

Предпочтительно импортировать полный архив v0.52.8. Пакет изменённых файлов нужен для просмотра/сравнения или ручного переноса в существующую копию: распаковать поверх корневой папки проекта с сохранением каталогов. Перед заменой сделать копию текущего проекта и сохранения.

`live_world_cached_map_layer.gd` не изменялся. Все изменённые GDScript-файлы используют отступы табами; исключение с 4 пробелами не затрагивалось.
