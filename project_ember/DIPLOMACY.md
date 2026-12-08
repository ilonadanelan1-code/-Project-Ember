# Project Ember — Diplomacy & AI Kingdoms

**Версия реализации:** v0.29.0  
**Целевая среда:** Godot 4.7.2 / GL Compatibility / Android landscape  
**Основа:** v0.28.0 — Faction Founding & Kingdom Identity  
**Схема сохранения:** `SAVE_VERSION = 1`, без повышения.

## 1. Цель и фраза для игрока

Девять королевств должны быть политическими соседями, а не только наборами городов и армий: у каждого есть характер, отношения, договоры и причины воевать или заключать мир.

**Фраза для игрока:** «У каждого соседа свой характер: торгуй, заключай союзы, требуй дань или готовься к войне».

## 2. Что берём из Age of Wonders 4 и что меняем

Берём принцип отношений между державами, разные дипломатические склонности, договоры, вассалитет, переговоры о мире и усталость от войны. Вместо сложной дипломатической симуляции используется небольшая детерминированная модель весов. Нет мультиплеера, переговорных деревьев на десятки пунктов и отдельной дипломатической валюты.

## 3. Правила механики

1. Идентификаторы девяти ИИ-королевств остаются `0..8`. Игрок использует дипломатический ID `-1`. Новые ID армий и королевств не вводятся.
2. Для каждой пары создаётся одна запись с каноническим ключом `lower_id:higher_id`. При девяти ИИ существует 45 отношений: девять пар «игрок — ИИ» и 36 пар «ИИ — ИИ».
3. Отношение измеряется от `-100` до `+100`. Оно не является договором: высокое отношение само по себе не создаёт союз, а низкое не объявляет войну без проверки характера и условий.
4. Характер ИИ определяется стабильным ID королевства. Порядок: `0 aggressor`, `1 merchant`, `2 isolationist`, `3 honorable`, `4 expansionist`, `5 merchant`, `6 honorable`, `7 aggressor`, `8 isolationist`.
5. Начальные отношения игрока: завоеватель `-14`, торговец `+18`, изоляционист `-2`, хранитель клятв `+15`, покоритель рубежей `-8`.
6. Начальные отношения ИИ–ИИ генерируются из `world_seed` и пары ID в диапазоне `-15..+15`; одинаковый характер даёт `+8`, наличие завоевателя в паре — `-7`, итог ограничивается диапазоном `-30..+30`.
7. В мирное время характер влияет на медленный дрейф отношения раз в три хода: завоеватель `-2`, торговец `+1`, изоляционист `0`, хранитель клятв `+1`, покоритель рубежей `-1`.
8. Пограничное напряжение возникает, если ближайший источник игрока (армия или город) находится не дальше четырёх гексов от города агрессивной/экспансионистской державы. Раз в пять ходов отношение снижается на `1`; при расстоянии `0..2` — на `2`. Между ИИ действует аналогичное правило, если хотя бы один сосед имеет воинственный характер.
9. Завоеватель или покоритель рубежей может объявить игроку войну при отношении `-55` или ниже, если нет активного перемирия и наступил его детерминированный ход проверки (`turn % 4 == kingdom_id % 4`). При объявлении отношение дополнительно снижается на `8`.
10. Между ИИ война возможна при отношении `-60` или ниже, если хотя бы один участник — завоеватель или покоритель рубежей и наступил ход проверки пары (`turn % 4 == (first_id + second_id) % 4`). При объявлении отношение снижается на `8`.
11. Объявление войны игроком снижает отношение на `35`. Нападение на армию в мирное время автоматически объявляет войну и сохраняет причину `battle_provocation`. Победа игрока в таком сражении дополнительно снижает отношение на `6`, поражение — на `2`.
12. Договоры имеют фиксированный ID: `peace`, `war`, `trade`, `alliance`, `tribute`, `vassal`. Торговля действует шесть ходов, союз — восемь, дань — пять, вассалитет — десять. Мир и война бессрочны до нового дипломатического решения. После заключения мира после войны действует отдельное перемирие на четыре хода.
13. Торговый договор и союз дают обеим сторонам `+2` золота за ход. Дань и вассалитет переводят верховной державе до `3` золота за ход, но казна плательщика не может уйти ниже нуля. Всё начисляется через существующие казны городов, без нового ресурса.
14. Игрок может предложить торговлю, союз или мир; потребовать дань или вассалитет; объявить войну. Торговля доступна в мирное время, союз — при действующем торговом договоре и отношении не ниже `35`, дань — при мире и преимуществе армии не менее `15%`, вассалитет — при преимуществе не менее `65%` и ослабленном/недоверчивом сопернике.
15. Если переговоры приняты, отношение увеличивается: торговля `+8`, союз `+12`, мир `+15`. Отклонённое предложение игрока снижает отношение на `3`. Отклонение предложения ИИ игроком снижает отношение на `2`.
16. Каждый ход войны увеличивает усталость на `5`, максимум до `100`. ИИ может предложить мир при усталости от `35`, на чётном ходу и с учётом четырёхходового кулдауна предложений. Мир запускает четырёхходовое перемирие.
17. Войны ИИ–ИИ при усталости от `50` проходят периодическую проверку мира. Шанс зависит от усталости, отношения и миролюбия обоих характеров. При успехе действует перемирие на четыре хода и отношение улучшается на `8`.
18. ИИ предлагает торговлю, если он торговец или хранитель клятв, отношение не ниже `18`, а ход подходит под расписание. Союз может быть предложен после торговли при отношении `55+`. Предложение мира может поступить во время затяжной войны.
19. Не более четырёх входящих предложений одновременно; от одной державы — не более одного ожидающего предложения; повторное предложение от неё возможно не раньше чем через четыре хода. Срок жизни предложения — три хода.
20. Все результаты переговоров детерминированы комбинацией действия, ID державы, номера хода и seed мира. Одинаковое состояние кампании даёт одинаковый результат — без случайных перебросов при перезагрузке.
21. Армии ИИ выбирают целью только державу, с которой существует активный договор `war`. Мирные армии занимаются развитием и не приближаются к игроку как будто уже враждуют.
22. При завершении торгового, союзного, даннического или вассального договора запись возвращается к миру; отношение получает штраф `-5`. ID, армии, города и ресурсы держав при этом не меняются.

