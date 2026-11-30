# Project Ember — Design Document

## Current release constraints — v0.45-rc1

- Current gameplay baseline: v0.45-rc1, Commander Integration Stages 1–4, is already present on `main` at commit `94f673d53719f38d0ac5b5570d75f019e7ab9579`. PR #32 is a documentation-only follow-up; it does not carry the gameplay integration.
- Engine target: Godot 4.7.2 stable, GL Compatibility, Android landscape. The user has confirmed that this v0.45-rc1 package launches and runs on the target phone; detailed device-specific performance measurements are not implied by that confirmation.
- Campaign saves remain at `SAVE_VERSION = 1`. New persistent fields must remain optional and legacy records must receive safe defaults. Stable unit, building, resource, faction and hero IDs must not be changed casually.
- Pixel art is the production visual direction. Strategic terrain uses authored hex-tile atlases; tactical terrain, troops, cavalry and commanders use pixel-art textures and animated sprite strips with nearest-neighbour filtering. Polygon/primitive soldiers are not an acceptable fallback. See `ART_BIBLE.md`, `SPRITE_ART_POLICY.md` and `TINY_SWORDS_INTEGRATION.md`.
- Mobile controls must respect safe areas, remain readable at phone aspect ratios and use touch targets of at least 48 dp. The start flow supports Continue/New Campaign, world-size and difficulty selection, faction founding and the first-run tutorial.
- Performance remains a release constraint: avoid per-hex nodes, per-frame full-world scans, unnecessary scene nodes and expensive rendering features.
- City capture, garrisons, sieges, realm elimination, campaign victory/defeat, manual tactical battles and deterministic field auto-battles are implemented. Their regression paths must remain intact when combat or campaign changes are made.
- Hero abilities are feature-gated and remain disabled by default. When enabled, player and enemy commanders use the shared ability rules; the default-off path and legacy Rally behavior must remain compatible.
- Godot 4.7.2 import/parser, smoke tests, B2 regression runners, tactical-vs-auto comparison, campaign simulations, static/visual validation and package checks are technical gates. Android testing remains a separate acceptance layer.

## High concept

Project Ember is a fantasy 4X strategy game with a persistent hex-map campaign and real-time tactical battles. The player develops a kingdom, manages cities and armies, explores a procedural world, commands heroes, negotiates with rival realms and captures territory. The art direction is illustrated pixel-art fantasy rather than low-poly or primitive 3D character art.

The intended feel combines strategic expansion and hero progression with direct control over battlefield groups. References are for broad design direction only; the project keeps its own rules, interfaces and visual identity.

## Core pillars

1. **Campaign consequence:** cities, armies, heroes, losses, loot, diplomacy and battle outcomes persist in the wider campaign.
2. **Readable pixel-art presentation:** terrain, unit roles, faction identity, status effects and commander actions are legible at phone scale.
3. **Tactical control:** orders, formations, target selection, terrain effects and ability use communicate clearly during real-time combat.
4. **Meaningful commanders and heroes:** commanders are full combat participants; their progression and active abilities affect both campaign and battle.
5. **A living procedural world:** rival kingdoms expand, develop economies, form treaties, wage wars, defend cities and contest neutral locations.
6. **Mobile-first stability:** controls, safe areas, performance and save compatibility are treated as core system constraints.

## Core loop

Choose a faction and world settings → explore the hex map → found and develop cities → recruit and improve armies → assign heroes and commanders → expand through diplomacy or war → fight manually or resolve eligible field battles automatically → capture cities and apply survivors, losses, rewards and progression → pursue a campaign victory condition or face defeat.

## Major systems

### Strategic map and kingdoms

The campaign uses a hex-based overworld with terrain movement, fog of war, settlements, territorial influence, roads, neutral locations, world events and nine AI kingdoms. World size and difficulty affect map bounds, starting conditions and AI economy. Kingdom AI manages cities, armies, recruitment, expansion, garrisons, diplomacy, war targets and sieges.

### Cities, economy and conquest

