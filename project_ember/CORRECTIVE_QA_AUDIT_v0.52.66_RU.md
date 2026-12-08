# Project Ember v0.52.66 — Corrective QA Pass 48

Дата: 8 декабря 2026 года  
Движок фокусных проверок: Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)

## Итог

- **143 PASS / 0 FAIL** в четырёх завершённых runtime-процессах.
- **535/535** проверок dependency-free static QA.
- **65/65** проверок Android input/lifecycle static QA.
- Исправлен один производственный файл: `scripts/live_world.gd`.
- Добавлены один регрессионный GDScript-тест и его сцена.
- Campaign `SAVE_VERSION = 1`; Live World `SAVE_VERSION = 1`.

## Дефект

Результат worker-хода Live World применяется на главном потоке по частям с бюджетом на кадр. После завершения worker задача уже может быть снята (`_simulation_task_id < 0`), но `_pending_turn_result_commit_active` и `_pending_turn_result_items` ещё содержат не обработанные сообщения, записи случайных событий и отчёты боёв.

При уходе приложения в фон `_save_live_world_at_lifecycle_boundary()` или при закрытии сцены `_exit_tree()` могло сохраниться новое состояние кампании до того, как отложенная очередь была обработана. Снимок сохраняет `_event_history`, `_event_records` и `_battle_queue`, но не содержит `_pending_turn_result_items`. Поэтому события и отчёты, ещё не перенесённые в эти сохраняемые структуры, могли исчезнуть после загрузки.

Если worker ещё не завершился, `_complete_simulation_task(false)` выполняет результат синхронно. Проблемный путь — worker уже закончил работу, но бюджетная очередь результата ещё не дошла до конца.

## Исправление

В `scripts/live_world.gd`:

1. `_save_live_world_at_lifecycle_boundary()` сначала завершает незаконченный worker, затем синхронно вызывает `_flush_pending_turn_result_commit_for_lifecycle()`, и только после этого захватывает и записывает снимок.
2. `_exit_tree()` использует тот же порядок до финального сохранения и ожидания IO-задачи.
3. Новый helper полностью обрабатывает `_pending_turn_result_items` через общий `_process_turn_result_item()`. Поэтому сообщения попадают в историю, случайные события сохраняют текст и metadata, а боевые отчёты попадают в очередь, которую включает save payload.
4. Завершение использует общий `_finalize_pending_turn_result_commit()`: completion serial увеличивается один раз; повторный вызов flush после завершения ничего не дублирует.
5. Во время lifecycle flush UI refresh подавляется, а временный снимок позиций армий для звука очищается. Обычная обработка по кадрам остаётся ограниченной прежним бюджетом.

## Регрессионный тест

Добавлены:

- `tests/live_world_lifecycle_result_flush_smoke_test.gd`
- `tests/live_world_lifecycle_result_flush_smoke_test.tscn`

Тест создаёт отложенную очередь из сообщения, случайного события с `event_id` и боевого отчёта, вызывает lifecycle flush и проверяет:

1. Флаг незавершённого commit сброшен.
2. Очередь полностью опустошена.
3. Текст сообщения сохранён в event history.
4. Metadata сообщения, случайного события и боя сохранены.
5. `event_id` и metadata случайного события сохранены.
6. Текст случайного события сохранён в event history.
7. Боевой отчёт попал в save-backed battle queue.
8. Completion serial увеличен ровно один раз.
9–11. Повторный flush не дублирует историю, боевые отчёты и завершение хода.
12. Static/source-order assertion подтверждает flush на app-background boundary до `_save_live_world()`.
13. Static/source-order assertion подтверждает flush в `_exit_tree()` до `_save_live_world()`.

**Результат: 13 PASS / 0 FAIL, exit code 0.** Финальный лог этого теста не содержит engine warnings.

## Фокусные runtime-проверки

| Процесс | PASS | FAIL | Exit |
|---|---:|---:|---:|
| `live_world_lifecycle_result_flush_smoke_test.tscn` | 13 | 0 | 0 |
| `live_world_autosave_cadence_smoke_test.tscn` | 7 | 0 | 0 |
| `live_world_simulation_smoke_test.tscn` | 46 | 0 | 0 |
| `save_load_validation_smoke_test.gd` | 77 | 0 | 0 |
| **Всего** | **143** | **0** | **4 процесса завершены** |

Существующие teardown warnings не скрываются: autosave cadence сообщает 4 ObjectDB instance и 2 ресурса; Live World simulation — 6 ObjectDB instance и 2 ресурса; save/load validation — 4 ObjectDB instance и 2 ресурса. Утверждения тестов прошли, и каждый процесс завершился с кодом 0. Новый lifecycle regression test завершается без таких предупреждений.

## Статические проверки

- `tools/qa/static_validate.py`: **535/535**.
- `tools/qa/android_input_lifecycle_validate.py`: **65/65**.
- `py_compile` для обоих QA-скриптов: успешно.
- Проверка метаданных подтверждает согласованные `project.godot`, `VERSION.txt`, Android export preset и Release Readiness smoke source.

## Версионирование и совместимость

- Application version: `0.52.66`.
- Android `versionName`: `0.52.66`.
- Android `versionCode`: `52066` (перед публикацией сверить с историей Play Console).
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Экономические, боевые, популяционные и балансные формулы не изменялись.

## Подсчёт кода

Подсчёт исключает `.godot` и `.git` кэши. «Рабочие строки» — непустые строки, не состоящие целиком из комментариев.

| Область | Файлы | Рабочие строки | Физические строки |
|---|---:|---:|---:|
| Производственный `scripts/` | 90 | **44 223** | 49 780 |
| Все GDScript проекта | 248 | 65 570 | 73 924 |
| Все исходные файлы проекта | 2 753 | — | — |

## Не выполнялось / ограничения

- Полный проектный GDScript parser и полный smoke suite не запускались.
- Длительная автономная симуляция на сотни ходов не выполнялась.
- Android Release Readiness runtime scene в этом проходе не запускалась; согласованность метаданных покрыта статическими проверками.
- APK не экспортировался: Godot import сообщил, что Android build-tools недоступны.
- Проверка на физическом Android-телефоне не выполнялась.

Архив содержит исходный проект, а не APK. Перед публикацией необходимо сверить Android `versionCode` с Play Console.
