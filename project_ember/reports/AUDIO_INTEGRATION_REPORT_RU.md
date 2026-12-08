# Project Ember — отчёт интеграции звука

**База проекта:** v0.52.18 Android Release Readiness  
**Проверенный движок:** Godot 4.7.2 Stable, GL Compatibility  
**Дата:** 3 декабря 2026 года

## Итог

- Подготовлено **76 OGG-файлов**, общий размер — **969 226 байт (0,924 MiB)**.
- Все файлы проверены `ffprobe`: Vorbis, mono, 44 100 Hz.
- WAV перекодированы в OGG Vorbis, mono, 44,1 кГц, quality 4; тишина обрезана, пики нормализованы. Для ультракоротких интерфейсных click-источников добавлен короткий хвост тишины, чтобы сохранить корректное кодирование OGG.
- `war_horns.wav` разделён на 5 сигналов по 4,5 секунды.
- `crowd_shouting.ogg` разделён на 4 фрагмента по 6 секунд с плавным fade-in/fade-out.
- Использованы только выбранные эффекты: исходные пакеты целиком в проект не копировались.
- Все 94 ссылки каталога ведут на существующие ресурсы. Звуки загружаются в память один раз при старте AudioManager.

## Архитектура

`AudioManager` — один Autoload (`project.godot`, блок `[autoload]`). `audio_catalog.gd` — единый список событий, вариантов, шин, уровня сигнала, cooldown и категории.

- Фиксированный пул: **10 `AudioStreamPlayer`**, создаётся один раз; одновременно звучит максимум 8 эффектов.
- Потоки хранятся в словаре менеджера. Узлы во время боя и каждого кадра не создаются.
- Случайные варианты не повторяются подряд; pitch jitter — ±5%.
- Минимальные интервалы задаются в каталоге; для общих боевых ударов действует ограничение 0,4 секунды на всю карту, для толпы — 8 секунд, для шагов — 1,5 секунды.
- Вызовы звука выполняются на главном потоке после применения результатов симуляции. WorkerThreadPool к AudioManager не обращается.
- При отсутствии конкретного файла путь пропускается с `push_warning`; событие без доступного потока молча не подменяется другим звуком и не вызывает вылет.

Шины: `Master`, `Music`, `SFX`, `UI`, `Ambient`, `Voices`. Отдельные регуляторы подключены к текущему `GameSettings`; музыка как дорожка не добавлялась, поскольку музыкальных источников среди предоставленных файлов не было.

При паузе дерева или паузе Live World Master приглушается. При сворачивании звук выключается по умолчанию либо тихо продолжается, если включена настройка «Звук при сворачивании». На ×2/×4 эффекты событий и боя реже срабатывают за счёт увеличенных cooldown; SFX/Voices приглушаются. На ×4 шаги отключены.

В Live World боевые и событийные звуки запускаются только для событий в видимой области карты или в радиусе трёх гексов от игрока. Шаги проверяются только после хода, если перемещение произошло в видимой области. Ограничение трёх звуковых маршрутов ленты на ход сохранено.

## Событие → файл → место вызова