Cities maintain independent population, food, gold, production, buildings, province improvements, recruitment queues and garrisons. The player can defeat an opposing field army, assault its separate city garrison and capture the city. Garrisons remain distinct from field armies; sieges can be resolved automatically or through a tactical defense battle. Defeated AI realms are eliminated through the conquest system.

### Armies and units

Player armies have independent unit rosters and strategic positions. The recruitable battlefield roles are melee/swordsmen, ranged/archers, spears and cavalry. Role IDs and shared catalog data connect recruitment, saves, forecasts and tactical combat. The ordinary army capacity remains 24 troops; commanders are tracked separately. Veterancy, army upgrades, hero assignments, equipment and deterministic loot are part of campaign progression.

### Tactical combat and automatic resolution

Manual battles run in the production tactical scene. Players can select units and issue movement, attack, attack-move, hold, stop, retreat and formation orders. Roles have distinct combat behavior; terrain zones, cover, high ground, marsh movement, flanking, exposed status and role-aware target selection affect combat.

Eligible player-versus-AI field battles also support deterministic auto-resolution from the strategic forecast. Auto-resolved results pass through the same campaign completion path as manual battles so survivors, losses, experience, rewards, movement, statistics and endgame checks remain consistent. Manual combat remains available. The B2 candidate retains `AUTO_BATTLE_LOSS_MULTIPLIER = 1.10`; the retained tactical comparison and forecast corridor are regression gates, not permission to change the coefficient without fresh evidence.

### Heroes and active abilities

The ruler and recruitable lords form a persistent hero roster. Heroes can be assigned to separate armies, gain experience and skill ranks, receive equipment and deterministic battle loot, and recover from wounds. Leadership, Tactics and Might contribute to commander statistics and ability progression.

The feature-gated ability set covers Rally/Battle Cry, Heal, Breakthrough and Fear. Player activation uses the tactical ability dock. The enemy commander can make live tactical decisions using the shared unlock, target, resource, cooldown and use-limit rules. The setting is off by default; switching it on during a running battle initializes both player and enemy ability systems. With the feature off, legacy enemy Rally behavior is preserved.

### Commander integration

Commanders are production `BattleUnit` participants, not decorative overlays. Player and enemy commanders use faction-specific blue/red pixel-art animation strips for Idle, Run, Strike, Super Attack, Guard and Magic Cast. They can be selected, moved, ordered to hold or attack, damaged and defeated through the normal battle-unit lifecycle. Commander health and result accounting remain separate from ordinary troop survivor arrays and are returned to campaign state through the existing result path.

### Diplomacy and campaign end states

Diplomacy includes relations, war, peace, alliances, trade, tribute, vassal agreements, casus belli, containment coalitions and strategic AI diplomacy.

The campaign supports magical ascension and conquest victory. Conquest victory is reached by capturing every AI capital or controlling at least 75% of existing world cities. Defeat occurs when the original player capital is lost, or when the player has neither cities nor field-army units. Victory and defeat are terminal states: campaign actions and turn advancement are locked, and a summary screen records the end reason and campaign statistics.

## Production rules

- Read the current project structure and affected scripts before editing.
- Prefer focused, reviewable changes and preserve existing systems unless a rewrite is necessary.
- Keep map, city, army, combat, hero, diplomacy, visual and UI responsibilities separated.
- Preserve `SAVE_VERSION = 1` unless a schema change is explicitly justified; new data must be optional and safely migrated.
- Preserve stable unit, building, resource, faction and hero identifiers.
- Keep pixel-art rendering as the only production character-art path. Do not silently substitute primitive meshes or polygon characters when assets are missing.
- Every significant gameplay change needs automated regression coverage where practical. Do not confuse static source checks with Godot runtime tests or Android device acceptance.
- Prioritize stability, legibility, campaign continuity and phone performance over feature count.
- Do not add multiplayer, complex physics, large quest systems or additional playable races before the solo campaign loop is stable.

## Current implementation state — v0.45-rc1

