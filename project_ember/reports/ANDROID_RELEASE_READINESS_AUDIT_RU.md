# Project Ember — аудит готовности Android Release

**Сборка:** Project Ember 0.52.18  
**Проверенный движок:** Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)  
**Рендерер:** GL Compatibility  
**Дата:** 3 декабря 2026 года

## Итог

Проект подготовлен к созданию Android Release ARM64 APK/AAB на уровне исходников, настроек экспорта и проверок. **Готовой подписанной APK в этом запуске нет**: в доступной среде отсутствуют Android SDK/Build Tools, JDK и Godot Android export templates. Поэтому запуск на физическом Android и 30-минутный soak test остаются обязательными ручными этапами.

На дату аудита Godot 4.8 — Release Candidate 1, а 4.7.2 — стабильный выпуск. Для релиза зафиксирован 4.7.2 Stable, а не RC. При экспорте из Android Editor на телефоне не требуется отдельная установка JDK/Android SDK, но должны быть доступны Android export templates; для desktop Godot нужен настроенный Java SDK и Android SDK.

## 1. Настройки приложения и экспорта

| Параметр | Значение | Статус / замечание |
|---|---|---|
| Название проекта и приложения | Project Ember | Настроено |
| Версия | 0.52.18 | Настроено |
| Android versionCode | 52018 | Сверить: должен быть выше опубликованного |
| Package / Unique Name | `com.example.projectember` | **Заменить на уникальный applicationId издателя**; если приложение уже выпускалось — сохранить прежний |
| Архитектура | arm64-v8a only | Настроено; armeabi-v7a/x86/x86_64 выключены |
| Рендерер | GL Compatibility | Сохранён |
| Ориентация | Landscape | Сохранена; портретный режим не включён |
| Иконка | `assets/project_ember_app_icon.png` | Добавлена и назначена в preset |
| Min SDK | 24 / Android 7.0 | Совместимо с базовой планкой Android для Compatibility renderer |
| Target SDK | 36 / Android 16 | Настроено; с 31 августа 2026 новые приложения и обновления Google Play должны target API 36+ |
| INTERNET | false | Отключено: сетевые запросы приложению не нужны |
| VIBRATE | true | Оставлено: проект вызывает `Input.vibrate_handheld()` |
| Остальные явные разрешения | false / отсутствуют | Ненужных разрешений не добавлено |
| `Export With Debug` | выключить при экспорте | Это флажок самого действия экспорта, а не сохраняемое поле preset |
| Подпись Release | пустые поля | Заполнить собственным release keystore перед production export; секреты не создавались и не включались в архив |

`project.godot` сохраняет `config/features = ["4.7", "GL Compatibility"]`, стартовую сцену `res://scenes/strategy_map.tscn`, альбомную ориентацию, `canvas_items` и `aspect=expand`. `SAVE_VERSION` остаётся 1.

## 2. Кандидаты на исключение из Android-экспорта

Исходные файлы **не удалены**. Указанные пути включены в `exclude_filter` Android Release preset после статического поиска ссылок по `scripts/` и `scenes/`. Размеры ниже — размер исходных файлов, без `.import` sidecar и без импортированных производных ресурсов.

| Кандидат | Размер |
|---|---:|
| `assets/map/city_marker_atlas.png` | 36 821 B / 36,0 KiB |
| `assets/combat/tiny_swords/atlas_manifest.json` | 6 123 B / 6,0 KiB |
| `assets/combat/cavalry/animation_manifest.json` | 20 325 B / 19,8 KiB |
| `assets/combat/cavalry/blue_jump.png` | 60 515 B / 59,1 KiB |
| `assets/combat/cavalry/blue_rearing.png` | 35 197 B / 34,4 KiB |
| `assets/combat/cavalry/blue_riding.png` | 108 857 B / 106,3 KiB |
| `assets/combat/cavalry/red_jump.png` | 62 623 B / 61,2 KiB |
| `assets/combat/cavalry/red_rearing.png` | 36 512 B / 35,7 KiB |
| `assets/combat/cavalry/red_riding.png` | 111 435 B / 108,8 KiB |
| `assets/combat/mythryl_pixel_terrain/64px/godot/*` | 19 файлов / 106 388 B / 103,9 KiB |
| `assets/combat/mythryl_pixel_terrain/64px/ground/*` | 30 файлов / 14 014 B / 13,7 KiB |
| `assets/combat/mythryl_pixel_terrain/64px/water/*` | 108 файлов / 156 303 B / 152,6 KiB |
| `assets/combat/mythryl_pixel_terrain/64px/nature/sheets/*` | 20 файлов / 56 031 B / 54,7 KiB |
| **Итого** | **186 файлов / 811 144 B / 0,77 MiB** |

