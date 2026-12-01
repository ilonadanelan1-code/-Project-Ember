## Unreleased — v0.47 Stage 1: Live World (visual and conflict pass)

- Adds a separate read-only observer scene launched from the campaign start menu; the scene does not create or replace a normal campaign save.
- Runs all ten kingdoms autonomously using the existing economy, diplomacy, expansion, neutral-site and strategic army systems.
- Renders the complete selected world terrain in observer mode instead of relying on the empty fog-of-war explored-cell index.
- Adds a lightweight full-world overview, orientation-aware starting zoom, an explicit full-map fit button, cached map coordinates and reduced per-hex overlay work during zoom/pan.
- Seeds up to three deterministic AI-vs-AI rivalries at world turns 12 / 42 / 78 (or immediately fills the quota when resuming an older high-turn save); wartime armies receive a one-hex-per-turn strategic march interval.
- Captures field-battle and siege results as structured observer events before the AI turn log is compacted; displays a battle notification and persistent battle counter.
- Saves observer simulations separately in `user://live_world_save.json`; leaving the mode restores the in-memory campaign snapshot and the regular campaign save remains byte-for-byte unchanged.
- Tactical playback of AI-vs-AI battles and direct divine intervention remain later stages; Stage 1 reports resolved strategic results.

## Unreleased — v0.46 PR C Arcane Victory Race Overview

- Adds a dedicated magical-race card to the Kingdoms overview panel with the current leader, leader progress toward 120 points and the player's own progress.
- Explains containment activation at 72/120 and the 18-point lead required before a rival can receive a victory-race casus belli.
- Shows when the player has an active containment claim against an AI leader and changes the hint after the victory threshold is reached.
- Keeps the compact top mobile HUD height, magical-race balance constants and campaign SAVE_VERSION unchanged; race status is derived from existing campaign data.
- Adds smoke coverage for player/AI leadership, leader progress, containment threshold, the active claim and completed victory.

## Unreleased — v0.46 PR B Leyline Nexus Recapture

- Allows a player army adjacent to an AI-controlled leyline nexus to contest it during an active war or under a valid victory-race casus belli.
- A newly captured nexus receives a three-turn protection window derived from its existing cleared_turn value; no new campaign-save field is added.
- Starts the existing tactical battle with the owner's stored nexus garrison and ruler commander. A failed assault preserves the original owner and surviving garrison; a victory transfers ownership to the player.
- Nexus recapture does not replay the neutral-site reward path or grant repeatable deterministic equipment loot.
- Retains SAVE_VERSION = 1 and adds regression coverage for assault eligibility, claims, protection, battle outcomes and reward suppression.

## Unreleased — v0.45-rc1 Commander Integration (Stages 1–4)

- Integrates twelve faction-specific commander animation strips (blue and red): Idle, Run, Strike, Super Attack, Guard and Magic Cast, using the shared 96×96 frame layout and runtime SpriteFrames library.
- Connects the commander visual to the production BattleUnit, preserving commander stats, selection, movement and attack orders, damage, death handling and separate battle-result accounting.
- Adds live enemy commander ability decisions for Rally, Fear, Breakthrough and Heal, reusing the B2 policy, unlock rules, target checks, resource costs, cooldowns and use limits.
- Keeps direct player activation on the existing ability dock. The device test setting remains disabled by default; enabling it during an active battle initializes both player and enemy ability systems.
- Adds production-scene smoke tests for commander participation, sprite animation selection, live ability decisions and enemy activation.
- Preserves B2 calibration (AUTO_BATTLE_LOSS_MULTIPLIER = 1.10), v0.43 feature-off parity, the asymmetric tactical benchmark, the Standard 180-turn campaign regression, and SAVE_VERSION = 1.
- Dependency-free validation for the integration package: static QA 696/696 and visual asset validation 145/145. Godot 4.7.2 CI and Android acceptance are tracked separately for this candidate.

## Unreleased — v0.43-rc1 Hero Abilities B1 (feature-gated)

- Adds a shared catalog for Battle Cry, Army Heal, Breakthrough and Fear. Costs are 30 / 50 / 35 / 40 respectively; battle resource starts at 80, caps at 100 and regenerates by 3 per second.
- Battle Cry grants all living allies +25% damage and +20% attack speed for 5 seconds. Breakthrough grants eligible foot units and cavalry +25% movement and damage for 4 seconds. Fear applies -25% movement and -20% attack speed to living enemies for 5 seconds. Army Heal restores up to 25% maximum health to living allies, never revives and can be used once per battle.
- Adds adaptive tactical ability controls: a right-edge vertical column in landscape and a 2×2 grid in portrait, both above the original four-button lower dock. Buttons are translucent, at least 48 dp, use icon + one-line caption and show cooldown / unavailable overlays.
- Adds a strategic hero ability overview. Unlocks derive from existing Leadership / Tactics / Might ranks; battle resource and cooldowns remain transient. Campaign SAVE_VERSION stays 1.
- Adds five B1 ability smoke tests plus a separate feature-off regression test. The ember_features/hero_abilities_enabled flag defaults to false. With the flag off, the ability HUD and system remain absent and the v0.42-rc3 Rally route stays active.
- B2 battle forecast / auto-battle and B3 AI commander decisions are not included.

## Unreleased — v0.42-rc3 Veteran capital garrison, battle UX and tactical framing

