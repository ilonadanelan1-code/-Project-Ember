# Project Ember v0.52.16 — изменённые файлы

Всего 13 файлов в исходном проекте:

| Путь | Тип изменения |
|---|---|
| `scripts/perf_overlay.gd` | Показ текущих счётчиков памяти/объектов и контрольные снимки 1/5/10 минут, фиксированный пул максимум 3 записи |
| `scripts/performance_report.gd` | Вывод срезов, включая orphan baseline, в скопированный отчёт |
| `scripts/strategy_map.gd` | Удалён неиспользуемый preload `CITY_MARKER_ATLAS` |
| `tools/qa/memory_resource_audit_validate.py` | Новый статический регрессионный валидатор 19 проверок |
| `tools/qa/gdscript_cleanup_validate.py` | Уточнена проверка: прежние сигнатуры обязательны, новые внутренние helper-методы допустимы |
| `VERSION.txt` | Версия кандидата v0.52.16, обе SAVE_VERSION остаются 1 |
| `BUILD_INFO.txt` | Описание аудита и ограничений измерителей |
| `PACKAGE_INFO.txt` | Состав кандидата и совместимость |
| `CHANGELOG.md` | Запись изменений v0.52.16 |
| `MEMORY_RESOURCE_AUDIT_RU.md` | Полный отчёт с таблицей находок и оценкой памяти |
| `MEMORY_RESOURCE_AUDIT_NOT_TOUCHED_RU.md` | Что не изменялось и почему |
| `MEMORY_RESOURCE_AUDIT_QA_RU.md` | QA и чек-лист для Android |
| `MEMORY_RESOURCE_AUDIT_CHANGED_FILES_RU.md` | Этот перечень файлов |

Все изменённые GDScript-файлы приложены целиком, не в виде patch. `scripts/live_world_cached_map_layer.gd` не изменялся и остаётся с четырьмя пробелами.
