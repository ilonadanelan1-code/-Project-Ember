# Исправление GDScript parser error: same_position

Файл: `scripts/touch_gesture_router.gd`

Причина: Godot не мог вывести статический тип локальной переменной `same_position` из выражения, в котором использовалось свойство `position` базового `InputEvent` после проверки типа в составном условии.

Исправление:
- `event` явно приводится к `InputEventMouse` в отдельную типизированную переменную `mouse_event`;
- `is_recent_echo` и `same_position` объявлены с явным типом `bool`.

Логика фильтрации эмулируемого мышиного события не изменена. Touch-события и UI-путь не менялись.

Проверка: `tools/qa/static_validate.py` — 425/425.