- Adds a catalog-owned starting capital garrison profile: Veteran AI capitals receive a swordsman, spearman and archer; Story and Standard retain the original swordsman + spearman. Field armies remain separate and AI field movement does not draw from city garrisons.
- Adds smoke tests for the three difficulty profiles, full-health Veteran defenders, garrison persistence during ordinary AI turns and a four-stage test-only diagnostic trace (new campaign, before field battle, before siege and after capture).
- Runs a paired 180-turn regression on the same sixteen seeds and all three world sizes for Standard and Veteran at coefficient 0.20. Reports AI magical victories, aggregate AI treasury, average treasury per living AI realm and AI-cleared leyline nexuses / POIs.
- Renames the city-panel commander section to “КОМАНДИР ВЫБРАННОЙ АРМИИ” and explicitly identifies the selected field army, so the commander is not presented as the ruler of the open city.
- Replaces the long battle-result wall with a three-line summary, exact player/enemy casualty wording, expandable detailed statistics and the “НА КАРТУ” action.
- Adds a contextual food-growth hint below the 12-food threshold. It reports the current food balance and actual income without introducing starvation, resource penalties or changes to the economy rules.
- Fits the tactical orthographic camera to the projected bounds of both deployed armies after spawn, respecting the viewport aspect ratio and retaining manual zoom controls.
- Leaves early-rush balance, leyline placement, magic-victory constants, Story and Standard garrison counts and SAVE_VERSION = 1 unchanged. The early-rush telemetry remains a proposal only.

## Unreleased — v0.42-rc2 Process-session start menu and battle return

- Adds the `AppSession` autoload with an in-memory, process-only flag for the initial start menu; no campaign save fields are added and `SAVE_VERSION = 1` is unchanged.
- Shows the New Campaign / Continue / Exit menu on the first strategic scene only. Tactical battle return and later strategy-scene recreation skip it.
- Preserves the forced `_show_start_menu(true)` path for an explicitly confirmed New Campaign action.
- Restores the selected player-army interaction state when the strategy scene is recreated after battle. The selected army ID and active city ID remain in the existing `CampaignState` autoload.
- Adds AppSession smoke coverage for cold launch, battle return, independent test-state resets, tutorial non-reopening, and selected army / active city retention.
- Leaves battle-result layout, tactical camera auto-fit and the low-food hint unchanged; these remain separate follow-up tasks.

## Unreleased — v0.42-rc1 Size-aware leyline placement and arcane diagnostics

- Adds world-generation v4, applying a 0.20 radius-based minimum distance for new leyline nexus placement from all nine AI capitals and the player capital. The thresholds are 15 / 17 / 18 hexes on compact / standard / large worlds.
- Keeps terrain generation identical to v3, preserves v3 neutral locations for old campaigns, leaves stable location ID encoding unchanged and keeps SAVE_VERSION = 1.
- Adds a deterministic full-map fallback that maintains at least two nexuses, the 72-POI cap and five-hex POI spacing without relaxing capital clearance.
- Tests three candidate coefficients (0.15 / 0.20 / 0.25) against sixteen seeds and all three map sizes; the minimum eligible POI counts are 49 / 34 / 29.
- Separates 180-turn coefficient experiments from the ordinary smoke runner and adds a selected 16-seed v4 diagnostic.
- Records arcane source types, number of nodes owned at victory, and the shortest land-path estimate from each winning realm city to any and to the nearest uncleared nexus.
- Combined sixteen-seed magical victories with coefficient 0.20: compact 6/16, standard 3/16, large 1/16, compared with v0.41's 9/16, 9/16 and 5/16. The compact result remains one victory above the requested 5/16 ceiling; the simulation has a passive player.
- Keeps the magic threshold (120), nexus power (+4/turn), conduit power (+2/turn) and maximum turn power (18) unchanged.
- Final CI on the v0.42-rc1 branch: static QA 309/309, GDScript parser 121/121, smoke tests 51/51, leyline diagnostics 48/48; full playable pixel-art Godot package assembled and uploaded as a workflow artifact.
- PR #22 remains a draft; Android device validation and selection of any further balance lever are still pending.

## Unreleased — Campaign balance and leyline placement QA

- Adds a deterministic 33-scenario campaign balance matrix: all three world sizes × all three difficulty presets at 80 turns, plus eight matched Standard-difficulty seeds × all three world sizes at up to 180 turns.
- Simulates 4,780 actual turns under Godot 4.7.2, preserving all nine AI kingdoms and validating world bounds, army/garrison limits and non-negative resources.
- Measures AI magical victories across eight matched seeds: 4/8 compact, 2/8 standard and 1/8 large worlds. No gameplay coefficients or the 120-point victory threshold were changed.
- Adds 24 matched world-size/seed checks for neutral-site placement: 1,728 points of interest, 76 leyline nexuses and 97/97 placement assertions passed.
- Records the full matrix, placement distances and recommended size-aware follow-up in `BALANCE_BASELINE_v0.41.md`.

## Unreleased — Campaign setup, world sizes and first-run tutorial

- Adds a dedicated mobile start menu with Continue, New Campaign and Exit; replacing an existing campaign still requires confirmation.
- Adds compact, standard and large world profiles with radii 72, 81 and 89 hexes. All nine AI kingdoms remain present; their capital coordinates scale into the selected boundary.
- Makes the terrain renderer and world-detail renderer share the maximum radius from WorldGenerator. Runtime world bounds and neutral-site generation follow the selected campaign radius while fog-save cell encoding stays on the stable maximum grid.
- Adds Story, Standard and Veteran difficulty presets. Story grants extra player food/gold and weakens AI income while raising AI army upkeep; Veteran strengthens AI income and lowers its upkeep.
- Adds a five-step introductory tutorial after faction founding. Completion is stored in the campaign so it is not shown again.
- Persists world size, difficulty and tutorial completion as optional fields. `SAVE_VERSION = 1` remains unchanged; legacy saves default to the original large world and standard difficulty.
- Adds campaign-setup smoke tests for all world bounds, scaled capitals, starting bonuses, difficulty modifiers and save/load compatibility. Physical Android UI and balance QA remain pending.