- **Strategic campaign:** procedural hex worlds, fog of war, multiple cities and armies, nine AI kingdoms, city development, roads and trade routes, neutral sites, world events, diplomacy and territorial influence.
- **Conquest:** player/AI garrisons, field-army and city-garrison battles, city capture, automatic/manual sieges, AI realm elimination and capital-loss defeat.
- **Campaign completion:** magical victory and conquest victory, corrected defeat conditions, terminal victory/defeat lock and end-of-campaign statistics.
- **Combat:** four troop roles, tactical formations and orders, biome terrain rules, flanking, status effects, role-aware target selection, battle reports and commander participation.
- **Auto-battle:** deterministic forecast-driven field-battle resolution, shared campaign result handling and the B2 loss calibration of 1.10.
- **Heroes:** persistent roster and recruitable lords, multiple army assignments, progression, equipment, loot, passive leadership and feature-gated active abilities.
- **Commander stages 1–4:** faction-colored animated pixel-art commanders, full gameplay participation, enemy live ability AI, production-scene smoke tests and packaging/QA coverage.
- **Compatibility:** campaign save schema remains version 1; old saves use optional-field defaults and migrations.
- **Device confirmation:** the user has tested the v0.45-rc1 playable ZIP on a phone and confirmed that it launches and runs. This does not replace separate measurements for FPS, long-session stability or individual feature acceptance.
- **Repository status:** the v0.45-rc1 gameplay integration is already on `main` at `94f673d`. The supplied playable ZIP is an RC test archive; PR #32 contains documentation corrections only.

## Current development priorities

1. Complete a fresh full Godot 4.7.2 CI run on the integrated branch after the documentation update: import/parser, all smoke suites, 288 paired hero-ability scenarios, v0.43 feature-off parity, the 32-pair tactical-vs-auto benchmark, Standard 180-turn campaign comparisons, Veteran-vs-Standard diagnostics and visual captures.
2. Preserve the B2 calibrated auto-battle behavior while testing any later balance change against both mirrored orientations, each force composition and the forecast confidence corridor.
3. Finish focused phone acceptance for commander animation states, commander selection/orders/death, player ability activation, enemy live ability use and portrait/landscape safe-area behavior. The user has confirmed the package runs on the phone; this list is feature-level follow-up, not a claim that those checks failed.
4. Continue campaign balance work using matched seeds and logged outcomes before changing magic-victory thresholds, leyline placement or AI economy coefficients.
5. Improve strategic-map and battlefield readability only through authored pixel-art assets, atlas optimization and measured mobile performance; do not reintroduce primitive character visuals.

## Visual direction — v0.45-rc1

The game uses a cohesive illustrated pixel-art fantasy style. The 3D Godot tactical scene is a gameplay and camera container; its soldiers and commanders are rendered as nearest-filtered animated pixel sprites. Primitive meshes may serve invisible collision, selection, health-bar or technical purposes, but they are not the visual substitute for character art.

- **Strategic map:** authored pointy-top hex terrain tiles, settlement and building props, faction banners, roads and map markers. Terrain IDs, hex coordinates, movement validation and ownership records remain authoritative.
- **Tactical battlefield:** pixel-isometric ground tiles and pixel-art environment assets. Biome dressing and gameplay zones remain deterministic and do not alter collision or pathing unless the relevant gameplay rule explicitly says so.
- **Troops and commanders:** animated pixel-art sprite atlases with nearest-neighbour filtering and faction-specific presentation. Missing required character art is a packaging failure, not a reason to fall back to primitive 3D models.
- **UI:** compact mobile panels, dark fantasy framing and restrained high-contrast accents. Gameplay state and combat statistics remain independent from visual asset implementation.
- **Authoritative art references:** `ART_BIBLE.md`, `SPRITE_ART_POLICY.md`, `TINY_SWORDS_INTEGRATION.md` and the asset manifests under `assets/combat/`.

## Visual and gameplay implementation boundaries