## 4. Таблицы данных

### Характеры

| ID | Название | Торговля | Союз | Мир | Дань | Вассалитет | Дрейф мира/3 хода |
|---|---|---:|---:|---:|---:|---:|---:|
| `aggressor` | Завоеватель | -8 | -12 | -3 | +4 | +8 | -2 |
| `merchant` | Торговец | +20 | +8 | +8 | -8 | -15 | +1 |
| `isolationist` | Изоляционист | -5 | -18 | +2 | -4 | -12 | 0 |
| `honorable` | Хранитель клятв | +8 | +18 | +15 | -10 | -18 | +1 |
| `expansionist` | Покоритель рубежей | 0 | -4 | -5 | +8 | +12 | -1 |

Числа в столбцах переговоров — вес характера, а не готовый процент.

### Распределение характеров

| ID ИИ | Характер | ID ИИ | Характер | ID ИИ | Характер |
|---:|---|---:|---|---:|---|
| 0 | Завоеватель | 3 | Хранитель клятв | 6 | Хранитель клятв |
| 1 | Торговец | 4 | Покоритель рубежей | 7 | Завоеватель |
| 2 | Изоляционист | 5 | Торговец | 8 | Изоляционист |

### Договоры

| ID | Срок | Эффект для казны | Условие завершения |
|---|---:|---|---|
| `peace` | Бессрочно | Нет | Объявление войны или новый договор |
| `war` | Бессрочно | Нет | Мирные переговоры |
| `trade` | 6 ходов | +2 золота/ход каждой стороне | Срок истёк или договор заменён |
| `alliance` | 8 ходов | +2 золота/ход каждой стороне | Срок истёк или договор заменён |
| `tribute` | 5 ходов | До 3 золота/ход плательщик → получатель | Срок истёк или договор заменён |
| `vassal` | 10 ходов | До 3 золота/ход вассал → сюзерен | Срок истёк или договор заменён |
| `truce` | 4 хода | Нельзя начинать бой с этой державой | `turn_number >= truce_until` |

### Изменения отношений

| Событие | Изменение |
|---|---:|
| Игрок объявил войну | -35 |
| Игрок атаковал в мирное время | -35 |
| Победа игрока в бою | -6 |
| Поражение игрока в бою | -2 |
| Принята торговля | +8 |
| Принят союз | +12 |
| Заключён мир | +15 |
| Игрок отклонил предложение ИИ | -2 |
| ИИ отклонил предложение игрока | -3 |
| Истечение временного договора | -5 |
| ИИ объявил войну из-за напряжения | -8 |
| Война ИИ–ИИ завершилась миром | +8 |