## Unreleased — Automatic player-versus-AI field battles

- Adds a deterministic auto-resolution option beside the existing manual tactical battle action in the field-battle forecast.
- Resolves projected survivor health, unit experience, commander health and battle statistics from the same role-, veterancy-, upgrade-, terrain- and commander-aware forecast.
- Applies results through the existing campaign battle completion path so diplomacy, campaign statistics, deterministic rewards, movement and endgame checks remain shared.
- Makes equal-strength simultaneous wipeouts explicit as mutual destruction; the manual tactical scene remains available.
- Keeps SAVE_VERSION = 1 and adds no persistent campaign fields. Android touch, balance and long-session QA remain pending.

## Unreleased — Campaign victory, defeat and end-of-campaign report

- Corrects defeat to trigger only when the original capital is lost, or when the player has neither cities nor field-army units. Remaining cities (with or without garrisons) and surviving field armies prevent realm-elimination defeat.
- Adds conquest victory when the player captures every AI capital or controls at least 75% of all currently existing world cities. The percentage is a catalog constant for later balance tuning.
- Makes every winner ID and player defeat a terminal campaign state. Map taps, touch gestures, command buttons, city/army controls, diplomacy, world-event choices and turn advancement are blocked after completion.
- Adds a shared victory/defeat screen with campaign summary statistics: turns, current cities, cities captured/lost, battle results and unit losses.
- Persists end reason and campaign statistics as optional fields. `SAVE_VERSION = 1` remains unchanged; legacy false-defeat saves are re-evaluated using the corrected rule.
- Adds regression coverage for capital loss, city/army survival, cityless defeat, conquest thresholds, terminal action locks and save migration.

## v0.39.2 — Conquest Stage 1c: capital defeat and campaign end state

- Losing the original player capital now ends the campaign whether the capital falls in an automatic AI siege or a manually played city-defense battle.
- Losing a non-capital settlement does not trigger defeat while the original capital remains held.
- Adds a dedicated mobile-friendly defeat overlay with a map-view action and a confirmed new-campaign restart flow.
- Stops strategic turn advancement, map selection/actions and pending world-event choices after defeat.
- Existing Stage 1b saves that already record capital loss are migrated to a completed defeat on load.
- Retains `SAVE_VERSION = 1`; no new saved fields or gameplay IDs are introduced.
- Adds dedicated Stage 1c regression coverage and updates the Stage 1b capital-loss expectation. The 180-turn peaceful AI expansion regression remains part of the full smoke-test suite.

## Unreleased — Conquest foundation (Stage 0)

- Adds a dedicated `EmberConquestCatalog` with a 12-squad city-garrison capacity and full-rate garrison upkeep.
- Adds safe normalization plus non-mutating squad-transfer helpers for future city-panel deployment and withdrawal.
- Adds isolated smoke coverage for legacy defaults, capacity, upkeep, unit-record preservation, transfer order and rejected transfers.
- Extends static QA to guard the conquest catalog and retain the existing 180-turn peaceful AI expansion regression.
- Does not connect the new catalog to campaign gameplay; city behaviour and `SAVE_VERSION = 1` remain unchanged.
- Verified on GitHub Actions with Godot 4.7.2: 42/42 smoke suites passed (26/26 conquest catalog checks; 34/34 strategic AI checks including the 180-turn peaceful expansion regression), static QA 273/273, and strategic-map visual captures 4/4. `SAVE_VERSION = 1` is unchanged.

## v0.39 — Block 11: Adaptive world-event director

- Replaces fixed every-fifth-turn event delivery with a deterministic campaign-aware storyteller.
- Calculates campaign pressure from treasury, food, production, army size, active wars and settlement footprint; tighter cooldowns and higher trigger odds apply during crises.
- Weights the existing event catalogue toward the realm's needs and avoids repeating the last three event types.
- Persists the director cooldown and short event history as an optional save field; old campaigns receive a safe fresh cooldown and `SAVE_VERSION = 1` is unchanged.
- Adds deterministic cadence, event variety, CampaignState integration and save/load regression coverage.

## v0.39 — Visual Integration: medieval atlas, monster factions and heraldry

- Integrates five owner-supplied licensed packs into one 1024×960 lossless WebP runtime atlas. The atlas is decoded once by Godot and individual sprite regions are cached for mobile use.
- Replaces the generic map city button with the Pixel Castle castle sprite, uses castle and cottage sprites for capitals/towns, and displays faction-coloured heraldic standards on player and AI settlements.
- Replaces neutral-site glyphs with medieval location icons and connects the city building/recruitment buttons to the supplied medieval visual set.
- Adds all 30 indexed Pixel Fantasy monster appearances with idle/attack SpriteFrames, plus the Medieval RTS red knight's idle, run and attack animations.
- Neutral sites now select themed guard and guardian appearances based on encounter type. Combat rules, unit roles, economy and campaign state remain unchanged.
- Adds asset-catalog smoke tests and a standalone QA validator for atlas integrity, frame metadata, references and licence notes.
- Campaign save schema remains SAVE_VERSION = 1. The original archives are not redistributed as standalone packs; the two heraldry archives without a usage licence are excluded pending permission.
- Android device inspection and final visual-scale tuning remain pending.

## v0.39 — Block 9: diplomatic border threat assessment