Visual changes must not silently alter campaign save keys, stable IDs, tactical damage, movement speed, formation slots, collision, selection, input mapping or battle-result accounting. Character sprite animation is presentation driven by the existing `BattleUnit` lifecycle; it must not become a second source of combat state. CI must continue to verify atlas dimensions, manifests, nearest filtering, required assets and smoke-test coverage.


## v0.24.1 — Tactical combat mechanics

The tactical battle still uses a flat 3D movement plane and the existing battlefield collider. Gameplay terrain is applied through deterministic, non-colliding zones derived from the existing biome ID and battle seed. The seed and biome remain runtime-only; zones are rebuilt on battle load.

### Terrain zones

- Grassland: no special zones; all terrain multipliers remain 1.00.
- Woodland: four symmetric forest-cover zones. Inside a zone, all roles move at ×0.90 and incoming ranged damage is ×0.82.
- Highlands: four symmetric high-ground zones. Inside a zone, all roles move at ×0.95; archers deal ×1.10 ranged damage; incoming ranged damage is ×0.92.
- Marsh: four symmetric mud zones. Infantry and commanders move at ×0.82; cavalry moves at ×0.65 and cannot arm or apply a charge.
- Zone positions are determined by the existing battle seed. Each zone is visually marked with a light fill and border; markers do not add collision bodies or alter pathing.

### Flanking, exposed and HOLD

- Melee attack arcs use the target's last combat-facing direction. Frontal attacks have ×1.00 damage, side attacks ×1.10, and rear attacks ×1.20.
- A confirmed side/rear melee hit applies `exposed` for 1.8 seconds. The effect does not stack; a new flank hit refreshes the timer. While exposed, the unit receives ×1.10 damage after armour and terrain protection.
- A unit with the existing `HOLD` order gains +1 effective armour against frontal attacks. Side and rear attacks bypass this bonus.
- Ranged attacks do not receive flank bonuses. Existing spear-versus-cavalry and cavalry charge multipliers remain active and are applied alongside the new modifiers.
- The `exposed` overhead marker is allocated only while the effect is active and is removed when it expires, keeping the normal BattleUnit node budget unchanged.

### Role-aware target selection

Automatic target acquisition uses the score `100 × role_preference − 4 × distance + 10 × missing_health_ratio`. Archers prefer cavalry, spearmen strongly prefer cavalry, cavalry prefer ranged troops, and commanders slightly prefer nearby cavalry/ranged threats. The current target remains stable until it becomes invalid; direct attack commands keep their existing priority.

### Battle report and saves

The result panel and `last_battle_result` dictionary receive additive `player_flank_attacks`, `enemy_flank_attacks` and `terrain_rules_version` keys. No campaign save-schema version bump is required. Terrain zones, exposed timers, facing direction and per-unit flank counters are transient battle state; survivor records retain their existing role/health shape.

### New source modules

- `scripts/battlefield_rules.gd` — deterministic zone data and gameplay multipliers.
- `scripts/battlefield_zone_visuals.gd` — non-colliding zone markers.
- `scripts/battle_flanking.gd` — attack-arc classification and damage modifiers.
- `scripts/combat_status_catalog.gd` — status data.
- `scripts/battle_ai_tactics.gd` — role-aware target scores.

### Validation boundary

Static validation checks the new rule values, source references and tests. The actual Godot 4.7.2 parser/import, runtime smoke-test suite and Android GPU/FPS tests still need to be run in Godot and on the target phone.


## v0.25.0 — Army veterancy and city upgrades

Surviving non-commander troops now retain individual experience in their campaign records. Battle XP is awarded once after battle using `clamp(6 + kills × 8 + floor(damage_dealt / 30), 6, 30)`. Unit ranks are Recruit (0 XP), Trained (40), Veteran (100) and Elite (180). Their bonuses are respectively none, +3% damage, +6% damage/+1 armour, and +10% damage/+2 armour. Maximum health and current HP are not modified by veterancy.

