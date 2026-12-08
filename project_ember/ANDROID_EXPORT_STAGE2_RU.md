# Android / GL Compatibility — параметры для Project Ember v0.52.2

Документ относится к Godot 4.7, рендереру GL Compatibility и Android. Значения из `project.godot` уже применены там, где это безопасно для проекта. Export Preset не создавался автоматически: он содержит локальные пути и подпись приложения, которые нельзя угадывать или публиковать вместе с исходниками.

## Project Settings — рекомендуемые значения

| Путь в Project Settings | Значение | Примечание |
|---|---:|---|
| `application/run/max_fps` | `60` | Верхний предел, не обещание 60 FPS. Цель для слабого телефона — стабильно удерживать не менее 30. |
| `application/run/low_processor_mode` | `false` | Обязательно для активного Live World: экран и камера требуют регулярной перерисовки. Не включать в игровом цикле. |
| `application/run/low_processor_mode_sleep_usec` | `6900` | Оставить стандартное значение; не действует при `low_processor_mode=false`. |
| `display/window/vsync/vsync_mode` | `1` — Enabled | Для Compatibility не выбирать Adaptive или Mailbox: эти режимы поддерживаются другими рендерерами, а в Compatibility будет fallback к Enabled. |
| `rendering/anti_aliasing/quality/msaa_2d` | `0` — Disabled | Отключено. |
| `rendering/anti_aliasing/quality/msaa_3d` | `0` — Disabled | Отключено. |
| `rendering/anti_aliasing/quality/screen_space_aa` | `0` — Disabled | FXAA выключен. |
| `rendering/textures/vram_compression/import_etc2_astc` | `true` | Для VRAM-compressed текстур на Android Compatibility использовать ETC2. High Quality ASTC не является путём для Compatibility. |
| `rendering/gl_compatibility/item_buffer_size` | `16384` | Оставить исходный безопасный лимит команд CanvasItem. Это количество команд, не байты и не лимит draw calls. Поднимать до `32768` только при фактически пропадающих CanvasItem/ошибках превышения. |

Текущая конфигурация проекта уже содержит `renderer/rendering_method="gl_compatibility"`, `renderer/rendering_method.mobile="gl_compatibility"`, `run/max_fps=60`, `run/low_processor_mode=false`, VSync `1`, MSAA/FXAA `0`, ETC2/ASTC import override `true` и item buffer `16384`.

## Текстуры и mipmaps

- Общий режим для пиксельных текстур/иконок: **Lossless**, Nearest filtering, mipmaps выключены, если нет явной потребности в уменьшении с mip-фильтрацией. Не переводить эти ресурсы массово в VRAM Compressed: артефакты заметны на пиксельной графике.
- Два дополнительных atlas-файла `world_surface_atlas.png` (4096×4096, RGB) и `world_detail_atlas.png` (3072×2048, RGBA) в проекте также импортируются как **Lossless с mipmaps=true**, а их standalone renderer scripts содержат mip-sampling. Однако по ссылкам сцен/скриптов текущая Live World сцена их не инстанцирует: `HexMapBatchRenderer` и `WorldDetailBatchRenderer` не используются из активной стратегии карты. Поэтому их рассчитанный размер нельзя включать в оценку resident GPU памяти без runtime-подтверждения.
- Эти два больших файла оставлены в проекте; удалять их в рамках hotfix не стал. Массовое переключение компрессии или mipmaps не выполнялось.
- Для 3D-текстур, которые действительно используются на моделях под разными углами и на дальнем расстоянии: VRAM Compressed (для Android Compatibility — ETC2) и mipmaps включать поштучно после проверки качества.
- ASTC High Quality не включать как целевое сжатие для GL Compatibility. Для Android Compatibility практический VRAM compression путь — ETC2; ASTC High Quality относится к другим renderer backends.
- Mipmaps увеличивают память текстуры примерно на треть. Для 2D включать только там, где они реально используются фильтром/шейдером при уменьшении; не отключать их у атласов, которые явно семплируют mip-levels.
- `rendering/textures/vram_compression/import_etc2_astc=true` — только параметр импорта VRAM-compressed текстур. Указанные два atlas сейчас имеют `vram_texture=false`, поэтому этот override сам по себе их не сжимает. Массовое переключение этих atlas на ETC2 не выполнялось: нужно сравнить качество и GPU memory на устройстве.
- Изменение `import_etc2_astc` не перепаковывает уже импортированные ресурсы само по себе. После изменения параметра Godot должен переимпортировать ресурсы, которым назначено VRAM Compressed. Не удалять `.godot/imported` во время незавершённого импорта.

## Android Export Preset

Для APK, устанавливаемого вручную на современный ARM64-телефон:

| Параметр пресета Android | Значение |
|---|---|
| Architecture / `arm64-v8a` | `On` |
| Architecture / `armeabi-v7a` | `Off` для APK только под 64-bit ARM; включать только если нужен отдельный APK для старых 32-bit устройств |
| Architecture / `x86` | `Off` |
| Architecture / `x86_64` | `Off`, если не нужен эмулятор/устройство x86-64 |
| `Export With Debug` | `Off` для Release APK |
| Release Keystore | Путь к своему `.keystore` |
| Release User | Свой key alias |
| Release Password | Пароль ключа |
| Debug Keystore | Не использовать как Release-ключ |

Не помещать keystore и пароль в ZIP проекта, Git, отчёты или чат. После установки Release APK убедиться, что он подписан тем же ключом, что и предыдущая Release-сборка; иначе Android потребует удалить установленную копию перед установкой.

### Порядок экспорта

1. Открыть `project.godot` в Godot 4.7 Android Editor.
2. Дождаться окончания импорта и проверить отсутствие ошибок парсера/ресурсов.
3. Открыть `Project → Export`, добавить пресет `Android`.
4. Выставить архитектуру ARM64, путь Release keystore, alias и пароль.
5. Снять `Export With Debug` и экспортировать APK.
6. Установить APK и проверить запуск отдельным приложением, не из редактора.

В Godot Android Editor экспорт через готовые Android templates не требует отдельной установки JDK и Android SDK. Для настольного Godot 4.7 официальная инструкция рекомендует OpenJDK 17 и Android SDK. Для Google Play нужен AAB/Gradle pipeline; этот документ описывает локальный APK для проверки на телефоне.

## Профили FPS

- Основной тест: `max_fps=60`, VSync Enabled. Измерять реальную частоту кадров, а не только FPS cap.
- Не поднимать cap до 90/120 до тех пор, пока тестовый сценарий не держит 60 без перегрева. Ограничение 60 снижает лишнюю нагрузку на телефон, но не ускоряет тяжёлый кадр.
- Low Processor Mode выключен в активном Live World, поскольку режим может пропускать регулярные перерисовки и увеличивать задержку реакции.
- Целевые критерии Stage 2 проверять по реальному устройству: FPS ≥30 в панораме и зуме; p95 frame time ≤33 ms; UI response не должен ждать конца симуляционного хода.
