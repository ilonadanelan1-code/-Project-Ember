# Project Ember v0.52.80 — файлы финального аудита Pass62

## Подтверждённые production fixes

- `scripts/live_world_map_visual_catalog.gd` — легенда Live World размещается только в пределах safe viewport и не перекрывает панель навигации или ленту событий. Проверка мобильной геометрии: 40/40.
- `scripts/live_world.gd` — проверка слышимости аудиоячейки учитывает выход Live World / карты из SceneTree перед lifecycle flush, избегая обращения к уже вышедшему viewport.

## QA и тестовая инфраструктура

- `tests/audio_pool_concurrency_smoke_test.gd` — детерминированное повторное использование освобождённого audio voice: 10/10.
- `tests/campaign_setup_smoke_test.gd` — fixture проходит через реальную загрузку/сохранение CampaignState: 33/33.
- `tests/live_world_battle_panel_smoke_test.gd` — стартовые фоновые задачи завершаются; отчёт добавляется штатным `_enqueue_battle_report()`: 48/48.
- `tests/live_world_camera_performance_smoke_test.gd` — ожидание async TileSet, settling камеры и фактического LOD, без ослабления проверок: 129/129.
- `tests/live_world_information_panels_smoke_test.gd` — безопасное ожидание CampaignState startup: 52/52.
- `tests/live_world_layer_visuals_smoke_test.gd` — фикстура обновляет фактические runtime revision counters: 108/108.
- `tests/live_world_map_gestures_smoke_test.gd`, `tests/live_world_navigation_smoke_test.gd`, `tests/live_world_panel_layout_smoke_test.gd` — ожидание startup worker tasks, затем корректное освобождение сцены; все три повторных процесса завершились с кодом 0.
- `tests/performance_benchmark_smoke_test.gd`, `tests/rc3_ui_smoke_test.gd`, `tests/ui_metrics_smoke_test.gd`, `tests/mobile_readability_layout_smoke_test.gd` — исправлены устаревшие/недостаточные предпосылки проверки и синхронизированы ожидания UI.
- `tools/qa/run_smoke_tests.sh` — успешный процесс не требует фиксированного формата финальной строки; ошибки и ненулевой exit code остаются блокирующими.

## Отчётность и метаданные

- `project.godot`, `export_presets.cfg`, `tests/android_release_readiness_smoke_test.gd` — версия 0.52.80, Android versionCode 52080.
- `VERSION.txt`, `BUILD_INFO.txt`, `PACKAGE_INFO.txt`, `CHANGELOG.md` — синхронизированы на Pass62; устранено старое описание пакета v0.52.60/Pass42.
- `reports/final_audit/` — логи полного smoke-набора, целевых повторных тестов и статических валидаторов.
- Форматы сохранения не менялись: Campaign `SAVE_VERSION = 1`; Live World `SAVE_VERSION = 1`.

Полный проектный smoke-набор: 145 уникальных тестов подтверждены; 142 прошли в агрегированном запуске, ещё 3 теста жизненного цикла отдельно перезапущены после исправления их startup-wait фикстур и все завершились с кодом 0. Подробности и остаточные ObjectDB/resource teardown warnings указаны в `CORRECTIVE_QA_AUDIT_v0.52.80_RU.md`.
