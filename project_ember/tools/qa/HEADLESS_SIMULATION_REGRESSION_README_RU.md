# Headless Simulation Regression Suite — Project Ember

Набор проверяет детерминизм стратегической симуляции, сохранение/загрузку, старые тестовые сохранения, граничные случаи и равенство синхронного и фонового хода.

## Требования

- Godot 4.x (проверено на Godot 4.7.2 stable).
- Bash и `tar`.
- Запуск из Linux/окружения с Linux-совместимой сборкой Godot.

## Установка

Скопировать файлы архива в корень Project Ember с сохранением структуры каталогов:

- `tests/headless_simulation_regression_suite.gd`
- `tools/qa/run_headless_simulation_regression_suite.sh`
- `tools/qa/HEADLESS_SIMULATION_REGRESSION_README_RU.md`

## Одна команда запуска

Из корня проекта:

```bash
GODOT_BIN=/полный/путь/к/Godot_v4.7.2-stable_linux.x86_64 tools/qa/run_headless_simulation_regression_suite.sh
```

Если `godot` уже доступен в `PATH`, достаточно:

```bash
tools/qa/run_headless_simulation_regression_suite.sh
```

Команда сначала выполняет headless-импорт проекта, затем запускает тест через `--headless --script`. Сцену `.tscn` раннер не загружает.

## Безопасность запуска

Обёртка создаёт временную копию проекта и отдельные `XDG_DATA_HOME` / `XDG_CONFIG_HOME`. Существующие пользовательские сохранения проекта не читаются, не заменяются и не удаляются. Временная копия удаляется после прогона.

## Отчёт и код завершения

После запуска создаются:

- `reports/HEADLESS_SIMULATION_REGRESSION_REPORT_RU.md` — сводка PASS / FAIL / SKIP и минимальные шаги воспроизведения;
- `reports/headless_simulation_regression_console.log` — консольный вывод тестов;
- `reports/headless_simulation_regression_import.log` — лог headless-импорта Godot.

Код завершения `0` означает, что все выполненные проверки прошли. Код `1` означает, что есть хотя бы один FAIL; SKIP отдельно отражается в отчёте и не считается PASS.

## Покрытие

1. Два независимых прогона Live World по 50 ходов с seed `104729`; отдельные SHA-256 для держав, городов и армий.
2. Сохранение и загрузка кампании с seed `314159`; сравнение состояния и продолжение до 10 ходов в двух ветках.
3. Рекурсивный поиск старых JSON-сохранений внутри `tests/fixtures` и `tests/`; попытка загрузки распознанных CampaignState и Live World файлов.
4. Пустой мир, пустой список ИИ, одна держава, город без построек, армия без цели, население `0` и `-5`.
5. Синхронный ход против реального `WorkerThreadPool` пути `advance_turn_on_snapshot()`.

## Результат проверенного запуска

Godot 4.7.2 stable: **22 PASS · 1 FAIL · 1 SKIP**.

FAIL относится к точному сравнению состояния после CampaignState save/load: `target_kingdom_id=-99` превращается в `0` при `KingdomAIScript.normalize_kingdom()`. Дополнительно нормализатор добавляет поля `hero.live_world_progression` и `random_event_army_speed_modifier`. Несмотря на это расхождение снимка, продолжение симуляции после загрузки совпало с непрерывной веткой.

SKIP: в `tests/fixtures` и `tests/` не обнаружено файлов тестовых сохранений старых версий. Два имеющихся fixture-файла — GDScript-тесты, не сохранения.

Игровые скрипты не менялись. Все новые GDScript-файлы используют табы.


## Раздельный запуск

Чтобы запускать части набора независимо, добавьте аргумент после `--`:

```bash
godot --headless --path . --script res://tests/headless_simulation_regression_suite.gd -- --suite-part=determinism
```

Доступные части: `determinism`, `save_load`, `legacy`, `edges`, `threads`; `all` запускает полный набор. Для каждой части задавайте отдельный `--report-path=...`, чтобы отчёты не перезаписывались.