Почему исключены:
- city marker atlas — нет runtime-ссылок; используемые значки карты берутся из действующего каталога и атласов;
- cavalry animation source strips и manifest — runtime использует собранные blue/red атласы, исходные листы не запрашиваются;
- Tiny Swords manifest — runtime-каталог не читает этот manifest; используемый боевой атлас остаётся в сборке;
- Mythryl 64px godot/ground/water/nature/sheets — исходные демонстрационные листы, тогда как renderer загружает действующие atlas/manifest и файлы окружения из соседних путей.

**Не исключать:**
- `assets/map/world_surface_atlas.png` — 22 643 739 B / 21,59 MiB, основной стратегический terrain atlas;
- `assets/map/world_detail_atlas.png` — 10 800 332 B / 10,30 MiB, действующий атлас деталей мира;
- объединённые runtime-атласы кавалерии и боевые атласы, которые запрашивает `CombatSpriteLibrary`;
- действующие terrain/nature/cliff atlas и manifests; соответствующие каталоги загружаются динамически.

В проекте не найдено аудио-файлов `.ogg/.mp3/.wav` или 3D-моделей `.glb/.gltf`. Больших неиспользуемых аудио/GLB/VFX-пакетов, которые можно безопасно отсеять, не обнаружено. Главные две карты-атласа занимают около 31,9 MiB на диске и остаются в экспорте.

## 3. Ошибки, сохранения и ресурсы

### Сохранения

- Сохранения кампании остаются на `SAVE_VERSION=1`.
- Проверка данных, резервная `.bak`, временный `.tmp`, атомарная замена и сохранение повреждённого файла в `.corrupt` сохранены.
- При испорченном основном JSON загрузка может восстановить последнюю исправную `.bak`; повреждённый первичный файл сохраняется для диагностики.
- Если исправной копии нет, игра запускает новую кампанию и сообщает о проблеме; автоматического изменения схемы сохранения нет.
- Сохранение при потере фокуса/пауze фиксируется в журнале; неуспех вызывает русское предупреждение.

### Отсутствующие ресурсы

- Основной atlas стратегической поверхности переведён с `preload()` на runtime-load с проверкой размера. При отсутствии/неверном размере создаётся небольшая mipmapped 32×32 подложка; карта может оставаться доступной, но теряет детализацию.
- Атлас деталей мира загружается динамически; при отсутствии используется прозрачная текстура 16×16, декоративные объекты исчезают, основная карта остаётся.
- Отсутствующий TileSet оставляет базовый фон и записывает предупреждение.
- Отсутствующий battlefield ground atlas переключает поле боя на базовую плоскость.
- Необязательные значки/эмблемы возвращают `null`/пустой ресурс и регистрируют предупреждение. При отсутствии критичного атласа бой может продолжиться без отдельных спрайтов бойцов; полноценная замена арт-ресурсам не подставляется.
- UI-тема уже имеет запасной плоский стиль.

### Нехватка памяти

Godot `NOTIFICATION_OS_MEMORY_WARNING` реализован только для iOS, а не Android. Поэтому GDScript не может гарантированно получить предупреждение перед тем, как Android завершит процесс при OOM. Новые fallback-пути покрывают ситуацию, когда загрузчик ресурса вернул ошибку/`null`, но не могут перехватить hard OOM или нативный сбой драйвера. Сохранение при уходе приложения в фон уменьшает риск потери данных, но не заменяет периодические безопасные сохранения и тест на слабом устройстве.

### Потеря фокуса

- Strategy Map сохраняет кампанию при `APPLICATION_PAUSED` / потере фокуса; успешность/ошибка записывается в журнал.
- Live World при потере фокуса приостанавливается и сохраняется. После возврата мир остаётся на паузе, пока игрок не нажмёт «Продолжить».
- Ручная проверка многозадачности на телефоне обязательна.