The city window includes a two-column Military Training grid. Each existing role has two empire-wide upgrade ranks purchased for gold, requiring that role's existing unlock building. Melee gains armour (+1/+2 total; 55/90 gold), ranged units gain damage (×1.06/×1.12 total; 65/105 gold), spearmen gain anti-cavalry multiplier (+0.10/+0.20; 60/95 gold), and cavalry gains charge multiplier (+0.08/+0.16; 85/135 gold). Rank-two values are totals, not additive to rank one. Upgrades affect current and future player troops when they next spawn into battle.

AI kingdom survivors receive the same battle XP and keep it through kingdom normalization. AI purchase of permanent upgrades is deferred until per-kingdom upgrade persistence and economy balance are implemented.

Save compatibility: `SAVE_VERSION` remains 1. Old troop records default to 0 XP; missing root `army_upgrades` defaults to rank 0 for all four stable roles. Temporary battle XP fields are removed before campaign save. No unit IDs, base catalog prices, resources or army cap are changed.

Validation: 78/78 static QA checks pass; the new `unit_progression_smoke_test.gd` covers XP thresholds, capped awards, legacy record defaults, upgrade costs/building requirements, save/load, AI normalization and combat modifiers. Godot parser/import/runtime tests and Android device validation remain pending because the engine executable is unavailable in the build environment.


## v0.26.0 — City development and economy

The city economy now adds three population-based city levels: Settlement (population 1–7, one province slot), City (8–13, three slots), and Metropolis (14–20, five slots). Reaching level 2 unlocks one permanent specialization: Agriculture (+20% food income), Commerce (+20% gold income), Industry (+20% stored production income), or Military (−10% gold recruit cost).

Cities can improve suitable adjacent owned hexes: farm plots on plains/farmland (+2 food/turn), trade posts on plains/farmland (+2 gold/turn), woodland camps in forests (+2 production/turn), and stone quarries on hills (+2 production/turn). Province capacity is limited by city level. All effects use only the existing gold, food and production resources.

The six existing buildings retain their IDs and gain level 2/3 improvements. Farms, markets and workshops increase the corresponding existing income; barracks, archery ranges and stables reduce gold recruitment costs for the roles they unlock. Building levels require corresponding city levels and are stored separately from the existing building ID list.

Living troops now cost upkeep per turn: melee 0.8, ranged 0.8, spear 0.9 and cavalry 1.4 gold. Total army upkeep is the rounded-up sum and is paid from player city treasuries after all city income is collected. A shortfall is displayed but does not cause desertion in this first pass. The AI uses the same rates and prioritizes a capital market before repeated recruitment so it does not spend its reserve without offsetting upkeep.

Save schema stays at version 1. Legacy cities default to no specialization, level 1 for existing buildings, no province improvements and zero prior upkeep. Queue records for building upgrades and province improvements are normalized on load. Detailed tables, formulas, UI behavior and deferred systems are documented in `CITY_DEVELOPMENT.md`.

Static validation: 93/93. The new `city_development_smoke_test.gd` source is included. Godot import/parser/runtime and Android UI/FPS tests remain pending; they were not executed in the build environment.

## Hotfix — v0.27.1 Campaign Loading

`CampaignState.load_campaign()` loads the legacy capital building list and then iterates over additional city records. The inner record previously redeclared the local name `loaded_buildings`, which Godot reports as a duplicate variable in the same function scope. The additional-city local is now named `city_buildings_data`; the contents passed to `_make_city_record()` and all save fields remain unchanged. Save schema remains version 1. Static validation: 113/113; the Godot parser and Android runtime still require device/editor verification.

## Current implementation — v0.27.0 World Exploration

