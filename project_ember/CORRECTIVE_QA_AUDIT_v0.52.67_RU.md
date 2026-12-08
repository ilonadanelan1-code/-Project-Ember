# Project Ember v0.52.67 — Corrective QA Pass 49

Дата: 8 декабря 2026 года  
Движок фокусных проверок: Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)

## Итог

- **375 PASS / 0 FAIL** в 13 завершённых runtime-процессах.
- Dependency-free static QA: **535/535**.
- Android input/lifecycle static QA: **65/65**.
- Android Release Readiness scene: **31/31**.
- Изменён один производственный файл: `scripts/kingdom_ai.gd`.
- Добавлен один runtime-регрессионный тест: `tests/ai_army_defender_single_battle_per_turn_smoke_test.gd`.
- Дополнен `tools/qa/static_validate.py`; обновлены версия приложения, Android export preset, release-readiness test, `VERSION.txt` и `CHANGELOG.md`.
- Campaign `SAVE_VERSION = 1`; Live World `SAVE_VERSION = 1`.

## Подтверждённый дефект

`EmberKingdomAI._move_army()` уже блокировал повторное участие текущей армии в полевом бою по `last_field_battle_turn`. Однако при выборе цели проверялся только маркер наступающей державы. В ветке `war_target_kind == "army"` не проверялось, участвовал ли защитник в полевом бою в этом же ходу.

Воспроизведение на трёх державах:

1. Первая армия вступает в бой с защитником.
2. `_mark_field_battle_for_turn()` выставляет одинаковый `last_field_battle_turn` обеим сторонам.
3. Вторая армия с действующим военным приказом на того же защитника вызывается позже в том же ходу.
4. До исправления второй бой тоже разрешался: появлялся второй боевой отчёт, и обе армии получали дополнительные потери.

Baseline-лог сохранён в `reports/pass49/defender_single_battle_baseline_reproduction.log`: **3 FAIL / 10 checks** на исходном v0.52.66. Провалены проверки отсутствия второго отчёта и неизменности сил после заблокированного боя.

## Исправление

В `scripts/kingdom_ai.gd`, в ветке столкновения с целевой полевой армией:

- Сначала остаётся существующая обработка пустой армии защитника: уничтоженная армия по-прежнему очищает устаревшие приказы.
- Если у живого защитника `last_field_battle_turn` совпадает с текущим ходом, второй бой не запускается.
- Наступающая армия получает статус `engaging` и понятную причину ожидания.
- Ни одна сторона не получает повторные потери; второй атакующий не получает ложную отметку о завершённом бое.
- В следующем ходу отметка уже не блокирует бой, и армия может атаковать цель штатно.

Никакие поля сохранения не добавлялись. Используется уже существующий `last_field_battle_turn`; схема сохранений осталась прежней.

## Новый регрессионный тест

`tests/ai_army_defender_single_battle_per_turn_smoke_test.gd`:

1. Создаёт одного защитника и двух соседних атакующих на проверенных сухопутных клетках.
2. Проверяет, что первый бой действительно состоялся и оставил защитнику армию.
3. Проверяет блокировку второго боя в том же ходу.
4. Проверяет неизменность обеих армий и числа боевых отчётов после отказа.
5. Проверяет, что ожидающий атакующий не получает отметку о состоявшемся бое.
6. Проверяет, что на следующем ходу бой разрешается.

Результат после исправления: **12 PASS / 0 FAIL**, exit code 0. Финальный лог теста не содержит предупреждений или ошибок движка.

## Фокусные runtime-проверки

| Процесс | PASS | FAIL | Exit |
|---|---:|---:|---:|
| `ai_army_defender_single_battle_per_turn_smoke_test` | 12 | 0 | 0 |
| `kingdom_field_battle_turn_lock_smoke_test` | 11 | 0 | 0 |
| `ai_army_war_order_lifecycle_smoke_test` | 109 | 0 | 0 |
| `ai_army_movement_recovery_smoke_test` | 20 | 0 | 0 |
| `ai_army_route_target_revalidation_smoke_test` | 7 | 0 | 0 |
| `ai_army_multi_chokepoint_contention_smoke_test` | 8 | 0 | 0 |
| `ai_simultaneous_settlement_capture_army_split_smoke_test` | 20 | 0 | 0 |
| `live_world_ai_conquest_smoke_test` | 25 | 0 | 0 |
| `campaign_capture_war_order_remap_smoke_test` | 21 | 0 | 0 |
| `ai_army_multi_chokepoint_fairness_smoke_test` | 57 | 0 | 0 |
| `strategic_ai_smoke_test` | 51 | 0 | 0 |
| `campaign_determinism_100_turns_smoke_test` | 3 | 0 | 0 |
| `android_release_readiness_smoke_test.tscn` | 31 | 0 | 0 |
| **Всего** | **375** | **0** | **13 процессов завершены** |

Отдельный teardown warning остаётся в `campaign_determinism_100_turns_smoke_test`: 4 ObjectDB instances и 2 ресурса still in use при завершении. Все три утверждения теста проходят, процесс завершается с кодом 0. Этот warning не относится к новой логике блокировки боя.

## Статические проверки

- `tools/qa/static_validate.py`: **535/535**.
- `tools/qa/android_input_lifecycle_validate.py`: **65/65**.
- В static QA добавлена проверка наличия defender-side guard и регрессионных утверждений нового теста.
- `py_compile` для обоих QA-валидаторов: успешно.
- Editor `.godot` cache удалён из релизного дерева и не включён в архив.

## Версионирование и совместимость

- Application version: `0.52.67`.
- Android `versionName`: `0.52.67`.
- Android `versionCode`: `52067` (перед публикацией сверить с историей Play Console).
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Экономические, боевые, популяционные и балансные формулы не изменялись.

Android Release Readiness проверил согласованность проекта и export preset, ресурсы стартовой сцены, Android ARM64-конфигурацию, права и диагностический журнал. Это не является доказательством успешной APK-сборки.

## Подсчёт кода

Подсчёт исключает `.godot`, `.git`, `__pycache__` и `.pyc`. «Рабочие строки» — непустые строки, не состоящие целиком из комментариев.

| Область | Файлы | Рабочие строки | Физические строки |
|---|---:|---:|---:|
| Производственный `scripts/` | 90 | **44 228** | 49 789 |
| Все GDScript проекта | 249 | 65 704 | 74 078 |
| Все исходные файлы проекта | 2 776 | — | — |

## Не выполнялось / ограничения

- Полный проектный GDScript parser и полный smoke suite не запускались.
- Длительная автономная Live World симуляция на сотни ходов не выполнялась; 100-ходовой deterministic test относится к CampaignState.
- APK не экспортировался: Godot editor import сообщает, что Android `build-tools` недоступны.
- Физический Android-телефон не тестировался.

Архив содержит полный исходный проект, а не APK. Перед публикацией необходимо сверить Android `versionCode` с Play Console.
