# Project Ember — исправления баланса

Основа: Project Ember v0.52.18, Godot 4.7.2 Stable.

## Что изменено

- Основание AI-города теперь проверяет общий лимит городов и застав.
- Регулярный доход от золота плавно снижается после мягкого порога и прекращается на жёсткой границе.
- Войны получают принудительное перемирие по истощению или максимальному возрасту; старый минимальный срок дальних войн Live World сохранён.

Полный список файлов, констант, ограничений и рисков: `reports/BALANCE_FIXES_REPORT_RU.md`.
Результаты headless-проверок и логи: `reports/BALANCE_FIXES_TEST_RESULTS_RU.txt` и `reports/balance_fix_logs/`.

## Запуск тестов на headless-версии Godot

Из корневой папки проекта:

```bash
godot --headless --path . --script tests/balance_ai_settlement_cap_smoke_test.gd
godot --headless --path . --script tests/balance_treasury_soft_cap_smoke_test.gd
godot --headless --path . --script tests/balance_forced_truce_smoke_test.gd
```

Регрессионные тесты:

```bash
godot --headless --path . --script tests/live_world_diplomacy_smoke_test.gd
godot --headless --path . --script tests/settlement_economy_smoke_test.gd
godot --headless --path . --script tests/diplomacy_smoke_test.gd
godot --headless --path . --script tests/campaign_determinism_100_turns_smoke_test.gd
godot --headless --path . --script tests/save_load_validation_smoke_test.gd
```

## Результат последней проверки

- Новые тесты: 39 PASS.
- Регрессии: 214 PASS.
- Всего: 253 PASS, 0 FAIL.
- GDScript parser: 209 проверено, 0 ошибок.
- `SAVE_VERSION`: 1.

Headless-проверки выполнены на Godot 4.7.2 Stable под Linux. Это не заменяет тестирование сборки на физическом Android.
