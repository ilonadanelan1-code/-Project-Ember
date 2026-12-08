# Project Ember — отчёт автоматических headless-тестов

- Дата запуска: 2026-12-03 03:58:31
- Движок: Godot 4.7.2-stable (official)
- Режим: `--headless --script`; сцена не загружалась
- Игровые скрипты в рамках этой тестовой задачи не изменялись

## Сводка

| Результат | Количество |
|---|---:|
| PASS | 4 |
| FAIL | 0 |
| SKIP | 0 |

## Результаты проверок

### Детерминизм / kingdoms SHA-256 — PASS

SHA-256 совпадает: 08427cfd45ad5d068196d94f3a99dd824f62a0031a915cd02effbd7d2ff3a66f

### Детерминизм / cities SHA-256 — PASS

SHA-256 совпадает: cc3489acc838a342922648b21539e04b653a6453c0af2a19cab3f9fee967cd02

### Детерминизм / armies SHA-256 — PASS

SHA-256 совпадает: 63b96a4c7897e57f9cf22379b74d6f187295e63b835e244d182677eed26ff95e

### Детерминизм / общий результат — PASS

Оба прогона достигли turn=51.

## Интерпретация

Неуспешных проверок в этом запуске нет.

## Запуск

```bash
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/qa/run_headless_simulation_regression_suite.sh
```
