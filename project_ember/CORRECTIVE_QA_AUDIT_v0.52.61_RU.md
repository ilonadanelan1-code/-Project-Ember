# Project Ember v0.52.61 — Corrective QA Pass 43

## Итог

**107 PASS / 0 FAIL** в четырёх целевых runtime-процессах на Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`). Полный набор тестов проекта и полный project-context parser suite не запускались.

## Найденный дефект и исправление

### Некорректные координаты могли открыть ручную оборону города

В `CampaignState.begin_player_city_defense_battle()` проверялось только расстояние между городом и армией. Если повреждённое сохранение содержало одинаковые недопустимые координаты, расстояние становилось нулевым, и проверка соседства могла пройти.

**Исправление в `scripts/campaign_state.gd`:** до расчёта расстояния теперь отдельно проверяются `city_cell_value` и `attacker_cell` через `WorldGeneratorScript.is_inside_world()`. Любая координата за пределами карты немедленно отклоняет вход в бой. Логика активной войны, состава армий, гарнизона и штатного запуска обороны не менялась.

## Регрессионное покрытие

В `tests/campaign_battle_entry_guards_smoke_test.gd` добавлен сценарий с одинаковыми sentinel-координатами `[9999, 9999]` у города и атакующей армии. Ожидается отказ от боя и отсутствие изменения `battle_in_progress`.

| Проверка | Результат |
|---|---:|
| `campaign_battle_entry_guards_smoke_test` | 33/33 |
| `campaign_player_peace_clears_ai_siege_smoke_test` | 12/12 |
| `campaign_repeated_city_attack_after_peace_smoke_test` | 31/31 |
| Android Release Readiness scene | 31/31 |
| **Всего** | **107/107** |

Финальные логи целевых тестов не содержат `SCRIPT ERROR`, `Parse Error`, `TEST FAILED`, предупреждений об утечках `ObjectDB` или незакрытых ресурсах.

## Версионирование и совместимость

- Application version: `0.52.61`.
- Android `versionName`: `0.52.61`.
- Android `versionCode`: `52061`.
- Export path: `build/Project-Ember-v0.52.61-arm64.apk`.
- Android ARM64, landscape, GL Compatibility сохранены.
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Экономические, боевые и демографические формулы не менялись.

Проверка Android Release Readiness подтверждает настройки проекта и экспортного профиля, но не является сборкой APK.

## Что не выполнялось

- Полный набор smoke-тестов проекта.
- Полный project-context parser suite.
- Длительная автономная симуляция Live World.
- Экспорт APK.
- Физическая проверка на Android-телефоне.

## Объём кода

Подсчёт по производственным `.gd`-файлам в `scripts/`:
- **90** файлов GDScript.
- **44 135** непустых строк, исключая строки, целиком состоящие из комментариев.
- **49 667** физических строк, включая пустые строки и комментарии.

Все GDScript-файлы репозитория (включая тесты и QA-инструменты): **243 файла**, **64 677** непустых некомментарных строк и **72 888** физических строк.