- Adds deterministic peace-time threat scoring for nearby rival kingdoms using diplomatic hostility, active incoming casus belli, distance to the realm's settlements and relative army strength.
- Threatened AI kingdoms enter a defensive alert posture, may recruit before war begins and delay expansion when their field force is too weak against the nearby rival.
- Existing war-only target selection remains unchanged: a warning does not start a war or send an army against a peaceful neighbor.
- The plan is transient; no new campaign save fields, resources or IDs are introduced. `SAVE_VERSION = 1` remains unchanged.
- Adds regression coverage for hostile neighbors, formal incoming claims, pre-war recruitment, defensive expansion holds, neutral-neighbor false positives and the absence of surprise war.

## v0.39 — Block 8: roads and internal trade routes

- Adds player-built roads between founded cities along deterministic axial hex paths. Routes can only use explored land in player or unclaimed territory; water, disputed and enemy-controlled cells are rejected.
- Road costs scale with distance and are paid from the active source city's gold and stored production. Each city can support up to two trade connections.
- Each connected city receives +1 gold per turn while the road remains operational. A hostile or disputed corridor suspends the trade income without deleting the road record.
- The city panel provides destination selection, route cost and status; completed roads appear as highlighted paths on the strategic map.
- Route endpoints, hex paths and creation turn are stored as optional save fields. Legacy saves receive an empty route list; SAVE_VERSION = 1 remains unchanged.
- Adds regression tests for path legality, costs, connection limits, city income, save/load and hostile interruption.

## v0.39 — Block 7: founded city list and quick switching

- Adds a compact two-column founded-city selector to the mobile city panel. Each entry shows the city name, population and treasury, with the active city clearly marked.
- Allows direct switching between player cities without returning to the strategic map.
- Saves the outgoing city's current fields before loading the selected city's resources, queue, buildings, specialization and province improvements.
- Rejects invalid city indices and routes existing map-cell city selection through the same validated switching method.
- Adds regression coverage for separate city treasuries, selection persistence, invalid indices and map-selection compatibility.
- Keeps the existing city records and `SAVE_VERSION = 1` unchanged.

## v0.38.2 — Godot Audit Hotfix

- Fixes an actual GDScript parse error in `kingdom_ai.gd` caused by a missing comment marker.
- Adds an explicit type to the campaign's fallback kingdom array to prevent type-inference failure.
- Repairs three smoke-test fixtures: campaign foundation reserve, save-enabled economy round-trip and AI kingdom ownership index.
- Replaces stale v0.31.0 package/import metadata with current release details.
- Godot 4.7.2 audit: 91/91 parser checks, 37/37 smoke suites, 1,452 passing assertions, 4/4 visual map captures and 233/233 static checks.
- `SAVE_VERSION` remains 1. Android device performance and touch validation remain pending.

## v0.38.1 — AI Expansion Stability Fix

- Fixes an early-game strategic deadlock where AI realms grew their armies toward ten units before founding another settlement; the resulting upkeep consumed the income needed to save for expansion.
- Lowers the early army target to the existing starting force, then scales army growth with additional cities and population. War and nearby threats still increase desired force size.
- Reserves the foundation budget and processes a due city/outpost foundation before city upgrades, building orders or recruitment can spend the treasury.
- Allows a controlled temporary net-gold deficit when the total treasury can cover the foundation and several turns of upkeep.
- Centralizes AI city foundation cost, population requirement and the four-city cap; removes the previous undocumented five-hex spacing restriction in favor of the configured three-hex city spacing.
- Adds a 180-turn peaceful multi-kingdom regression simulation to verify that AI actually expands across several realms instead of merely retaining its starting capitals.
- Retains cities, outposts, annexation, collection, territorial influence, economy and SAVE_VERSION 1.
- Static QA: 233/233 checks passed. Godot 4.7.2 parser and runtime smoke tests still require execution in Godot.

## v0.38.0 — Settlement Economy & Frontier Outposts

- Adds outposts as a separate low-development settlement type with their own treasury, passive income and upkeep; cities retain population growth, specializations and production queues.
- Adds a city/outpost foundation chooser, cheaper outpost foundation, dynamic settler cost scaling and a configurable soft city-upkeep threshold.
- Adds the city → outpost → field-army territorial influence hierarchy for player and AI kingdoms. Ownership remains calculated on demand without a saved owner grid.
- Adds outpost resource collection, nearby-city annexation and conversion into a full city; stored gold, food, production and valid province improvements are transferred.
- Adds a realm economy summary covering combined treasuries, resource income, army upkeep, settlement upkeep and net gold flow.
- AI kingdoms can found frontier outposts subject to gold reserves, production, nearby threat and cell scoring, and can merge nearby outposts when reserve conditions allow.
- Adds settlement-aware diplomacy sources, neutral-site occupancy checks, map markers and a mobile outpost detail panel.
- Adds regression sources for player and AI outpost economy, annexation, save/load and legacy records. `SAVE_VERSION` remains 1; old saves receive safe defaults.
- Static QA: 230/230 checks passed locally. Godot parser and runtime smoke execution for this integrated build still require Godot 4.7.2.

## v0.36.1 — Map Motion Performance Hotfix

- Adds a temporary low-cost map rendering mode while the camera is panning or zooming.
- Keeps terrain, fog-of-war visibility, city markers, army markers and the selected-army movement indicators responsive during movement.
- Defers territory ownership lookup, borders, roads, coastlines, province improvements, neutral-site details and city labels until 160 ms after the last camera input.
- Restores full map detail automatically after the camera settles; no game rules, campaign data or save schema are changed.
- Adds static QA guards for the motion rendering policy. Physical Android FPS validation remains pending.

## v0.34.0 — Hero Roster & Recruitable Lords