- Adds up to 72 deterministic neutral points of interest with a minimum five-hex spacing and a minimum of four opening exploration targets for the supported start area.
- Adds five terrain-bound location types: ancient ruins, monster lairs, abandoned mines, forgotten shrines and mercenary camps.
- Neutral guards have three tiers (3/5/8 troops), persistent survivors and guardian health; victory clears the site and pays its three-resource reward into the nearest player city.
- The strategic map only reveals markers through explored fog-of-war cells. Tapping an adjacent site launches the existing tactical battle scene.
- Adds six concise campaign events on a five-turn cadence, each with two choices. Existing gold, food, stored production, population, map reveal and troop XP are reused; no fourth resource is introduced.
- AI kingdom expansion and its next-step army movement avoid POI hexes; AI neutral-site battles are deferred.
- Cleared points remain as inert map history if the victorious army occupies their hex. Legacy occupied, uncleared points are filtered on load.
- Adds `neutral_locations`, `pending_world_event`, `last_world_event_text` and `world_events_resolved` to save data without changing `SAVE_VERSION := 1`.
- See `WORLD_EXPLORATION.md` for exact tables, formulas, save fields, UI, AI rules, risks and release checks.
- Static validation for the v0.27.0 feature baseline: 112/112. Current v0.27.1 hotfix validation: 113/113. Godot parser/import, GDScript runtime tests and Android device checks remain pending because the build environment has no Godot executable.


## v0.28.0 — Создание королевства и фракционные стили

Перед новой кампанией игрок выбирает один из четырёх народов (`riverfolk`, `stoneborn`, `steppe_clans`, `woodland_kin`), одну из четырёх культур (`agrarian`, `mercantile`, `artisan`, `warrior`), ровно две разные черты из шести и название королевства. Народы и культуры не добавляют отдельные роли войск: они специализируют существующие `melee`, `ranged`, `spear`, `cavalry`, экономику и разведку.

Народ `riverfolk` даёт +12 стартовой еды и +1 еды/ход за ферму; `stoneborn` — +8 стартового накопленного производства и +1 производства/ход за мастерскую; `steppe_clans` снижают цену найма кавалерии до ×0,88 и её содержание до ×0,90; `woodland_kin` снижают цену найма лучников до ×0,88 и дают армии +1 гекс обзора. Культуры дают соответственно +2 еды за ферму, +2 золота за рынок, +2 производства за мастерскую или общую цену найма ×0,94.

Черты: `disciplined` — содержание армии ×0,92; `veteran_cadre` — +20 XP каждому стартовому бойцу; `frontier_guides` — +1 гекс обзора; `provincial_charters` — +1 провинциальный участок в каждом городе (общий максимум 6); `guild_charters` — цена найма ×0,94; `public_granaries` — +1 еды/ход в каждом городе. Фиксированные доходные бонусы складываются, множители скидок перемножаются. Совокупная скидка найма ограничена 25% (`clamp` множителя от 0,75 до 1,00).

Все девять ИИ-королевств получают детерминированные фракции и используют те же доходные, кадровые и содержательные модификаторы. Одноразовые стартовые запасы и опыт применяются к ИИ при новой генерации мира, без повторного начисления при загрузке старой кампании.

Новая кампания ждёт подтверждения выбора фракции; пока панель открыта, команды карты заблокированы. Описания прокручиваются в вертикальном ScrollContainer, кнопка основания остаётся закреплена внизу. Название королевства по умолчанию зависит от народа и может быть изменено.

Сохранение получает необязательные поля `player_faction` и `kingdoms[].faction`; `SAVE_VERSION` остаётся 1. Старые кампании без выбора получают нейтральную идентичность `legacy`, а стартовые бонусы задним числом не начисляются. ID ролей, зданий и ресурсов не меняются; четвёртый ресурс, уникальные расы/роли и дерево исследований отложены. Полные таблицы, формулы и UI описаны в `FACTION_CREATION.md`.

Статический QA: 140/140. `faction_setup_smoke_test.gd` добавлен, но не исполнялся; Godot 4.7.2 parser/import и Android device validation остаются обязательными внешними проверками.

## v0.29.0 — Дипломатия и характеры королевств

Все девять ИИ-королевств получают один из пяти детерминированных характеров: завоеватель, торговец, изоляционист, хранитель клятв или покоритель рубежей. Между игроком (`-1`) и девятью ИИ, а также между всеми парами ИИ хранится шкала отношений `-100..+100` — всего 45 записей с каноническими ключами `lower_id:higher_id`.

