# Project Ember — отчёт автоматических headless-тестов

- Дата запуска: 2026-12-03 02:57:48
- Движок: Godot 4.7.2-stable (official)
- Режим: `--headless --script`; сцена не загружалась
- Игровые скрипты в рамках этой тестовой задачи не изменялись

## Сводка

| Результат | Количество |
|---|---:|
| PASS | 22 |
| FAIL | 1 |
| SKIP | 1 |

## Результаты проверок

### Детерминизм / kingdoms SHA-256 — PASS

SHA-256 совпадает: 08427cfd45ad5d068196d94f3a99dd824f62a0031a915cd02effbd7d2ff3a66f

### Детерминизм / cities SHA-256 — PASS

SHA-256 совпадает: cc3489acc838a342922648b21539e04b653a6453c0af2a19cab3f9fee967cd02

### Детерминизм / armies SHA-256 — PASS

SHA-256 совпадает: 63b96a4c7897e57f9cf22379b74d6f187295e63b835e244d182677eed26ff95e

### Детерминизм / общий результат — PASS

Оба прогона достигли turn=51.

### Сохранение/загрузка / одинаковое исходное состояние — PASS

Обе кампании достигли turn=6.

### Сохранение/загрузка / запись файла — PASS

save_campaign() вернул true.

### Сохранение/загрузка / чтение файла — PASS

load_campaign() вернул true.

### Сохранение/загрузка / состояние после загрузки — FAIL

До загрузки: fd9ddd57406f4ed2918f61b41f4a304f0c51d0650876dcc8bea0145c2fa2500f; после загрузки: 6a03af79802777b384cd5e405284ee7bbba7564490e27c01aa8547850fc68aba; отличающиеся поля: kingdoms; первые различия: kingdoms[0]/hero/live_world_progression: появилось после загрузки | kingdoms[0]/target_kingdom_id: -99 -> 0 | kingdoms[0]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[1]/hero/live_world_progression: появилось после загрузки | kingdoms[1]/target_kingdom_id: -99 -> 0 | kingdoms[1]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[2]/hero/live_world_progression: появилось после загрузки | kingdoms[2]/target_kingdom_id: -99 -> 0 | kingdoms[2]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[3]/hero/live_world_progression: появилось после загрузки | kingdoms[3]/target_kingdom_id: -99 -> 0 | kingdoms[3]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[4]/hero/live_world_progression: появилось после загрузки | kingdoms[4]/target_kingdom_id: -99 -> 0 | kingdoms[4]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[5]/hero/live_world_progression: появилось после загрузки | kingdoms[5]/target_kingdom_id: -99 -> 0 | kingdoms[5]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[6]/hero/live_world_progression: появилось после загрузки | kingdoms[6]/target_kingdom_id: -99 -> 0 | kingdoms[6]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[7]/hero/live_world_progression: появилось после загрузки | kingdoms[7]/target_kingdom_id: -99 -> 0 | kingdoms[7]/random_event_army_speed_modifier: появилось после загрузки | kingdoms[8]/hero/live_world_progression: появилось после загрузки | kingdoms[8]/target_kingdom_id: -99 -> 0 | kingdoms[8]/random_event_army_speed_modifier: появилось после загрузки

**Минимальное воспроизведение:**

```text
Seed 314159; advance_campaign_turn() 5 раз; save_campaign(); загрузить новый CampaignState через load_campaign(); сравнить CAMPAIGN_DIGEST_FIELDS.
```

### Сохранение/загрузка / идентичное продолжение — PASS

Обе ветки достигли turn=11; SHA-256 игрового состояния совпадает. При сравнении учтено, что отсутствующий random_event_army_speed_modifier эквивалентен его нейтральному значению 0.0.

### Старые тестовые сохранения — SKIP

В проекте не найдено файлов тестовых сохранений. Проверять нечего; сканирование tests/fixtures и tests/ завершено.

### Граница / пустой мир — PASS

Симуляция должна содержать ровно десять держав.

### Граница / пустой список ИИ — PASS

ИИ вернул пустой список событий.

### Граница / одна держава — PASS

Одна держава обработана; событий: 1.

### Граница / город без построек — PASS

Город с пустыми buildings/building_levels/build_queue обработан; базовый доход рассчитан: { "food": 2, "gold": 4, "production": 4 }.

### Граница / армия без цели — PASS

Армия сохранена без действительной военной цели.

### Граница / население 0 — PASS

После normalize_kingdom население=1.

### Граница / население -5 — PASS

После normalize_kingdom население=1.

### Потоки / синхронный контрольный ход — PASS

Синхронный ход завершён.

### Потоки / завершение фоновой задачи — PASS

WorkerThreadPool завершил задачу за 50 мс.

### Потоки / результат фоновой симуляции — PASS

Worker вернул корректный пакет состояния.

### Потоки / эквивалентность полного состояния — PASS

SHA-256 синхронного и фонового состояния совпадает: 50f7e4aa5414dd044a9ec2515e52687bca258ed85fbb1b44107e440bc68005c2.

### Потоки / kingdoms — PASS

Категория идентична.

### Потоки / cities — PASS

Категория идентична.

### Потоки / armies — PASS

Категория идентична.

## Интерпретация

Обнаружено 1 неуспешных проверок. Игровой код не изменялся; причины и минимальные шаги воспроизведения приведены выше.

### Подтверждённое расхождение сохранения

При загрузке CampaignState вызывает KingdomAIScript.normalize_kingdom(). В тестовом сохранении у державы без цели target_kingdom_id равен -99; после нормализации он становится 0. Поле используется как признак цели, поэтому это изменение состояния, а не только преобразование int/float. В тех же записях загрузчик добавляет отсутствующие поля live_world_progression и random_event_army_speed_modifier со значениями по умолчанию.

Целые и дробные числа с одинаковым значением при сравнении хешей считаются равными. Поэтому найденный FAIL нельзя объяснить только JSON-преобразованием 0 в 0.0.
Пропущенные проверки не засчитываются как успешные. Для старых тестовых сохранений это означает, что файлы-кандидаты не обнаружены либо формат не распознан.

## Запуск

```bash
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/qa/run_headless_simulation_regression_suite.sh
```