- Adds a stable player hero roster containing the ruler and up to three recruitable lords.
- Adds three specialist lords: Leadership, Tactics and Might; each costs 100 gold and starts with its matching skill at rank 1.
- Adds recruitment and active-commander selection to the city panel. The selected hero commands the existing player army in the next battle.
- Preserves each hero's individual level, experience, skill ranks, health and wounds across commander switching.
- Migrates legacy saves from the single player_hero record into the additive hero_roster structure; SAVE_VERSION remains 1 and the legacy active-hero field remains supported.
- Adds smoke coverage for recruitment costs, duplicate recruitment, commander changes, individual progression and old-save migration.
- Independent player armies and per-army commander assignment remain Stage V; no movement or troop roster split is introduced in this release.

## v0.33.1 — Pixel Art Restoration & Release Guard

- Restores the supplied Tiny Swords 1152×2304 combat sprite atlas and matching animation manifest in playable release archives. The generated atlas matches the previously working restored-sprite build pixel-for-pixel.
- Keeps the existing blue/red infantry, archer, lancer and commander SpriteFrames, mounted cavalry animation sheets, nearest-neighbour filtering, alpha cut and unshaded billboard rendering.
- Removes the procedural low-poly 3D model as an active BattleUnit fallback. Source-only Git checkouts report the missing licensed asset rather than silently changing the game's visual style.
- Adds a permanent combat pixel-art policy and a release packager that refuses to create a playable ZIP without the atlas, manifest, correct dimensions and pixel-sprite runtime.
- Keeps licensed PNGs out of the public source repository and prevents source-only CI from uploading a misleading playable archive.
- Leaves battlefield terrain art, combat gameplay, unit statistics, animations, combat timing, territory rules and SAVE_VERSION unchanged.

## v0.33.0 — Territorial Control & Frontier Fortifications

- Replaces fixed city-adjacency ownership rings with deterministic territorial influence from settlements, field armies and frontier watchtowers.
- Cities project control according to population, capital status and military specialization; field armies add a smaller temporary influence zone that moves with their position.
- Resolves overlap as contested land rather than assigning arbitrary ownership. Disputed borders are highlighted in amber; ownership is calculated from current campaign records without saving a second world-sized owner grid.
- Adds the watchtower province improvement on forest and hill hexes. It costs 55 gold and 12 production, adds one production per turn, projects influence up to eight hexes from its site and grants +1 armour to player troops fighting within three hexes in friendly territory.
- AI kingdoms can prioritize a frontier watchtower when their cities are threatened. Watchtower markers are drawn for both player and AI kingdoms.
- Settlers cannot found cities inside a rival kingdom's territory or on contested land; neutral and friendly territory remain valid.
- Keeps territory derived from existing city/army records and province-improvement lists. `SAVE_VERSION` remains 1.
- Adds territorial-control smoke tests and static QA guards for ownership, disputed borders, army projection, outpost influence and tactical armour.

## v0.32.0 — Strategic Kingdom AI

- Adds a shared strategic planner that evaluates each AI kingdom's treasury, three-resource income, army upkeep, population, current force strength and active wars every turn.
- Replaces the fixed recruitment pattern with doctrine-aware force composition and counters to enemy cavalry/ranged-heavy armies using existing unit roles and unlock buildings.
- Makes city orders react to economic pressure: markets protect gold income, farms protect food growth, workshops support production, and recruitment pauses when the realm cannot sustain its army.
- Gates new settlements on treasury reserves, net income and nearby military threats; chooses expansion hexes by terrain yield, local resources, neutral-site proximity and distance from rival cities.
- Selects active war destinations by distance, relative force strength and threats to the kingdom's own cities; armies do not abandon an active war to pursue neutral sites.
- Keeps AI plans transient, existing role/building/resource IDs unchanged and `SAVE_VERSION` at 1.
- Adds strategic planner smoke coverage and static QA guards. Godot 4.7.2 import, parser, smoke tests and visual map captures run in GitHub Actions.

## v0.31.0 — AI Neutral Site Expeditions

- Gives each living AI kingdom a peaceful-world objective: it can reserve a nearby neutral site and move its army toward it when no active war target takes priority.
- Prevents living AI kingdoms from selecting the same reserved target; army size and estimated force strength gate expeditions against stronger guard tiers.
- Resolves AI-vs-neutral encounters through a deterministic, bounded strategic skirmish using unit role damage, veterancy, current health and armor. Defeated guards and guardian health persist for a later expedition.
- AI victories record the capturing kingdom and campaign turn, transfer the existing resource reward to the nearest AI city and apply location-specific effects to surviving troops.
- Gives AI-owned abandoned mines +2 stored production per turn for the nearest city; player mine income is restricted to player-owned sites.
- Shows the capturing kingdom when the player taps an explored, AI-cleared location.
- Adds regression coverage for AI target assignment, movement, victory, reward payment and ownership normalization. `SAVE_VERSION` remains 1; legacy cleared sites default to player ownership.
- Static project validation: 169/169 checks passed locally; Godot 4.7.2 import, parser, smoke tests and map captures run in GitHub Actions for the release branch.

## v0.30.0 — Neutral Sites & Exploration Expansion

- Gives all five existing neutral location types a distinct post-victory effect while retaining their original resource rewards and stable location IDs.
- Ancient ruins reveal a remote five-hex survey centered twelve hexes from the ruin; monster lairs grant +12 XP to each surviving troop; shrines restore the ruler; mercenary camps recruit one swordsman when army capacity allows or grant 25 gold when full.
- Cleared abandoned mines become persistent economic sites, granting +2 stored production per campaign turn to the nearest player city.
- Changes the scout-report event to reveal a deterministic remote radius-four area centered twelve hexes from the army, beyond normal army vision.
- Keeps neutral-site state in the existing location records and reuses the existing three resources; no save-schema version bump or new campaign resource is introduced.
- Fixes Godot 4.7.2 smoke-test regressions involving typed empty arrays, typed faction building lists, updated AI war-only movement, current animated-sprite rendering, the faction-founding restart flow and the current mobile HUD layout.
- Updates H regression coverage and static QA guards. Full Godot 4.7.2 runtime results are recorded in `QA_REPORT_v0.30.0.txt` after the branch run.

