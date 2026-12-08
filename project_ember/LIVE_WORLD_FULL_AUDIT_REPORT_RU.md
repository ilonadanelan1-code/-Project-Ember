# Project Ember v0.52.18 — полный аудит Live World и исправление пустого рельефа

Дата аудита: 2026-12-07  
База: `Project-Ember-v0.52.18-TileMap-Precomputed-Optimized.zip`  
Движок целевой сборки: Godot 4.8-rc1, GL Compatibility, Android.

## Краткий вывод

По переданным скриншотам подтверждается не просто просадка FPS: в отдельных состояниях виден цвет фона renderer (`#1c5785`) и политические линии поверх него, но нет грунтовых TileMap-тайлов. В исходниках обнаружена гонка старта, при которой первый запрос камеры мог быть потерян во время асинхронной загрузки TileSet. Это согласуется с предыдущим замером входа в Live World: 12 543,5 мс до первого preview и состояние первого слоя `тайм-аут / не готов`.

Предыдущий патч уже содержал идею глобального 4x overview, однако первый запрос камеры отправлялся до создания TileMapLayer. После завершения `_ready()` renderer не воспроизводил этот запрос. Поэтому наличие кода глобального fallback само по себе не гарантировало, что слой будет построен.

В этом аудите добавлено воспроизведение раннего запроса после завершения загрузки TileSet, строгая проверка готовности preview и защита обычной кампании от правил observer LOD. Полное подтверждение в Godot и на Android не выполнено: исполняемого Godot в рабочей среде нет.

## Найденные причины и исправления

### 1. Потерянный первый запрос Live World

**Файл:** `scripts/hex_terrain_tilemap_renderer.gd`  
**Функции:** `_ready()`, `set_live_world_camera()`.

`StrategyMap._ready()` создаёт renderer и отправляет камеру, пока `_ready()` renderer приостановлен на `ResourceLoader.load_threaded_request()` / `await process_frame`. В этот момент TileMapLayer ещё не существуют; ранний вызов сохранял центр/масштаб, но не мог поставить сборку. После загрузки TileSet renderer создавал слои и завершал `_ready()` без обязательного запуска сборки.

**Исправление:** сразу после создания обоих TileMapLayer и lookup-каталогов renderer проверяет сохранённый режим и параметры камеры; если Live World уже запросил камеру — выполняет `_sync_active_lod_visibility()` и ставит сборку первого preview в очередь. Это сохраняет асинхронную загрузку и не переносит работу TileMap в worker.

### 2. Потерянный первый запрос обычной кампании

**Файл:** `scripts/hex_terrain_tilemap_renderer.gd`  
**Функция:** `set_map_tiles()`.

Обычная карта могла отправить массив клеток до окончания threaded TileSet load. Ранний возврат терял этот запрос.

**Исправление:** последний запрос клеток, zoom, центра камеры и размера viewport хранится до готовности TileMapLayer и воспроизводится после загрузки. Если Live World успел стать активным, его camera request имеет приоритет.

### 3. Обычная кампания могла скрыть собственный грунт

**Файл:** `scripts/hex_terrain_tilemap_renderer.gd`  
**Функция:** `_sync_active_lod_visibility()`.

Общая LOD-функция применяла к обычной кампании условия `live_world_observer_mode` и coverage observer-кэша. Вне Live World эти условия не выполняются, поэтому цикл скрытия TileMapLayer мог оставить обычную карту без видимого ground layer.

**Исправление:** для обычной кампании добавлена отдельная ветка: скрываются неактивные TileMapLayer, затем включается обычный `_ground_layer`, а видимость `_feature_layer` определяется текущим zoom. Добавлена проверка в `hex_tileset_renderer_smoke_test.gd`.

### 4. Небезопасное закрытие загрузочного экрана

**Файл:** `scripts/live_world.gd`  
**Функции:** `_wait_for_initial_terrain_preview()`, `_finish_live_world_loading()`, `_on_retry_initial_terrain_preview_pressed()`.

Старая проверка ждала только ненулевое количество отрисованных клеток около 12 секунд, после чего экран загрузки закрывался даже без корректного первого preview.