### Переговоры и ограничения

| Параметр | Значение |
|---|---:|
| Диапазон отношения | -100..+100 |
| Минимальный шанс | 5% |
| Максимальный шанс | 95% |
| Максимум предложений в очереди | 4 |
| Срок жизни предложения | 3 хода |
| Кулдаун нового предложения от той же державы | 4 хода |
| Пограничный радиус | 4 гекса |
| Пограничная проверка | Раз в 5 ходов |
| Усталость от войны | +5/ход, максимум 100 |
| Порог предложения мира игроку от ИИ | 35 усталости |
| Порог мира между ИИ | 50 усталости |

## 5. Формулы

Обозначения: `R` — отношение, `W` — усталость от войны `0..100`, `P` — сила армии игрока, `T` — сила армии цели, `q = P / max(1,T)`, `pressure = clamp((q - 1) × 20, -18, 25)`.

Сила армии рассчитывается по каждому бойцу:

`unit_power = damage × 1.8 + max_health × 0.12 + armor × 3 + veterancy_rank × 4`

`army_power = max(1, Σ(unit_power × current_health / max_health))`

| Действие | Сырая оценка до ограничения |
|---|---|
| Торговля | `45 + 0.35R + personality.trade` |
| Союз | `30 + 0.52R + personality.alliance + clamp((q - 1) × 8, -8, 10)` |
| Мир | `20 + 0.62W + 0.20R + clamp((q - 1) × 12, -12, 16) + personality.peace` |
| Дань | `22 + 0.18R + 1.35 × pressure + personality.tribute` |
| Вассалитет | `8 + 0.14R + 1.8 × pressure + 0.28W + personality.vassal` |

`chance = clamp(round(raw_score), 5, 95)`.

Пример торговли: игрок имеет отношение `R=18` к торговцу (`personality.trade=20`). Тогда оценка `45 + 6.3 + 20 = 71.3`, шанс округляется до `71%`.

Пример требования дани: отношение `R=10`, армия игрока сильнее на 50% (`q=1.5`, `pressure=10`), характер цели имеет `tribute=-8`. Оценка `22 + 1.8 + 13.5 - 8 = 29.3`, шанс `29%`.

ИИ–ИИ предлагает мир по формуле `clamp(round(25 + 0.55W + 0.12R + (peace_weight_a + peace_weight_b)/2), 5, 95)` при `W >= 50` и наступлении планового хода проверки.

Пограничный штраф: `-1` при расстоянии `3..4`, `-2` при расстоянии `0..2`, только для агрессивного/экспансионистского участника и только на назначенном пятом ходу.

## 6. Схема сохранения

Новые необязательные поля корневого JSON:

```json
{
  "diplomacy_relations": {
    "-1:0": {
      "relation": -14,
      "treaty": "peace",
      "treaty_until": 0,
      "war_exhaustion": 0,
      "overlord_id": -99,
      "war_reason": "none",
      "truce_until": 0,
      "last_offer_turn": 0,
      "last_change_turn": 1
    }
  },
  "pending_diplomacy_offers": []
}
```

В реальном сейве словарь содержит всю матрицу из 45 пар. Допустимые `war_reason`: `none`, `player_declaration`, `battle_provocation`, `border_tension`, `resolved`.

- `SAVE_VERSION` остаётся `1`.
- Для старого сейва без `diplomacy_relations` матрица строится заново детерминированно из существующего `world_seed` и ID девяти держав.
- Старый сейв без `pending_diplomacy_offers` получает пустой список.
- Неизвестные договоры заменяются на `peace`, отношение ограничивается `-100..+100`, неизвестные причины войны — на `none`.
- `last_diplomacy_events` — временные сообщения текущего сеанса и не сохраняются.
- Характеры ИИ вычисляются из стабильного `kingdom_id`, поэтому отдельные сохранённые ID или миграция не нужны.

## 7. UI на телефоне