## v0.29.0 — Diplomacy & AI Kingdoms
- Adds five deterministic diplomatic personalities for the nine existing AI kingdoms.
- Adds a 45-pair player/AI relationship matrix with canonical keys and bounded relationship values.
- Adds peace, war, trade, alliance, tribute and vassal treaties with defined durations, income and capped gold transfers.
- Adds explainable deterministic acceptance weights, incoming proposals, stale-offer validation and negotiation cooldowns.
- Adds player/AI declarations of war, border tension, war causes, war exhaustion, AI-AI conflict resolution and four-turn truces.
- AI armies select only realms with an active war treaty as strategic targets.
- Adds the mobile diplomacy panel and relationship/treaty/war information.
- Adds optional `diplomacy_relations` and `pending_diplomacy_offers` save fields; `SAVE_VERSION` remains 1 and legacy saves receive defaults.
- Adds `DIPLOMACY.md`, `diplomacy_smoke_test.gd` and static QA guards.
- Static validation: 162/162. Godot parser/import, runtime smoke tests and Android validation remain pending because the Godot executable is unavailable in the build environment.

## v0.28.0 — Faction Founding & Kingdom Identity
- Adds a new-campaign founding panel with four peoples, four cultures, exactly two different traits and an editable kingdom name.
- Adds data-driven faction bonuses to the existing three-resource economy, recruitment costs, army upkeep, scouting radius and province capacity; no new resources or role IDs are introduced.
- Adds one-time starting resource/experience bonuses for the player and all nine AI kingdoms.
- AI kingdoms receive deterministic faction identities and use matching income, recruitment and upkeep modifiers.
- Adds a scrollable faction setup surface with a fixed 56 dp confirmation button and blocks map commands until founding is confirmed.
- Adds optional `player_faction` and `kingdoms[].faction` save fields; `SAVE_VERSION` remains 1 and legacy saves receive neutral/stable faction identities without retroactive starting bonuses.
- Adds `faction_setup_smoke_test.gd` and static QA guards for faction choices, modifiers, AI starting bonuses, save fallback and mobile setup behavior.
- Static validation: 140/140. Godot parser/import, runtime smoke tests and Android validation remain pending because the Godot executable is unavailable in the build environment.

## v0.27.2 — GDScript Typing & Warning Hotfix
- Fixes the `valid_province` type-inference error by explicitly typing the source cell value, validated array and boolean result.
- Renames `_make_city_record()`'s `name` parameter to `city_display_name`, avoiding `Node.name` shadowing.
- Renames `get_world_owner_at()` city-cell locals to `player_city_hex` and `kingdom_city_hex`.
- Replaces two city-distance integer-division expressions with the existing typed `WorldGeneratorScript.hex_distance()` helper.
- Adds regression checks for each reported error/warning.
- No gameplay values, persistent JSON fields, unit/building/resource IDs or save schema changed; save schema remains version 1.
- Static validation: 117/117. Godot parser/import and Android runtime checks remain pending.

## v0.27.1 — Campaign Loading Hotfix
- Fixes the GDScript parse error in `CampaignState.load_campaign()`: the per-city buildings array is now named `city_buildings_data`, avoiding a second declaration of `loaded_buildings` in the same function scope.
- No gameplay values, save fields, city data, building IDs, resource IDs or serialization behavior are changed.
- Adds a static QA regression guard for the exact duplicate-local declaration.
- Keeps campaign save schema version 1.
- Static validation: 113/113. Godot parser/import and Android runtime checks remain pending.

## v0.27.0 — World Exploration & Neutral Sites
- Adds up to 72 deterministic neutral points of interest with five terrain-compatible types and minimum five-hex spacing.
- Ensures at least four opening exploration targets in the start ring through a deterministic fallback candidate pool.
- Adds three guard tiers (3/5/8 troops), veteran experience, separate guardian commanders and persistent retreat damage.
- Victory clears a site and transfers its existing-resource reward to the nearest player city; cleared map history persists under the player's army marker.
- Adds six deterministic campaign events every five turns, each with two choices and cost/population validation.
- Reuses only gold, food, stored production, population, fog-of-war reveal and existing troop experience; no fourth resource is added.
- AI city founding and next-step army movement avoid neutral site hexes; AI neutral battles remain deferred.
- Keeps save schema version 1 with deterministic defaults for legacy saves.
- Static validation: 112/112. Godot parser/import and Android runtime checks remain pending.

## v0.25.0 — Army Veterancy & Upgrades
- Gives each surviving non-commander troop individual battle XP using `clamp(6 + kills × 8 + floor(damage / 30), 6, 30)`.
- Adds Recruit, Trained, Veteran and Elite ranks at 0/40/100/180 cumulative XP.
- Adds modest veteran bonuses to attack damage and armour without increasing max HP or healing.
- Adds two city-purchased upgrade ranks for all four stable unit role IDs, gated by existing buildings.
- Adds survivor XP and promotions to the tactical battle report.
- Preserves enemy survivors' veterancy through AI kingdom normalization.
- Keeps save schema version 1; old unit records default to 0 XP and missing army upgrade data defaults to rank 0.
- Static validation: 78/78. Godot runtime/parser and Android tests remain pending.