**Исправление:** готовность подтверждается сразу тремя условиями: валидный full-world overview, ненулевое число тайлов и ровно один видимый ground layer. Тайм-аут увеличен до 30 секунд; при неготовой карте остаётся русский экран прогресса с кнопкой повтора. Пустая синяя карта больше не считается успешной загрузкой.

### 5. Регрессионные ошибки QA/редактора

- Проверки UiMetrics autoload объединены в `tests/ui_metrics_smoke_test.gd`; redundant `tests/ui_metrics_autoload_usage_smoke_test.gd` удалён.
- В UI smoke-test переменная Autoload типизирована конкретным `UiMetricsService`, а не `Node`, прежде чем вызываются методы сервиса.
- Декларации счётчиков smoke-test производительности приведены к единому блоку в начале файла.
- `tools/qa/gdscript_cleanup_validate.py` исправлен: многострочный `await call(...)` теперь проверяется после закрывающей скобки вызова, а не только в фиксированном окне строк.
- `tools/qa/run_smoke_tests.sh` получил executable bit. Прямой запуск из README теперь не должен заканчиваться `Permission denied`.
- Добавлены недостающие UID sidecars, удалён orphan UID.

Редакторские тосты на присланном скриншоте обрезаны и не содержат полного сообщения parser; поэтому точную причину старых отказов двух smoke-test скриптов без Godot log подтвердить нельзя. Их структура и типизация приведены в порядок, redundant тест удалён, но runtime-результат остаётся непроверенным.

## Изменённые и удалённые файлы

### Runtime / GDScript

- `scripts/hex_terrain_tilemap_renderer.gd` — очередь camera/map запросов до готовности TileSet, replay после создания TileMapLayer, раздельная видимость обычной карты и Live World fallback.
- `scripts/live_world.gd` — загрузочный gate, проверка полного overview и retry вместо преждевременного показа пустого мира.
- `scripts/perf_overlay.gd` — touch targets 48/52 dp.
- `scripts/campaign_state.gd` — явно помечен совместимый неиспользуемый параметр; сигнатура и логика сохранены.
- `scripts/hex_map_batch_renderer.gd` — явно помечен совместимый неиспользуемый параметр.
- `scripts/kingdom_ai.gd` — имя неиспользуемого параметра не затеняет встроенные имена.
- `scripts/strategy_map.gd` — имена неиспользуемых параметров; удалён дублированный `set_process(true)`.
- `scripts/ui_theme.gd` — неиспользуемый параметр помечен `_scale`.

### QA / тесты / ресурсы

- `tests/hex_tileset_renderer_smoke_test.gd` — ранний запрос обычной карты до TileSet load; проверка, что ground layer включается после загрузки.
- `tests/live_world_camera_performance_smoke_test.gd` — проверки persistent overview, резкого camera pan, переключения слоя и возврата local LOD.
- `tests/performance_benchmark_smoke_test.gd` — декларации и fixture state приведены к единому виду.
- `tests/ui_metrics_smoke_test.gd` — тест регистрации и использования UiMetrics autoload.
- `tests/headless_simulation_regression_suite.gd`, `tests/balance_forced_truce_smoke_test.gd`, `tools/qa/live_world_500_turn_balance_runner.gd` — имена seed-параметров очищены от затенения.
- `tools/qa/gdscript_cleanup_validate.py`, `tools/qa/static_validate.py` — дополнительные регрессионные проверки.
- `tools/qa/run_smoke_tests.sh` — executable bit.
- Новые UID: `scripts/campaign_save_load_worker.gd.uid`, `scripts/world_location_generation_worker.gd.uid`, `tests/campaign_determinism_100_turns_smoke_test.gd.uid`.
- Удалены: `tests/ui_metrics_autoload_usage_smoke_test.gd` (проверки перенесены в основной UI metrics test), orphan `tests/campaign_determinism_20_turns_smoke_test.gd.uid`.

`CHANGELOG.md` содержит запись об аудите.

## Результаты проверок в доступной среде

