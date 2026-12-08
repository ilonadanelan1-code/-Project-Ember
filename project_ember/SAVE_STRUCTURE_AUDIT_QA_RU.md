# Project Ember v0.52.18 — результаты QA аудита сохранений и структуры

## Новые проверки

| Проверка | Результат |
|---|---:|
| Валидация сохранений и структуры | 33/33 |
| Аудит симуляции | 20/20 |
| Аудит памяти и ресурсов | 19/19 |
| Android input / lifecycle | 57/57 |
| GDScript cleanup | 32/32 |
| Уведомления Live World | 40/40 |
| Визуальные ресурсы | 145/145 |

## Общие baseline-проверки

- Общий статический QA: 491/492. Единственная ошибка — `Stage 1a smoke tests cover garrison management, upkeep and player city capture`.
- Static QA осад: 60/61. Единственная ошибка — `final assault uses existing deterministic battle resolver with wall modifier`.
- Оба результата были повторно получены на исходном архиве v0.52.17 без изменений: это baseline-дефекты, а не регрессии v0.52.18.
- Python QA scripts: `compileall` прошёл.
- `tools/qa/run_persistence_smoke_tests.sh`: синтаксис Bash проверен (`bash -n`).

## GDScript API и формат

- Автоматическое сравнение публичных сигнатур `func name(...)` изменённых GDScript с v0.52.17: различий нет.
- `CampaignState.SAVE_VERSION = 1`, `LiveWorldSimulator.SAVE_VERSION = 1`, `LiveWorld.SAVE_VERSION` остаётся публичным alias на ту же константу.
- `scripts/live_world_cached_map_layer.gd` идентичен исходному файлу побайтно; его четыре пробела сохранены.
- Изменённые GDScript используют табы. Пробелы внутри shader source в `hex_map_batch_renderer.gd` являются частью Godot ShaderLanguage, не GDScript-отступами.

## Runtime-ограничение

В текущей среде нет исполняемого Godot 4.7/4.8. Команда `./tools/qa/run_persistence_smoke_tests.sh` была запущена и остановилась с exit 127 (`Godot executable not found`) до editor import. Поэтому GDScript parser, импорт проекта и четыре headless smoke tests в этой среде не запускались и не заявляются как пройденные.

Для запуска в среде с Godot CLI:

```bash
./tools/qa/run_persistence_smoke_tests.sh
```

Или указать бинарник:

```bash
GODOT_BIN=/absolute/path/to/godot ./tools/qa/run_persistence_smoke_tests.sh
```

Runner копирует проект во временный каталог, задаёт уникальное имя приложения и отдельные XDG-пути, запускает headless editor import и затем тесты. Он не использует и не перезаписывает пользовательское сохранение установленной игры.