# Changelog

## v0.24.1 — Tactical Combat Expansion
- Completes the planned tactical-combat batch: terrain gameplay, flanking/status effects, role-aware target selection and battle-result statistics.
- Adds four symmetric seed-derived gameplay zones for woodland, highlands and marsh battles; grassland remains neutral.
- Adds forest cover (−10% movement, −18% incoming ranged damage), high ground (archer +10% ranged damage, −8% incoming ranged damage, −5% movement), and marsh (infantry −18% speed, cavalry −35% speed and no charge).
- Adds side/rear melee damage bonuses (+10%/+20%), a 1.8-second exposed status (+10% incoming damage), and +1 frontal armour under HOLD.
- Adds a light temporary status marker, role-aware target scoring and flank-hit statistics.
- Preserves the flat collider, current unit IDs, unit base catalog values, army cap, commander data and save-schema version.
- Adds terrain, flanking/status and AI target scoring smoke-test sources.
- Static validation: 70/70. Godot runtime/parser and Android tests remain pending.

## v0.24.0 — Tactical Flanking & Status (merged into v0.24.1 package)
- Adds the flank arc classification, side/rear modifiers, exposed status and HOLD frontal armour bonus.

## v0.23.0 — Tactical Terrain Zones (merged into v0.24.1 package)
- Adds deterministic non-colliding forest, high-ground and marsh zones to existing battle biomes.

## v0.21.1 — Pixel Terrain Type Fix
- Fixes the Sprite3D pixel-filter assignments to use `BaseMaterial3D.TEXTURE_FILTER_NEAREST`, matching the property enum expected by Godot 4.7.2.
- Adds a battlefield smoke-test assertion for nearest-neighbour filtering on billboard terrain props.
- Adds a static QA guard against reintroducing the CanvasItem/BaseMaterial3D enum mismatch.
- No changes to terrain art, units, cavalry, combat, AI, input, collision or save data.
- Static validation and ZIP integrity are re-run for this hotfix. Godot runtime and Android testing remain separate checks.


## v0.21.0 — Mythryl Pixel Terrain Battlefield
- Replaces the previous tactical ground texture and Tactics Terrain dressing with the user-supplied Mythryl Studio 2D Pixel Terrain 64px Free Edition.
- Builds the battle surface from true isometric 64x32 diamond tiles: varied grass, dirt roads, grass/dirt corner blends, shallow water and shoreline transitions.
- Batches the complete ground surface into one mesh and one atlas material to avoid a draw call per tile.
- Adds pack-native trees, pines, bushes, rocks, flowers and grass-cliff sprites across the four tactical biomes.
- Keeps props visual-only; no terrain collision, height rules or pathfinding changes are introduced.
- Preserves the original battlefield dimensions, movement plane, ground collider, camera, all unit sprites/animations (including cavalry), combat logic, AI, orders, projectiles, strategic map, campaign and save schema.
- Static validation: 48/48. Godot runtime and physical Android validation remain pending.

## v0.20.0 — Pixel Cavalry & 2.5D Battlefield
- Replaces the procedural low-poly cavalry with mounted pixel-art sheets for both factions.
- Adds mounted idle, gallop/run, rearing attack and jump/charge animations.
- Adds a nearest-filtered pixel-style ground surface and biome-aware battlefield dressing.
- Preserves the original movement plane, ground collider and combat simulation.

## v0.19.3 — Attack Command Reliability
- Makes a direct attack order clear stale cooldowns and immediately activate the unit.
- Prevents ally-separation steering from pushing units away from an ordered enemy.
- Directly ordered archers fire inside attack range instead of retreating due to preferred spacing.
- Adds regression coverage for attack orders, pursuit, stale cooldown and close-range ranged fire.
- Preserves gameplay stats, damage, AI and saves.

## v0.19.2 — Melee Contact Hotfix
- Restores the original melee reach when starting an attack.
- Commits a melee strike through its visible contact frame rather than rechecking a smaller radius after the wind-up.
- Prevents small target movement from cancelling a valid hit.
- Adds a regression test for a moving target.
- Preserves combat stats, AI, ranged timing, animations and save data.

## v0.19.1 — Combat Readability Pass
- Applies melee damage at the weapon-contact frame rather than at swing start.
- Delays arrow creation until the bow release frame.
- Turns sprites toward active targets during movement and combat.
- Ignores dead/corpse targets and cancels unfinished hits/projectiles when new orders arrive.
- Adds guard and lancer defence recovery poses, with more proportional lancer scaling.
- Adds smoke tests for hit timing, arrow release, corpses and order cancellation.
- Preserves unit stats, damage, cooldowns, AI and save data.

## v0.22.0 — Strategy & UI Icon Integration
- Integrates both supplied icon sets while retaining their source licences and original variants in the project.
- Gives strategic capitals and towns distinct player/AI pixel-art settlement markers; uses crossed swords for armies and a worker sprite for settlers.
- Adds compact gold, food and stored-production indicators to the mobile HUD and city panel.
- Adds contextual icons to city buildings, troop recruitment, attack, army and city actions.
- Keeps only implemented resources visible; wood and stone are not added to campaign economy or saves.
- Does not change campaign balance, combat, AI, tactical battlefield, controls or save format.
- Static validation and archive integrity are checked; Godot runtime and Android checks remain pending.

## UI skin
- Panels, buttons and focus frame now use 9-slice textures from Pixel UI Fantasy Free (CC BY 4.0), recoloured to the game palette. Flat styles remain as fallback. Not runtime-tested; open in Godot to import the PNGs.

