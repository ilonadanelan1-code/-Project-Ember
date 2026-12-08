# Project Ember v0.52.76 — Corrective QA Pass58

**Дата:** 8 декабря 2026 года  
**Godot:** 4.7.2.stable.official.ed1daf0bf  
**Статус:** 204 PASS / 0 FAIL в 11 целевых runtime-процессах; все процессы завершились с кодом 0.

## Обнаруженный дефект

После захвата исторической столицы массив городов державы уплотняется. `territory_catalog.gd` передавал текущий индекс города в существующие функции силы и радиуса влияния. Они применяют столичный бонус при индексе `0`, поэтому обычный город, сдвинувшийся на нулевой индекс, получал дополнительное влияние, а сохранённая настоящая столица при смещении теряла бонус. Ошибка затрагивала AI и игрока; у записей городов игрока явный `is_capital` отсутствовал.

## Исправление

1. `scripts/territory_catalog.gd`: сила и радиус влияния выбираются по устойчивому `city.is_capital`, а не по изменяемому индексу. Для старых записей без поля сохранён fallback `city_index == 0`.
2. `scripts/campaign_state.gd`: общий конструктор записи города сохраняет `is_capital` сравнением координаты с `player_capital_cell`. Старые сохранения получают тот же флаг при обычной реконструкции городских записей.
3. `tests/pass58_territory_capital_flag_smoke_test.gd`: четыре регрессионные проверки охватывают нормализацию игрока, потерю столицы, сохранение бонуса у перемещённой по индексу столицы и аналогичный сценарий AI.

**Эмпирическое воспроизведение:** обе производственные правки временно откатывались вместе на копии Pass57. До исправления — 4 FAIL / 4. После восстановления исправлений — 4 PASS / 4, код выхода 0. Подробности — `reports/pass58/baseline_reproduction.txt`.

Численные формулы, коэффициенты и значения бонуса не менялись; изменён только выбор города, который получает существующий столичный бонус. Campaign и Live World `SAVE_VERSION = 1`.

## Целевые runtime-проверки

Запускались отдельными процессами Godot 4.7.2, каждый завершился с кодом `0`.

| Тест | PASS | FAIL |
|---|---:|---:|
| Pass58 capital flag regression | 4 | 0 |
| Territorial control | 21 | 0 |
| Live World AI conquest | 25 | 0 |
| AI multi-city loss recovery | 23 | 0 |
| Simultaneous settlement capture / army split | 20 | 0 |
| Campaign city-capture state transfer | 10 | 0 |
| Campaign capture war-order remap | 21 | 0 |
| Pass56 manual-defense capture | 13 | 0 |
| Pass57 orphan-siege cleanup | 7 | 0 |
| AI last-city rear-threat siege recall | 29 | 0 |
| Android Release Readiness scene | 31 | 0 |
| **Итого** | **204** | **0** |

В трёх процессах итогового набора (Pass58 capital regression, territorial control и Pass56 manual defense) при завершении появлялось предупреждение Godot о 4 ObjectDB instances и 2 ресурсах. Утверждения этих тестов прошли, код выхода каждого процесса — `0`. Отдельный повторный запуск окончательной Pass58-регрессии (`territory_capital_final_replay.log`) завершился без такого предупреждения.

## Статические проверки

| Валидатор | Результат |
|---|---:|
| Основной статический QA | **555/555** |
| GDScript cleanup | 27/27 |
| Persistence / structure | 39/39 |
| Android input / lifecycle | 65/65 |
| Simulation audit | 34/34 |
| Siege validation | 69/69 |
| Memory / resource audit | 19/19 |
| Live World notifications | 41/41 |
| Visual assets / atlases | 145/145 |

Python QA-файлы прошли `py_compile`.

## Изменённые файлы

- `scripts/territory_catalog.gd`
- `scripts/campaign_state.gd`
- `tests/pass58_territory_capital_flag_smoke_test.gd` и соответствующий `.uid`
- `tools/qa/static_validate.py`
- `project.godot`, `export_presets.cfg`, `tests/android_release_readiness_smoke_test.gd`, `VERSION.txt`
- `BUILD_INFO.txt`, `CHANGELOG.md`, `CHANGED_FILES_README_RU.md`
- `reports/pass58/` — результаты тестов и валидаторов

## Версия и совместимость

- Application version: `0.52.76`.
- Android versionName: `0.52.76`.
- Android versionCode: `52076`.
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Форматы сохранений не менялись.

## Объём кода

Подсчёт по файлам проекта, исключая `.godot`, `.git` и `__pycache__`:

| Метрика | Значение |
|---|---:|
| Файлы проекта | 2 958 |
| Производственные GDScript в `scripts/` | 90 файлов |
| `scripts/` — непустые строки без полноформатных комментариев | 44 354 |
| `scripts/` — физические строки | 49 949 |
| Все GDScript проекта | 257 файлов |
| Все GDScript — непустые строки без полноформатных комментариев | 66 784 |
| Все GDScript — физические строки | 75 323 |

## Не выполнялось

Полный парсер всего проекта и полный smoke suite не запускались; длительная автономная симуляция, экспорт APK и физическая проверка на Android-устройстве не проводились. GitHub `main` этим Pass не обновлялся.
