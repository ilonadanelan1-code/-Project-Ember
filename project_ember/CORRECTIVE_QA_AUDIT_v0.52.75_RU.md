# Project Ember v0.52.75 — Corrective QA Pass 57

Дата: 8 декабря 2026 года  
Движок адресных runtime-проверок: Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)

## Итог Pass57

Обнаружена и исправлена ошибка порядка выполнения в `KingdomAI.process_turns()`: при ожидании ручной обороны города игроком метод завершал обработку хода AI раньше глобальной очистки устаревших осад.

Если одна держава уничтожалась ранее в том же ходе, её армия могла оставить ссылку в `siege_state` другого города. Когда дальнейшая обработка AI приостанавливалась для ручной обороны игрока, эта запись не удалялась. Она оставалась до следующего выполнения очистки и могла временно блокировать осадную логику.

## Причина

До исправления порядок в `scripts/kingdom_ai.gd` был следующим:

```gdscript
var pending_siege_value: Variant = kingdom.get("pending_player_siege", {})
if pending_siege_value is Dictionary and not pending_siege_value.is_empty():
    return events
_cleanup_orphaned_sieges(kingdoms, player_cities, player_cell)
```

При непустом `pending_player_siege` управление выходило из функции до вызова `_cleanup_orphaned_sieges()`.

## Исправление

Перед ранним возвратом добавлен вызов той же централизованной очистки:

```gdscript
var pending_siege_value: Variant = kingdom.get("pending_player_siege", {})
if pending_siege_value is Dictionary and not pending_siege_value.is_empty():
    # A manual player defense pauses the remaining AI turns. Still run the
    # global siege cleanup before returning so an army eliminated earlier
    # in this same turn cannot leave a stale siege lock on another realm.
    _cleanup_orphaned_sieges(kingdoms, player_cities, player_cell)
    return events
_cleanup_orphaned_sieges(kingdoms, player_cities, player_cell)
```

Сохранены исходные свойства потока:
- запрос ручной обороны игрока остаётся активным;
- возвращается тот же поток событий;
- действующая осада живой соседней армии сохраняется;
- осадная запись уничтоженной державы удаляется до паузы оставшихся ходов AI;
- порядок и правила экономики, боёв, населения и баланса не менялись.

## Воспроизведение и регрессия

Новый тест: `tests/pass57_orphan_siege_manual_defense_return_smoke_test.gd`.

Сценарий включает уничтоженную державу с остаточной записью осады, непустой запрос ручной обороны у следующей AI-державы и отдельную корректную осаду живой соседней армии.

| Состояние | Результат |
|---|---:|
| Pass56 baseline до исправления | 6 PASS / 1 FAIL |
| Pass57 после исправления | 7 PASS / 0 FAIL |
| Повторный запуск финальной версии теста после переименования аргумента `seed` в `world_seed` | 7 PASS / 0 FAIL |

Тест доказывает одновременно удаление осады уничтоженной державы и сохранение действующей осады живой армией. Полный baseline-лог сохранён в `reports/pass57/baseline_reproduction.txt`.

## Runtime-проверки Godot 4.7.2

| Тест | PASS |
|---|---:|
| Pass57 orphan siege / manual defense early return | 7 |
| Pass56 manual defense city capture | 13 |
| Campaign city capture state transfer | 10 |
| Campaign capture war-order remap | 21 |
| AI simultaneous settlement capture / army split | 20 |
| Campaign repeated city attack after peace | 31 |
| Live World AI conquest | 25 |
| Campaign battle entry guards | 33 |
| Pass52 eliminated-kingdom own orders cleanup | 79 |
| Pass53 dead-kingdom diplomacy load cleanup | 9 |
| Pass54 eliminated-kingdom owned-entity load cleanup | 10 |
| Android Release Readiness scene | 31 |
| **Всего** | **289 PASS / 0 FAIL** |

Все 12 процессов завершились с кодом `0`. Подробные логи и сводка находятся в `reports/pass57/`.

Пять старых тестовых процессов (Pass52, Pass53, Pass54, Pass55 city-state transfer и Pass56 manual-defense capture) сохраняют известное предупреждение Godot при завершении: 4 ObjectDB instances leaked и 2 resources still in use. Их проверки прошли, а процессы завершились с кодом 0. Новый Pass57-тест такого предупреждения не выдаёт.

## Статические проверки

| Валидатор | Результат |
|---|---:|
| Основной статический QA | **554/554** |
| GDScript cleanup | 27/27 |
| Persistence / structure | 39/39 |
| Android input / lifecycle | 65/65 |
| Simulation audit | 34/34 |
| Siege validation | 69/69 |
| Memory / resource audit | 19/19 |
| Live World notifications | 41/41 |
| Visual assets / atlases | 145/145 |

В основной статический валидатор добавлена проверка того, что `_cleanup_orphaned_sieges()` вызывается до раннего `return events` в ветке ожидания ручной обороны. Он также проверяет наличие регрессионного теста. Python QA-файлы успешно прошли `py_compile`.

## Файлы

- Производственный файл: `scripts/kingdom_ai.gd`.
- Новый тест: `tests/pass57_orphan_siege_manual_defense_return_smoke_test.gd` и соответствующий `.uid`.
- Обновлены `tools/qa/static_validate.py`, `BUILD_INFO.txt`, `VERSION.txt`, `CHANGELOG.md`, `CHANGED_FILES_README_RU.md`, `project.godot`, `export_presets.cfg` и `tests/android_release_readiness_smoke_test.gd`.
- Результаты проверок: `reports/pass57/`.

## Версия и совместимость

- Application version: `0.52.75`.
- Android versionName: `0.52.75`.
- Android versionCode: `52075`.
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Форматы сохранений не менялись.

## Ограничения проверки

Не запускались полный парсер всего проекта и полный smoke suite, длительная автономная симуляция, экспорт APK и проверка на физическом Android-устройстве. Godot использовался для указанных адресных headless-тестов. GitHub `main` этим Pass не обновлялся.

## Объём исходного кода

Подсчёт выполнен по файлам проекта, исключая `.godot`, `.git` и `__pycache__`:

| Метрика | Значение |
|---|---:|
| Файлы проекта | 2 926 |
| Производственные GDScript в `scripts/` | 90 файлов |
| `scripts/` — непустые строки без полноформатных комментариев | 44 351 |
| `scripts/` — физические строки | 49 944 |
| Все GDScript проекта | 256 файлов |
| Все GDScript — непустые строки без полноформатных комментариев | 66 710 |
| Все GDScript — физические строки | 75 236 |