1. В панели «Ещё → Королевства» у разведанных живых держав есть кнопка «Дипломатия».
2. Детальная панель показывает название и правителя, характер и его короткое описание, отношение `-100..+100`, название договора, срок, усталость от войны, причину войны и количество бойцов по последним сведениям.
3. Доступные действия показывают шанс принятия прямо на кнопке; под кнопкой — условие и последствие.
4. Входящие предложения ИИ появляются в верхней части панели королевств с крупными кнопками «Принять» и «Отклонить».
5. Неизвестная столица не раскрывает характер и сведения армии: дипломатическая панель открывается после разведки столицы.
6. Если армия игрока пытается атаковать вассала или державу под перемирием, интерфейс объясняет причину отказа.
7. Уведомление о приближении армии теперь показывается только для держав, с которыми идёт война, а не для мирных соседей.
8. Новая дипломатическая панель прокручивается; отдельные кнопки используют существующую мобильную систему UI Metrics и не требуют мелких целей касания.

## 8. Влияние на ИИ

- ИИ получает один из пяти характеров по ID державы.
- Все 45 пар отношений хранятся в матрице и обновляются один раз за ход.
- ИИ развивает города независимо от дипломатии; активная война влияет на выбор стратегической цели армии.
- Мирная армия не идёт к игроку. Военная армия выбирает ближайшую державу с активным `war`.
- Торговцы и хранители клятв чаще инициируют торговлю; завоеватели и покорители рубежей сильнее реагируют на близость границ.
- При истощении войны ИИ может предложить мир. Войны между ИИ тоже имеют автоматический механизм завершения.
- Ни одна модель не выполняется каждый кадр: все решения обрабатываются при смене хода.

## 9. Риски баланса и производительности

1. **Пограничная война может застать игрока врасплох.** Смягчение: предупреждения на карте, постепенное изменение отношения, порог `-55`, плановая проверка раз в четыре хода.
2. **Торговые договоры могут ускорить накопление золота.** Смягчение: только `+2` золота каждой стороне, договор ограничен шестью ходами; союз — восемью.
3. **Вассалитет может сделать казну ИИ слишком слабой.** Смягчение: выплата ограничена фактической казной и тремя золотыми за ход; длительность — десять ходов.
4. **ИИ может заключать слишком много договоров.** Смягчение: не более четырёх входящих предложений, один на державу, кулдаун четыре хода; расчёт только на стратегическом ходе.
5. **Проверка расстояний растёт с числом городов.** Сейчас всего 45 пар и малое количество городов; вычисления выполняются раз в ход. Если в будущем число держав значительно вырастет, потребуется кеш ближайших границ.

## 10. План внедрения

### G-01 — Отношения и характеры
- Каталог `diplomacy_catalog.gd`, 45 записей отношений, пять характеров, шкала отношения и отображение в панели держав.
- Не входит: магия, дипломатические ресурсы, мультиплеер, сложные переговорные диалоги.
- Проверка Android: открыть «Королевства», выбрать разведанную державу, сверить характер и отношение, сохранить и перезапустить.
- Автотесты: стартовая матрица, детерминированные пары, clamp старых значений, сохранение старого сейва.

### G-02 — Договоры и экономические последствия
- Торговля, союз, дань, вассалитет, сроки, выплаты из существующих казн и входящие предложения ИИ.
- Не входит: отдельная торговля товарами, маршруты караванов, пошлины и четвёртый ресурс.
- Проверка Android: заключить торговлю, завершить несколько ходов, увидеть `+2` золота, проверить истечение; потребовать дань у ослабленной державы.
- Автотесты: длительность договоров, ограничения казны, выплаты обеим сторонам, очередь предложений, валидация устаревшего предложения.

### G-03 — Войны, пограничное напряжение и мир
- Объявление войны, причина войны, автоматическая война из-за границы, движение армий только по войне, усталость войны и мир после истощения.
- Не входит: мирные конференции, капитуляции по провинциям, дипломатические победные очки.
- Проверка Android: начать войну, проверить движение ИИ, наблюдать усталость, принять мир и убедиться в четырёхходовом перемирии.
- Автотесты: переход договора `peace → war → peace`, AI–AI война и мир, запрет атаки во время перемирия и вассалитета, старые сейвы.

**Текущий пакет включает G-01, G-02 и G-03.** Все новые правила находятся в `scripts/diplomacy_catalog.gd`, вызовы — в `campaign_state.gd`, стратегическое поведение — в `kingdom_ai.gd`, мобильная панель — в `strategy_map.gd`.

## Быстрая проверка после установки