| Событие | Звуковые файлы | Где вызывается |
|---|---|---|
| Нажатие обычной кнопки | `ui/click_01…04.ogg` | `audio_manager.gd:223–258` — глобальный hook `BaseButton` |
| Открытие / закрытие / назад | `ui/open.ogg`, `ui/close.ogg`, `ui/back.ogg` | `audio_manager.gd:223–258` — изменение числа видимых панелей после обработчика кнопки |
| Переключатель / прокрутка | `ui/toggle.ogg`, `ui/scroll.ogg` | `audio_manager.gd:223–285` — hook `CheckButton`/`CheckBox` и `ScrollContainer` |
| Сворачивание / развёртывание ленты | `ui/minimize.ogg`, `ui/maximize.ogg` | `live_world.gd:1480` — `_toggle_event_feed()` |
| Ошибка / подтверждение интерфейса | `ui/error.ogg`, `ui/confirmation.ogg` | `toast_manager.gd:43`; успешное/неуспешное ручное сохранение — `live_world.gd:3660` |
| Обычное / важное / критичное уведомление | `ui/pluck.ogg`, `ui/question.ogg`, `ui/bong.ogg` | `toast_manager.gd:118` — `notify_event()` |
| Выбор поселения | `ui/select.ogg` | `live_world.gd:3261` — `_on_live_world_map_tap()` |
| Перелёт камеры к закладке | `map/cloth.ogg` | `live_world.gd:3212` — `_navigate_to_cell()` |
| Добавление / удаление закладки | `ui/drop.ogg`, `ui/scratch.ogg` | `live_world.gd:2937`, `2982` |
| Рост города | `ui/confirmation.ogg` + `events/book_flip_01…03.ogg` | Live World: `live_world.gd:913`; классическая кампания: `strategy_map.gd:7653–7708` — сравнение снимка до/после хода |
| Новое здание | `events/metal_pot.ogg` | Live World: `live_world.gd:913`; классическая кампания: `strategy_map.gd:7679` |
| Повышение героя | `ui/confirmation.ogg` + `ui/pluck.ogg` | Live World: `live_world.gd:913`; классическая кампания после боя: `strategy_map.gd:7733` |
| Экономика / торговый путь | `events/coin.ogg`, `events/handle_coins.ogg`, `events/handle_coins_02.ogg` | Live World: `live_world.gd:913`; создание торгового пути: `strategy_map.gd:6778` |
| Хорошее / плохое событие | `events/handle_small_leather.ogg`, `events/creak_01…02.ogg` | `live_world.gd:913` — `_try_play_live_world_event_audio()` |
| Эпидемия | `events/glitch.ogg` | `live_world.gd:913` — ветка эпидемии/чумы |
| Объявление войны | `events/war_horn_01…05.ogg` + `battle/sword_unsheathe.ogg` | Live World: `live_world.gd:913`; классическая кампания: `strategy_map.gd:5691` — успешное объявление войны |
| Начало осады | `world/door_close.ogg`, `events/creak_01…02.ogg`, `battle/metal_clang.ogg`, тихий `voices/crowd_shouting_01…04.ogg` | `live_world.gd:913` — ветка начала осады |
| Штурм / бой | `battle/metal_clang.ogg`, `battle/sword_01…10.ogg`, `battle/swing.ogg`, `battle/chop.ogg`; иногда `voices/crowd_shouting_01…04.ogg` | `live_world.gd:913`; общая частота ударов — `audio_manager.gd:127–139`; тактический бой — `combat_effects.gd:144` |
| Взятие города | `world/door.ogg`, громче `battle/metal_clang.ogg`, `voices/crowd_shouting_01…04.ogg` | Live World: `live_world.gd:913`; классическая кампания: `strategy_map.gd:7733` |
| Мир | `events/book_close.ogg` | `live_world.gd:913`; классическая кампания: `strategy_map.gd:5691` при принятом мире |
| Гибель героя | `ui/bong.ogg` + `world/drop_leather.ogg` | `live_world.gd:913` — сообщение о гибели героя |
| Шаги армий | `world/footstep_01…04.ogg` | `live_world.gd:1021` — `_play_movement_footstep_if_needed()` |
| Орочьи голоса | `voices/orc_grunt_1…5.ogg`, `orc_growl.ogg`, `orc_growl_2.ogg`, `orc_fight.ogg`, `orc_fight_2.ogg`, `orc_fight_3.ogg`, `orc_laugh.ogg`, `orc_dies.ogg` | **Пока не подключены.** В `faction_catalog.gd` нет орочьей фракции, действующих орочьих армий не обнаружено; файлы оставлены в каталоге для будущей фракции. |

## Источники и лицензии

