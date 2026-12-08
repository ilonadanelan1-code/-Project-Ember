# Project Ember — отчёт автоматических headless-тестов

- Дата запуска: 2026-12-03 03:58:32
- Движок: Godot 4.7.2-stable (official)
- Режим: `--headless --script`; сцена не загружалась
- Игровые скрипты в рамках этой тестовой задачи не изменялись

## Сводка

| Результат | Количество |
|---|---:|
| PASS | 4 |
| FAIL | 1 |
| SKIP | 0 |

## Результаты проверок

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

## Интерпретация

Обнаружено 1 неуспешных проверок. Игровой код не изменялся; причины и минимальные шаги воспроизведения приведены выше.

### Подтверждённое расхождение сохранения

При загрузке CampaignState вызывает KingdomAIScript.normalize_kingdom(). В тестовом сохранении у державы без цели target_kingdom_id равен -99; после нормализации он становится 0. Поле используется как признак цели, поэтому это изменение состояния, а не только преобразование int/float. В тех же записях загрузчик добавляет отсутствующие поля live_world_progression и random_event_army_speed_modifier со значениями по умолчанию.

Целые и дробные числа с одинаковым значением при сравнении хешей считаются равными. Поэтому найденный FAIL нельзя объяснить только JSON-преобразованием 0 в 0.0.

## Запуск

```bash
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/qa/run_headless_simulation_regression_suite.sh
```
