# Project Ember v0.52.18 — Headless QA

В этот полный проект интегрирован набор автоматических регрессионных тестов.
Игровые исходники не менялись.

## Запуск (Linux, Godot 4.7.2)

Из корня этой папки:

```bash
GODOT_BIN=/полный/путь/к/godot tools/qa/run_headless_simulation_regression_suite.sh
```

Если `godot` находится в PATH:

```bash
tools/qa/run_headless_simulation_regression_suite.sh
```

Тесты работают через `--headless --script`, без загрузки сцены.
Раннер создаёт временную копию проекта и отдельное хранилище, чтобы не затронуть игровые сохранения.

## Последний подтверждённый результат

Godot 4.7.2 stable: **22 PASS · 1 FAIL · 1 SKIP**.

FAIL: точное состояние после CampaignState save/load отличается:
`target_kingdom_id` меняется с `-99` на `0`; также добавляются поля по умолчанию
`hero.live_world_progression` и `random_event_army_speed_modifier`.
При этом продолжение симуляции после загрузки совпадает с непрерывной веткой.

SKIP: в `tests/fixtures` и `tests/` нет файлов старых тестовых сохранений.

Подробности: `reports/HEADLESS_SIMULATION_REGRESSION_REPORT_RU.md`.