## 4. Журнал

Добавлены `scripts/error_journal.gd` (autoload `ErrorJournal`) и `scripts/ember_diagnostics.gd` (безопасный bridge для обычного приложения и CLI smoke-тестов).

- Путь: `user://project_ember_errors.log`.
- Жёсткий лимит: 128 KiB; старые строки удаляются целиком, новые остаются.
- Каждая строка содержит дату/время, уровень, версию приложения и контекст.
- Из меню настроек: `ДИАГНОСТИКА` → `СКОПИРОВАТЬ ЖУРНАЛ ОШИБОК`.
- В основных ветках сохранения, lifecycle и загрузки графических ресурсов добавлены русские сообщения и журналирование.
- В `scripts/` и `scenes/` не осталось прямых `print()`, `print_rich()` или `printerr()` вызовов.

Ограничение: журнал не перехватывает все engine/native exceptions, GPU driver crashes, Android low-memory kills или системный logcat. Для таких сбоев нужен Android logcat/ADB.

## 5. Первый запуск

В изолированном чистом профиле Godot 4.7.2 загрузил `project.godot` и стартовую `strategy_map.tscn`; выход процесса — 0. Не найдено запросов к несуществующим путям в штатной чистой установке. При отсутствии сохранений создаётся поток новой кампании/настройки; обучение показывается в первом запуске после входа в игру, если флаг `tutorial_completed` отсутствует/ложный. Реальные пользовательские данные не затрагивались.

Дополнительно в отдельной копии удалены два обязательных atlas PNG: оба renderer получили валидные fallback Texture2D (32×32 и 16×16), probe завершился кодом 0. Godot записал ожидаемые ошибки загрузки файлов в технический вывод; приложение не аварийно завершилось.

## 6. Проверки

| Проверка | Результат |
|---|---:|
| GDScript parser Godot 4.7.2 | 199/199 PASS |
| Android release preset smoke test | 31/31 PASS |
| Визуальный каталог, лицензии и runtime sprites | 147/147 PASS |
| Validate visual atlases | 145/145 PASS |
| Live World notifications / lifecycle | 32/32 PASS |
| Persistence smoke suite | PASS: валидация, old save, determinism, empty world, atomic save, backup recovery |
| Ранее прогнанный focused subset | 8/8 PASS |
| Чистый профиль первого запуска | exit 0 |
| Проверка fallback при удалённых world atlas в копии | exit 0; оба fallback texture валидны |
| Static QA validator | 491/492; одна и та же Stage 1a проверка падает и на pristine baseline — предсуществующее расхождение validator/test coverage |
| Настоящий APK export в Linux-среде | НЕ СОБРАН: SDK/JDK/export templates отсутствуют |

`Export With Debug` нельзя подтвердить статически в файле preset: Godot выставляет его в UI экспорта; перед ручным Release export флажок должен быть выключен.

## 7. Файлы, которые изменены

- `.gitignore`
- `project.godot`
- `export_presets.cfg`
- `assets/project_ember_app_icon.png` и `.import`
- `scripts/error_journal.gd` + `.uid`
- `scripts/ember_diagnostics.gd` + `.uid`
- `scripts/settings_panel.gd`
- `scripts/toast_manager.gd`
- `scripts/campaign_state.gd`
- `scripts/live_world.gd`
- `scripts/strategy_map.gd`
- `scripts/hex_map_batch_renderer.gd`
- `scripts/world_detail_batch_renderer.gd`
- `scripts/hex_terrain_tilemap_renderer.gd`
- `scripts/battlefield_visuals.gd`
- `scripts/combat_sprite_library.gd`
- `scripts/visual_asset_catalog.gd`
- `scripts/game_icon_catalog.gd`
- `tests/android_release_readiness_smoke_test.gd` + `.tscn`

Игровой баланс, формулы, сцены оформления и схема сохранений не менялись. В `live_world_cached_map_layer.gd` изменений нет; его отступы остаются в 4 пробела. Остальные изменённые GDScript используют табы. Целостность содержимого исходных `.import` и ресурсов не нарушалась, кэш `.godot` в пакеты не включается.
