# Исправление вызовов UiMetrics в Live World

## Причина

В TileMap-сборке `live_world.gd` содержал:

```gdscript
const UiMetricsScript = preload("res://scripts/ui_metrics.gd")
```

и пять вызовов `UiMetricsScript.dp(...)`. `ui_metrics.gd` объявляет `class_name UiMetricsService`, а `dp()` — нестатический метод экземпляра. Поэтому вызов через предварительно загруженный класс вызывает ошибку парсера.

## Исправление

Удалена константа `UiMetricsScript` и все пять вызовов заменены на `UiMetrics.dp(...)`. `UiMetrics` уже зарегистрирован как Autoload в `project.godot`:

```ini
UiMetrics="*res://scripts/ui_metrics.gd"
```

Другие части `live_world.gd`, `strategy_map.gd` и `combat_test.gd` уже используют этот экземпляр.

## Исправленные выражения

- Размер панели: `UiMetrics.dp(280.0)`
- Высота панели: `UiMetrics.dp(116.0)`
- Межстрочный интервал: `UiMetrics.dp(10.0)`
- Ширина прогресс-бара: `UiMetrics.dp(260.0)`
- Высота прогресс-бара: `UiMetrics.dp(8.0)`

Пять выражений находились в трёх строках исходного файла (294, 297 и 315). После удаления строки preload номера строк сдвинулись на одну позицию.

## Не менялось

- `scripts/ui_metrics.gd` — метод `dp()` остался нестатическим;
- `project.godot` — уже правильная Autoload-регистрация;
- игровая логика, баланс и формат сохранений;
- `SAVE_VERSION` остаётся `1`.

## Проверки

Статический поиск по всем `.gd` файлам проекта не обнаружил вызовов `UiMetricsScript.dp/sp`, `UiMetricsService.dp/sp` или `UIMetricsService.dp/sp`. Проверено, что Autoload `UiMetrics` существует, `dp()` объявлен как обычный метод экземпляра, а `SAVE_VERSION` в симуляторе равен `1`.

Godot 4.8-rc1 в среде подготовки отсутствует, поэтому GDScript parser и сцену Live World запустить здесь не удалось. После импорта этой папки следует выполнить проверку в редакторе и открыть Live World.