## v0.26.0 — City Development & Economy
- Adds three population-based city levels (Settlement 1–7, City 8–13, Metropolis 14–20) and province capacities of 1/3/5.
- Adds four one-time specializations: +20% food, +20% gold, +20% production, or −10% gold recruitment cost.
- Adds four terrain-bound adjacent province improvements, each producing +2 of one existing resource per turn.
- Adds level-two and level-three upgrades for all six existing building IDs.
- Adds per-troop gold upkeep: melee 0.8, ranged 0.8, spear 0.9, cavalry 1.4; total is rounded up and paid from city treasuries after income.
- Adds a mobile city panel section for specialization, province improvements, building upgrades and army upkeep.
- Extends the AI economy with specializations, province projects, building upgrades and upkeep; capital AI prioritizes a market before repeated recruitment.
- Preserves the three-resource economy, stable resource/building/unit IDs, 24-troop cap and save schema version 1.
- Static validation: 93/93. Godot parser/import/runtime and Android tests remain pending.

  
## v0.39 — Block 6: tactical battle forecast

- Adds a non-mutating strategic forecast before kingdom battles, showing estimated victory chance, uncertainty range, force counts and projected losses.
- Reuses unit catalogue statistics, current health, veterancy, army upgrades, anti-cavalry/charge modifiers, role-target preferences, commander stats and average biome modifiers.
- Requires a separate confirmation to enter the existing tactical scene. The forecast never auto-resolves a battle and never changes campaign state.
- Documents the limits: formations, flanking, real-time orders and ability timing can change the actual result. Save schema remains version 1.
- Adds `battle_estimator_smoke_test.gd` for deterministic calculations, matchups, terrain, commanders and non-mutation.

## v0.39.1 — Faction-native pixel graphics

- Replaces the generic map capital/town markers with four faction-specific architecture families: Riverfolk, Stoneborn, Steppe Clans and Woodland Kin. Capital and ordinary town sprites use different silhouettes.
- Gives the four playable peoples their own 16×32 standard and assigns nine additional unique standards to the nine AI kingdoms. Owner banners are visible on cities, outposts and moving army markers.
- Replaces placeholder neutral-site symbols with separate ruins, lair, mine, shrine, mercenary camp and leyline icons. Uncleared sites also show a type-specific guardian portrait.
- Gives farms, trade posts, forest camps, quarries, watchtowers and arcane conduits separate strategic-map icons.
- Packs 33 selected source sprites at their native dimensions into a 512×512 lossless WebP atlas; the runtime caches AtlasTexture regions. The strategic map uses nearest filtering and fits buildings by their longest side without squashing their proportions.
- Includes both supplied source licences and credits. The source archives and individual sprite files are not redistributed.
- Does not change gameplay IDs, combat logic or campaign save version 1.
- Local validation: Python static QA **408/408**; visual-asset validator **145/145**. Godot 4.7.2 import, parser, runtime smoke tests and in-engine map captures remain tracked in CI; Android performance requires device testing.


## Project Ember v0.39.1 — Conquest Stage 1a

- Adds separate saved garrison rosters to player and AI cities while preserving campaign save version 1 and loading old records with safe defaults.
- Newly generated AI capitals receive a two-squad defensive garrison; other AI cities receive one squad.
- Adds a mobile city-panel garrison section with touch-sized controls to transfer existing squads into and out of the selected city's garrison.
- Prevents transferring the final field squad into a garrison, but still allows troops to be recalled into an empty field army.
- Charges full-rate maintenance for player and AI garrisons in the existing military upkeep calculation.
- Enables city assaults only after the defending kingdom's field army has been defeated. The existing tactical battle scene then fights the city's garrison as a separate force.
- On victory, transfers the city to the player's settlement list with an empty garrison and removes it from the former kingdom. Empty-garrison cities are captured without launching an empty battle.
- A kingdom that loses its final city remains dormant until Stage 1b adds full kingdom elimination.
- AI sieges, the automated/manual city-defense setting, kingdom elimination and player-capital defeat remain in the next stages.
- Adds Stage 1a smoke coverage for army/garrison transfers, upkeep, battle gating, city capture and legacy AI city defaults.


## Project Ember v0.39.1 — Conquest Stage 1b

- Gives AI war planners concrete city targets: armies first engage the defending field force, then besiege city garrisons as separate forces.
- Adds deterministic AI-vs-AI field battles and city sieges. Surviving attackers occupy a captured city as its new garrison, up to the 12-squad capacity.
- Adds a campaign setting under Settings → City Defense: **Автобой** (default) or **Ручной бой**. The choice is saved with the campaign; older saves default safely to automatic defense.
- In automatic mode, AI attacks resolve during the turn without opening a manual battle. In manual mode, the turn pauses at the siege and launches the existing tactical scene with the city's garrison as the defending player force.
- A successful manual defense keeps surviving defenders in the city and does not replace or move the separate field army. If defense fails, the city transfers to the attacker together with surviving attackers.
- When a realm loses its final city, it is marked eliminated, its field army and outposts are removed, and bilateral treaties, war references, casus belli, containment coalitions and pending offers are cleaned.
- Eliminated realms no longer count toward the magic-victory race and are identified in the diplomacy panel. The UI shows the number of surviving kingdoms.
- The player's original capital cell and capital-loss state are persisted separately. Losing the capital is detected and recorded for Stage 1c; the final defeat screen and end-of-campaign handling remain deferred.
- AI garrison maintenance is included in both turn payments and strategic economy planning.
- Keeps `SAVE_VERSION = 1`; missing defense settings in legacy saves resolve to automatic defense.
- Adds Stage 1b smoke tests for war target selection, auto/manual sieges, city garrison preservation, kingdom elimination and diplomacy cleanup.