1. Создай новую кампанию и открой разведанную державу через «Ещё → Королевства → Дипломатия».
2. У торговца и хранителя клятв проверь положительное начальное отношение; у завоевателя — отрицательное.
3. Предложи торговлю, проверь отображённый шанс и результат. При принятии обе стороны должны получать `+2` золота за ход.
4. Войди в войну объявлением или атакой и проверь, что армия ИИ начинает движение только после объявления войны.
5. Во время войны проверь `+5` усталости за ход и предложение мира от ИИ после порога `35`.
6. Скопируй сохранение v0.28.0 в тестовую папку, загрузи его и убедись, что новая дипломатическая матрица создаётся без изменения номера схемы.

**Проверка в этой сборочной среде:** 162/162 статических QA-проверок пройдены. GDScript smoke-test включён как исходник, но не исполнялся. Godot 4.7.2 parser/import/runtime и Android touch/FPS тесты не выполнялись, потому что исполняемый файл Godot недоступен.

## v0.39 — Block 4: diplomatic behavior and relationship memory

The v0.39 extension keeps the existing 45-pair diplomacy matrix and `SAVE_VERSION = 1`. New state is optional and stored inside each existing pair record.

### Persistent relationship memory

- Each pair stores up to 12 recent diplomatic events with actor, target, turn, action, message, relation delta and resulting relation.
- Repeated identical action IDs in the same turn are idempotent and cannot apply a second relation change.
- Legacy pair records normalize to an empty history and safe defaults for all gift and statement fields.
- History is bounded per pair; it does not grow with campaign length.

### Personality reactions to actions

- Action reaction combines the target ruler's saved likes/dislikes with a small personality-specific response.
- The acting ruler's alignment, personality, leading affinity and strategic behavior tags are also included, so a ruler can like a generous gift but dislike the worldview of its sender.
- Reactions cover gifts, border/outpost expansion, declared wars, treaty breaches, allied support, coercion and keeping agreements.
- Reactions are applied through one deterministic function and the resulting delta is written to relationship history.
- A border claim caused by player expansion is recorded as a concrete diplomatic grievance rather than an unexplained periodic modifier.

### Gifts

| Gift | Cost | Base relation |
|---|---:|---:|
| Small | 25 gold | +4 |
| Generous | 50 gold | +8 |
| Royal | 90 gold | +12 |

- The target ruler's preferences and personality modify the base relation effect.
- A pair has a six-turn player-gift cooldown and a lifetime cap of 24 positive relation points gained from player gifts.
- Gifts are paid from player city treasuries; outpost reserves are not treated as spendable city gold.
- Merchant and honorable AI rulers may send a deterministic 20-gold gift when relations are friendly and their capital can afford it. AI gifts have a 12-turn cooldown and an 18-point lifetime relationship cap.
- AI gift gold is transferred to the player's capital and deducted from the sender's capital on the same campaign turn.

### Public diplomatic statements

- An AI ruler publicly declares friendship at relation `+65` or higher.
- It publicly names the player a rival at relation `-45` or lower.
- A statement is withdrawn or revised after the relation moves back across `+45` or `-25` respectively.
- Statements have a six-turn minimum interval and are stored in the pair record for the diplomacy panel.

### Mobile UI

- The diplomacy detail panel shows the current public position and the latest four relationship-history entries.
- Three gift actions show their cost, base relation effect, remaining cooldown or the lifetime cap.
- Existing diplomacy controls remain in the scrollable mobile panel; no new always-visible HUD row is added.

### Validation additions

- Tests cover personality/preference reaction, action idempotency, bounded history, lifetime gift caps, legacy normalization, public statements and AI-to-player gift transfers.


## v0.39 — Block 5: permanent affinity claims and containment coalitions

- Completed Arcane Conduits now create permanent, pair-specific diplomatic claims for nearby rival realms. Each claim preserves the source improvement, source cell and dominant affinity of the builder's saved ruler profile.
- A permanent claim is distinct from the existing eight-turn claims: it survives normal expiry, peace treaties and the use of another casus belli. Repeated checks of the same improvement cell are idempotent; separate sites remain separate sources.
- The existing Arcane Conduit remains the only province improvement tied to the ascension system. It retains its existing +2 arcane power/turn; no extra income or duplicate affinity bonus is introduced.
- Magical containment is no longer only a pressure score and a claim. AI rulers evaluate hostility, personality, ideological reaction to the leader's dominant affinity, relative army power, common allies and current war status.
- AI rulers that commit are stored as coalition members in the existing diplomatic pair records. When at least two members have enough combined power, qualifying members declare real wars with reason `victory_race` and join reason `containment_coalition`. The existing war-target selection then moves their armies against the magical leader.
- Player and legacy save data remain on `SAVE_VERSION = 1`. New claim source fields and coalition membership are optional pair-record fields with bounded normalization.
- Arcane Conduit counting is deduplicated by occupied hex across cities and outposts so a duplicated record cannot stack arcane power.