| Проверка | Результат |
|---|---:|
| Static QA | 503/503 |
| GDScript cleanup / indentation | 27/27 |
| Android input / lifecycle | 57/57 |
| Persistence / code structure | 33/33 |
| Simulation audit | 20/20 |
| Live World notifications | 40/40 |
| Memory / resources | 19/19 |
| Visual assets | 145/145 |
| **Всего статических проверок** | **844/844** |
| GDScript delimiter/string lexical scan | 212 файлов, 0 структурных несоответствий |
| GDScript UID sidecars | 212 файлов, 0 missing / 0 orphan / 0 duplicate / 0 invalid |
| Прямые `UiMetricsScript.dp/sp` и `UiMetricsService.dp/sp` вызовы | 0 в runtime source |
| Campaign SAVE_VERSION | 1 |
| Live World SAVE_VERSION | 1 |
| `live_world_cached_map_layer.gd` | не изменён; четыре пробела сохранены |

### Запуск официального smoke runner

`tools/qa/run_smoke_tests.sh` был запущен после исправления executable bit. Встроенная visual-asset QA завершилась `145/145`, затем runner штатно остановился с кодом `2` и сообщением:

`Godot executable not found: godot`

В этой среде нет `godot` / `godot4`, `gdtoolkit` или tree-sitter GDScript parser. Поэтому **Godot 4.8-rc1 parser, import, запуск сцен и реальные smoke tests не были выполнены**. Утверждать «0 ошибок Godot» нельзя.

## Производительность: исходная база и статус

Последний присланный Android-стенд до этого аудита:

- 28,8 FPS среднего; p50/p95/p99 33,02 / 47,58 / 55,37 мс; максимум 76,36 мс.
- 660 кадров >33 мс (50,08%); 36 кадров >50 мс (2,73%).
- Вход в Live World 12 543,5 мс; первый слой — тайм-аут / не готов.
- `tilemap_set_cells_terrain_connect`: 6 299,83 мс суммарно, 1 318 вызовов, максимум 14,85 мс на одну клетку.
- `tilemap_window_apply_batch`: 6 235,42 мс суммарно, 73 батча, максимум суммарной работы батча 109,73 мс. Это не один кадр; максимум кадра был 76,36 мс.

На двух новых скриншотах overlay показывал 17–20 FPS (средние 18,4 / 24,1), текущий кадр 42,76 / 39,58 мс, 5-секундный пик 146,64 / 129,07 мс, TIME_PROCESS 134,2 / 116,5 мс и draw calls 1 793 / 1 808.

**После патча новые Android FPS/p95/max не измерялись.** Статические проверки не подтверждают цель 30 FPS, p95 ≤33 мс и максимум ≤50 мс. Этот патч исправляет подтверждённую гонку и не позволяет закрыть экран загрузки без грунта, но runtime-приёмка остаётся обязательной.

## Проверка на Android — короткий критерий приёмки

1. Открыть новый мир большого размера, дождаться закрытия загрузочного экрана. Он должен закрываться только при `world_overview_ready=true`, `rendered_tiles>0`, `visible_ground_layers=1`.
2. В Live World выбрать ×4 и дать симуляции идти; не трогать камеру 10–15 секунд.
3. Резко переместить камеру на другой участок мира, включая край окна и обратное направление. При перестройке local LOD должен сразу оставаться видимым full-world 4x overview; сплошной фон под линиями держав недопустим внутри области карты.
4. Вернуться к прежнему участку и приблизить карту: local 1x/2x LOD должен заменить overview без пустого кадра и без двух одновременно видимых ground layers.
5. Проверить обычную кампанию отдельно: после загрузки TileSet обычный ground layer должен оставаться видимым.
6. Запустить `performance_benchmark_smoke_test` и `live_world_camera_performance_smoke_test` в Godot; пройти 60 секунд без остановки. Сохранить полный parser/test log.
7. Повторить открытие сохранённого большого мира и нового мира; проверить, что загрузочный retry не приводит к зависанию и не стирает сохранение.

## Неизменённые ограничения

- Игровая логика, баланс, формулы симуляции/экономики/боя не менялись.
- Save schema и `SAVE_VERSION = 1` сохранены.
- Публичные runtime signatures не менялись; изменены только имена неиспользуемых параметров для warning hygiene.
- Нет обращений к TileMapLayer, AudioManager или узлам сцены из worker thread.
- `live_world_cached_map_layer.gd` не менялся.
