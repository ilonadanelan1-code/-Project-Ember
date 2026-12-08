# Project Ember — Live World mobile layout

Открыть проект в Godot 4.7.2 Stable или совместимом Godot 4.x GL Compatibility.

Изменения описаны в:
- `reports/LIVE_WORLD_MOBILE_LAYOUT_PERFORMANCE_REPORT_RU.md`
- `reports/LIVE_WORLD_PHONE_CHECKLIST_RU.md`

Регрессионные сцены:
- `res://tests/live_world_panel_layout_smoke_test.tscn`
- `res://tests/live_world_navigation_smoke_test.tscn`
- `res://tests/live_world_map_gestures_smoke_test.tscn`
- `res://tests/live_world_layer_visuals_smoke_test.tscn`
- `res://tests/live_world_camera_performance_smoke_test.tscn`

Android FPS и общее количество GPU draw calls нужно замерить на самом телефоне. Headless-проверки подтверждают структуру интерфейса и поведение кэшей, но не гарантируют достижение 30 FPS на конкретном устройстве.
