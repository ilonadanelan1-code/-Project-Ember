# Project Ember v0.52.31 — корректирующий аудит №13

Дата: 7 декабря 2026 г.  
База: `v0.52.30`  
Движок: **Godot 4.7.2 stable**, Linux x86_64 (бинарник из загруженного пользователем архива)

## Найденные проблемы и исправления

1. `scripts/hex_terrain_tilemap_renderer.gd`: вывод типа для `is_persistent_overview` завершался ошибкой парсинга. Явно объявлен `bool`.
2. `scripts/live_world.gd`: две переменные `city_cell` выводились из Variant-значения. Для обеих явно задан `Vector2i`.
3. `tests/diplomacy_smoke_test.gd`: вложенная запись `filtered_coalition` явно типизирована как `Dictionary`.
4. `tests/player_army_smoke_test.gd`: явно типизированы три индекса армии как `int` и состояние `siege_is_empty` как `bool`.
5. В дипломатической фикстуре для пары `0:1` проверка `overlord_id` выполнялась при treaty по умолчанию `peace`. Фикстура исправлена на `treaty = "tribute"`; производственная нормализация не ослаблялась.
6. `tools/qa/parse_all_scripts.gd` усилен: теперь скрипт считается прошедшим только если ресурс является `GDScript` и `can_instantiate()` возвращает `true`. Сам факт возврата ресурса больше не считается успешной компиляцией.

## Результаты реального запуска Godot 4.7.2

### Парсер

- Project-context parser: **213 GDScript-файлов проверено, 0 ошибок парсинга**.
- После исправлений повторно выполнен скан всех скриптов проекта, включая `scripts/`, `tests/` и `tools/qa/`.

### Persistence runner

Все четыре сценария завершились успешно:

- Campaign/Live World save-load validation, включая пустой и заблокированный кэш маршрута;
- детерминированность двух кампаний на 100 ходов;
- пустой Live World и пустой список городов;
- атомарная запись, backup recovery и запрет перезаписи стратегического checkpoint во время незавершённого боя.

В объединённом логе — 98 строк `PASS`.

### Целевые runtime smoke-тесты

| Тест | Проверки |
|---|---:|
| Diplomacy | 109 |
| Player Army | 58 |
| Kingdom Pathfinding | 22 |
| Field Battle Turn Lock | 11 |
| City Siege | 28 |
| Live World Diplomacy | 20 |
| Live World AI Conquest | 25 |
| **Всего** | **273** |

Все семь тестов прошли после исправления фикстуры дипломатии.

### Проверка Android-релизных метаданных

`android_release_readiness_smoke_test.tscn`: **31 проверка пройдена, 0 провалов**. Проверены версия приложения, Android versionName/versionCode, landscape, GL Compatibility, ресурсы и разрешения. Это не экспорт APK.

### Запуск основной сцены

Основная сцена запущена в headless-режиме на пять кадров: exit code `0`, `SCRIPT ERROR` и `Parse Error` не обнаружены. При принудительном завершении движок вывел предупреждения: 6 ObjectDB instances и 2 resources still in use. Это отмечено как отдельная задача жизненного цикла; отсутствие утечек не заявляется.

## Android

Android export не выполнялся. Godot вывел сообщение `Unable to open Android 'build-tools' directory.` В среде не настроены Android SDK/build-tools. APK и Android device runtime не проверялись.

## Совместимость и ограничения изменений

- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Экономические, боевые, демографические формулы и баланс не менялись.
- Android versionCode `52031`; перед публикацией сверить с историей Google Play.
- Архив содержит исходники, не APK.

## Файлы

- `BUILD_INFO.txt` — подтверждённая конфигурация сборки и границы проверок.
- `CHANGELOG.md` — запись v0.52.31.
- `godot_4_7_2_project_context_parser.log` и остальные внешние QA-логи сохраняются отдельно в рабочей папке; они не включены в исходный ZIP.