## v0.39 — Block 9: peace-time border threat assessment

The strategic planner now evaluates a nearby rival before the relationship becomes an active war. This is a warning and force-readiness calculation only; it does not change diplomatic treaties.

- A peace-time neighbor is considered only when the pair is still under `peace` and either relation is `-45` or lower or the neighbor holds an active incoming casus belli against the realm.
- The threat score combines relationship hostility, distance from the rival field army to the realm's cities/outposts, relative army strength and a bonus for an active incoming claim. The alert threshold is 55/100 and the maximum warning distance is eight hexes.
- Alliances, trade, tribute and vassal agreements are excluded from this warning path.
- A threatened kingdom may recruit when it has at least 25 gold in reserve, even before a formal war starts. Its army target is increased and an exposed weaker realm pauses new settlement expansion.
- Defensive warning does not change the treaty, consume a claim, declare war or create a movement destination. `select_war_target` still accepts only actual `war` treaties.
- The score and defensive posture are transient planner output. No campaign save fields, resource IDs or `SAVE_VERSION` changes are required.
- Regression coverage includes hostile and neutral neighbors, incoming claims, alliance exclusion, pre-war recruitment, expansion holds and the guarantee that a peace-time alert does not create an attack target.

## 11. Дополнительные правила автономного Live World

Эти правила включаются только вызовом `process_turn(..., autonomous_world = true)` из `LiveWorldSimulator`. Обычная кампания игрока продолжает использовать исходное локальное пограничное напряжение и прежние пороги.

| Параметр | Автономный Live World |
|---|---:|
| Радиус стратегического соперничества | 58 гексов между ближайшими городами |
| Характеры, создающие военное давление | `aggressor`, `expansionist` |
| Частота проверки соперничества | 4 хода |
| Порог претензии | отношение `<= -30` |
| Порог объявления войны | отношение `<= -48` |
| Одновременные войны на одну державу | не более 1 |
| Прирост усталости войны | +1/ход |
| Минимальная длительность войны | `clamp(distance × 3 + 12, 48, 180)` ходов |
| Перемирие после мира | существующее значение `TRUCE_DURATION` (4 хода) |

Военное давление рассчитывается детерминированно. Оно увеличивается при более агрессивном характере, меньшем расстоянии между державами и уже отрицательном отношении. После достижения порога создаётся стандартная претензия `border_encroachment`; претензия сама по себе не запускает войну без одновременного выполнения порога отношений, планового хода проверки, отсутствия перемирия и свободного военного фронта у обеих сторон.

После объявления войны стратегический ИИ выбирает только действительного противника по активному договору `war`. Если прямой ход не приближает армию к цели из-за воды или занятой клетки, `KingdomAI` использует поиск пути по проходимой суше. В поиск также передаются нейтральные точки, города и аванпосты как препятствия. Если проходимого маршрута нет, армия безопасно остаётся на месте.

Успешная осада не использует отдельную новую механику: город и гарнизон передаются через существующий `_capture_city_for_kingdom`. Если у обороняющейся державы не осталось городов, вызывается стандартная очистка договоров и устранение державы через `eliminate_kingdom`.

В записи пары отношений дополнительно сохраняются необязательные `war_started_turn` и `war_initial_distance`. Их отсутствие в старом сейве безопасно нормализуется; `SAVE_VERSION` остаётся `1`.



### Stage A validation

- Five deterministic seeds verify autonomous AI war onset by turn 120, one active front per realm, minimum war duration, eventual peace and post-war truce.
- A ten-realm observer simulation (seed `470046`) ran for 120 turns: the first AI war began on turn 57; both sides received the correct war target; the maximum number of simultaneous wars in the world was three.
- A separate AI-vs-AI route-and-conquest test begins at least eight hexes from an enemy capital and verifies movement through `KingdomAI.process_turns`, a victorious city siege with a structured casualty report, city transfer, cityless-realm elimination and treaty cleanup (11/11 assertions).
- A 401-turn full observer run was not certified in this QA pass; it exceeded the available test execution window.