Добавлены договоры `peace`, `war`, `trade`, `alliance`, `tribute` и `vassal`. Торговля длится 6 ходов и даёт обеим сторонам +2 золота/ход; союз длится 8 ходов с тем же доходом; дань длится 5 ходов, вассалитет — 10, выплата составляет до 3 золота/ход и не может опустить казну ниже нуля. После окончания войны при заключении мира действует перемирие на 4 хода. Усталость войны растёт на 5/ход.

Игрок может предлагать торговлю, союз и мир, требовать дань или вассалитет и объявлять войну. Шансы приёма рассчитываются по отношению, характеру, соотношению силы армий и усталости войны, затем применяются детерминированно от seed/ID/хода. Входящие предложения ИИ имеют срок жизни 3 хода; одновременно хранится не более четырёх, не более одного от каждой державы и с четырёхходовым кулдауном.

Пограничное напряжение при расстоянии до 4 гексов постепенно ухудшает отношения агрессивных держав; при достижении порога возможна война. Армии ИИ двигаются к противнику только при активном договоре `war`. Войны ИИ–ИИ могут завершиться автоматическим миром после накопления усталости. Причина войны (`player_declaration`, `battle_provocation`, `border_tension`, `resolved`) отображается в дипломатической панели.

Сохранение получает необязательные поля `diplomacy_relations` и `pending_diplomacy_offers`; `SAVE_VERSION` остаётся 1. Старые кампании получают 45 новых отношений из seed мира и пустую очередь предложений. Не добавляются новые ресурсы или ID королевств/юнитов/зданий. Подробные таблицы, формулы, пороги, UI и тест-план находятся в `DIPLOMACY.md`.

Статический QA: 162/162. `diplomacy_smoke_test.gd` включён (исходник, не запускался). Godot parser/import/runtime и Android validation требуют отдельного прогона в среде с Godot 4.7.2.


## v0.32.0 — Strategic kingdom AI

The campaign AI now uses a shared deterministic planner rather than relying only on a fixed building/recruitment sequence. At each kingdom turn it estimates city income, treasury reserves, unit upkeep, population and force strength; selects an economic focus and a sustainable army target; and chooses a recruitment role from doctrine plus the active enemy roster. Capital orders protect the market before recruiting, while secondary cities develop food and production according to the kingdom's current needs.

Settlement founding is permitted only when the realm has a minimum reserve and can sustain the new city without ignoring a nearby military threat. Candidate hexes are scored by terrain productivity, useful neighboring terrain, distance from existing cities and rivals, and proximity to neutral sites. During active wars the army selects a treaty opponent using distance, relative army strength and the proximity of the enemy force to its own cities. A war army will not leave an active campaign to pursue a peaceful neutral expedition.

Planner output is transient turn state. No new mandatory campaign fields, resources, stable unit IDs or building IDs are introduced; `SAVE_VERSION` remains 1. Balance and actual Android performance remain subject to longer device playtests.


## v0.33.0 — Territorial control and frontier fortifications

Territory is calculated deterministically from the current settlements, field armies and watchtowers. Cities project a broad influence field based on population, capital status and military specialization. Armies add a smaller temporary field around their current strategic position. If two rival kingdoms have comparable influence on a hex, the cell becomes disputed instead of being assigned to whichever kingdom is processed first. The strategic map renders player, AI and contested regions without persisting a second world-sized ownership grid.

Watchtowers are a new forest/hill province improvement. They cost 55 gold and 12 production, add one production each turn, and project influence up to eight hexes from their location. In a kingdom battle, player troops gain +1 armour when the battle takes place within three hexes of a friendly watchtower and the origin hex remains under friendly control. Neutral-site battles do not receive the fortification bonus. Threatened AI kingdoms can prioritize building a watchtower in a free forest/hill province.

A settler may establish a city in neutral or friendly territory but cannot plant a new settlement inside rival-owned or contested land. Territorial ownership is recalculated from the existing records each time it is needed. No new mandatory campaign fields, resource IDs or save migration are introduced; `SAVE_VERSION` remains 1. Long-campaign balance and Android rendering cost remain device-playtest items.