- Kenney UI Audio, Interface Sounds и RPG Audio — автор Kenney Vleugels, источник Kenney.nl, лицензия CC0 1.0. Оригинальные `License.txt` приложены в `assets/audio/LICENSES/`.
- StarNinjas sword.1–10 — источник и автор указаны в описании пользователя. Отдельный файл лицензии внутри архива отсутствовал; CC0 указана в задании пользователя.
- RPG Sound Pack — автор artisticdude по описанию пользователя. В архиве не обнаружен отдельный `License.txt`; CC0 указана пользователем.
- Orc Commander — автор не указан в самом ZIP. CC0 указана в задании пользователя. Включены только 12 несловесных звуков; фразы `DIE HUMAN SCUM` и другие реплики не включались.
- `crowd_shouting.ogg` и `war_horns.wav` предоставлены пользователем; их отдельные авторские метаданные не обнаружены. Включены на основании указанной пользователем CC0-подборки.
- Medieval Sound Effects Weapon Impacts (`.7z`) **пропущен**: в рабочей среде отсутствует доступный 7z-распаковщик. Содержимое и вложенную лицензию не удалось проверить; никакие звуки из него не использованы. Для тяжёлых ударов применён `metal_clang.ogg` из доступного RPG Audio.

## Изменённые и новые файлы

- `project.godot` — регистрация `AudioManager` в Autoload.
- `scripts/audio_catalog.gd` — новый единый каталог событий.
- `scripts/audio_manager.gd` — новый менеджер, загрузка ресурсов, фиксированный пул, шины, throttling, случайные варианты, громкость на паузе/в фоне/при ускорении, автоматические UI hooks.
- `scripts/game_settings.gd`, `scripts/settings_panel.gd` — сохранение и отображение регуляторов громкости и переключателей.
- `scripts/live_world.gd` — звук событий Live World, лента, закладки, выбор города, шаги, сохранение, состояние паузы.
- `scripts/strategy_map.gd` — звуки торговли, дипломатии, рост/строительство кампании, результаты боя.
- `scripts/toast_manager.gd` — звуки ошибок и приоритетных уведомлений.
- `scripts/combat_effects.gd` — боевые звуки переведены на AudioManager; публичные сигнатуры оставлены.
- `tests/audio_smoke_test.gd`, `tests/audio_runtime_bootstrap_smoke_test.gd`, `tests/audio_runtime_bootstrap_smoke_test.tscn` — тесты загрузки и runtime-компиляции.
- `tests/combat_effects_smoke_test.gd` — проверка переиспользования единого пула.
- `assets/audio/**` — 76 OGG, credits и license-файлы.

`SAVE_VERSION` остаётся 1. Формулы, баланс, симуляция, сцены карты и внешний вид не менялись.

## Проверки

| Проверка | Результат |
|---|---:|
| Audio smoke test | 23 PASS, 0 FAIL |
| Combat effects smoke test | 26 PASS, 0 FAIL |
| Campaign smoke test | 19 PASS, 0 FAIL |
| Campaign determinism 20 turns | 3 PASS, 0 FAIL |
| Save/load validation | 58 PASS, 0 FAIL |
| Runtime bootstrap (основные изменённые скрипты + AudioManager) | 12 PASS, 0 FAIL |
| Основная сцена, короткий headless startup | Exit 0, скриптовых ошибок нет |
| Проверка форматов OGG | 76 файлов, 0 ошибок: Vorbis / mono / 44,1 кГц |
| Ссылки каталога | 94 ссылки, отсутствующих ресурсов нет |

Итого: **141 проверка PASS, 0 FAIL** в завершённых тестовых наборах. У CLI-тестов, которые запускают Autoload AudioManager, при закрытии процесса остаётся предупреждение Godot `4 resources still in use`; это предупреждение завершения тестового процесса, а не ошибка загрузки проекта. Отдельная runtime-проверка внутри обычного запуска проекта компилирует изменённые `LiveWorld`, `StrategyMap`, `SettingsPanel`, `ToastManager` и `CombatEffects` без ошибок. Повторный импорт редактора завершил сканирование и повторную обработку всех трёх исправленных OGG, но процесс Godot завершился с кодом 134 на этапе закрытия headless Editor; в журнале нет ошибок импорта или парсера. Среда не содержит Android SDK Build Tools, поэтому APK-экспорт здесь не выполнялся.

Тесты на физическом Android-телефоне, реальная аудиосессия через звонок/наушники и измерение влияния на FPS не выполнялись. Их проверочный список находится в `AUDIO_START_HERE_RU.md`.
