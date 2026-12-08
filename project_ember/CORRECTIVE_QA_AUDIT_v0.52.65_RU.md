# Project Ember v0.52.65 — Corrective QA Pass 47

Дата: 8 декабря 2026 г.  
Движок: Godot 4.7.2 Stable (`4.7.2.stable.official.ed1daf0bf`)  
Платформа проекта: Android, landscape, GL Compatibility  
Базовый архив: `Project-Ember-v0.52.64-Corrective-QA-Pass46.zip`

## 1. Результат прохода

**130 PASS / 0 FAIL** в трёх завершившихся адресных runtime-процессах. Дополнительно: статическая проверка проекта **532/532**, Android input/lifecycle static validation **65/65**.

Pass47 исправляет учёт хода автосохранения Live World при асинхронной записи уже отделённого снимка. Пока файл записывается, автономная симуляция может продолжать переходить на следующие ходы. Раньше успешное завершение IO безусловно обнуляло `_turns_since_save`, даже если после снимка уже прошло несколько ходов.

## 2. Найденный дефект

Файл: `scripts/live_world.gd`.

Порядок событий до исправления:
1. На ходу N создавался detached snapshot и запускался асинхронный copy/IO pipeline.
2. После завершения snapshot worker симуляция могла продолжать двигать мир, пока отдельный worker записывал уже скопированный payload на диск.
3. При успешном завершении `_complete_live_world_save_task()` выставлял `_turns_since_save = 0`.

Из-за этого ходы N+1…N+k, произошедшие после snapshot, не учитывались при планировании следующего автосохранения. Например, если снимок соответствовал ходу 10, а запись завершилась на ходу 19, девять уже совершённых ходов терялись из счётчика; следующее сохранение могло быть отложено ещё на полный десятиходовый интервал.

## 3. Исправление

В `scripts/live_world.gd`:
- Добавлено `_save_snapshot_turn_number`, фиксирующее `CampaignState.turn_number` при постановке snapshot-задачи.
- Добавлена чистая функция `_get_turns_since_saved_snapshot(current_turn, snapshot_turn)`. Она возвращает ноль для отсутствующего/некорректного маркера или при уменьшении номера хода; иначе возвращает разницу, ограниченную `AUTOSAVE_TURN_INTERVAL`.
- После успешной записи счётчик теперь восстанавливается из разницы между текущим номером хода и номером хода, представленного записанным snapshot.
- Маркер сбрасывается после успешного завершения, а также на всех ошибочных путях подготовки и запуска IO/записи. Существующий retry-путь при ошибке остаётся активным.
- Если во время записи был запрошен ещё один snapshot, механизм `_save_pending_after_current` продолжает ставить свежий снимок после завершения предыдущего.

Изменение не вмешивается в симуляцию, скорость хода, порядок применения игровых эффектов, worker ownership или формат сохранения.

## 4. Регрессионный тест

Добавлены:
- `tests/live_world_autosave_cadence_smoke_test.gd`
- `tests/live_world_autosave_cadence_smoke_test.tscn`

Проверяются семь случаев:
- запись завершилась на том же ходу, что и snapshot;
- один ход прошёл во время IO;
- девять ходов прошли во время IO;
- десятиходовый порог достигнут во время IO;
- разница больше одного интервала ограничена одним интервалом;
- текущий номер хода меньше snapshot-маркера;
- snapshot-маркер отсутствует.

Результат: **7 PASS / 0 FAIL**, код завершения 0.

## 5. Остальные проверки

| Процесс | Результат | Код завершения |
|---|---:|---:|
| Live World autosave cadence | 7/7 | 0 |
| Live World simulation scene | 46/46 | 0 |
| Save/load validation | 77/77 | 0 |
| **Итого завершённых runtime-процессов** | **130/130** | **0** |
| Static validation | 532/532 | 0 |
| Android input/lifecycle static | 65/65 | 0 |

Android Release Readiness: тест вывел **31 PASS / 0 FAIL** и итоговую строку `SMOKE TEST: 31 checks passed`, однако процесс не вернул управление в пределах лимита выполнения инструмента во время teardown. Поэтому он **не включён** в 130 завершённых runtime-проверок; успешный код завершения для него не заявляется.

## 6. Предупреждения при завершении тестов

- Live World simulation smoke test: 6 ObjectDB instances и 2 resources still in use — то же предупреждение, что отмечалось в Pass46.
- Save/load validation: 4 ObjectDB instances и 2 resources still in use — то же предупреждение, что отмечалось в Pass46.
- Autosave cadence scene test: 4 ObjectDB instances и 2 resources still in use при завершении autoload-окружения; все семь проверок пройдены, код выхода 0.
- Android Release Readiness: все 31 assertion выведены как PASS, но teardown не завершился в допустимом окне; результат не засчитывается как полностью завершившийся процесс.

## 7. Версионирование и совместимость

- Application version: `0.52.65`.
- Android `versionName`: `0.52.65`.
- Android `versionCode`: `52065` — перед публикацией сверить с историей Play Console.
- Export preset APK path: `build/Project-Ember-v0.52.65-arm64.apk`.
- Campaign `SAVE_VERSION = 1`.
- Live World `SAVE_VERSION = 1`.
- Экономические, боевые, популяционные и AI balance formulas не изменялись.
- APK не экспортировался; доступность Android build-tools в этом проходе отдельно не перепроверялась.

## 8. Не выполнялось

- Полный проектный GDScript parser и полный smoke suite.
- Длительная автономная симуляция Live World.
- APK export и физический Android-device тест.

## 9. Объём кода

Подсчёт выполнен по физическим файлам `.gd`, исключая `.godot` и `.git`. «Непустые строки без комментариев» исключают пустые строки и строки, целиком начинающиеся с `#`.

| Область | Файлов | Непустых строк без комментариев | Физических строк |
|---|---:|---:|---:|
| Производственный код `scripts/` | 90 | **44 203** | 49 750 |
| Весь проектный GDScript | 247 | **65 455** | 73 785 |

## 10. Изменённые файлы

- `scripts/live_world.gd` — маркер номера хода снимка и восстановление счётчика после успешного асинхронного IO.
- `tests/live_world_autosave_cadence_smoke_test.gd` и `.tscn` — семь регрессионных проверок.
- `tools/qa/static_validate.py` — три статических контракта для snapshot turn marker, cadence accounting и regression coverage.
- `project.godot`, `export_presets.cfg`, `tests/android_release_readiness_smoke_test.gd`, `VERSION.txt` — версия 0.52.65 / versionCode 52065.
- `CHANGELOG.md`, `BUILD_INFO.txt`, `reports/pass47/` — документация и отчёты.
