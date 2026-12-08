# Изменённые файлы — v0.52.17

В архиве Changed-Files содержится полное содержимое 13 исходных файлов, сохраняющее относительные пути проекта.

| Файл | Суть изменения |
|---|---|
| `scripts/touch_gesture_router.gd` | canceled events, завершение drag перед pinch, очистка при app pause/focus out, учёт UI пальцев. |
| `scripts/bottom_sheet.gd` | touch ID и сброс жеста при отмене/паузе. |
| `scripts/combat_test.gd` | защита camera pan от UI multitouch, отмена selection/marquee, Android Back, lifecycle pause, PerfOverlay UI registration. |
| `scripts/strategy_map.gd` | Back stack panels, lifecycle save + de-duplication, PerfOverlay UI registration, ellipsis. |
| `scripts/live_world.gd` | SafeAreaContainer, Back stack, pause/save/worker flush, button hit sizes, focus state. |
| `scripts/safe_area_container.gd` | orientation/resume safe-area refresh. |
| `scripts/settings_panel.gd` | transparent modal input shield, 48dp controls, pause ownership release. |
| `scripts/confirm_dialog.gd` | transparent modal input shield, focus/ellipsis, hold cancellation on pause/focus loss. |
| `scripts/perf_overlay.gd` | focus/touch target properties, control getter for input-router exclusion. |
| `scripts/toast_manager.gd` | badge/card hit behavior, no focus, ellipsis, badge placement, 48dp settings controls. |
| `scripts/live_world_notification_catalog.gd` | 48dp notification badge and settings panel dimensions. |
| `tests/touch_gesture_router_smoke_test.gd` | regression tests: drag→pinch, mixed UI/world multitouch, canceled touch and reset tap. |
| `tools/qa/android_input_lifecycle_validate.py` | new static Android input/UI/lifecycle contract validation. |

`project.godot`, save schemas, visuals and `scripts/live_world_cached_map_layer.gd` are unchanged. Metadata/report files live in the full project archive.
