extends Node

## Shared campaign state for the strategy map, city economy and tactical battles.
## Only persistent data is stored here; scene nodes and UI remain in their own scenes.

const UNIT_CATALOG_SCRIPT = preload("res://scripts/unit_catalog.gd")
const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")
const EarlyRushTelemetryScript = preload("res://scripts/early_rush_telemetry.gd")
const ArmyUpgradeCatalogScript = preload("res://scripts/army_upgrade_catalog.gd")
const CityDevelopmentCatalogScript = preload("res://scripts/city_development_catalog.gd")
const CitySiegeCatalogScript = preload("res://scripts/city_siege_catalog.gd")
const TerritoryCatalogScript = preload("res://scripts/territory_catalog.gd")
const BattlefieldBiomesScript = preload("res://scripts/battlefield_biomes.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")
const KingdomAIScript = preload("res://scripts/kingdom_ai.gd")
const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")
const WorldEventCatalogScript = preload("res://scripts/world_event_catalog.gd")
const WorldEventDirectorScript = preload("res://scripts/world_event_director.gd")
const RandomEventCatalogScript = preload("res://scripts/world_random_event_catalog.gd")
const FactionCatalogScript = preload("res://scripts/faction_catalog.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const LordCatalogScript = preload("res://scripts/lord_catalog.gd")
const ItemCatalogScript = preload("res://scripts/item_catalog.gd")
const CommanderStatsScript = preload("res://scripts/commander_stats.gd")
const SettlementCatalogScript = preload("res://scripts/settlement_catalog.gd")
const ArcaneVictoryCatalogScript = preload("res://scripts/arcane_victory_catalog.gd")
const BattleEstimatorScript = preload("res://scripts/battle_estimator.gd")
const HeroAbilityCatalogScript = preload("res://scripts/hero_ability_catalog.gd")
const HeroAbilityBattlePolicyScript = preload("res://scripts/hero_ability_battle_policy.gd")
const BattleAutoResolverScript = preload("res://scripts/battle_auto_resolver.gd")
const ConquestCatalogScript = preload("res://scripts/conquest_catalog.gd")
const CampaignSetupCatalogScript = preload("res://scripts/campaign_setup_catalog.gd")
const WorldLocationGenerationWorkerScript = preload("res://scripts/world_location_generation_worker.gd")
const CampaignSaveLoadWorkerScript = preload("res://scripts/campaign_save_load_worker.gd")
const StrategicMapDetailsScript = preload("res://scripts/strategic_map_details.gd")
const ROLE_MELEE := UNIT_CATALOG_SCRIPT.ROLE_MELEE
const ROLE_RANGED := UNIT_CATALOG_SCRIPT.ROLE_RANGED
const ROLE_SPEAR := UNIT_CATALOG_SCRIPT.ROLE_SPEAR
const ROLE_CAVALRY := UNIT_CATALOG_SCRIPT.ROLE_CAVALRY
const ARMY_CAPACITY := 24
const MAX_PLAYER_ARMIES := 4
const PRIMARY_PLAYER_ARMY_ID := "army_primary"
const SAVE_PATH := "user://project_ember_campaign.json"
const SAVE_TEMP_PATH := SAVE_PATH + ".tmp"
const SAVE_BACKUP_PATH := SAVE_PATH + ".bak"
const SAVE_VERSION := 1
const SAVE_ARRAY_FIELDS: Array[String] = [
	"explored_cells", "neutral_locations", "kingdoms", "pending_diplomacy_offers",
	"player_units", "player_armies", "enemy_units", "hero_roster", "city_buildings",
	"city_build_queue", "cities", "trade_routes", "outposts",
]
const SAVE_DICTIONARY_ARRAY_FIELDS: Array[String] = [
	"neutral_locations", "kingdoms", "pending_diplomacy_offers", "player_units",
	"player_armies", "enemy_units", "hero_roster", "city_build_queue", "cities",
	"trade_routes", "outposts",
]
const SAVE_STRING_ARRAY_FIELDS: Array[String] = ["city_buildings"]
const SAVE_INTEGER_ARRAY_FIELDS: Array[String] = ["explored_cells"]
const SAVE_DICTIONARY_FIELDS: Array[String] = [
	"army_upgrades", "player_hero", "player_faction", "enemy_hero",
	"player_diplomacy_profile", "diplomacy_relations", "campaign_statistics",
	"pending_world_event", "world_event_director_state", "last_battle_result",
]
const SAVE_BOOLEAN_FIELDS: Array[String] = [
	"tutorial_completed", "enemy_present", "last_battle_report_pending", "city_founded",
	"settler_active", "campaign_lost", "player_capital_lost",
]
const SAVE_STRING_FIELDS: Array[String] = [
	"world_size_id", "difficulty_id", "campaign_end_reason", "city_defense_mode",
	"city_name", "selected_player_army_id", "active_hero_id", "last_world_event_text",
]
const SAVE_INTEGER_FIELDS: Array[String] = [
	"version", "world_seed", "world_generation_version", "battle_reward_counter",
	"arcane_victory_progress", "last_arcane_power_gain", "campaign_winner_id", "turn_number", "world_events_resolved",
	"player_moves_left", "army_upkeep_last_due", "army_upkeep_last_paid", "city_population",
	"city_food", "city_gold", "city_production_bank", "active_city_id", "settler_moves_left",
	"settler_origin_city_id", "settlement_upkeep_last_due", "settlement_upkeep_last_paid",
]
const WORLD_RADIUS := WorldGeneratorScript.WORLD_RADIUS
const WORLD_HEX_COUNT := WorldGeneratorScript.WORLD_HEX_COUNT
const KINGDOM_COUNT := WorldGeneratorScript.KINGDOM_COUNT
const MAX_TRADE_ROUTE_DISTANCE := 18
const MAX_TRADE_ROUTES_PER_CITY := 2
const TRADE_ROUTE_GOLD_PER_CITY := 1
const TRADE_ROUTE_BASE_GOLD_COST := 16
const TRADE_ROUTE_GOLD_PER_HEX := 3
const TRADE_ROUTE_BASE_PRODUCTION_COST := 3
const TRADE_ROUTE_PRODUCTION_PER_HEX := 1

const CITY_BUILDINGS := {
	"farm": {
		"name": "Ферма",
		"gold_cost": 25,
		"production_cost": 5,
		"description": "+5 еды каждый ход",
	},
	"market": {
		"name": "Рынок",
		"gold_cost": 35,
		"production_cost": 6,
		"description": "+4 золота каждый ход",
	},
	"workshop": {
		"name": "Мастерская",
		"gold_cost": 45,
		"production_cost": 8,
		"description": "+3 производства каждый ход",
	},
	"barracks": {
		"name": "Казармы",
		"gold_cost": 50,
		"production_cost": 8,
		"description": "Открывают найм мечников и копейщиков",
	},
	"archery_range": {
		"name": "Стрельбище",
		"gold_cost": 40,
		"production_cost": 8,
		"description": "Открывает найм лучников · нужны казармы",
	},
	"stable": {
		"name": "Конюшня",
		"gold_cost": 60,
		"production_cost": 10,
		"description": "Открывает найм кавалерии · нужны казармы",
	},
	"walls": {
		"name": "Городские стены",
		"gold_cost": CitySiegeCatalogScript.WALL_GOLD_COST,
		"production_cost": CitySiegeCatalogScript.WALL_PRODUCTION_COST,
		"description": "Замедляют осаду и повышают защиту города",
	},
}

var _startup_loading_canvas: CanvasLayer
var _startup_loading_label: Label
var _startup_loading_bar: ProgressBar
var _startup_campaign_read_worker: RefCounted
var _startup_campaign_read_task_id: int = -1
var _startup_world_prewarm_worker: RefCounted
var _startup_world_prewarm_task_id: int = -1
var _initial_world_prewarm_ms: float = -1.0
var _initial_campaign_read_ms: float = -1.0
var _initial_campaign_apply_ms: float = -1.0
var _startup_campaign_preloaded_data: Dictionary = {}
var _startup_campaign_preloaded_from_backup: bool = false
var campaign_started: bool = false
var campaign_lost: bool = false
var turn_number: int = 1
var player_moves_left: int = 1
var player_cell: Vector2i = Vector2i(-2, 0)
var enemy_cell: Vector2i = Vector2i(2, 0)
var enemy_present: bool = true
var player_units: Array[Dictionary] = []
var army_upgrades: Dictionary = {"melee": 0, "ranged": 0, "spear": 0, "cavalry": 0}
var player_armies: Array[Dictionary] = []
var selected_player_army_id: String = PRIMARY_PLAYER_ARMY_ID
var enemy_units: Array[Dictionary] = []
var player_hero: Dictionary = {}
var hero_roster: Array[Dictionary] = []
var active_hero_id: String = "hero_ruler"
var player_faction: Dictionary = FactionCatalogScript.get_legacy_selection()
var faction_setup_pending: bool = false
var enemy_hero: Dictionary = {}
var world_seed: int = WorldGeneratorScript.DEFAULT_SEED
var world_generation_version: int = WorldGeneratorScript.WORLD_GENERATION_VERSION
var world_size_id: String = CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID
var difficulty_id: String = CampaignSetupCatalogScript.DEFAULT_DIFFICULTY_ID
var tutorial_completed: bool = false
var kingdoms: Array[Dictionary] = []
var diplomacy_relations: Dictionary = {}
var player_diplomacy_profile: Dictionary = {}
var arcane_victory_progress: int = 0
var last_arcane_power_gain: int = 0
var campaign_winner_id: int = -2
var campaign_end_reason: String = ""
var campaign_statistics: Dictionary = {
	"battles_total": 0,
	"battles_won": 0,
	"battles_lost": 0,
	"player_unit_losses": 0,
	"enemy_unit_losses": 0,
	"cities_captured": 0,
	"cities_lost": 0,
}
var pending_diplomacy_offers: Array[Dictionary] = []
var last_diplomacy_events: Array[String] = []
var last_kingdom_events: Array[String] = []
var neutral_locations: Array[Dictionary] = []
var pending_world_event: Dictionary = {}
var last_world_event_text: String = ""
var world_events_resolved: int = 0
var world_event_director_state: Dictionary = {}
var live_world_random_event_state: Dictionary = {}
var battle_kingdom_id: int = -1
var battle_target_type: String = "kingdom"
var battle_location_id: String = ""
var battle_city_index: int = -1
var battle_defender_units: Array[Dictionary] = []
var city_defense_mode: String = "auto"
var player_capital_cell: Vector2i = Vector2i(-3, 1)
var player_capital_lost: bool = false
var explored_cells: Dictionary = {}
var visible_cells: Dictionary = {}
## Shows the complete world only while the isolated Live World scene is active.
## This flag is runtime-only and is deliberately excluded from campaign saves.
var live_world_observer_mode: bool = false

const ARMY_VISION_RADIUS := 9
const CITY_VISION_RADIUS := 4
const SETTLER_VISION_RADIUS := 3

# First playable city: the capital exists from the start. Settler-based expansion
# is deliberately deferred until the basic city -> army -> battle loop is stable.
var city_founded: bool = true
var city_name: String = "Каменный Брод"
var city_cell: Vector2i = Vector2i(-3, 1)
var city_population: int = 5
var city_food: int = 8
var city_gold: int = 120
var city_production_bank: int = 0
var city_buildings: Array[String] = []
var city_build_queue: Array[Dictionary] = []
var city_last_event: String = ""
var city_specialization: String = ""
var city_building_levels: Dictionary = {}
var city_province_improvements: Array[Dictionary] = []
var city_garrison: Array[Dictionary] = []
var army_upkeep_last_due: int = 0
var army_upkeep_last_paid: int = 0
var cities: Array[Dictionary] = []
var trade_routes: Array[Dictionary] = []
var outposts: Array[Dictionary] = []
var active_city_id: int = 0
var settler_active: bool = false
var settler_cell: Vector2i = Vector2i.ZERO
var settler_moves_left: int = 1
var settler_origin_city_id: int = -1
var settlement_upkeep_last_due: int = 0
var settlement_upkeep_last_paid: int = 0

# Runtime-only Live World visual revisions. These counters are deliberately not
# part of SAVE_* fields: they are rebuilt from the loaded campaign and therefore
# do not change the save schema or SAVE_VERSION.
var live_world_revision_cities: int = 0
var live_world_revision_outposts: int = 0
var live_world_revision_ownership: int = 0
var live_world_revision_detail_geometry: int = 0
var live_world_revision_neutral_locations: int = 0
var live_world_revision_armies: int = 0
var live_world_revision_diplomacy: int = 0
var live_world_revision_trade_routes: int = 0
var live_world_revision_economy: int = 0
var _live_world_revision_fingerprints: Dictionary = {}

var battle_in_progress: bool = false
var battle_origin_cell: Vector2i = Vector2i.ZERO
var battle_enemy_cell: Vector2i = Vector2i.ZERO
# Runtime-only battle presentation data; deliberately excluded from campaign saves.
var battlefield_biome_id: String = BattlefieldBiomesScript.GRASSLAND
var battlefield_seed: int = 841207
var battle_territory_armor_bonus: float = 0.0
var battle_enemy_territory_armor_bonus: float = 0.0
var battle_reward_counter: int = 0
var last_battle_result: Dictionary = {}
var last_battle_report_pending: bool = false
var _prevent_save_overwrite: bool = false


func initialize_live_world_revisions() -> void:
	# Called after a Live World campaign has been created or loaded. Establish a
	# baseline without reporting the initial population as a runtime mutation.
	_live_world_revision_fingerprints = _build_live_world_revision_fingerprints({})


func update_live_world_revisions_from_turn_state(state_values: Dictionary) -> void:
	# The worker publishes detached containers. Compare only the compact fields
	# used by map layers; do not stringify or deep-copy whole campaign dictionaries.
	var next_fingerprints := _build_live_world_revision_fingerprints(state_values)
	for revision_name in [
		"cities", "outposts", "ownership", "detail_geometry",
		"neutral_locations", "armies", "diplomacy", "trade_routes", "economy",
	]:
		var next_value := int(next_fingerprints.get(revision_name, 0))
		var previous_value := int(_live_world_revision_fingerprints.get(revision_name, next_value))
		if next_value == previous_value:
			continue
		match revision_name:
			"cities": live_world_revision_cities += 1
			"outposts": live_world_revision_outposts += 1
			"ownership": live_world_revision_ownership += 1
			"detail_geometry": live_world_revision_detail_geometry += 1
			"neutral_locations": live_world_revision_neutral_locations += 1
			"armies": live_world_revision_armies += 1
			"diplomacy": live_world_revision_diplomacy += 1
			"trade_routes": live_world_revision_trade_routes += 1
			"economy": live_world_revision_economy += 1
	_live_world_revision_fingerprints = next_fingerprints


func _build_live_world_revision_fingerprints(state_values: Dictionary) -> Dictionary:
	var next_cities: Variant = state_values.get("cities", cities)
	var next_kingdoms: Variant = state_values.get("kingdoms", kingdoms)
	var next_outposts: Variant = state_values.get("outposts", outposts)
	var next_neutral: Variant = state_values.get("neutral_locations", neutral_locations)
	var next_armies: Variant = state_values.get("player_armies", player_armies)
	var next_relations: Variant = state_values.get("diplomacy_relations", diplomacy_relations)
	var next_routes: Variant = state_values.get("trade_routes", trade_routes)
	var city_parts: Array = []
	var outpost_parts: Array = []
	var owner_parts: Array = []
	var geometry_parts: Array = []
	var neutral_parts: Array = []
	var army_parts: Array = []
	var economy_parts: Array = []

	if next_cities is Array:
		for city_value in next_cities:
			_append_live_world_city_revision_parts(city_parts, owner_parts, geometry_parts, economy_parts, city_value, -1)
	if next_kingdoms is Array:
		for kingdom_index in range(next_kingdoms.size()):
			var kingdom_value: Variant = next_kingdoms[kingdom_index]
			if not kingdom_value is Dictionary:
				continue
			var kingdom: Dictionary = kingdom_value
			var alive := bool(kingdom.get("alive", true))
			var faction_value: Variant = kingdom.get("faction", {})
			var faction: Dictionary = faction_value if faction_value is Dictionary else {}
			var people_id_hash := str(faction.get("people_id", "stoneborn")).hash()
			owner_parts.append([kingdom_index, alive])
			city_parts.append(["faction", kingdom_index, people_id_hash])
			outpost_parts.append(["faction", kingdom_index, people_id_hash])
			var kingdom_cities: Variant = kingdom.get("cities", [])
			if kingdom_cities is Array:
				for city_value in kingdom_cities:
					_append_live_world_city_revision_parts(city_parts, owner_parts, geometry_parts, economy_parts, city_value, kingdom_index)
			var kingdom_outposts: Variant = kingdom.get("outposts", [])
			if kingdom_outposts is Array:
				for outpost_value in kingdom_outposts:
					_append_live_world_outpost_revision_parts(outpost_parts, geometry_parts, economy_parts, outpost_value, kingdom_index)
			var army_value: Variant = kingdom.get("army", [])
			army_parts.append([
				kingdom_index, alive,
				hash(army_value),
				hash(kingdom.get("army_cell", [])),
				int(kingdom.get("war_target_kingdom_id", -99)),
				str(kingdom.get("war_target_kind", "")).hash(),
				int(kingdom.get("war_target_city_index", -1)),
				hash(kingdom.get("war_target_cell", [])),
				str(kingdom.get("war_movement_status", "")).hash(),
			])
	if next_outposts is Array:
		var player_faction_value: Variant = state_values.get("player_faction", player_faction)
		var player_faction_record: Dictionary = player_faction_value if player_faction_value is Dictionary else {}
		var player_people_id_hash := str(player_faction_record.get("people_id", "stoneborn")).hash()
		city_parts.append(["player_faction", player_people_id_hash])
		outpost_parts.append(["player_faction", player_people_id_hash])
		for outpost_value in next_outposts:
			_append_live_world_outpost_revision_parts(outpost_parts, geometry_parts, economy_parts, outpost_value, -1)
	if next_neutral is Array:
		for neutral_value in next_neutral:
			if not neutral_value is Dictionary:
				continue
			var neutral: Dictionary = neutral_value
			var neutral_cell := WorldGeneratorScript.array_to_cell(neutral.get("cell", []), Vector2i(9999, 9999))
			neutral_parts.append([
				neutral_cell.x, neutral_cell.y,
				str(neutral.get("type", "ancient_ruins")).hash(),
				bool(neutral.get("cleared", false)),
				int(neutral.get("cleared_by", -2)),
				hash(neutral.get("garrison", [])),
			])
			geometry_parts.append([3, neutral_cell.x, neutral_cell.y])
	if next_armies is Array:
		for army_value in next_armies:
			if not army_value is Dictionary:
				continue
			var army: Dictionary = army_value
			army_parts.append([
				str(army.get("id", "")).hash(),
				hash(army),
			])

	return {
		"cities": hash(city_parts),
		"outposts": hash(outpost_parts),
		"ownership": hash(owner_parts),
		"detail_geometry": hash(geometry_parts),
		"neutral_locations": hash(neutral_parts),
		"armies": hash(army_parts),
		"diplomacy": hash(next_relations),
		"trade_routes": hash(next_routes),
		"economy": hash(economy_parts),
	}


func _append_live_world_city_revision_parts(
		city_parts: Array,
		owner_parts: Array,
		geometry_parts: Array,
		economy_parts: Array,
		city_value: Variant,
		owner_id: int
) -> void:
	if not city_value is Dictionary:
		return
	var city: Dictionary = city_value
	var cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
	var improvements: Variant = city.get("province_improvements", [])
	var active_events: Variant = city.get("active_random_events", [])
	var siege: Variant = city.get("siege_state", {})
	var building_levels: Variant = city.get("building_levels", {})
	var buildings: Variant = city.get("buildings", [])
	city_parts.append([
		owner_id, cell.x, cell.y,
		str(city.get("name", "Поселение")).hash(),
		CityDevelopmentCatalogScript.get_city_level(int(city.get("population", 1))),
		hash(improvements), hash(active_events), hash(buildings),
		int(building_levels.get("walls", 0)) if building_levels is Dictionary else 0,
		hash(siege),
	])
	owner_parts.append([owner_id, cell.x, cell.y])
	geometry_parts.append([1, owner_id, cell.x, cell.y])
	if improvements is Array:
		for improvement_value in improvements:
			if not improvement_value is Dictionary:
				continue
			var improvement: Dictionary = improvement_value
			var improvement_cell := WorldGeneratorScript.array_to_cell(improvement.get("cell", []), cell)
			geometry_parts.append([4, owner_id, improvement_cell.x, improvement_cell.y, str(improvement.get("id", "")).hash()])
	_append_live_world_economy_revision_parts(economy_parts, city)


func _append_live_world_outpost_revision_parts(
		outpost_parts: Array,
		geometry_parts: Array,
		economy_parts: Array,
		outpost_value: Variant,
		owner_id: int
) -> void:
	if not outpost_value is Dictionary:
		return
	var outpost: Dictionary = outpost_value
	var cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []), Vector2i(9999, 9999))
	outpost_parts.append([owner_id, cell.x, cell.y, str(outpost.get("name", "Застава")).hash()])
	geometry_parts.append([2, owner_id, cell.x, cell.y])
	_append_live_world_economy_revision_parts(economy_parts, outpost)


func _append_live_world_economy_revision_parts(target: Array, value: Variant) -> void:
	if not value is Dictionary:
		return
	var record: Dictionary = value
	var garrison: Variant = record.get("garrison", [])
	target.append([
		int(record.get("gold", 0)), int(record.get("food", 0)),
		int(record.get("production_bank", 0)), int(record.get("population", 0)),
		garrison.size() if garrison is Array else 0,
	])


func _exit_tree() -> void:
	# Startup workers may still be running when the application closes. Join
	# them before releasing their RefCounted callables and worker objects.
	_join_startup_worker_tasks()


func _join_startup_worker_tasks() -> void:
	# Claim each task ID before waiting. _exit_tree() and an interrupted startup
	# coroutine can both reach this helper in the same shutdown window; clearing
	# the shared ID first prevents a second wait on an already-joined task.
	var campaign_read_task_id := _startup_campaign_read_task_id
	_startup_campaign_read_task_id = -1
	if campaign_read_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(campaign_read_task_id)
	var world_prewarm_task_id := _startup_world_prewarm_task_id
	_startup_world_prewarm_task_id = -1
	if world_prewarm_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(world_prewarm_task_id)
	_startup_campaign_read_worker = null
	_startup_world_prewarm_worker = null


func _ready() -> void:
	_create_startup_loading_overlay()
	_set_startup_loading_progress(8.0, "Чтение сохранённой кампании…")
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var campaign_loaded := await _load_campaign_during_startup()
	if not is_inside_tree():
		return
	if campaign_loaded:
		_set_startup_loading_progress(100.0, "Кампания загружена")
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_hide_startup_loading_overlay()
		return
	var prewarm_started_usec := Time.get_ticks_usec()
	await _warm_default_world_locations_async()
	if not is_inside_tree():
		return
	_initial_world_prewarm_ms = float(Time.get_ticks_usec() - prewarm_started_usec) / 1000.0
	if FileAccess.file_exists(SAVE_PATH) and not _preserve_unreadable_save():
		EmberDiagnostics.record_error_once("campaign-preserve-failed", "Не удалось сохранить копию повреждённого файла кампании. Автосохранение отключено для защиты данных.", "CampaignState._ready", true)
		push_error("Project Ember: the existing save could not be backed up; automatic saving is disabled to protect it.")
		_set_startup_loading_progress(94.0, "Сохранение исходного файла перед запуском…")
		prepare_new_campaign(true)
	else:
		_set_startup_loading_progress(94.0, "Создание начального состояния мира…")
		prepare_new_campaign(false)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_hide_startup_loading_overlay()


func _load_campaign_during_startup() -> bool:
	var worker := CampaignSaveLoadWorkerScript.new()
	_startup_campaign_read_worker = worker
	var read_started_usec := Time.get_ticks_usec()
	_startup_campaign_read_task_id = WorkerThreadPool.add_task(
		Callable(worker, "read_campaign_save").bind(
			SAVE_PATH,
			SAVE_BACKUP_PATH,
			SAVE_VERSION,
			SAVE_ARRAY_FIELDS,
			SAVE_DICTIONARY_FIELDS,
			SAVE_BOOLEAN_FIELDS,
			SAVE_STRING_FIELDS,
			SAVE_INTEGER_FIELDS,
			SAVE_DICTIONARY_ARRAY_FIELDS,
			SAVE_STRING_ARRAY_FIELDS,
			SAVE_INTEGER_ARRAY_FIELDS
		),
		false,
		"Project Ember campaign save read and validation"
	)
	if _startup_campaign_read_task_id < 0:
		_startup_campaign_read_worker = null
		return load_campaign()
	var progress_value := 10.0
	while not WorkerThreadPool.is_task_completed(_startup_campaign_read_task_id):
		progress_value = minf(24.0, progress_value + 0.12)
		_set_startup_loading_progress(progress_value, "Чтение и проверка сохранения…")
		await get_tree().process_frame
		if not is_inside_tree():
			_join_startup_worker_tasks()
			return false
	_join_startup_worker_tasks_for_campaign_read()
	_initial_campaign_read_ms = float(Time.get_ticks_usec() - read_started_usec) / 1000.0
	var result := worker.take_result()
	_startup_campaign_read_worker = null
	if not bool(result.get("success", false)):
		return false
	var payload_value: Variant = result.get("payload", {})
	if not payload_value is Dictionary:
		return false
	_startup_campaign_preloaded_data = payload_value
	_startup_campaign_preloaded_from_backup = bool(result.get("loaded_from_backup", false))
	_set_startup_loading_progress(25.0, "Применение состояния кампании…")
	var apply_started_usec := Time.get_ticks_usec()
	var loaded := load_campaign()
	_initial_campaign_apply_ms = float(Time.get_ticks_usec() - apply_started_usec) / 1000.0
	return loaded


func _join_startup_worker_tasks_for_campaign_read() -> void:
	var campaign_read_task_id := _startup_campaign_read_task_id
	_startup_campaign_read_task_id = -1
	if campaign_read_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(campaign_read_task_id)


func get_initial_campaign_read_ms() -> float:
	return _initial_campaign_read_ms


func get_initial_campaign_apply_ms() -> float:
	return _initial_campaign_apply_ms


func _create_startup_loading_overlay() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "CampaignStartupLoadingOverlay"
	canvas.layer = 125
	add_child(canvas)
	_startup_loading_canvas = canvas
	var background := ColorRect.new()
	background.color = Color("#09131c")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(280.0, 110.0)
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	panel.add_child(layout)
	var title := Label.new()
	title.text = "PROJECT EMBER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#e8c98a"))
	layout.add_child(title)
	_startup_loading_label = Label.new()
	_startup_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_startup_loading_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_startup_loading_label)
	_startup_loading_bar = ProgressBar.new()
	_startup_loading_bar.min_value = 0.0
	_startup_loading_bar.max_value = 100.0
	_startup_loading_bar.show_percentage = false
	_startup_loading_bar.custom_minimum_size = Vector2(250.0, 8.0)
	layout.add_child(_startup_loading_bar)


func _set_startup_loading_progress(value: float, message: String) -> void:
	if is_instance_valid(_startup_loading_label):
		_startup_loading_label.text = message
	if is_instance_valid(_startup_loading_bar):
		_startup_loading_bar.value = clampf(value, 0.0, 100.0)


func _hide_startup_loading_overlay() -> void:
	if is_instance_valid(_startup_loading_canvas):
		_startup_loading_canvas.queue_free()
	_startup_loading_canvas = null
	_startup_loading_label = null
	_startup_loading_bar = null


func _warm_default_world_locations_async() -> void:
	_set_startup_loading_progress(28.0, "Подготовка рельефа и точек интереса мира…")
	var startup_world_size := CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(startup_world_size))
	var worker := WorldLocationGenerationWorkerScript.new()
	_startup_world_prewarm_worker = worker
	_startup_world_prewarm_task_id = WorkerThreadPool.add_task(
		Callable(worker, "warm_cache").bind(WorldGeneratorScript.DEFAULT_SEED, WorldGeneratorScript.WORLD_GENERATION_VERSION),
		false,
		"Project Ember startup world pre-generation"
	)
	if _startup_world_prewarm_task_id < 0:
		_startup_world_prewarm_worker = null
		WorldLocationCatalogScript.generate_locations(WorldGeneratorScript.DEFAULT_SEED, WorldGeneratorScript.WORLD_GENERATION_VERSION)
		return
	var progress_value := 32.0
	while not WorkerThreadPool.is_task_completed(_startup_world_prewarm_task_id):
		progress_value = minf(88.0, progress_value + 0.18)
		_set_startup_loading_progress(progress_value, "Формирование точек интереса…")
		await get_tree().process_frame
		if not is_inside_tree():
			_join_startup_worker_tasks()
			return
	var world_prewarm_task_id := _startup_world_prewarm_task_id
	_startup_world_prewarm_task_id = -1
	if world_prewarm_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(world_prewarm_task_id)
	_startup_world_prewarm_worker = null


func get_initial_world_prewarm_ms() -> float:
	return _initial_world_prewarm_ms


@warning_ignore("unused_parameter")
func prepare_new_campaign(
		preserve_existing_save: bool = false,
		selected_world_size_id: String = CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID,
		selected_difficulty_id: String = CampaignSetupCatalogScript.DEFAULT_DIFFICULTY_ID,
		selected_world_seed: int = -1
) -> void:
	## Builds a fresh campaign in memory and waits for the player to choose a faction.
	## A protected unreadable save is never overwritten by the setup confirmation.
	world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(selected_world_size_id)
	difficulty_id = CampaignSetupCatalogScript.normalize_difficulty_id(selected_difficulty_id)
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(world_size_id))
	new_campaign(false, selected_world_seed)
	player_faction = {}
	faction_setup_pending = true
	# Do not replace the previous campaign until the new faction is confirmed.
	_prevent_save_overwrite = true


func apply_player_faction(raw_selection: Dictionary) -> bool:
	if is_campaign_finished() or not faction_setup_pending or not FactionCatalogScript.is_valid_selection(raw_selection):
		return false
	player_faction = FactionCatalogScript.normalize_selection(raw_selection)
	player_diplomacy_profile = DiplomacyCatalogScript.normalize_leader_profile(
		{},
		DiplomacyCatalogScript.PLAYER_ID,
		player_faction,
		0,
		world_seed
	)
	DiplomacyCatalogScript.refresh_player_relationships(
		diplomacy_relations,
		kingdoms,
		player_diplomacy_profile
	)
	var starting_resources := FactionCatalogScript.apply_starting_bonus(
		player_faction,
		{"food": city_food, "gold": city_gold, "production": city_production_bank},
		player_units
	)
	city_food = int(starting_resources.get("food", city_food))
	city_gold = int(starting_resources.get("gold", city_gold))
	city_production_bank = int(starting_resources.get("production", city_production_bank))
	var setup_bonus := CampaignSetupCatalogScript.get_player_starting_bonus(difficulty_id)
	city_gold += maxi(0, int(setup_bonus.get("gold", 0)))
	city_food += maxi(0, int(setup_bonus.get("food", 0)))
	faction_setup_pending = false
	_prevent_save_overwrite = false
	_save_active_city()
	refresh_fog_of_war()
	save_campaign()
	EarlyRushTelemetryScript.start_campaign(_build_early_rush_context())
	return true


func get_player_faction_summary() -> String:
	if player_faction.is_empty() or str(player_faction.get("people_id", FactionCatalogScript.LEGACY_ID)) == FactionCatalogScript.LEGACY_ID:
		return "Наследная держава"
	var people_data := FactionCatalogScript.get_people(str(player_faction.get("people_id", "")))
	var culture_data := FactionCatalogScript.get_culture(str(player_faction.get("culture_id", "")))
	return "%s · %s" % [str(people_data.get("name", "Народ")), str(culture_data.get("name", "Культура"))]


func _preserve_unreadable_save() -> bool:
	var backup_path := SAVE_PATH + ".corrupt"
	var suffix := 1
	while FileAccess.file_exists(backup_path):
		backup_path = "%s.corrupt.%d" % [SAVE_PATH, suffix]
		suffix += 1
	var source_absolute := ProjectSettings.globalize_path(SAVE_PATH)
	var backup_absolute := ProjectSettings.globalize_path(backup_path)
	var copy_error: Error = DirAccess.copy_absolute(source_absolute, backup_absolute)
	if copy_error != OK:
		EmberDiagnostics.record_error_once("campaign-corrupt-copy", "Не удалось сохранить копию повреждённого файла кампании. Исходный файл не удалён.", "CampaignState._preserve_unreadable_save", true)
		push_error("Project Ember: could not preserve unreadable save. Error code: %d" % int(copy_error))
		return false
	EmberDiagnostics.record_warning_once("campaign-corrupt-save", "Основное сохранение не прошло проверку. Его копия сохранена отдельно; данные не перезаписывались автоматически.", "CampaignState._preserve_unreadable_save", true)
	push_warning("Project Ember: unreadable save preserved as %s before starting a fresh campaign." % backup_path)
	return true


func new_campaign(persist: bool = true, selected_world_seed: int = -1) -> void:
	world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(world_size_id)
	difficulty_id = CampaignSetupCatalogScript.normalize_difficulty_id(difficulty_id)
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(world_size_id))
	_prevent_save_overwrite = false
	faction_setup_pending = false
	player_faction = FactionCatalogScript.get_legacy_selection()
	campaign_started = true
	campaign_lost = false
	arcane_victory_progress = 0
	last_arcane_power_gain = 0
	campaign_winner_id = -2
	campaign_end_reason = ""
	campaign_statistics = _make_default_campaign_statistics()
	tutorial_completed = false
	turn_number = 1
	battle_reward_counter = 0
	player_moves_left = 1
	player_cell = Vector2i(-2, 0)
	world_seed = selected_world_seed if selected_world_seed >= 0 else WorldGeneratorScript.DEFAULT_SEED
	world_generation_version = WorldGeneratorScript.WORLD_GENERATION_VERSION
	player_units = _make_starting_army()
	army_upgrades = {"melee": 0, "ranged": 0, "spear": 0, "cavalry": 0}
	player_hero = _make_hero_record("Эдрик", "Правитель Каменного Брода")
	player_hero["id"] = "hero_ruler"
	player_hero["kind"] = "ruler"
	hero_roster = [player_hero.duplicate(true)]
	active_hero_id = "hero_ruler"
	player_armies.clear()
	selected_player_army_id = PRIMARY_PLAYER_ARMY_ID
	player_armies.append(_make_player_army_record(PRIMARY_PLAYER_ARMY_ID, "Первая армия", player_cell, player_units, active_hero_id, army_upgrades, player_moves_left))
	kingdoms = KingdomAIScript.create_initial_kingdoms(world_seed, difficulty_id)
	player_diplomacy_profile = DiplomacyCatalogScript.create_leader_profile(
		DiplomacyCatalogScript.PLAYER_ID,
		player_faction,
		0,
		world_seed
	)
	diplomacy_relations = DiplomacyCatalogScript.create_initial_relations(
		kingdoms.size(),
		world_seed,
		kingdoms,
		player_diplomacy_profile
	)
	pending_diplomacy_offers.clear()
	last_diplomacy_events.clear()
	neutral_locations = WorldLocationCatalogScript.generate_locations(world_seed, world_generation_version)
	pending_world_event.clear()
	last_world_event_text = ""
	world_events_resolved = 0
	world_event_director_state = WorldEventDirectorScript.create_state()
	live_world_random_event_state = {
		"seed": world_seed,
		"events_without_trigger": 0,
		"last_event_turn": 0,
		"sequence": 0,
		"last_probability": RandomEventCatalogScript.BASE_WORLD_EVENT_CHANCE,
		"last_new_event_count": 0,
	}
	last_kingdom_events.clear()
	battle_kingdom_id = -1
	battle_target_type = "kingdom"
	battle_location_id = ""
	battle_city_index = -1
	battle_defender_units.clear()
	city_defense_mode = "auto"
	player_capital_cell = Vector2i(-3, 1)
	player_capital_lost = false
	_sync_primary_kingdom()
	city_founded = true
	city_name = "Каменный Брод"
	city_cell = Vector2i(-3, 1)
	player_capital_cell = city_cell
	city_population = 5
	city_food = 8
	city_gold = 120
	city_production_bank = 0
	city_buildings.clear()
	city_build_queue.clear()
	city_last_event = ""
	city_specialization = ""
	city_building_levels.clear()
	city_province_improvements.clear()
	city_garrison.clear()
	army_upkeep_last_due = 0
	army_upkeep_last_paid = 0
	cities.clear()
	trade_routes.clear()
	outposts.clear()
	active_city_id = 0
	cities.append(_make_city_record(0, city_name, city_cell, city_population, city_food, city_gold, city_production_bank, city_buildings, city_build_queue))
	settler_active = false
	settler_cell = Vector2i.ZERO
	settler_moves_left = 1
	settler_origin_city_id = -1
	settlement_upkeep_last_due = 0
	settlement_upkeep_last_paid = 0
	battle_in_progress = false
	last_battle_result.clear()
	last_battle_report_pending = false
	explored_cells.clear()
	visible_cells.clear()
	refresh_fog_of_war()
	if persist:
		save_campaign()
	else:
		_prevent_save_overwrite = true


func _make_starting_army() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for _index in range(3):
		result.append({"role": ROLE_MELEE, "health": 125.0, "experience": 0})
	for _index in range(2):
		result.append({"role": ROLE_RANGED, "health": 72.0, "experience": 0})
	return result


func _make_player_army_record(
		army_id: String,
		army_name: String,
		army_cell: Vector2i,
		units: Array[Dictionary],
		hero_id: String,
		upgrades: Dictionary,
		moves_left: int
) -> Dictionary:
	return {
		"id": army_id,
		"name": army_name,
		"cell": WorldGeneratorScript.cell_to_array(army_cell),
		"units": _copy_unit_records(units),
		"hero_id": hero_id,
		"upgrades": _read_army_upgrades(upgrades),
		"moves_left": clampi(moves_left, 0, 1),
	}


func _get_player_army_index(army_id: String) -> int:
	for index in range(player_armies.size()):
		if str(player_armies[index].get("id", "")) == army_id:
			return index
	return -1


func _get_primary_player_army() -> Dictionary:
	var index := _get_player_army_index(PRIMARY_PLAYER_ARMY_ID)
	if index >= 0:
		return player_armies[index].duplicate(true)
	if not player_armies.is_empty():
		return player_armies[0].duplicate(true)
	return _make_player_army_record(PRIMARY_PLAYER_ARMY_ID, "Первая армия", player_cell, player_units, active_hero_id, army_upgrades, player_moves_left)


func _sync_selected_player_army_from_legacy() -> void:
	if player_armies.is_empty():
		return
	var index := _get_player_army_index(selected_player_army_id)
	if index < 0:
		return
	var record: Dictionary = player_armies[index]
	record["cell"] = WorldGeneratorScript.cell_to_array(player_cell)
	record["units"] = _copy_unit_records(player_units)
	record["moves_left"] = clampi(player_moves_left, 0, 1)
	record["upgrades"] = _read_army_upgrades(army_upgrades)
	record["hero_id"] = active_hero_id
	player_armies[index] = record


func _load_selected_player_army_to_legacy() -> bool:
	var index := _get_player_army_index(selected_player_army_id)
	if index < 0:
		return false
	var record: Dictionary = player_armies[index]
	player_cell = WorldGeneratorScript.array_to_cell(record.get("cell", []), player_cell)
	player_units = _read_unit_records(record.get("units", []))
	player_moves_left = clampi(int(record.get("moves_left", 1)), 0, 1)
	army_upgrades = _read_army_upgrades(record.get("upgrades", {}))
	active_hero_id = str(record.get("hero_id", ""))
	player_hero = _get_hero_record(active_hero_id)
	return true


func get_player_army_at(cell: Vector2i) -> Dictionary:
	for record in player_armies:
		var army_cell := WorldGeneratorScript.array_to_cell(record.get("cell", []), Vector2i(9999, 9999))
		if army_cell == cell:
			return record.duplicate(true)
	return {}


func has_surviving_player_garrisons() -> bool:
	_save_active_city()
	for city_value in cities:
		var garrison_value: Variant = city_value.get("garrison", [])
		if garrison_value is Array and not garrison_value.is_empty():
			return true
	return false


func get_player_army_total_units() -> int:
	_sync_selected_player_army_from_legacy()
	var total := 0
	for record in player_armies:
		var units_value: Variant = record.get("units", [])
		if units_value is Array:
			total += units_value.size()
	return total


func is_campaign_finished() -> bool:
	return campaign_lost or campaign_winner_id != -2


func _make_default_campaign_statistics() -> Dictionary:
	return {
		"battles_total": 0,
		"battles_won": 0,
		"battles_lost": 0,
		"player_unit_losses": 0,
		"enemy_unit_losses": 0,
		"cities_captured": 0,
		"cities_lost": 0,
	}


func _normalize_campaign_statistics(raw_value: Variant) -> Dictionary:
	var normalized := _make_default_campaign_statistics()
	if not raw_value is Dictionary:
		return normalized
	for key in normalized.keys():
		normalized[key] = maxi(0, int(raw_value.get(key, 0)))
	return normalized


func _increment_campaign_stat(stat_id: String, amount: int = 1) -> void:
	if not campaign_statistics.has(stat_id):
		campaign_statistics[stat_id] = 0
	campaign_statistics[stat_id] = maxi(0, int(campaign_statistics.get(stat_id, 0)) + amount)


func _get_total_world_city_count() -> int:
	var total := cities.size()
	for kingdom in kingdoms:
		var kingdom_cities: Variant = kingdom.get("cities", [])
		if kingdom_cities is Array:
			total += kingdom_cities.size()
	return total


func _has_conquest_victory() -> bool:
	if ConquestCatalogScript.owns_all_capitals(cities, WorldGeneratorScript.kingdom_capital_cells()):
		return true
	return ConquestCatalogScript.is_city_share_victory(cities.size(), _get_total_world_city_count())


func evaluate_campaign_end_state() -> void:
	campaign_lost = player_capital_lost or (cities.is_empty() and get_player_army_total_units() <= 0)
	if campaign_lost:
		campaign_end_reason = "capital_lost" if player_capital_lost else "realm_eliminated"
		return
	if campaign_winner_id != -2:
		return
	if _has_conquest_victory():
		campaign_winner_id = DiplomacyCatalogScript.PLAYER_ID
		campaign_end_reason = "conquest"
		last_world_event_text = "Твоя держава завоевала все столицы или установила контроль над %d%% городов мира. Кампания выиграна." % int(ConquestCatalogScript.CONQUEST_VICTORY_CITY_SHARE_PERCENT)
		last_diplomacy_events.append(last_world_event_text)


func get_campaign_statistics_summary() -> String:
	var battles_total := int(campaign_statistics.get("battles_total", 0))
	var battles_won := int(campaign_statistics.get("battles_won", 0))
	var battles_lost := int(campaign_statistics.get("battles_lost", 0))
	return "Ход кампании: %d\nГородов под контролем: %d\nЗахвачено / потеряно городов: %d / %d\nСражения: %d · победы: %d · поражения: %d\nПотери своих / врага: %d / %d" % [
		turn_number,
		cities.size(),
		int(campaign_statistics.get("cities_captured", 0)),
		int(campaign_statistics.get("cities_lost", 0)),
		battles_total,
		battles_won,
		battles_lost,
		int(campaign_statistics.get("player_unit_losses", 0)),
		int(campaign_statistics.get("enemy_unit_losses", 0)),
	]


func get_hero_assigned_army_id(hero_id: String) -> String:
	if hero_id.is_empty():
		return ""
	for record in player_armies:
		if str(record.get("hero_id", "")) == hero_id:
			return str(record.get("id", ""))
	return ""


func get_unassigned_hero_id() -> String:
	for hero in hero_roster:
		var hero_id := str(hero.get("id", ""))
		if not hero_id.is_empty() and get_hero_assigned_army_id(hero_id).is_empty():
			return hero_id
	return ""


func get_player_army_spawn_cell(origin: Vector2i) -> Vector2i:
	for offset in WorldGeneratorScript.neighbors():
		var candidate := origin + offset
		if not WorldGeneratorScript.is_inside_world(candidate) or get_world_terrain(candidate) == "water":
			continue
		if get_city_index_at(candidate) >= 0 or get_kingdom_index_at_army(candidate) >= 0:
			continue
		var occupied_by_player_army := false
		for record in player_armies:
			var army_id := str(record.get("id", ""))
			var army_cell := WorldGeneratorScript.array_to_cell(record.get("cell", []), Vector2i(9999, 9999))
			if army_cell == candidate and army_id != selected_player_army_id:
				occupied_by_player_army = true
				break
		if WorldLocationCatalogScript.has_location_at(neutral_locations, candidate):
			continue
		if settler_active and settler_cell == candidate:
			continue
		if not occupied_by_player_army:
			return candidate
	return Vector2i(9999, 9999)


func can_create_player_army() -> bool:
	_sync_selected_player_army_from_legacy()
	if battle_in_progress or is_campaign_finished() or player_armies.size() >= MAX_PLAYER_ARMIES:
		return false
	if player_armies.size() >= hero_roster.size() or player_units.size() < 2:
		return false
	return not get_unassigned_hero_id().is_empty() and get_player_army_spawn_cell(player_cell) != Vector2i(9999, 9999)


func create_player_army(split_count: int = 0) -> bool:
	_sync_selected_player_army_from_legacy()
	if not can_create_player_army():
		return false
	var source_units := _copy_unit_records(player_units)
	var transfer_count := split_count if split_count > 0 else maxi(1, source_units.size() / 2)
	transfer_count = clampi(transfer_count, 1, source_units.size() - 1)
	var split_index := source_units.size() - transfer_count
	var remaining_units: Array[Dictionary] = []
	var transferred_units: Array[Dictionary] = []
	for index in range(source_units.size()):
		if index < split_index:
			remaining_units.append(source_units[index].duplicate(true))
		else:
			transferred_units.append(source_units[index].duplicate(true))
	var spawn_cell := get_player_army_spawn_cell(player_cell)
	if spawn_cell == Vector2i(9999, 9999):
		return false
	var assigned_hero_id := get_unassigned_hero_id()
	if assigned_hero_id.is_empty():
		return false
	var serial := 2
	var new_army_id := "army_%02d" % serial
	while _get_player_army_index(new_army_id) >= 0:
		serial += 1
		new_army_id = "army_%02d" % serial
	player_units = remaining_units
	_sync_selected_player_army_from_legacy()
	player_armies.append(_make_player_army_record(
		new_army_id,
		"Армия %d" % serial,
		spawn_cell,
		transferred_units,
		assigned_hero_id,
		army_upgrades,
		1
	))
	selected_player_army_id = new_army_id
	_load_selected_player_army_to_legacy()
	refresh_fog_of_war()
	save_campaign()
	return true


func select_player_army(army_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress or army_id.is_empty() or _get_player_army_index(army_id) < 0:
		return false
	_sync_selected_player_army_from_legacy()
	selected_player_army_id = army_id
	if not _load_selected_player_army_to_legacy():
		return false
	refresh_fog_of_war()
	save_campaign()
	return true


func move_selected_player_army(target_cell: Vector2i) -> bool:
	if is_campaign_finished() or battle_in_progress or player_moves_left <= 0:
		return false
	_sync_selected_player_army_from_legacy()
	if not WorldGeneratorScript.is_inside_world(player_cell):
		return false
	if WorldGeneratorScript.hex_distance(player_cell, target_cell) != 1:
		return false
	if not WorldGeneratorScript.is_inside_world(target_cell) or get_world_terrain(target_cell) == "water":
		return false
	if get_city_index_at(target_cell) >= 0 or get_kingdom_index_at_army(target_cell) >= 0:
		return false
	for record in player_armies:
		if str(record.get("id", "")) == selected_player_army_id:
			continue
		if WorldGeneratorScript.array_to_cell(record.get("cell", []), Vector2i(9999, 9999)) == target_cell:
			return false
	player_cell = target_cell
	player_moves_left -= 1
	_sync_selected_player_army_from_legacy()
	refresh_fog_of_war()
	save_campaign()
	return true


func _make_unique_legacy_entity_id(prefix: String, preferred_index: int, seen_ids: Dictionary) -> String:
	var serial := maxi(0, preferred_index)
	var candidate := "%s_%d" % [prefix, serial]
	while seen_ids.has(candidate):
		serial += 1
		candidate = "%s_%d" % [prefix, serial]
	return candidate


func _read_player_armies(value: Variant, fallback: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen_ids: Dictionary = {}
	var assigned_heroes: Dictionary = {}
	if value is Array:
		for index in range(mini(value.size(), MAX_PLAYER_ARMIES)):
			var raw_value: Variant = value[index]
			if not raw_value is Dictionary:
				continue
			var raw: Dictionary = raw_value
			var army_id := str(raw.get("id", "")).strip_edges()
			if army_id.is_empty() or seen_ids.has(army_id):
				army_id = _make_unique_legacy_entity_id("army_legacy", index, seen_ids)
			seen_ids[army_id] = true
			var fallback_cell := WorldGeneratorScript.array_to_cell(fallback.get("cell", []), player_cell)
			var army_cell := WorldGeneratorScript.array_to_cell(raw.get("cell", []), fallback_cell)
			if not WorldGeneratorScript.is_inside_world(army_cell):
				army_cell = fallback_cell
			var units := _read_unit_records(raw.get("units", []))
			var upgrades_value: Variant = raw.get("upgrades", {})
			var upgrades: Dictionary = upgrades_value if upgrades_value is Dictionary else {}
			var hero_id := str(raw.get("hero_id", ""))
			if hero_id.is_empty() or _get_hero_record(hero_id).is_empty() or assigned_heroes.has(hero_id):
				hero_id = ""
				for hero in hero_roster:
					var candidate_id := str(hero.get("id", ""))
					if not candidate_id.is_empty() and not assigned_heroes.has(candidate_id):
						hero_id = candidate_id
						break
			if not hero_id.is_empty():
				assigned_heroes[hero_id] = true
			var army_name := str(raw.get("name", "Армия %d" % (index + 1))).strip_edges()
			if army_name.is_empty():
				army_name = "Армия %d" % (index + 1)
			result.append(_make_player_army_record(
				army_id,
				army_name,
				army_cell,
				units,
				hero_id,
				upgrades,
				clampi(int(raw.get("moves_left", 1)), 0, 1)
			))
	if result.is_empty():
		var fallback_id := str(fallback.get("id", PRIMARY_PLAYER_ARMY_ID))
		var fallback_units := _read_unit_records(fallback.get("units", []))
		var fallback_cell := WorldGeneratorScript.array_to_cell(fallback.get("cell", []), player_cell)
		var fallback_hero_id := str(fallback.get("hero_id", ""))
		if fallback_hero_id.is_empty() or _get_hero_record(fallback_hero_id).is_empty():
			fallback_hero_id = str(hero_roster[0].get("id", "")) if not hero_roster.is_empty() else ""
		var fallback_upgrades_value: Variant = fallback.get("upgrades", {})
		var fallback_upgrades: Dictionary = fallback_upgrades_value if fallback_upgrades_value is Dictionary else {}
		result.append(_make_player_army_record(
			fallback_id,
			str(fallback.get("name", "Первая армия")),
			fallback_cell,
			fallback_units,
			fallback_hero_id,
			fallback_upgrades,
			int(fallback.get("moves_left", 1))
		))
	var has_primary := false
	for record in result:
		if str(record.get("id", "")) == PRIMARY_PLAYER_ARMY_ID:
			has_primary = true
			break
	if not has_primary:
		if result.size() >= MAX_PLAYER_ARMIES:
			result.pop_back()
		var primary_fallback := fallback.duplicate(true)
		primary_fallback["id"] = PRIMARY_PLAYER_ARMY_ID
		primary_fallback["name"] = "Первая армия"
		var primary_hero_id := str(primary_fallback.get("hero_id", ""))
		if primary_hero_id.is_empty() or assigned_heroes.has(primary_hero_id):
			primary_hero_id = ""
			for hero in hero_roster:
				var candidate_id := str(hero.get("id", ""))
				if not candidate_id.is_empty() and not assigned_heroes.has(candidate_id):
					primary_hero_id = candidate_id
					break
		primary_fallback["hero_id"] = primary_hero_id
		result.push_front(_make_player_army_record(
			PRIMARY_PLAYER_ARMY_ID,
			"Первая армия",
			WorldGeneratorScript.array_to_cell(primary_fallback.get("cell", []), player_cell),
			_read_unit_records(primary_fallback.get("units", [])),
			primary_hero_id,
			primary_fallback.get("upgrades", {}),
			int(primary_fallback.get("moves_left", 1))
		))
	return result


func _make_hero_record(hero_name: String, hero_title: String) -> Dictionary:
	return {
		"name": hero_name,
		"title": hero_title,
		"level": 1,
		"experience": 0,
		"skill_points": 0,
		"skills": {"leadership": 0, "tactics": 0, "might": 0},
		"health": 210.0,
		"wounded_turns": 0,
		"equipment": {"weapon": "", "armor": "", "relic": ""},
		"inventory": [],
	}



func get_lord_candidate_catalog() -> Array[Dictionary]:
	return LordCatalogScript.get_candidates()


func is_lord_recruited(candidate_id: String) -> bool:
	for hero in hero_roster:
		if str(hero.get("id", "")) == candidate_id:
			return true
	return false


func can_recruit_lord(candidate_id: String) -> bool:
	var candidate := LordCatalogScript.get_candidate(candidate_id)
	if is_campaign_finished() or candidate.is_empty() or battle_in_progress:
		return false
	if hero_roster.size() >= LordCatalogScript.MAX_HERO_ROSTER_SIZE:
		return false
	if is_lord_recruited(candidate_id):
		return false
	return city_gold >= int(candidate.get("cost", 0))


func recruit_lord(candidate_id: String) -> bool:
	if not can_recruit_lord(candidate_id):
		return false
	var candidate := LordCatalogScript.get_candidate(candidate_id)
	if candidate.is_empty():
		return false
	var cost := maxi(0, int(candidate.get("cost", 0)))
	city_gold -= cost
	var hero := _make_hero_record(
		str(candidate.get("name", "Новый лорд")),
		str(candidate.get("title", "Командир"))
	)
	hero["id"] = candidate_id
	hero["kind"] = "lord"
	var skills_value: Variant = hero.get("skills", {})
	var skills: Dictionary = skills_value.duplicate(true) if skills_value is Dictionary else {}
	var specialty := str(candidate.get("specialty", ""))
	if ["leadership", "tactics", "might"].has(specialty):
		skills[specialty] = 1
	hero["skills"] = skills
	hero["health"] = get_hero_max_health(hero)
	hero_roster.append(hero)
	save_campaign()
	return true


func activate_hero(hero_id: String) -> bool:
	return assign_hero_to_army(selected_player_army_id, hero_id)


func assign_hero_to_army(army_id: String, hero_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress or hero_id.is_empty():
		return false
	_sync_selected_player_army_from_legacy()
	_sync_active_hero_to_roster()
	var army_index := _get_player_army_index(army_id)
	var hero_record := _get_hero_record(hero_id)
	if army_index < 0 or hero_record.is_empty():
		return false
	for record in player_armies:
		if str(record.get("id", "")) != army_id and str(record.get("hero_id", "")) == hero_id:
			return false
	var army: Dictionary = player_armies[army_index]
	army["hero_id"] = hero_id
	player_armies[army_index] = army
	if army_id == selected_player_army_id:
		active_hero_id = hero_id
		player_hero = hero_record
	save_campaign()
	return true


func _get_hero_record(hero_id: String) -> Dictionary:
	for hero in hero_roster:
		if str(hero.get("id", "")) == hero_id:
			return hero.duplicate(true)
	return {}


func _sync_active_hero_to_roster() -> void:
	if player_hero.is_empty():
		return
	if active_hero_id.is_empty():
		active_hero_id = str(player_hero.get("id", "hero_ruler"))
	if active_hero_id.is_empty():
		active_hero_id = "hero_ruler"
	player_hero["id"] = active_hero_id
	var active_record := player_hero.duplicate(true)
	for index in range(hero_roster.size()):
		if str(hero_roster[index].get("id", "")) == active_hero_id:
			hero_roster[index] = active_record
			return
	hero_roster.append(active_record)


func _read_hero_roster(value: Variant, fallback_hero: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen_ids: Dictionary = {}
	if value is Array:
		for index in range(value.size()):
			var raw_hero: Variant = value[index]
			if not raw_hero is Dictionary:
				continue
			var fallback := fallback_hero.duplicate(true)
			if index > 0:
				fallback["id"] = "hero_legacy_%d" % index
			var hero := _read_hero_record(raw_hero, fallback)
			var hero_id := str(hero.get("id", "")).strip_edges()
			if hero_id.is_empty() or seen_ids.has(hero_id):
				hero_id = _make_unique_legacy_entity_id("hero_legacy", index, seen_ids)
			hero["id"] = hero_id
			if hero_id == "hero_ruler":
				hero["kind"] = "ruler"
			else:
				hero["kind"] = str(hero.get("kind", "lord"))
			seen_ids[hero_id] = true
			result.append(hero)
	if result.is_empty():
		var legacy_hero := _read_hero_record(fallback_hero, fallback_hero)
		legacy_hero["id"] = str(fallback_hero.get("id", "hero_ruler"))
		legacy_hero["kind"] = str(fallback_hero.get("kind", "ruler"))
		result.append(legacy_hero)
	return result


func get_hero_equipment_modifiers(hero: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for modifier_key in ItemCatalogScript.MODIFIER_KEYS:
		result[modifier_key] = 1.0 if modifier_key == "attack_damage_multiplier" else 0.0
	var equipment := _normalize_hero_equipment(hero.get("equipment", {}))
	for slot_id in ItemCatalogScript.SLOT_IDS:
		var item_id := str(equipment.get(slot_id, ""))
		if item_id.is_empty():
			continue
		var item := ItemCatalogScript.get_item(item_id)
		var item_modifiers_value: Variant = item.get("modifiers", {})
		if not item_modifiers_value is Dictionary:
			continue
		var item_modifiers: Dictionary = item_modifiers_value
		for modifier_key in ItemCatalogScript.MODIFIER_KEYS:
			if not item_modifiers.has(modifier_key):
				continue
			if modifier_key == "attack_damage_multiplier":
				result[modifier_key] = float(result.get(modifier_key, 1.0)) * float(item_modifiers.get(modifier_key, 1.0))
			else:
				result[modifier_key] = float(result.get(modifier_key, 0.0)) + float(item_modifiers.get(modifier_key, 0.0))
	return result


func get_hero_combat_stats(hero: Dictionary, territory_armor_bonus: float = 0.0) -> Dictionary:
	return CommanderStatsScript.calculate(hero, get_hero_equipment_modifiers(hero), territory_armor_bonus)


func get_hero_stats_with_item(hero: Dictionary, slot_id: String, item_id: String) -> Dictionary:
	if not ItemCatalogScript.SLOT_IDS.has(slot_id):
		return {}
	var item := ItemCatalogScript.get_item(item_id)
	if item.is_empty() or str(item.get("slot", "")) != slot_id:
		return {}
	var hero_copy := hero.duplicate(true)
	var equipment := _normalize_hero_equipment(hero_copy.get("equipment", {}))
	equipment[slot_id] = item_id
	hero_copy["equipment"] = equipment
	return get_hero_combat_stats(hero_copy)


func get_hero_inventory_item_ids(hero_id: String) -> Array[String]:
	var hero := _get_hero_record(hero_id)
	return _normalize_hero_inventory(hero.get("inventory", []))


func equip_item_to_hero(hero_id: String, item_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress or not ItemCatalogScript.is_valid_item(item_id):
		return false
	var hero := _get_hero_record(hero_id)
	if hero.is_empty():
		return false
	var inventory := _normalize_hero_inventory(hero.get("inventory", []))
	var inventory_index := inventory.find(item_id)
	if inventory_index < 0:
		return false
	var item := ItemCatalogScript.get_item(item_id)
	var slot_id := str(item.get("slot", ""))
	if not ItemCatalogScript.SLOT_IDS.has(slot_id):
		return false
	var equipment := _normalize_hero_equipment(hero.get("equipment", {}))
	var current_item_id := str(equipment.get(slot_id, ""))
	if current_item_id == item_id:
		return false
	inventory.remove_at(inventory_index)
	if not current_item_id.is_empty():
		inventory.append(current_item_id)
	equipment[slot_id] = item_id
	hero["inventory"] = inventory
	hero["equipment"] = equipment
	var new_max_health := float(get_hero_combat_stats(hero).get("max_health", get_hero_max_health(hero)))
	hero["health"] = minf(float(hero.get("health", new_max_health)), new_max_health)
	_store_hero_record(hero_id, hero)
	save_campaign()
	return true


func unequip_hero_slot(hero_id: String, slot_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress or not ItemCatalogScript.SLOT_IDS.has(slot_id):
		return false
	var hero := _get_hero_record(hero_id)
	if hero.is_empty():
		return false
	var equipment := _normalize_hero_equipment(hero.get("equipment", {}))
	var item_id := str(equipment.get(slot_id, ""))
	if item_id.is_empty():
		return false
	var inventory := _normalize_hero_inventory(hero.get("inventory", []))
	if inventory.size() >= ItemCatalogScript.MAX_HERO_INVENTORY:
		return false
	inventory.append(item_id)
	equipment[slot_id] = ""
	hero["equipment"] = equipment
	hero["inventory"] = inventory
	var new_max_health := float(get_hero_combat_stats(hero).get("max_health", get_hero_max_health(hero)))
	hero["health"] = minf(float(hero.get("health", new_max_health)), new_max_health)
	_store_hero_record(hero_id, hero)
	save_campaign()
	return true


func _store_hero_record(hero_id: String, hero: Dictionary) -> void:
	for index in range(hero_roster.size()):
		if str(hero_roster[index].get("id", "")) == hero_id:
			hero_roster[index] = hero.duplicate(true)
			break
	if active_hero_id == hero_id:
		player_hero = hero.duplicate(true)


func _add_item_to_hero_inventory(hero_id: String, item_id: String) -> bool:
	if not ItemCatalogScript.is_valid_item(item_id):
		return false
	var hero := _get_hero_record(hero_id)
	if hero.is_empty():
		return false
	var inventory := _normalize_hero_inventory(hero.get("inventory", []))
	if inventory.size() >= ItemCatalogScript.MAX_HERO_INVENTORY:
		return false
	inventory.append(item_id)
	hero["inventory"] = inventory
	_store_hero_record(hero_id, hero)
	return true


func _normalize_hero_equipment(value: Variant) -> Dictionary:
	var result := {"weapon": "", "armor": "", "relic": ""}
	if not value is Dictionary:
		return result
	for slot_id in ItemCatalogScript.SLOT_IDS:
		var item_id := str(value.get(slot_id, ""))
		var item := ItemCatalogScript.get_item(item_id)
		if not item.is_empty() and str(item.get("slot", "")) == slot_id:
			result[slot_id] = item_id
	return result


func _normalize_hero_inventory(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if not value is Array:
		return result
	for item_value in value:
		var item_id := str(item_value)
		if ItemCatalogScript.is_valid_item(item_id) and result.size() < ItemCatalogScript.MAX_HERO_INVENTORY:
			result.append(item_id)
	return result


func get_hero_max_health(hero: Dictionary) -> float:
	return float(get_hero_combat_stats(hero).get("max_health", 210.0))


func get_hero_xp_to_next_level() -> int:
	var level := clampi(int(player_hero.get("level", 1)), 1, 30)
	return 100 + (level - 1) * 75


func award_hero_experience(victory: bool, kills: int, damage: float) -> int:
	if player_hero.is_empty():
		player_hero = _make_hero_record("Эдрик", "Правитель Каменного Брода")
	var gain := 35 + maxi(0, kills) * 10 + floori(maxf(0.0, damage) / 40.0)
	gain += (60 if victory else 20)
	var old_max_health := get_hero_max_health(player_hero)
	player_hero["experience"] = maxi(0, int(player_hero.get("experience", 0))) + gain
	while int(player_hero.get("level", 1)) < 30:
		var threshold := 100 + (int(player_hero.get("level", 1)) - 1) * 75
		if int(player_hero.get("experience", 0)) < threshold:
			break
		player_hero["experience"] = int(player_hero.get("experience", 0)) - threshold
		player_hero["level"] = int(player_hero.get("level", 1)) + 1
		player_hero["skill_points"] = int(player_hero.get("skill_points", 0)) + 1
		var current_health := float(player_hero.get("health", old_max_health))
		if current_health > 0.0:
			player_hero["health"] = minf(get_hero_max_health(player_hero), current_health + 20.0)
	save_campaign()
	return gain


func upgrade_hero_skill(skill_id: String) -> bool:
	if is_campaign_finished() or not ["leadership", "tactics", "might"].has(skill_id):
		return false
	if int(player_hero.get("skill_points", 0)) <= 0:
		return false
	var skills_value: Variant = player_hero.get("skills", {})
	var skills: Dictionary = skills_value.duplicate(true) if skills_value is Dictionary else {}
	var current_rank := clampi(int(skills.get(skill_id, 0)), 0, 5)
	if current_rank >= 5:
		return false
	var old_max_health := get_hero_max_health(player_hero)
	skills[skill_id] = current_rank + 1
	player_hero["skills"] = skills
	player_hero["skill_points"] = int(player_hero.get("skill_points", 0)) - 1
	if skill_id == "might":
		var current_health := float(player_hero.get("health", old_max_health))
		if current_health > 0.0:
			player_hero["health"] = minf(
				get_hero_max_health(player_hero),
				current_health + get_hero_max_health(player_hero) - old_max_health
			)
	save_campaign()
	return true


func _read_hero_record(value: Variant, fallback: Dictionary) -> Dictionary:
	var source: Dictionary = value if value is Dictionary else fallback
	var result := fallback.duplicate(true)
	result["id"] = str(source.get("id", result.get("id", "hero_ruler")))
	result["kind"] = str(source.get("kind", result.get("kind", "ruler")))
	result["name"] = str(source.get("name", result.get("name", "Командир")))
	result["title"] = str(source.get("title", result.get("title", "Правитель")))
	result["level"] = clampi(int(source.get("level", 1)), 1, 30)
	result["experience"] = maxi(0, int(source.get("experience", 0)))
	result["skill_points"] = clampi(int(source.get("skill_points", 0)), 0, 99)
	var raw_skills: Variant = source.get("skills", {})
	var skills: Dictionary = raw_skills.duplicate(true) if raw_skills is Dictionary else {}
	for skill_id in ["leadership", "tactics", "might"]:
		skills[skill_id] = clampi(int(skills.get(skill_id, 0)), 0, 5)
	result["skills"] = skills
	result["equipment"] = _normalize_hero_equipment(source.get("equipment", result.get("equipment", {})))
	result["inventory"] = _normalize_hero_inventory(source.get("inventory", result.get("inventory", [])))
	result["wounded_turns"] = clampi(int(source.get("wounded_turns", 0)), 0, 5)
	result["health"] = clampf(
		float(source.get("health", get_hero_max_health(result))),
		0.0,
		get_hero_max_health(result)
	)
	return result


func _recover_hero_record(hero: Dictionary) -> void:
	if hero.is_empty():
		return
	var max_health := get_hero_max_health(hero)
	var current_health := clampf(float(hero.get("health", max_health)), 0.0, max_health)
	if current_health <= 0.0:
		hero["health"] = max_health * 0.35
		hero["wounded_turns"] = 2
	elif int(hero.get("wounded_turns", 0)) > 0:
		hero["health"] = minf(max_health, current_health + max_health * 0.12)
		hero["wounded_turns"] = maxi(0, int(hero.get("wounded_turns", 0)) - 1)
	else:
		hero["health"] = minf(max_health, current_health + max_health * 0.18)


func _ensure_hero_ready_for_battle(hero: Dictionary) -> void:
	if hero.is_empty():
		return
	var max_health := get_hero_max_health(hero)
	var current_health := clampf(float(hero.get("health", max_health)), 0.0, max_health)
	if current_health <= 0.0:
		# A defeated ruler can remain in a legacy kingdom record at zero HP.
		# Never spawn a visible, selectable but inert commander in a battle.
		hero["health"] = max_health * 0.35
		hero["wounded_turns"] = maxi(2, int(hero.get("wounded_turns", 0)))
	else:
		hero["health"] = current_health


func _recover_campaign_heroes() -> void:
	if hero_roster.is_empty():
		var ruler_fallback := _make_hero_record("Эдрик", "Правитель Каменного Брода")
		ruler_fallback["id"] = "hero_ruler"
		ruler_fallback["kind"] = "ruler"
		hero_roster = _read_hero_roster([], player_hero if not player_hero.is_empty() else ruler_fallback)
		active_hero_id = str(hero_roster[0].get("id", "hero_ruler"))
	_sync_active_hero_to_roster()
	for index in range(hero_roster.size()):
		var player_record: Dictionary = hero_roster[index]
		_recover_hero_record(player_record)
		hero_roster[index] = player_record
	var active_record := _get_hero_record(active_hero_id)
	if not active_record.is_empty():
		player_hero = active_record
	else:
		active_hero_id = str(hero_roster[0].get("id", "hero_ruler"))
		player_hero = hero_roster[0].duplicate(true)
	if kingdoms.is_empty():
		_recover_hero_record(enemy_hero)
		return

	# Recover the actual hero records stored on every kingdom. Recovering only
	# the convenience enemy_hero copy loses the update when _sync_primary_kingdom
	# reloads the ruler from kingdoms on the same turn.
	for index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[index]
		var fallback := _make_hero_record(
			str(kingdom.get("ruler", "Воевода")),
			"Правитель " + str(kingdom.get("name", "Королевства"))
		)
		var hero := _read_hero_record(kingdom.get("hero", fallback), fallback)
		_recover_hero_record(hero)
		kingdom["hero"] = hero.duplicate(true)
		kingdoms[index] = kingdom

	var primary: Dictionary = kingdoms[0]
	var primary_fallback := _make_hero_record(
		str(primary.get("ruler", "Воевода")),
		"Правитель " + str(primary.get("name", "Королевства"))
	)
	enemy_hero = _read_hero_record(primary.get("hero", primary_fallback), primary_fallback)

func begin_battle(biome_id: String = "", kingdom_id: int = -1) -> bool:
	if battle_in_progress or is_campaign_finished() or player_units.is_empty():
		return false
	if kingdom_id < 0:
		kingdom_id = get_kingdom_index_at_army(enemy_cell)
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return false
	var target_kingdom: Dictionary = kingdoms[kingdom_id]
	if not bool(target_kingdom.get("alive", true)):
		return false
	var target_army: Array[Dictionary] = _read_unit_records(target_kingdom.get("army", []))
	if target_army.is_empty():
		return false
	var target_cell := WorldGeneratorScript.array_to_cell(target_kingdom.get("army_cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(player_cell) or not WorldGeneratorScript.is_inside_world(target_cell):
		return false
	if WorldGeneratorScript.hex_distance(player_cell, target_cell) > 1:
		return false
	var diplomatic_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
	var current_treaty := str(diplomatic_record.get("treaty", "peace"))
	if current_treaty == "vassal" and turn_number <= int(diplomatic_record.get("treaty_until", 0)):
		return false
	if current_treaty != "war":
		if turn_number < int(diplomatic_record.get("truce_until", 0)):
			return false
		DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "war", turn_number)
		var provoked_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
		provoked_record["war_reason"] = "battle_provocation"
		provoked_record["war_initiator_id"] = DiplomacyCatalogScript.PLAYER_ID
		provoked_record["war_target_id"] = kingdom_id
		DiplomacyCatalogScript.set_record(diplomacy_relations, -1, kingdom_id, provoked_record)
		DiplomacyCatalogScript.change_relation(diplomacy_relations, -1, kingdom_id, -35, turn_number)
		_record_diplomacy_event("Ты нарушил мир и начал войну с державой «%s»." % str(target_kingdom.get("name", "Королевство")))
	battle_kingdom_id = kingdom_id
	battle_target_type = "kingdom"
	battle_location_id = ""
	battle_city_index = -1
	enemy_units = target_army
	enemy_cell = WorldGeneratorScript.array_to_cell(target_kingdom.get("army_cell", []))
	var default_enemy_hero := _make_hero_record(
		str(target_kingdom.get("ruler", "Воевода")),
		"Правитель " + str(target_kingdom.get("name", "Королевства"))
	)
	enemy_hero = _read_hero_record(target_kingdom.get("hero", default_enemy_hero), default_enemy_hero)
	_ensure_hero_ready_for_battle(player_hero)
	_ensure_hero_ready_for_battle(enemy_hero)
	# Persist this safety recovery so a damaged old save cannot respawn the same
	# enemy commander at zero health on every subsequent battle.
	target_kingdom["hero"] = enemy_hero.duplicate(true)
	kingdoms[kingdom_id] = target_kingdom
	battle_origin_cell = player_cell
	battle_enemy_cell = enemy_cell
	battle_territory_armor_bonus = TerritoryCatalogScript.get_defensive_armor_bonus(battle_origin_cell, cities, kingdoms, outposts)
	var battle_terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor := battle_origin_cell + offset
		battle_terrain_map[neighbor] = get_world_terrain(neighbor)
	var generated_biome := BattlefieldBiomesScript.resolve_from_terrain_map(battle_terrain_map, battle_origin_cell)
	battlefield_biome_id = biome_id if BattlefieldBiomesScript.biome_ids().has(biome_id) else generated_biome
	battlefield_seed = BattlefieldBiomesScript.seed_for_cell(battle_origin_cell)
	battle_in_progress = true
	EarlyRushTelemetryScript.record_event("field_battle_started", _build_early_rush_context(kingdom_id, -1, "kingdom"))
	return true




func _ensure_war_for_city_attack(kingdom_id: int) -> bool:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return false
	var target_kingdom: Dictionary = kingdoms[kingdom_id]
	var diplomatic_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
	var current_treaty := str(diplomatic_record.get("treaty", "peace"))
	if current_treaty == "vassal" and turn_number <= int(diplomatic_record.get("treaty_until", 0)):
		return false
	if current_treaty != "war":
		if turn_number < int(diplomatic_record.get("truce_until", 0)):
			return false
		DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "war", turn_number)
		var provoked_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
		provoked_record["war_reason"] = "city_assault"
		provoked_record["war_initiator_id"] = DiplomacyCatalogScript.PLAYER_ID
		provoked_record["war_target_id"] = kingdom_id
		DiplomacyCatalogScript.set_record(diplomacy_relations, -1, kingdom_id, provoked_record)
		DiplomacyCatalogScript.change_relation(diplomacy_relations, -1, kingdom_id, -35, turn_number)
		_record_diplomacy_event("Ты начал войну с державой «%s», атаковав её город." % str(target_kingdom.get("name", "Королевства")))
	return true


func begin_city_battle(kingdom_id: int, city_index: int) -> bool:
	_sync_selected_player_army_from_legacy()
	if battle_in_progress or is_campaign_finished() or kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return false
	if cities.size() >= SettlementCatalogScript.MAX_PLAYER_SETTLEMENTS:
		return false
	var target_kingdom: Dictionary = kingdoms[kingdom_id]
	if not bool(target_kingdom.get("alive", true)):
		return false
	var target_cities_value: Variant = target_kingdom.get("cities", [])
	if not target_cities_value is Array or city_index < 0 or city_index >= target_cities_value.size():
		return false
	if not _read_unit_records(target_kingdom.get("army", [])).is_empty():
		return false
	var target_cities: Array = target_cities_value
	var target_city: Dictionary = target_cities[city_index]
	var target_cell := WorldGeneratorScript.array_to_cell(target_city.get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(target_cell):
		return false
	var siege_state := CitySiegeCatalogScript.normalize_siege_state(target_city.get("siege_state", {}))
	if not siege_state.is_empty() and int(siege_state.get("attacker_id", -99)) != CitySiegeCatalogScript.PLAYER_ATTACKER_ID:
		return false
	if not siege_state.is_empty():
		var current_besieger := _find_player_siege_army_record(siege_state, target_cell)
		var current_besieger_id := str(current_besieger.get("id", ""))
		if current_besieger_id.is_empty() or not _activate_player_siege_army(current_besieger_id):
			return false
	if not WorldGeneratorScript.is_inside_world(player_cell) or player_units.is_empty() or WorldGeneratorScript.hex_distance(player_cell, target_cell) > 1:
		return false
	if not siege_state.is_empty():
		var siege_army_id := str(siege_state.get("attacker_army_id", ""))
		if not siege_army_id.is_empty() and siege_army_id != selected_player_army_id:
			return false
	# Do not declare war for an assault that cannot start. All local preconditions
	# (available army, range, and exclusive siege ownership) must pass first.
	if not _ensure_war_for_city_attack(kingdom_id):
		return false
	var siege_started := siege_state.is_empty()
	if siege_started:
		var wall_level := CitySiegeCatalogScript.get_wall_level(target_city)
		siege_state = CitySiegeCatalogScript.create_siege_state(CitySiegeCatalogScript.PLAYER_ATTACKER_ID, turn_number, wall_level)
		siege_state["last_progress_turn"] = turn_number
		siege_state["attacker_army_id"] = selected_player_army_id if not selected_player_army_id.is_empty() else PRIMARY_PLAYER_ARMY_ID
	else:
		if str(siege_state.get("attacker_army_id", "")).is_empty():
			siege_state["attacker_army_id"] = selected_player_army_id if not selected_player_army_id.is_empty() else PRIMARY_PLAYER_ARMY_ID
	target_city["siege_state"] = siege_state
	target_cities[city_index] = target_city
	target_kingdom["cities"] = target_cities
	kingdoms[kingdom_id] = target_kingdom
	if siege_started:
		_append_city_siege_feed_event("Начата осада города «%s» твоей армией." % str(target_city.get("name", "город")))
		EarlyRushTelemetryScript.record_event("siege_started", _build_early_rush_context(kingdom_id, city_index, "city"))
		save_campaign()
		return true
	if float(siege_state.get("progress", 0.0)) < CitySiegeCatalogScript.SIEGE_SURRENDER_PROGRESS:
		return true
	return _begin_player_city_assault_battle(kingdom_id, city_index)


func _begin_player_city_assault_battle(kingdom_id: int, city_index: int) -> bool:
	if battle_in_progress or kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return false
	var target_kingdom: Dictionary = kingdoms[kingdom_id]
	if not bool(target_kingdom.get("alive", true)) or not _read_unit_records(target_kingdom.get("army", [])).is_empty():
		return false
	var target_cities_value: Variant = target_kingdom.get("cities", [])
	if not target_cities_value is Array or city_index < 0 or city_index >= target_cities_value.size():
		return false
	var target_cities: Array = target_cities_value
	var target_city: Dictionary = target_cities[city_index]
	var target_cell := WorldGeneratorScript.array_to_cell(target_city.get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(target_cell):
		return false
	var siege_state := CitySiegeCatalogScript.normalize_siege_state(target_city.get("siege_state", {}))
	if int(siege_state.get("attacker_id", -99)) != CitySiegeCatalogScript.PLAYER_ATTACKER_ID:
		return false
	var besieging_army := _find_player_siege_army_record(siege_state, target_cell)
	var besieging_army_id := str(besieging_army.get("id", ""))
	if besieging_army_id.is_empty() or not _activate_player_siege_army(besieging_army_id):
		return false
	if not WorldGeneratorScript.is_inside_world(player_cell) or WorldGeneratorScript.hex_distance(player_cell, target_cell) > 1:
		return false
	var wall_level := CitySiegeCatalogScript.get_wall_level(target_city)
	target_city["siege_state"] = {}
	target_cities[city_index] = target_city
	target_kingdom["cities"] = target_cities
	kingdoms[kingdom_id] = target_kingdom
	var garrison := ConquestCatalogScript.normalize_garrison(target_city.get("garrison", []))
	if garrison.is_empty():
		var captured := capture_kingdom_city(kingdom_id, city_index)
		if captured:
			_append_city_siege_feed_event("Город «%s» капитулировал после осады и перешёл под твой контроль." % str(target_city.get("name", "город")))
			var captured_level := CityDevelopmentCatalogScript.get_city_level(clampi(int(target_city.get("population", 2)), 1, 20))
			var captured_capital := bool(target_city.get("is_capital", int(target_city.get("id", city_index)) == 0))
			if captured_capital or captured_level >= 3:
				var audio_manager := get_node_or_null("/root/AudioManager")
				if is_instance_valid(audio_manager):
					audio_manager.call("play_music_jingle", "victory_theme")
		return captured
	battle_kingdom_id = kingdom_id
	battle_city_index = city_index
	battle_target_type = "city"
	battle_location_id = ""
	enemy_units = _read_unit_records(garrison)
	enemy_cell = target_cell
	var default_enemy_hero := _make_hero_record(str(target_kingdom.get("ruler", "Воевода")), "Правитель " + str(target_kingdom.get("name", "Королевства")))
	enemy_hero = _read_hero_record(target_kingdom.get("hero", default_enemy_hero), default_enemy_hero)
	_ensure_hero_ready_for_battle(player_hero)
	_ensure_hero_ready_for_battle(enemy_hero)
	target_kingdom["hero"] = enemy_hero.duplicate(true)
	kingdoms[kingdom_id] = target_kingdom
	battle_origin_cell = player_cell
	battle_enemy_cell = target_cell
	battle_territory_armor_bonus = TerritoryCatalogScript.get_defensive_armor_bonus(player_cell, cities, kingdoms, outposts)
	battle_enemy_territory_armor_bonus = float(wall_level) * CitySiegeCatalogScript.WALL_MANUAL_BATTLE_ARMOR_PER_LEVEL
	var battle_terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor := player_cell + offset
		battle_terrain_map[neighbor] = get_world_terrain(neighbor)
	var generated_biome := BattlefieldBiomesScript.resolve_from_terrain_map(battle_terrain_map, player_cell)
	battlefield_biome_id = generated_biome
	battlefield_seed = BattlefieldBiomesScript.seed_for_cell(player_cell)
	battle_in_progress = true
	_append_city_siege_feed_event("Осада города «%s» завершена. Начался штурм." % str(target_city.get("name", "город")))
	return true


func _append_city_siege_feed_event(message: String) -> void:
	var siege_entries := 0
	for event_text in last_kingdom_events:
		var lowered := str(event_text).to_lower()
		if lowered.contains("осад") or lowered.contains("штурм города") or lowered.contains("капитулировал") or lowered.contains("дань"):
			siege_entries += 1
	if siege_entries < CitySiegeCatalogScript.MAX_SIEGE_FEED_ENTRIES_PER_TURN:
		last_kingdom_events.append(message)


func _find_player_siege_army_record(siege_state: Dictionary, siege_city_cell: Vector2i) -> Dictionary:
	var requested_army_id := str(siege_state.get("attacker_army_id", "")).strip_edges()
	var fallback_record: Dictionary = {}
	for record_value in player_armies:
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value
		var army_id := str(record.get("id", "")).strip_edges()
		if army_id.is_empty() or (not requested_army_id.is_empty() and army_id != requested_army_id):
			continue
		var army_cell := WorldGeneratorScript.array_to_cell(record.get("cell", []), Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(army_cell) or WorldGeneratorScript.hex_distance(army_cell, siege_city_cell) > 1:
			continue
		var units := _read_unit_records(record.get("units", []))
		if units.is_empty():
			continue
		var candidate := record.duplicate(true)
		candidate["id"] = army_id
		candidate["units"] = units
		if army_id == selected_player_army_id:
			return candidate
		if fallback_record.is_empty():
			fallback_record = candidate
	if not fallback_record.is_empty():
		return fallback_record
	if not requested_army_id.is_empty() and not player_armies.is_empty():
		return {}
	var legacy_units := _read_unit_records(player_units)
	if legacy_units.is_empty() or not WorldGeneratorScript.is_inside_world(player_cell) or WorldGeneratorScript.hex_distance(player_cell, siege_city_cell) > 1:
		return {}
	var legacy_id := selected_player_army_id if not selected_player_army_id.is_empty() else PRIMARY_PLAYER_ARMY_ID
	if not requested_army_id.is_empty() and requested_army_id != legacy_id:
		return {}
	return {"id": legacy_id, "cell": WorldGeneratorScript.cell_to_array(player_cell), "units": legacy_units}


func _activate_player_siege_army(army_id: String) -> bool:
	if army_id.is_empty():
		return false
	_sync_selected_player_army_from_legacy()
	if player_armies.is_empty():
		if selected_player_army_id.is_empty():
			selected_player_army_id = army_id
		return selected_player_army_id == army_id and not _read_unit_records(player_units).is_empty()
	if _get_player_army_index(army_id) < 0:
		return false
	if selected_player_army_id != army_id:
		selected_player_army_id = army_id
	return _load_selected_player_army_to_legacy()


func _clear_player_led_sieges_against_kingdom(kingdom_id: int) -> void:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return
	var defender: Dictionary = kingdoms[kingdom_id]
	var city_values: Variant = defender.get("cities", [])
	if not city_values is Array:
		return
	var defender_cities: Array = city_values
	var changed := false
	for city_index in range(defender_cities.size()):
		if not defender_cities[city_index] is Dictionary:
			continue
		var city: Dictionary = defender_cities[city_index]
		var siege_state := CitySiegeCatalogScript.normalize_siege_state(city.get("siege_state", {}))
		if siege_state.is_empty() or int(siege_state.get("attacker_id", -99)) != CitySiegeCatalogScript.PLAYER_ATTACKER_ID:
			continue
		city["siege_state"] = {}
		defender_cities[city_index] = city
		changed = true
		_append_city_siege_feed_event("Осада города «%s» прекращена: с державой заключён мир." % str(city.get("name", "город")))
	if changed:
		defender["cities"] = defender_cities
		kingdoms[kingdom_id] = defender


func _clear_ai_led_sieges_from_player_cities(kingdom_id: int) -> void:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return
	var changed := false
	for city_index in range(cities.size()):
		if not cities[city_index] is Dictionary:
			continue
		var city: Dictionary = cities[city_index]
		var siege_state := CitySiegeCatalogScript.normalize_siege_state(city.get("siege_state", {}))
		if siege_state.is_empty() or int(siege_state.get("attacker_id", -999)) != kingdom_id:
			continue
		city["siege_state"] = {}
		cities[city_index] = city
		changed = true
		_append_city_siege_feed_event("Осада города «%s» прекращена: с державой заключён мир." % str(city.get("name", "город")))
	if changed and active_city_id >= 0 and active_city_id < cities.size():
		_load_active_city()


func _clear_player_ai_peace_siege_state(kingdom_id: int) -> void:
	# Peace ends the field order and both directions of city siege ownership.
	# Clear a stale manual-defense handoff even if a damaged legacy record no
	# longer contains the matching detailed war order.
	KingdomAIScript.clear_war_order_for_pair(kingdoms, kingdom_id, DiplomacyCatalogScript.PLAYER_ID)
	if kingdom_id >= 0 and kingdom_id < kingdoms.size():
		var attacker: Dictionary = kingdoms[kingdom_id]
		attacker.erase("pending_player_siege")
		kingdoms[kingdom_id] = attacker
	_clear_player_led_sieges_against_kingdom(kingdom_id)
	_clear_ai_led_sieges_from_player_cities(kingdom_id)


func _advance_player_led_city_sieges() -> void:
	_sync_selected_player_army_from_legacy()
	for defender_id in range(kingdoms.size()):
		var defender: Dictionary = kingdoms[defender_id]
		if not bool(defender.get("alive", true)):
			continue
		var cities_value: Variant = defender.get("cities", [])
		if not cities_value is Array:
			continue
		var defender_cities: Array = cities_value
		var changed := false
		for city_index in range(defender_cities.size()):
			if not defender_cities[city_index] is Dictionary:
				continue
			var city: Dictionary = defender_cities[city_index]
			var siege_state := CitySiegeCatalogScript.normalize_siege_state(city.get("siege_state", {}))
			if siege_state.is_empty() or int(siege_state.get("attacker_id", -99)) != CitySiegeCatalogScript.PLAYER_ATTACKER_ID:
				continue
			var player_treaty := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, defender_id)
			if str(player_treaty.get("treaty", "peace")) != "war":
				city["siege_state"] = {}
				defender_cities[city_index] = city
				changed = true
				_append_city_siege_feed_event("Осада города «%s» прекращена: с державой заключён мир." % str(city.get("name", "город")))
				continue
			var siege_city_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
			if not WorldGeneratorScript.is_inside_world(siege_city_cell) or not bool(defender.get("alive", true)) or not _read_unit_records(defender.get("army", [])).is_empty():
				city["siege_state"] = {}
				defender_cities[city_index] = city
				changed = true
				_append_city_siege_feed_event("Осада города «%s» прекращена: подступы больше не блокируются." % str(city.get("name", "город")))
				continue
			var besieging_army := _find_player_siege_army_record(siege_state, siege_city_cell)
			var besieging_army_id := str(besieging_army.get("id", ""))
			var besieging_units := _read_unit_records(besieging_army.get("units", []))
			var attacker_strength := CitySiegeCatalogScript.get_force_strength(besieging_units)
			if besieging_army_id.is_empty() or attacker_strength <= 0.0:
				city["siege_state"] = {}
				defender_cities[city_index] = city
				changed = true
				_append_city_siege_feed_event("Осада города «%s» прекращена: осаждающая армия потеряла подступы или больше не существует." % str(city.get("name", "город")))
				continue
			if str(siege_state.get("attacker_army_id", "")).is_empty():
				siege_state["attacker_army_id"] = besieging_army_id
				city["siege_state"] = siege_state
			var wall_level := CitySiegeCatalogScript.get_wall_level(city)
			var garrison := ConquestCatalogScript.normalize_garrison(city.get("garrison", []))
			var defender_strength := CitySiegeCatalogScript.get_force_strength(garrison)
			var protected_defender_strength := defender_strength * (1.0 + float(wall_level) * CitySiegeCatalogScript.WALL_DEFENSE_PER_LEVEL)
			var relief_strength := KingdomAIScript._get_siege_relief_strength(defender_id, CitySiegeCatalogScript.PLAYER_ATTACKER_ID, city, kingdoms, diplomacy_relations, turn_number)
			var result := CitySiegeCatalogScript.advance_siege(city, CitySiegeCatalogScript.PLAYER_ATTACKER_ID, turn_number, attacker_strength, protected_defender_strength, wall_level, relief_strength)
			var outcome := str(result.get("outcome", "active"))
			var progress := float(result.get("progress", 0.0))
			var ticks := int(result.get("ticks", 0))
			if outcome == "relieved":
				city["siege_state"] = {}
				defender_cities[city_index] = city
				changed = true
				_append_city_siege_feed_event("Союзники державы «%s» сняли твою осаду города «%s»." % [str(defender.get("name", "противника")), str(city.get("name", "город"))])
				continue
			if outcome != "relief" and CitySiegeCatalogScript.can_accept_tribute(city, attacker_strength, protected_defender_strength, ticks, wall_level):
				var tribute := CitySiegeCatalogScript.get_tribute_amount(city, wall_level)
				if tribute > 0:
					city["gold"] = maxi(0, int(city.get("gold", 0)) - tribute)
					defender_cities[city_index] = city
					defender["cities"] = defender_cities
					kingdoms[defender_id] = defender
					_capital_gold_change(cities, tribute)
					DiplomacyCatalogScript.set_treaty(diplomacy_relations, defender_id, DiplomacyCatalogScript.PLAYER_ID, "tribute", turn_number, CitySiegeCatalogScript.SIEGE_TRIBUTE_TREATY_TURNS, DiplomacyCatalogScript.PLAYER_ID)
					city["siege_state"] = {}
					defender_cities[city_index] = city
					defender["cities"] = defender_cities
					kingdoms[defender_id] = defender
					_append_city_siege_feed_event("Держава «%s» выплатила тебе дань %d золота и заключила соглашение на %d ходов. Осада города «%s» снята." % [str(defender.get("name", "противника")), tribute, CitySiegeCatalogScript.SIEGE_TRIBUTE_TREATY_TURNS, str(city.get("name", "город"))])
					changed = true
					continue
			if outcome == "surrender":
				var final_state: Dictionary = result.get("state", siege_state).duplicate(true)
				final_state["progress"] = CitySiegeCatalogScript.SIEGE_SURRENDER_PROGRESS
				city["siege_state"] = final_state
				defender_cities[city_index] = city
				defender["cities"] = defender_cities
				kingdoms[defender_id] = defender
				_append_city_siege_feed_event("Город «%s» капитулировал после %d ходов осады. Начинается решающий штурм." % [str(city.get("name", "город")), ticks])
				_begin_player_city_assault_battle(defender_id, city_index)
				return
			defender_cities[city_index] = city
			changed = true
			if outcome == "relief" or ticks % 2 == 0:
				_append_city_siege_feed_event("Осада «%s»: прогресс %d%% · ход %d." % [str(city.get("name", "город")), roundi(progress), ticks])
		if changed:
			defender["cities"] = defender_cities
			kingdoms[defender_id] = defender


func get_battle_player_units() -> Array[Dictionary]:
	if battle_target_type == "player_city_defense":
		return _copy_unit_records(battle_defender_units)
	return _copy_unit_records(player_units)


func begin_player_city_defense_battle(attacker_kingdom_id: int, city_index: int) -> bool:
	if battle_in_progress or is_campaign_finished() or player_capital_lost or attacker_kingdom_id < 0 or attacker_kingdom_id >= kingdoms.size():
		return false
	if city_index < 0 or city_index >= cities.size():
		return false
	var attacker_relation := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, attacker_kingdom_id)
	if str(attacker_relation.get("treaty", "peace")) != "war":
		return false
	var attacker: Dictionary = kingdoms[attacker_kingdom_id]
	if not bool(attacker.get("alive", true)):
		return false
	var attackers := _read_unit_records(attacker.get("army", []))
	if attackers.is_empty():
		return false
	var city: Dictionary = cities[city_index]
	var city_cell_value := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
	var attacker_cell := WorldGeneratorScript.array_to_cell(attacker.get("army_cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(city_cell_value) or not WorldGeneratorScript.is_inside_world(attacker_cell):
		return false
	if WorldGeneratorScript.hex_distance(city_cell_value, attacker_cell) > 1:
		return false
	var defenders := ConquestCatalogScript.normalize_garrison(city.get("garrison", []))
	if defenders.is_empty():
		KingdomAIScript._capture_city_for_kingdom(kingdoms, attacker_kingdom_id, DiplomacyCatalogScript.PLAYER_ID, city_index, cities, attackers, turn_number, diplomacy_relations)
		_increment_campaign_stat("cities_lost")
		if city_cell_value == player_capital_cell:
			player_capital_lost = true
		evaluate_campaign_end_state()
		if cities.is_empty():
			active_city_id = -1
			city_garrison.clear()
			city_buildings.clear()
			city_build_queue.clear()
			city_building_levels.clear()
			city_province_improvements.clear()
			city_name = "Потерянная держава"
			city_gold = 0
			city_food = 0
			city_production_bank = 0
		else:
			if active_city_id == city_index:
				active_city_id = 0
			elif active_city_id > city_index:
				active_city_id -= 1
			active_city_id = clampi(active_city_id, 0, cities.size() - 1)
			_load_active_city()
		save_campaign()
		return true

	battle_kingdom_id = attacker_kingdom_id
	battle_city_index = city_index
	battle_target_type = "player_city_defense"
	battle_location_id = ""
	battle_defender_units = defenders
	enemy_units = attackers
	var default_enemy_hero := _make_hero_record(str(attacker.get("ruler", "Воевода")), "Правитель " + str(attacker.get("name", "Королевства")))
	enemy_hero = _read_hero_record(attacker.get("hero", default_enemy_hero), default_enemy_hero)
	_ensure_hero_ready_for_battle(player_hero)
	_ensure_hero_ready_for_battle(enemy_hero)
	attacker["hero"] = enemy_hero.duplicate(true)
	kingdoms[attacker_kingdom_id] = attacker
	battle_origin_cell = city_cell_value
	battle_enemy_cell = attacker_cell
	var wall_level := CitySiegeCatalogScript.get_wall_level(city)
	battle_territory_armor_bonus = TerritoryCatalogScript.get_defensive_armor_bonus(city_cell_value, cities, kingdoms, outposts) + float(wall_level) * CitySiegeCatalogScript.WALL_MANUAL_BATTLE_ARMOR_PER_LEVEL
	var battle_terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor := city_cell_value + offset
		battle_terrain_map[neighbor] = get_world_terrain(neighbor)
	battlefield_biome_id = BattlefieldBiomesScript.resolve_from_terrain_map(battle_terrain_map, city_cell_value)
	battlefield_seed = BattlefieldBiomesScript.seed_for_cell(city_cell_value)
	battle_in_progress = true
	return true


func capture_kingdom_city(kingdom_id: int, city_index: int) -> bool:
	if is_campaign_finished():
		return false
	if kingdom_id < 0 or kingdom_id >= kingdoms.size() or cities.size() >= SettlementCatalogScript.MAX_PLAYER_SETTLEMENTS:
		return false
	var kingdom: Dictionary = kingdoms[kingdom_id]
	var source_cities: Variant = kingdom.get("cities", [])
	if not source_cities is Array or city_index < 0 or city_index >= source_cities.size():
		return false
	if not _read_unit_records(kingdom.get("army", [])).is_empty():
		return false
	var source_city: Dictionary = source_cities[city_index].duplicate(true)
	var source_cell := WorldGeneratorScript.array_to_cell(source_city.get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(player_cell) or not WorldGeneratorScript.is_inside_world(source_cell) or WorldGeneratorScript.hex_distance(player_cell, source_cell) > 1:
		return false
	_save_active_city()
	var early_rush_capture_context := _build_early_rush_context(kingdom_id, city_index, "city")
	early_rush_capture_context["city_name"] = str(source_city.get("name", "Завоёванный город"))
	early_rush_capture_context["city_is_capital"] = bool(source_city.get("is_capital", int(source_city.get("id", 0)) == 0))
	var source_buildings_value: Variant = source_city.get("buildings", [])
	var source_buildings: Array = source_buildings_value if source_buildings_value is Array else []
	var conquered := _make_city_record(
		cities.size(),
		str(source_city.get("name", "Завоёванный город")),
		source_cell,
		clampi(int(source_city.get("population", 3)), 1, 20),
		maxi(0, int(source_city.get("food", 0))),
		maxi(0, int(source_city.get("gold", 0))),
		maxi(0, int(source_city.get("production_bank", 0))),
		source_buildings,
		_read_city_queue(source_city.get("build_queue", [])),
		str(source_city.get("specialization", "")),
		source_city.get("building_levels", {}),
		source_city.get("province_improvements", []),
		[]
	)
	# Random-event and loyalty state belongs to the settlement, not its former
	# ruler. Preserve it exactly as normal active-city save/load does; siege and
	# garrison state are deliberately reset because the previous defense ended.
	conquered["loyalty"] = clampi(
		int(source_city.get("loyalty", RandomEventCatalogScript.DEFAULT_CITY_LOYALTY)),
		RandomEventCatalogScript.MIN_CITY_LOYALTY,
		RandomEventCatalogScript.MAX_CITY_LOYALTY
	)
	conquered["event_growth_progress"] = clampf(
		float(source_city.get("event_growth_progress", 0.0)),
		-RandomEventCatalogScript.EVENT_GROWTH_PROGRESS_LIMIT,
		RandomEventCatalogScript.EVENT_GROWTH_PROGRESS_LIMIT
	)
	conquered["event_loyalty_progress"] = clampf(
		float(source_city.get("event_loyalty_progress", 0.0)),
		-RandomEventCatalogScript.EVENT_LOYALTY_PROGRESS_LIMIT,
		RandomEventCatalogScript.EVENT_LOYALTY_PROGRESS_LIMIT
	)
	var active_random_events_value: Variant = source_city.get("active_random_events", [])
	conquered["active_random_events"] = active_random_events_value.duplicate(true) if active_random_events_value is Array else []
	conquered["siege_state"] = {}
	conquered["last_event"] = "Город завоёван на %d-м ходу. Гарнизон уничтожен." % turn_number
	cities.append(conquered)
	_increment_campaign_stat("cities_captured")
	source_cities.remove_at(city_index)
	for index in range(source_cities.size()):
		if source_cities[index] is Dictionary:
			source_cities[index]["id"] = index
	kingdom["cities"] = source_cities
	if source_cities.is_empty():
		kingdom["alive"] = false
		kingdom["army"] = []
		kingdom["outposts"] = []
		kingdom["arcane_victory_progress"] = 0
		kingdom["last_action"] = "Королевство уничтожено"
		KingdomAIScript.clear_eliminated_kingdom_orders(kingdom)
		DiplomacyCatalogScript.eliminate_kingdom(diplomacy_relations, kingdom_id, kingdoms.size(), turn_number)
		_remove_pending_offers_for_kingdom(kingdom_id)
	else:
		kingdom["last_action"] = "Потерял город: %s" % str(source_city.get("name", "город"))
	kingdoms[kingdom_id] = kingdom
	KingdomAIScript.remap_war_city_orders_after_city_removal(kingdoms, kingdom_id, city_index, source_cell)
	if not bool(kingdom.get("alive", true)):
		KingdomAIScript.clear_war_orders_targeting_kingdom(kingdoms, kingdom_id)
	active_city_id = cities.size() - 1
	_load_active_city()
	_sync_primary_kingdom()
	evaluate_campaign_end_state()
	EarlyRushTelemetryScript.record_event("city_captured", early_rush_capture_context)
	if not battle_in_progress:
		save_campaign()
	return true


func _build_early_rush_context(
	target_kingdom_id: int = -1,
	target_city_index: int = -1,
	target_type: String = ""
) -> Dictionary:
	var player_gold_total := 0
	var player_capital_gold := 0
	for city_index in range(cities.size()):
		var city_record: Dictionary = cities[city_index]
		var gold_value := maxi(0, int(city_record.get("gold", 0)))
		if city_index == active_city_id:
			gold_value = maxi(0, city_gold)
		player_gold_total += gold_value
		var city_cell_value := WorldGeneratorScript.array_to_cell(city_record.get("cell", []), Vector2i(9999, 9999))
		if city_cell_value == player_capital_cell:
			player_capital_gold = gold_value
	if cities.is_empty() and city_founded:
		player_gold_total = maxi(0, city_gold)
		player_capital_gold = player_gold_total

	var target_kingdom_name := ""
	var target_city_name := ""
	var target_cell := player_cell
	var enemy_field_army_units := 0
	var enemy_garrison_units := 0
	var target_is_capital := false
	if target_kingdom_id >= 0 and target_kingdom_id < kingdoms.size():
		var target_kingdom: Dictionary = kingdoms[target_kingdom_id]
		target_kingdom_name = str(target_kingdom.get("name", "Вражеская держава"))
		enemy_field_army_units = _read_unit_records(target_kingdom.get("army", [])).size()
		if target_type == "city":
			var target_cities: Variant = target_kingdom.get("cities", [])
			if target_cities is Array and target_city_index >= 0 and target_city_index < target_cities.size():
				var target_city: Dictionary = target_cities[target_city_index]
				target_city_name = str(target_city.get("name", "Город"))
				target_cell = WorldGeneratorScript.array_to_cell(target_city.get("cell", []), player_cell)
				target_is_capital = bool(target_city.get("is_capital", int(target_city.get("id", 0)) == 0))
				enemy_garrison_units = ConquestCatalogScript.normalize_garrison(target_city.get("garrison", [])).size()
		else:
			target_cell = WorldGeneratorScript.array_to_cell(target_kingdom.get("army_cell", []), player_cell)

	var stats_value: Variant = campaign_statistics
	var stats: Dictionary = stats_value if stats_value is Dictionary else {}
	return {
		"world_seed": world_seed,
		"world_size_id": world_size_id,
		"difficulty_id": difficulty_id,
		"turn": turn_number,
		"target_type": target_type,
		"target_kingdom_id": target_kingdom_id,
		"target_kingdom_name": target_kingdom_name,
		"target_city_index": target_city_index,
		"target_city_name": target_city_name,
		"target_is_capital": target_is_capital,
		"player_cell": [player_cell.x, player_cell.y],
		"target_cell": [target_cell.x, target_cell.y],
		"hex_distance": WorldGeneratorScript.hex_distance(player_cell, target_cell) if target_kingdom_id >= 0 else -1,
		"player_city_count": cities.size(),
		"player_field_army_units": player_units.size(),
		"enemy_field_army_units": enemy_field_army_units,
		"enemy_garrison_units": enemy_garrison_units,
		"player_gold_total": player_gold_total,
		"player_capital_gold": player_capital_gold,
		"player_cumulative_unit_losses": int(stats.get("player_unit_losses", 0)),
	}


func get_battle_estimate(kingdom_id: int) -> Dictionary:
	var unavailable := {"available": false, "message": "Сейчас нельзя начать это сражение."}
	if battle_in_progress or is_campaign_finished():
		unavailable["message"] = "Кампания сейчас не готова к новому сражению."
		return unavailable
	if player_units.is_empty():
		unavailable["message"] = "В выбранной армии нет боеспособных отрядов."
		return unavailable
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		unavailable["message"] = "Вражеская держава не найдена."
		return unavailable
	var target_kingdom: Dictionary = kingdoms[kingdom_id]
	if not bool(target_kingdom.get("alive", true)):
		unavailable["message"] = "Эта держава больше не существует."
		return unavailable
	var target_army := _read_unit_records(target_kingdom.get("army", []))
	if target_army.is_empty():
		unavailable["message"] = "У противника нет полевой армии для этого сражения."
		return unavailable
	var target_cell := WorldGeneratorScript.array_to_cell(target_kingdom.get("army_cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(player_cell) or not WorldGeneratorScript.is_inside_world(target_cell) or WorldGeneratorScript.hex_distance(player_cell, target_cell) > 1:
		unavailable["message"] = "Для начала боя нужно подойти к вражеской армии вплотную."
		return unavailable
	var diplomatic_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
	var current_treaty := str(diplomatic_record.get("treaty", "peace"))
	if current_treaty == "vassal" and turn_number <= int(diplomatic_record.get("treaty_until", 0)):
		unavailable["message"] = "Нельзя атаковать вассала, пока действует договор верховенства."
		return unavailable
	if current_treaty != "war" and turn_number < int(diplomatic_record.get("truce_until", 0)):
		unavailable["message"] = "Перемирие ещё действует. Дождись его окончания."
		return unavailable
	var player_hero_copy := player_hero.duplicate(true)
	if player_hero_copy.is_empty():
		player_hero_copy = _make_hero_record("Эдрик", "Правитель державы")
	_ensure_hero_ready_for_battle(player_hero_copy)
	var default_enemy_hero := _make_hero_record(
		str(target_kingdom.get("ruler", "Воевода")),
		"Правитель " + str(target_kingdom.get("name", "Королевства"))
	)
	var enemy_hero_copy := _read_hero_record(target_kingdom.get("hero", default_enemy_hero), default_enemy_hero)
	_ensure_hero_ready_for_battle(enemy_hero_copy)
	# Preserve actual commander combat stats; only the ability policy receives
	# the enemy AI's turn-based battle-only unlock profile.
	var enemy_ability_hero_copy := HeroAbilityBattlePolicyScript.build_enemy_battle_hero_record(enemy_hero_copy, turn_number)
	var territory_bonus := TerritoryCatalogScript.get_defensive_armor_bonus(player_cell, cities, kingdoms, outposts)
	var player_stats := get_hero_combat_stats(player_hero_copy, territory_bonus)
	var enemy_stats := get_hero_combat_stats(enemy_hero_copy)
	var terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor := player_cell + offset
		terrain_map[neighbor] = get_world_terrain(neighbor)
	var biome_id := BattlefieldBiomesScript.resolve_from_terrain_map(terrain_map, player_cell)
	var estimate := BattleEstimatorScript.estimate(
		player_units,
		target_army,
		player_hero_copy,
		enemy_ability_hero_copy,
		player_stats,
		enemy_stats,
		army_upgrades,
		_read_army_upgrades(target_kingdom.get("army_upgrades", {})),
		biome_id,
		territory_bonus,
		HeroAbilityCatalogScript.is_feature_enabled()
	)
	if not bool(estimate.get("valid", false)):
		unavailable["message"] = str(estimate.get("message", "Не удалось рассчитать силы армий."))
		return unavailable
	estimate["available"] = true
	estimate["biome_name"] = "Лес" if biome_id == BattlefieldBiomesScript.WOODLAND else "Высоты" if biome_id == BattlefieldBiomesScript.HIGHLANDS else "Болото" if biome_id == BattlefieldBiomesScript.MARSH else "Равнина"
	estimate["kingdom_name"] = str(target_kingdom.get("name", "Вражеская держава"))
	estimate["will_start_war"] = current_treaty != "war"
	return estimate

func resolve_battle_automatically(kingdom_id: int) -> Dictionary:
	var estimate := get_battle_estimate(kingdom_id)
	if not bool(estimate.get("available", false)):
		return {"success": false, "message": str(estimate.get("message", "Автобой сейчас недоступен."))}
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return {"success": false, "message": "Вражеская держава не найдена."}

	var target_kingdom: Dictionary = kingdoms[kingdom_id]
	var enemy_units_copy := _read_unit_records(target_kingdom.get("army", []))
	var player_hero_copy := player_hero.duplicate(true)
	if player_hero_copy.is_empty():
		player_hero_copy = _make_hero_record("Эдрик", "Правитель державы")
	_ensure_hero_ready_for_battle(player_hero_copy)
	var default_enemy_hero := _make_hero_record(
		str(target_kingdom.get("ruler", "Воевода")),
		"Правитель " + str(target_kingdom.get("name", "Королевства"))
	)
	var enemy_hero_copy := _read_hero_record(target_kingdom.get("hero", default_enemy_hero), default_enemy_hero)
	_ensure_hero_ready_for_battle(enemy_hero_copy)
	# Use the same ability unlocks as the tactical battle, but keep the
	# original hero record for stat calculation and persistent campaign state.
	var enemy_ability_hero_copy := HeroAbilityBattlePolicyScript.build_enemy_battle_hero_record(enemy_hero_copy, turn_number)
	var territory_bonus := TerritoryCatalogScript.get_defensive_armor_bonus(player_cell, cities, kingdoms, outposts)
	var player_stats := get_hero_combat_stats(player_hero_copy, territory_bonus)
	var enemy_stats := get_hero_combat_stats(enemy_hero_copy)
	var resolution := BattleAutoResolverScript.resolve(
		player_units,
		enemy_units_copy,
		player_hero_copy,
		enemy_ability_hero_copy,
		player_stats,
		enemy_stats,
		estimate,
		true
	)
	if not bool(resolution.get("valid", false)):
		return {"success": false, "message": str(resolution.get("message", "Не удалось рассчитать автобой."))}

	var biome_id := str(estimate.get("biome_id", BattlefieldBiomesScript.GRASSLAND))
	if not begin_battle(biome_id, kingdom_id):
		return {"success": false, "message": "Условия сражения изменились. Автобой не был запущен."}

	var player_survivors: Array[Dictionary] = resolution.get("player_survivors", [])
	var enemy_survivors: Array[Dictionary] = resolution.get("enemy_survivors", [])
	complete_battle(
		player_survivors,
		enemy_survivors,
		bool(resolution.get("victory", false)),
		resolution.get("stats", {}),
		float(resolution.get("player_commander_health", -1.0)),
		float(resolution.get("enemy_commander_health", -1.0))
	)
	return {
		"success": true,
		"message": "",
		"result": last_battle_result.duplicate(true),
	}



func get_neutral_location_index_at(cell: Vector2i, include_cleared: bool = true) -> int:
	for index in range(neutral_locations.size()):
		var location: Dictionary = neutral_locations[index]
		if not include_cleared and bool(location.get("cleared", false)):
			continue
		if WorldGeneratorScript.array_to_cell(location.get("cell", [])) == cell:
			return index
	return -1


func get_neutral_location_by_id(location_id: String) -> Dictionary:
	for location in neutral_locations:
		if str(location.get("id", "")) == location_id:
			return location.duplicate(true)
	return {}


func begin_location_battle(location_id: String) -> bool:
	if battle_in_progress or is_campaign_finished() or player_units.is_empty():
		return false
	var location_index := -1
	for index in range(neutral_locations.size()):
		if str(neutral_locations[index].get("id", "")) == location_id:
			location_index = index
			break
	if location_index < 0:
		return false
	var location: Dictionary = neutral_locations[location_index]
	if bool(location.get("cleared", false)):
		return false
	var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(player_cell) or not WorldGeneratorScript.is_inside_world(location_cell):
		return false
	if WorldGeneratorScript.hex_distance(player_cell, location_cell) > 1:
		return false
	var guards_value: Variant = location.get("guards", [])
	var guards := _read_unit_records(guards_value)
	var saved_guardian_health := clampf(float(location.get("guardian_health", 95.0 + float(int(location.get("guard_tier", 1)) - 1) * 30.0)), 0.0, 210.0)
	if guards.is_empty() and saved_guardian_health <= 0.0:
		return false
	battle_target_type = "location"
	battle_location_id = location_id
	battle_city_index = -1
	battle_territory_armor_bonus = 0.0
	battle_enemy_territory_armor_bonus = 0.0
	battle_kingdom_id = -2
	enemy_units = guards
	enemy_cell = location_cell
	battle_origin_cell = player_cell
	battle_enemy_cell = location_cell
	var battle_terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor := location_cell + offset
		battle_terrain_map[neighbor] = get_world_terrain(neighbor)
	battlefield_biome_id = BattlefieldBiomesScript.resolve_from_terrain_map(battle_terrain_map, location_cell)
	battlefield_seed = BattlefieldBiomesScript.seed_for_cell(location_cell)
	var type_id := str(location.get("type", "ancient_ruins"))
	var guardian_name := "Старший хранитель"
	match type_id:
		"monster_lair": guardian_name = "Вожак логова"
		"abandoned_mine": guardian_name = "Главарь шахтёров"
		"forgotten_shrine": guardian_name = "Хранитель святилища"
		"mercenary_camp": guardian_name = "Капитан наёмников"
	enemy_hero = _make_hero_record(guardian_name, WorldLocationCatalogScript.get_display_name(type_id))
	enemy_hero["health"] = saved_guardian_health
	_ensure_hero_ready_for_battle(enemy_hero)
	# Keep guardian health synchronized with the recovered battle record.
	location["guardian_health"] = float(enemy_hero.get("health", saved_guardian_health))
	neutral_locations[location_index] = location
	battle_in_progress = true
	return true


func get_leyline_nexus_assault_block_reason(location_id: String) -> String:
	if battle_in_progress:
		return "Сейчас уже идёт сражение."
	if is_campaign_finished():
		return "Кампания завершена."
	_sync_selected_player_army_from_legacy()
	if player_units.is_empty():
		return "В выбранной армии нет боеспособных отрядов."
	var location_index := _find_leyline_location_index(location_id)
	if location_index < 0:
		return "Лейлайн-узел не найден."
	var location: Dictionary = neutral_locations[location_index]
	if str(location.get("type", "")) != "leyline_nexus" or not bool(location.get("cleared", false)):
		return "Этот объект не является захваченным лейлайн-узлом."
	var owner_id := int(location.get("cleared_by", -2))
	if owner_id == -1:
		return "Узел уже находится под контролем твоей державы."
	if owner_id < 0 or owner_id >= kingdoms.size():
		return "У узла нет действующей державы-владельца."
	var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []), Vector2i(9999, 9999))
	if not WorldGeneratorScript.is_inside_world(player_cell):
		return "Позиция полевой армии находится за пределами карты."
	if not WorldGeneratorScript.is_inside_world(location_cell):
		return "Координаты лейлайн-узла находятся за пределами карты."
	var distance := WorldGeneratorScript.hex_distance(player_cell, location_cell)
	if distance > 1:
		return "Подведи полевую армию на соседний гекс. Сейчас до узла %d гекс(а)." % distance
	var capture_turn := maxi(0, int(location.get("cleared_turn", 0)))
	var elapsed_turns := maxi(0, turn_number - capture_turn)
	var protection_remaining := ConquestCatalogScript.LEYLINE_CAPTURE_PROTECTION_TURNS - maxi(0, elapsed_turns - 1)
	if capture_turn > 0 and elapsed_turns <= ConquestCatalogScript.LEYLINE_CAPTURE_PROTECTION_TURNS:
		return "Узел защищён после недавнего захвата. Осталось полных ходов защиты: %d." % protection_remaining
	var owner_kingdom: Dictionary = kingdoms[owner_id]
	if bool(owner_kingdom.get("alive", true)):
		var diplomatic_record := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, owner_id)
		var current_treaty := str(diplomatic_record.get("treaty", "peace"))
		if current_treaty == "vassal" and turn_number <= int(diplomatic_record.get("treaty_until", 0)):
			return "Узел принадлежит твоему сюзерену. Сначала должен завершиться вассальный договор."
		if current_treaty != "war":
			if turn_number < int(diplomatic_record.get("truce_until", 0)):
				return "С державой действует перемирие ещё %d ход(а)." % (int(diplomatic_record.get("truce_until", 0)) - turn_number)
			var has_victory_race_claim := false
			for claim in DiplomacyCatalogScript.get_active_casus_belli(diplomatic_record, turn_number, DiplomacyCatalogScript.PLAYER_ID):
				if str(claim.get("cause", "")) == "victory_race":
					has_victory_race_claim = true
					break
			if not has_victory_race_claim:
				return "Нужна война с владельцем или действующая претензия на сдерживание магического лидера."
	return ""


func begin_leyline_nexus_battle(location_id: String) -> bool:
	if not get_leyline_nexus_assault_block_reason(location_id).is_empty():
		return false
	var location_index := _find_leyline_location_index(location_id)
	if location_index < 0:
		return false
	var location: Dictionary = neutral_locations[location_index]
	var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
	var owner_id := int(location.get("cleared_by", -2))
	if owner_id < 0 or owner_id >= kingdoms.size():
		return false
	var owner_kingdom: Dictionary = kingdoms[owner_id]
	if bool(owner_kingdom.get("alive", true)):
		var diplomatic_record := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, owner_id)
		if str(diplomatic_record.get("treaty", "peace")) != "war":
			var consumed_claim := DiplomacyCatalogScript.consume_casus_belli(
				diplomacy_relations,
				DiplomacyCatalogScript.PLAYER_ID,
				owner_id,
				turn_number,
				"victory_race"
			)
			if consumed_claim.is_empty():
				return false
			DiplomacyCatalogScript.set_treaty(
				diplomacy_relations,
				DiplomacyCatalogScript.PLAYER_ID,
				owner_id,
				"war",
				turn_number
			)
			var war_record := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, owner_id)
			war_record["war_reason"] = "victory_race"
			war_record["war_initiator_id"] = DiplomacyCatalogScript.PLAYER_ID
			war_record["war_target_id"] = owner_id
			DiplomacyCatalogScript.set_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, owner_id, war_record)
			DiplomacyCatalogScript.change_relation(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, owner_id, -35, turn_number)
			_record_diplomacy_event("Ты начал войну с державой «%s», оспорив её лейлайн-узел по праву магического сдерживания." % str(owner_kingdom.get("name", "Королевство")))
	battle_target_type = "leyline_nexus"
	battle_location_id = location_id
	battle_city_index = -1
	battle_kingdom_id = owner_id
	battle_territory_armor_bonus = 0.0
	battle_enemy_territory_armor_bonus = 0.0
	enemy_units = _read_unit_records(ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", [])))
	enemy_cell = location_cell
	battle_origin_cell = player_cell
	battle_enemy_cell = location_cell
	var battle_terrain_map: Dictionary = {}
	for offset in WorldGeneratorScript.neighbors():
		var neighbor := location_cell + offset
		battle_terrain_map[neighbor] = get_world_terrain(neighbor)
	battlefield_biome_id = BattlefieldBiomesScript.resolve_from_terrain_map(battle_terrain_map, location_cell)
	battlefield_seed = BattlefieldBiomesScript.seed_for_cell(location_cell)
	var owner_name := str(owner_kingdom.get("name", "Королевства"))
	var owner_ruler := str(owner_kingdom.get("ruler", "Воевода"))
	var default_enemy_hero := _make_hero_record(owner_ruler, "Защитник лейлайн-узла державы «%s»" % owner_name)
	enemy_hero = _read_hero_record(owner_kingdom.get("hero", default_enemy_hero), default_enemy_hero)
	_ensure_hero_ready_for_battle(enemy_hero)
	battle_in_progress = true
	return true


func get_nearest_player_city_index(cell: Vector2i) -> int:
	return _find_nearest_player_city_index(cell)


func _find_nearest_player_city_index(cell: Vector2i) -> int:
	if cities.is_empty():
		return -1
	var best_city_index := 0
	var best_distance := 999999
	for index in range(cities.size()):
		var city: Dictionary = cities[index]
		var city_cell_value := WorldGeneratorScript.array_to_cell(city.get("cell", []))
		var distance := WorldGeneratorScript.hex_distance(cell, city_cell_value)
		if distance < best_distance:
			best_distance = distance
			best_city_index = index
	return best_city_index


func _grant_neutral_location_reward(location_index: int) -> String:
	if location_index < 0 or location_index >= neutral_locations.size() or cities.is_empty():
		return ""
	_save_active_city()
	var location: Dictionary = neutral_locations[location_index]
	var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
	var best_city_index := _find_nearest_player_city_index(location_cell)
	if best_city_index < 0:
		return ""
	var reward: Dictionary = location.get("reward", {})
	var target_city: Dictionary = cities[best_city_index]
	var gold_gain := maxi(0, int(reward.get("gold", 0)))
	var food_gain := maxi(0, int(reward.get("food", 0)))
	var production_gain := maxi(0, int(reward.get("production", 0)))
	target_city["gold"] = maxi(0, int(target_city.get("gold", 0))) + gold_gain
	target_city["food"] = maxi(0, int(target_city.get("food", 0))) + food_gain
	target_city["production_bank"] = maxi(0, int(target_city.get("production_bank", 0))) + production_gain
	cities[best_city_index] = target_city
	if best_city_index == active_city_id:
		_load_active_city()
	return "Награда в %s: +%d золота, +%d еды, +%d производства." % [str(target_city.get("name", "город")), gold_gain, food_gain, production_gain]


func _apply_neutral_location_special_reward(location: Dictionary) -> String:
	var type_id := str(location.get("type", ""))
	var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
	match type_id:
		"ancient_ruins":
			var survey_origin := _find_scout_reveal_origin(location_cell, 12, 5)
			_reveal_fog_area(survey_origin, 5)
			return "Старые карты раскрыли удалённый участок мира."
		"monster_lair":
			for unit in player_units:
				unit["experience"] = clampi(int(unit.get("experience", 0)) + 12, 0, 999999)
			return "Войска получили по 12 опыта за победу над чудовищами."
		"abandoned_mine":
			return "Шахта работает: ближайшее поселение получает +2 производства каждый ход."
		"forgotten_shrine":
			player_hero["health"] = get_hero_max_health(player_hero)
			player_hero["wounded_turns"] = 0
			return "Святилище полностью восстановило здоровье правителя."
		"leyline_nexus":
			return "Узел лей-линии закреплён за державой. Он будет приносить арканную силу каждый ход."
		"mercenary_camp":
			if player_units.size() < 24:
				player_units.append({
					"role": UNIT_CATALOG_SCRIPT.ROLE_MELEE,
					"health": UNIT_CATALOG_SCRIPT.get_max_health(UNIT_CATALOG_SCRIPT.ROLE_MELEE),
					"experience": 0,
				})
				return "Один мечник-наёмник присоединился к армии."
			city_gold += 25
			_save_active_city()
			return "Армия заполнена: за снаряжение лагеря получено 25 золота."
	return ""


func complete_battle(
		player_survivors: Array[Dictionary],
		enemy_survivors: Array[Dictionary],
		victory: bool,
		stats: Dictionary,
		player_commander_health: float = -1.0,
		enemy_commander_health: float = -1.0
) -> void:
	if not battle_in_progress:
		return

	var initial_player_force_size := battle_defender_units.size() if battle_target_type == "player_city_defense" else player_units.size()
	var initial_enemy_force_size := enemy_units.size()
	var player_losses := maxi(0, initial_player_force_size - player_survivors.size())
	var enemy_losses := maxi(0, initial_enemy_force_size - enemy_survivors.size())
	_increment_campaign_stat("battles_total")
	_increment_campaign_stat("battles_won" if victory else "battles_lost")
	_increment_campaign_stat("player_unit_losses", player_losses)
	_increment_campaign_stat("enemy_unit_losses", enemy_losses)
	if battle_target_type in ["kingdom", "city"]:
		var early_rush_battle_context := _build_early_rush_context(battle_kingdom_id, battle_city_index, battle_target_type)
		early_rush_battle_context.merge({
			"victory": victory,
			"player_losses_this_battle": player_losses,
			"enemy_losses_this_battle": enemy_losses,
			"player_initial_force_size": initial_player_force_size,
			"enemy_initial_force_size": initial_enemy_force_size,
			"player_survivors": player_survivors.size(),
			"enemy_survivors": enemy_survivors.size(),
		}, true)
		EarlyRushTelemetryScript.record_event("battle_resolved", early_rush_battle_context)
	var player_progression := _summarize_unit_progression(player_survivors)
	var enemy_progression := _summarize_unit_progression(enemy_survivors)
	if battle_target_type != "player_city_defense":
		player_units = _read_unit_records(player_survivors)
	enemy_units = _read_unit_records(enemy_survivors)
	var defeated_kingdom_name := "Вражеское королевство"
	var city_capture_succeeded := false
	var captured_city_is_capital := false
	var captured_city_level := 0
	var city_defended_succeeded := false
	var location_index := -1
	var location_for_special_reward: Dictionary = {}
	if battle_target_type == "location":
		for index in range(neutral_locations.size()):
			if str(neutral_locations[index].get("id", "")) == battle_location_id:
				location_index = index
				break
		if location_index >= 0:
			var location: Dictionary = neutral_locations[location_index]
			defeated_kingdom_name = WorldLocationCatalogScript.get_display_name(str(location.get("type", "ancient_ruins")))
			location["guards"] = _copy_unit_records(enemy_units)
			if enemy_commander_health >= 0.0:
				location["guardian_health"] = clampf(enemy_commander_health, 0.0, 210.0)
			if victory:
				location["cleared"] = true
				location["cleared_by"] = -1
				location["cleared_turn"] = turn_number
				location["guards"] = []
				location["guardian_health"] = 0.0
				neutral_locations[location_index] = location
				location_for_special_reward = location.duplicate(true)
				last_world_event_text = _grant_neutral_location_reward(location_index)
			else:
				neutral_locations[location_index] = location
	if battle_target_type == "leyline_nexus":
		for index in range(neutral_locations.size()):
			if str(neutral_locations[index].get("id", "")) == battle_location_id:
				location_index = index
				break
		if location_index >= 0:
			var location: Dictionary = neutral_locations[location_index]
			var former_owner_id := int(location.get("cleared_by", battle_kingdom_id))
			var former_owner_name := "бывшего владельца"
			if former_owner_id >= 0 and former_owner_id < kingdoms.size():
				former_owner_name = str(kingdoms[former_owner_id].get("name", "Королевства"))
			defeated_kingdom_name = "Лейлайн-узел · %s" % former_owner_name
			if victory:
				location["cleared"] = true
				location["cleared_by"] = -1
				location["cleared_turn"] = turn_number
				location["garrison"] = []
				location["guards"] = []
				location["guardian_health"] = 0.0
				last_world_event_text = "Лейлайн-узел перешёл под контроль твоей державы. Повторная награда за захват не предусмотрена."
			else:
				location["cleared"] = true
				location["cleared_by"] = former_owner_id
				location["garrison"] = ConquestCatalogScript.normalize_leyline_garrison(enemy_units)
				last_world_event_text = "Гарнизон удержал лейлайн-узел. Выжившие защитники сохранены."
			neutral_locations[location_index] = location
			if former_owner_id >= 0 and former_owner_id < kingdoms.size():
				var former_owner: Dictionary = kingdoms[former_owner_id]
				if enemy_commander_health >= 0.0:
					var former_hero := _read_hero_record(former_owner.get("hero", enemy_hero), enemy_hero)
					former_hero["health"] = clampf(enemy_commander_health, 0.0, get_hero_max_health(former_hero))
					if enemy_commander_health <= 0.0:
						former_hero["wounded_turns"] = 2
					former_owner["hero"] = former_hero
				kingdoms[former_owner_id] = former_owner
				DiplomacyCatalogScript.change_relation(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, former_owner_id, -6 if victory else -2, turn_number)
	elif battle_target_type == "player_city_defense" and battle_kingdom_id >= 0 and battle_kingdom_id < kingdoms.size():
		var attacker: Dictionary = kingdoms[battle_kingdom_id]
		defeated_kingdom_name = str(attacker.get("name", "Вражеское королевство"))
		if battle_city_index >= 0 and battle_city_index < cities.size():
			var defended_city: Dictionary = cities[battle_city_index].duplicate(true)
			var defended_city_name := str(defended_city.get("name", "Город"))
			var defended_cell := WorldGeneratorScript.array_to_cell(defended_city.get("cell", []), Vector2i(9999, 9999))
			if victory:
				defended_city["garrison"] = _copy_unit_records(player_survivors)
				cities[battle_city_index] = defended_city
				if active_city_id == battle_city_index:
					city_garrison = _copy_unit_records(player_survivors)
				attacker["army"] = _copy_unit_records(enemy_survivors)
				attacker["army_cell"] = WorldGeneratorScript.cell_to_array(battle_enemy_cell)
				attacker["last_action"] = "Осада города «%s» отбита" % defended_city_name
				city_defended_succeeded = true
			else:
				captured_city_is_capital = defended_cell == player_capital_cell
				captured_city_level = CityDevelopmentCatalogScript.get_city_level(clampi(int(defended_city.get("population", 2)), 1, 20))
				var attacker_cities: Array = attacker.get("cities", [])
				var conquered_city := defended_city.duplicate(true)
				conquered_city["id"] = attacker_cities.size()
				# A settlement changes owner only after its defense resolves. The old
				# siege belongs to the former ownership/war context and must not follow it.
				conquered_city["siege_state"] = {}
				var attacker_capital_cell := WorldGeneratorScript.array_to_cell(attacker.get("capital_cell", []), Vector2i(9999, 9999))
				conquered_city["is_capital"] = WorldGeneratorScript.is_inside_world(attacker_capital_cell) and defended_cell == attacker_capital_cell
				var occupying_garrison: Array[Dictionary] = []
				var remaining_attackers: Array[Dictionary] = []
				for unit_index in range(enemy_survivors.size()):
					if unit_index < ConquestCatalogScript.GARRISON_CAPACITY:
						occupying_garrison.append(enemy_survivors[unit_index].duplicate(true))
					else:
						remaining_attackers.append(enemy_survivors[unit_index].duplicate(true))
				conquered_city["garrison"] = occupying_garrison
				attacker_cities.append(conquered_city)
				attacker["cities"] = attacker_cities
				_increment_campaign_stat("cities_lost")
				attacker["army"] = remaining_attackers
				attacker["army_cell"] = WorldGeneratorScript.cell_to_array(defended_cell)
				attacker["last_action"] = "Захватил город игрока «%s»" % defended_city_name
				cities.remove_at(battle_city_index)
				for city_id in range(cities.size()):
					cities[city_id]["id"] = city_id
				kingdoms[battle_kingdom_id] = attacker
				KingdomAIScript.remap_war_city_orders_after_city_removal(
					kingdoms,
					DiplomacyCatalogScript.PLAYER_ID,
					battle_city_index,
					defended_cell
				)
				attacker = kingdoms[battle_kingdom_id]
				if defended_cell == player_capital_cell:
					player_capital_lost = true
				city_capture_succeeded = true
				if cities.is_empty():
					active_city_id = -1
					city_garrison.clear()
					city_buildings.clear()
					city_build_queue.clear()
					city_building_levels.clear()
					city_province_improvements.clear()
					city_name = "Потерянная держава"
					city_gold = 0
					city_food = 0
					city_production_bank = 0
				else:
					if active_city_id == battle_city_index:
						active_city_id = 0
					elif active_city_id > battle_city_index:
						active_city_id -= 1
					_load_active_city()
		attacker.erase("pending_player_siege")
		if enemy_commander_health >= 0.0:
			var attacker_hero: Dictionary = attacker.get("hero", {})
			attacker_hero["health"] = clampf(enemy_commander_health, 0.0, 210.0)
			if enemy_commander_health <= 0.0:
				attacker_hero["wounded_turns"] = 2
			attacker["hero"] = attacker_hero
		kingdoms[battle_kingdom_id] = attacker
		DiplomacyCatalogScript.change_relation(diplomacy_relations, -1, battle_kingdom_id, -2 if victory else -6, turn_number)
	elif battle_kingdom_id >= 0 and battle_kingdom_id < kingdoms.size():
		var defeated_kingdom: Dictionary = kingdoms[battle_kingdom_id]
		defeated_kingdom_name = str(defeated_kingdom.get("name", defeated_kingdom_name))
		if battle_target_type == "city":
			var target_cities: Variant = defeated_kingdom.get("cities", [])
			if target_cities is Array and battle_city_index >= 0 and battle_city_index < target_cities.size():
				var target_city: Dictionary = target_cities[battle_city_index]
				defeated_kingdom_name = str(target_city.get("name", "Город")) + " · " + defeated_kingdom_name
				captured_city_is_capital = bool(target_city.get("is_capital", int(target_city.get("id", battle_city_index)) == 0))
				captured_city_level = CityDevelopmentCatalogScript.get_city_level(clampi(int(target_city.get("population", 2)), 1, 20))
				target_city["garrison"] = _copy_unit_records(enemy_units)
				target_cities[battle_city_index] = target_city
				defeated_kingdom["cities"] = target_cities
				defeated_kingdom["last_action"] = "Город удержал оборону" if not victory else "Потерял город: %s" % str(target_city.get("name", "город"))
				kingdoms[battle_kingdom_id] = defeated_kingdom
				if victory:
					city_capture_succeeded = capture_kingdom_city(battle_kingdom_id, battle_city_index)
					defeated_kingdom = kingdoms[battle_kingdom_id]
					if bool(defeated_kingdom.get("alive", true)):
						defeated_kingdom["last_action"] = "Потерял город: %s" % str(target_city.get("name", "город"))
						kingdoms[battle_kingdom_id] = defeated_kingdom
		else:
			defeated_kingdom["army"] = _copy_unit_records(enemy_units)
			defeated_kingdom["army_cell"] = WorldGeneratorScript.cell_to_array(battle_enemy_cell)
			defeated_kingdom["last_action"] = "Армия потерпела поражение" if victory else "Армия удержала позиции"
		if enemy_commander_health >= 0.0:
			var kingdom_hero: Dictionary = defeated_kingdom.get("hero", {})
			kingdom_hero["health"] = clampf(enemy_commander_health, 0.0, 210.0)
			if enemy_commander_health <= 0.0:
				kingdom_hero["wounded_turns"] = 2
			defeated_kingdom["hero"] = kingdom_hero
		kingdoms[battle_kingdom_id] = defeated_kingdom
		DiplomacyCatalogScript.change_relation(diplomacy_relations, -1, battle_kingdom_id, -6 if victory else -2, turn_number)
	last_battle_result = stats.duplicate(true)
	last_battle_result["kingdom_id"] = battle_kingdom_id if battle_target_type in ["kingdom", "city", "player_city_defense", "leyline_nexus"] else -1
	last_battle_result["kingdom_name"] = defeated_kingdom_name
	last_battle_result["target_type"] = battle_target_type
	last_battle_result["city_captured"] = battle_target_type in ["city", "player_city_defense"] and city_capture_succeeded
	last_battle_result["captured_city_is_capital"] = captured_city_is_capital
	last_battle_result["captured_city_level"] = captured_city_level
	last_battle_result["captured_city_is_important"] = city_capture_succeeded and (captured_city_is_capital or captured_city_level >= 3)
	last_battle_result["city_defended"] = battle_target_type == "player_city_defense" and city_defended_succeeded
	last_battle_result["territory_armor_bonus"] = battle_territory_armor_bonus
	if battle_target_type in ["location", "leyline_nexus"]:
		last_battle_result["location_id"] = battle_location_id
		last_battle_result["location_reward"] = last_world_event_text if battle_target_type == "location" and victory else ""
		last_battle_result["location_captured"] = battle_target_type == "leyline_nexus" and victory
	last_battle_result["victory"] = victory
	last_battle_result["player_survivors"] = player_survivors.size() if battle_target_type == "player_city_defense" else player_units.size()
	last_battle_result["enemy_survivors"] = enemy_units.size()
	last_battle_result["player_unit_xp_awarded"] = int(player_progression.get("xp_awarded", 0))
	last_battle_result["player_unit_promotions"] = int(player_progression.get("promotions", 0))
	last_battle_result["enemy_unit_xp_awarded"] = int(enemy_progression.get("xp_awarded", 0))
	last_battle_result["enemy_unit_promotions"] = int(enemy_progression.get("promotions", 0))
	if player_commander_health >= 0.0:
		player_hero["health"] = clampf(player_commander_health, 0.0, get_hero_max_health(player_hero))
		if player_commander_health <= 0.0:
			player_hero["wounded_turns"] = 2
	if enemy_commander_health >= 0.0:
		enemy_hero["health"] = clampf(enemy_commander_health, 0.0, get_hero_max_health(enemy_hero))
		if enemy_commander_health <= 0.0:
			enemy_hero["wounded_turns"] = 2
	if victory and not location_for_special_reward.is_empty():
		var special_reward_text := _apply_neutral_location_special_reward(location_for_special_reward)
		if not special_reward_text.is_empty():
			last_world_event_text += " " + special_reward_text
	var hero_xp_gained := award_hero_experience(
		victory,
		int(stats.get("player_kills", 0)),
		float(stats.get("player_damage", 0.0))
	)
	last_battle_result["hero_xp_gained"] = hero_xp_gained
	if battle_target_type != "leyline_nexus":
		battle_reward_counter += 1
	var reward_target_id := battle_location_id if battle_target_type in ["location", "leyline_nexus"] else "%d:%d" % [battle_kingdom_id, battle_city_index] if battle_target_type == "city" else str(battle_kingdom_id)
	var reward_item_id := ItemCatalogScript.get_deterministic_battle_reward(
		world_seed,
		turn_number,
		battle_reward_counter,
		battle_target_type,
		reward_target_id,
		active_hero_id
	) if victory and battle_target_type != "leyline_nexus" else ""
	if not reward_item_id.is_empty() and _add_item_to_hero_inventory(active_hero_id, reward_item_id):
		var reward_item := ItemCatalogScript.get_item(reward_item_id)
		last_battle_result["equipment_reward_id"] = reward_item_id
		last_battle_result["equipment_reward_name"] = str(reward_item.get("name", reward_item_id))
	else:
		last_battle_result["equipment_reward_id"] = ""
		last_battle_result["equipment_reward_name"] = ""
	last_battle_result["hero_level"] = int(player_hero.get("level", 1))
	last_battle_result["hero_skill_points"] = int(player_hero.get("skill_points", 0))
	last_battle_report_pending = true

	if battle_target_type != "player_city_defense":
		if victory:
			player_cell = battle_enemy_cell
		else:
			player_cell = battle_origin_cell

	_sync_selected_player_army_from_legacy()
	battle_in_progress = false
	evaluate_campaign_end_state()
	battle_kingdom_id = -1
	battle_target_type = "kingdom"
	battle_location_id = ""
	battle_city_index = -1
	battle_defender_units.clear()
	battle_territory_armor_bonus = 0.0
	battle_enemy_territory_armor_bonus = 0.0
	player_moves_left = 0
	_sync_primary_kingdom()
	save_campaign()


func _copy_unit_records(source: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for record in source:
		result.append(record.duplicate(true))
	return result


func _make_city_record(id: int, city_display_name: String, cell: Vector2i, population: int, food: int, gold: int, production: int, buildings: Array, queue: Array, specialization: String = "", building_levels: Dictionary = {}, province_improvements: Array = [], garrison: Array = []) -> Dictionary:
	return {
		"id": id, "name": city_display_name, "cell": [cell.x, cell.y], "population": population,
		"food": food, "gold": gold, "production_bank": production,
		"buildings": buildings.duplicate(), "build_queue": queue.duplicate(true),
		"specialization": specialization,
		"building_levels": CityDevelopmentCatalogScript.normalize_building_levels(buildings, building_levels),
		"province_improvements": CityDevelopmentCatalogScript.normalize_province_improvements(province_improvements),
		"is_capital": cell == player_capital_cell,
		"garrison": ConquestCatalogScript.normalize_garrison(garrison),
		"last_event": "",
		"loyalty": RandomEventCatalogScript.DEFAULT_CITY_LOYALTY,
		"event_growth_progress": 0.0,
		"event_loyalty_progress": 0.0,
		"active_random_events": [],
		"siege_state": {},
	}


func _make_outpost_record(id: int, outpost_name: String, cell: Vector2i, food: int = 0, gold: int = 0, production: int = 0, province_improvements: Array = []) -> Dictionary:
	var normalized_improvements := CityDevelopmentCatalogScript.normalize_province_improvements(province_improvements)
	var limited_improvements: Array[Dictionary] = []
	for improvement in normalized_improvements:
		if limited_improvements.size() >= SettlementCatalogScript.OUTPOST_MAX_PROVINCE_IMPROVEMENTS:
			break
		limited_improvements.append(improvement.duplicate(true))
	return {
		"id": id,
		"name": outpost_name,
		"cell": [cell.x, cell.y],
		"food": maxi(0, food),
		"gold": maxi(0, gold),
		"production_bank": maxi(0, production),
		"province_improvements": limited_improvements,
		"last_event": "",
	}


func _read_player_city_records(value: Variant) -> Dictionary:
	var result: Array[Dictionary] = []
	var source_index_to_city_index: Dictionary = {}
	var occupied_cells: Dictionary = {}
	if not value is Array:
		return {"cities": result, "index_map": source_index_to_city_index}
	for source_index in range(value.size()):
		var raw: Variant = value[source_index]
		if not raw is Dictionary:
			continue
		var xy: Variant = raw.get("cell", [])
		if not SaveDataValidatorScript.is_valid_cell_array(xy):
			continue
		var cell := WorldGeneratorScript.array_to_cell(xy, Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(cell) or get_world_terrain(cell) == "water":
			continue
		var cell_key := "%d:%d" % [cell.x, cell.y]
		if occupied_cells.has(cell_key):
			continue
		var city_id := result.size()
		var city_buildings_data: Array = raw.get("buildings", []) if raw.get("buildings", []) is Array else []
		var city_queue := _read_city_queue(raw.get("build_queue", []), city_id)
		for order in city_queue:
			if str(order.get("kind", "")) == "settler":
				order["origin_city_id"] = city_id
		var record := _make_city_record(
			city_id,
			str(raw.get("name", "Поселение %d" % (city_id + 1))),
			cell,
			clampi(int(raw.get("population", 2)), 1, 20),
			maxi(0, int(raw.get("food", 0))),
			maxi(0, int(raw.get("gold", 0))),
			maxi(0, int(raw.get("production_bank", 0))),
			city_buildings_data,
			city_queue,
			str(raw.get("specialization", "")),
			raw.get("building_levels", {}),
			raw.get("province_improvements", []),
			raw.get("garrison", [])
		)
		record["last_event"] = str(raw.get("last_event", ""))
		record["loyalty"] = clampi(int(raw.get("loyalty", RandomEventCatalogScript.DEFAULT_CITY_LOYALTY)), RandomEventCatalogScript.MIN_CITY_LOYALTY, RandomEventCatalogScript.MAX_CITY_LOYALTY)
		record["event_growth_progress"] = clampf(float(raw.get("event_growth_progress", 0.0)), -RandomEventCatalogScript.EVENT_GROWTH_PROGRESS_LIMIT, RandomEventCatalogScript.EVENT_GROWTH_PROGRESS_LIMIT)
		record["event_loyalty_progress"] = clampf(float(raw.get("event_loyalty_progress", 0.0)), -RandomEventCatalogScript.EVENT_LOYALTY_PROGRESS_LIMIT, RandomEventCatalogScript.EVENT_LOYALTY_PROGRESS_LIMIT)
		var random_events_value: Variant = raw.get("active_random_events", [])
		record["active_random_events"] = random_events_value.duplicate(true) if random_events_value is Array else []
		record["siege_state"] = CitySiegeCatalogScript.normalize_siege_state(raw.get("siege_state", {}))
		result.append(record)
		source_index_to_city_index[source_index] = city_id
		occupied_cells[cell_key] = true
	return {"cities": result, "index_map": source_index_to_city_index}


func _resolve_saved_active_city_index(saved_index_value: Variant, index_map: Dictionary, legacy_active_cell: Vector2i) -> int:
	if cities.is_empty():
		return -1
	if SaveDataValidatorScript.is_integer_number(saved_index_value):
		var saved_index := int(saved_index_value)
		if index_map.has(saved_index):
			return int(index_map[saved_index])
	for city_index in range(cities.size()):
		var candidate_cell := WorldGeneratorScript.array_to_cell(cities[city_index].get("cell", []), Vector2i(9999, 9999))
		if candidate_cell == legacy_active_cell:
			return city_index
	return 0


func _remap_saved_city_index(saved_index_value: Variant, index_map: Dictionary, fallback_city_index: int = -1) -> int:
	if not SaveDataValidatorScript.is_integer_number(saved_index_value):
		return fallback_city_index
	var saved_index := int(saved_index_value)
	return int(index_map[saved_index]) if index_map.has(saved_index) else fallback_city_index


func _remap_saved_trade_route_city_indices(value: Variant, index_map: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	for raw_value in value:
		if not raw_value is Dictionary:
			continue
		var from_value: Variant = raw_value.get("from_city_id", -1)
		var to_value: Variant = raw_value.get("to_city_id", -1)
		if not SaveDataValidatorScript.is_integer_number(from_value) or not SaveDataValidatorScript.is_integer_number(to_value):
			continue
		var source_from_id := int(from_value)
		var source_to_id := int(to_value)
		if not index_map.has(source_from_id) or not index_map.has(source_to_id):
			continue
		var normalized_from_id := int(index_map[source_from_id])
		var normalized_to_id := int(index_map[source_to_id])
		if normalized_from_id == normalized_to_id:
			continue
		var remapped: Dictionary = raw_value.duplicate(true)
		remapped["from_city_id"] = normalized_from_id
		remapped["to_city_id"] = normalized_to_id
		result.append(remapped)
	return result


func _read_outposts(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	var occupied: Dictionary = {}
	for city in cities:
		var city_cell_value := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		occupied["%d:%d" % [city_cell_value.x, city_cell_value.y]] = true
	for raw in value:
		if not raw is Dictionary or cities.size() + result.size() >= SettlementCatalogScript.MAX_PLAYER_SETTLEMENTS:
			continue
		var cell_value: Variant = raw.get("cell", [])
		if not SaveDataValidatorScript.is_valid_cell_array(cell_value):
			continue
		var cell := WorldGeneratorScript.array_to_cell(cell_value, Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(cell) or get_world_terrain(cell) == "water":
			continue
		var key := "%d:%d" % [cell.x, cell.y]
		if occupied.has(key):
			continue
		var too_close_to_existing_outpost := false
		var minimum_outpost_spacing := SettlementCatalogScript.get_minimum_spacing(
			SettlementCatalogScript.TYPE_OUTPOST,
			SettlementCatalogScript.TYPE_OUTPOST
		)
		for existing_outpost in result:
			var existing_cell := WorldGeneratorScript.array_to_cell(existing_outpost.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.hex_distance(cell, existing_cell) < minimum_outpost_spacing:
				too_close_to_existing_outpost = true
				break
		if too_close_to_existing_outpost:
			continue
		var improvements_value: Variant = raw.get("province_improvements", [])
		var improvements: Array = improvements_value if improvements_value is Array else []
		var record := _make_outpost_record(
			result.size(),
			str(raw.get("name", "Застава %d" % (result.size() + 1))),
			cell,
			maxi(0, int(raw.get("food", 0))),
			maxi(0, int(raw.get("gold", 0))),
			maxi(0, int(raw.get("production_bank", 0))),
			improvements
		)
		record["last_event"] = str(raw.get("last_event", ""))
		result.append(record)
		occupied[key] = true
	return result


func get_settlement_counts() -> Dictionary:
	return {"cities": cities.size(), "outposts": outposts.size(), "total": cities.size() + outposts.size()}


func get_settler_cost_preview() -> Dictionary:
	return SettlementCatalogScript.get_settler_cost(cities.size(), outposts.size())


func get_outpost_income(outpost_index: int) -> Dictionary:
	if outpost_index < 0 or outpost_index >= outposts.size():
		return {"food": 0, "gold": 0, "production": 0}
	var improvements_value: Variant = outposts[outpost_index].get("province_improvements", [])
	var improvements: Array = improvements_value if improvements_value is Array else []
	return SettlementCatalogScript.get_outpost_income(improvements)


func get_outpost_income_summary(outpost_index: int) -> String:
	var income := get_outpost_income(outpost_index)
	return "+%d еды · +%d золота · +%d производства за ход" % [
		int(income.get("food", 0)), int(income.get("gold", 0)), int(income.get("production", 0))
	]


func _get_settler_origin_city_index() -> int:
	if settler_origin_city_id >= 0 and settler_origin_city_id < cities.size():
		return settler_origin_city_id
	if active_city_id >= 0 and active_city_id < cities.size():
		return active_city_id
	return 0 if not cities.is_empty() else -1


func _get_city_resource_balance(city_index: int) -> Dictionary:
	if city_index < 0 or city_index >= cities.size():
		return {}
	if city_index == active_city_id:
		return {"gold": city_gold, "production": city_production_bank, "food": city_food}
	var record: Dictionary = cities[city_index]
	return {
		"gold": maxi(0, int(record.get("gold", 0))),
		"production": maxi(0, int(record.get("production_bank", 0))),
		"food": maxi(0, int(record.get("food", 0))),
	}


func _can_spend_city_resources(city_index: int, gold_cost: int, production_cost: int) -> bool:
	var balance := _get_city_resource_balance(city_index)
	return not balance.is_empty() and int(balance.get("gold", 0)) >= gold_cost and int(balance.get("production", 0)) >= production_cost


func _spend_city_resources(city_index: int, gold_cost: int, production_cost: int) -> bool:
	if not _can_spend_city_resources(city_index, gold_cost, production_cost):
		return false
	_save_active_city()
	var record: Dictionary = cities[city_index].duplicate(true)
	record["gold"] = maxi(0, int(record.get("gold", 0)) - gold_cost)
	record["production_bank"] = maxi(0, int(record.get("production_bank", 0)) - production_cost)
	cities[city_index] = record
	if city_index == active_city_id:
		_load_active_city()
	return true


func get_outpost_index_at(cell: Vector2i) -> int:
	for index in range(outposts.size()):
		var outpost_cell := WorldGeneratorScript.array_to_cell(outposts[index].get("cell", []), Vector2i(9999, 9999))
		if outpost_cell == cell:
			return index
	return -1


func get_nearest_outpost_index(cell: Vector2i, max_distance: int = 999999) -> int:
	var best_index := -1
	var best_distance := max_distance + 1
	for index in range(outposts.size()):
		var outpost_cell := WorldGeneratorScript.array_to_cell(outposts[index].get("cell", []), Vector2i(9999, 9999))
		var distance := WorldGeneratorScript.hex_distance(cell, outpost_cell)
		if distance < best_distance:
			best_distance = distance
			best_index = index
	return best_index

func _save_active_city() -> void:
	if cities.is_empty() or active_city_id < 0 or active_city_id >= cities.size():
		return
	var previous_city: Dictionary = cities[active_city_id] if cities[active_city_id] is Dictionary else {}
	var updated_city := _make_city_record(active_city_id, city_name, city_cell, city_population, city_food, city_gold, city_production_bank, city_buildings, city_build_queue, city_specialization, city_building_levels, city_province_improvements, city_garrison)
	for event_state_key in ["loyalty", "event_growth_progress", "event_loyalty_progress", "active_random_events", "siege_state"]:
		if previous_city.has(event_state_key):
			var previous_value: Variant = previous_city[event_state_key]
			updated_city[event_state_key] = previous_value.duplicate(true) if previous_value is Array or previous_value is Dictionary else previous_value
	updated_city["last_event"] = city_last_event
	cities[active_city_id] = updated_city

func _load_active_city() -> void:
	if cities.is_empty():
		active_city_id = -1
		city_garrison.clear()
		city_buildings.clear()
		city_build_queue.clear()
		city_building_levels.clear()
		city_province_improvements.clear()
		city_name = "Потерянная держава"
		city_population = 0
		city_food = 0
		city_gold = 0
		city_production_bank = 0
		city_last_event = "Все поселения потеряны."
		return
	active_city_id = clampi(active_city_id, 0, cities.size() - 1)
	var c: Dictionary = cities[active_city_id]
	city_name = str(c.get("name", "Поселение"))
	var xy: Array = c.get("cell", [-3, 1])
	city_cell = Vector2i(int(xy[0]), int(xy[1]))
	city_population = clampi(int(c.get("population", 2)), 1, 20)
	city_food = maxi(0, int(c.get("food", 0)))
	city_gold = maxi(0, int(c.get("gold", 0)))
	city_production_bank = maxi(0, int(c.get("production_bank", 0)))
	city_buildings.clear()
	for id in c.get("buildings", []):
		if CITY_BUILDINGS.has(str(id)) and not city_buildings.has(str(id)):
			city_buildings.append(str(id))
	city_build_queue = _read_city_queue(c.get("build_queue", []))
	city_specialization = str(c.get("specialization", "")) if CityDevelopmentCatalogScript.is_valid_specialization(str(c.get("specialization", ""))) else ""
	city_building_levels = CityDevelopmentCatalogScript.normalize_building_levels(city_buildings, c.get("building_levels", {}))
	city_province_improvements = CityDevelopmentCatalogScript.normalize_province_improvements(c.get("province_improvements", []))
	city_garrison = ConquestCatalogScript.normalize_garrison(c.get("garrison", []))
	city_last_event = str(c.get("last_event", ""))

func select_city_by_id(city_id: int) -> bool:
	if is_campaign_finished() or city_id < 0 or city_id >= cities.size():
		return false
	if city_id == active_city_id:
		return true
	_save_active_city()
	active_city_id = city_id
	_load_active_city()
	return true

func select_city_at(cell: Vector2i) -> bool:
	return select_city_by_id(get_city_index_at(cell))

func get_city_index_at(cell: Vector2i) -> int:
	for i in range(cities.size()):
		var xy: Array = cities[i].get("cell", [])
		if xy.size() >= 2 and Vector2i(int(xy[0]), int(xy[1])) == cell:
			return i
	return -1


func get_kingdom_city_at(cell: Vector2i) -> Dictionary:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		if not bool(kingdom.get("alive", true)):
			continue
		var kingdom_cities: Variant = kingdom.get("cities", [])
		if not kingdom_cities is Array:
			continue
		for city_index in range(kingdom_cities.size()):
			var city_value: Variant = kingdom_cities[city_index]
			if not city_value is Dictionary:
				continue
			if WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999)) == cell:
				return {"kingdom_id": kingdom_index, "city_index": city_index, "city": city_value.duplicate(true), "kingdom_name": str(kingdom.get("name", "Королевство"))}
	return {}


func can_manage_active_city_garrison() -> bool:
	if is_campaign_finished() or battle_in_progress or active_city_id < 0 or active_city_id >= cities.size():
		return false
	var city_cell_value := WorldGeneratorScript.array_to_cell(cities[active_city_id].get("cell", []), Vector2i(9999, 9999))
	return WorldGeneratorScript.is_inside_world(player_cell) and WorldGeneratorScript.is_inside_world(city_cell_value) and WorldGeneratorScript.hex_distance(player_cell, city_cell_value) <= 1


func _find_leyline_location_index(location_id: String) -> int:
	if location_id.is_empty():
		return -1
	for index in range(neutral_locations.size()):
		if str(neutral_locations[index].get("id", "")) == location_id:
			return index
	return -1


func can_manage_leyline_garrison(location_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress:
		return false
	var location_index := _find_leyline_location_index(location_id)
	if location_index < 0:
		return false
	var location: Dictionary = neutral_locations[location_index]
	if str(location.get("type", "")) != "leyline_nexus":
		return false
	if not bool(location.get("cleared", false)) or int(location.get("cleared_by", -2)) != -1:
		return false
	var node_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []), Vector2i(9999, 9999))
	return WorldGeneratorScript.is_inside_world(player_cell) and WorldGeneratorScript.is_inside_world(node_cell) and WorldGeneratorScript.hex_distance(player_cell, node_cell) <= 1


func get_leyline_garrison_upkeep_for_location(location: Dictionary) -> float:
	if str(location.get("type", "")) != "leyline_nexus" or not bool(location.get("cleared", false)) or int(location.get("cleared_by", -2)) != -1:
		return 0.0
	var total_upkeep := 0.0
	for unit in ConquestCatalogScript.normalize_leyline_garrison(location.get("garrison", [])):
		var role_id := str(unit.get("role", ROLE_MELEE))
		var unit_data := UNIT_CATALOG_SCRIPT.get_data(role_id)
		total_upkeep += float(unit_data.get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(role_id, player_faction)
	return total_upkeep * ConquestCatalogScript.LEYLINE_GARRISON_UPKEEP_MULTIPLIER


func get_leyline_garrison_upkeep_per_turn() -> int:
	var total_upkeep := 0.0
	for location in neutral_locations:
		total_upkeep += get_leyline_garrison_upkeep_for_location(location)
	return ceili(total_upkeep)


func transfer_unit_to_leyline_garrison(location_id: String, unit_index: int) -> bool:
	_sync_selected_player_army_from_legacy()
	if not can_manage_leyline_garrison(location_id) or player_units.size() <= 1:
		return false
	var location_index := _find_leyline_location_index(location_id)
	if location_index < 0:
		return false
	var location: Dictionary = neutral_locations[location_index]
	var transfer := ConquestCatalogScript.transfer_to_leyline_garrison(
		player_units, location.get("garrison", []), [unit_index]
	)
	if not bool(transfer.get("success", false)):
		return false
	player_units = _read_unit_records(transfer.get("source_units", []))
	location["garrison"] = ConquestCatalogScript.normalize_leyline_garrison(transfer.get("destination_units", []))
	neutral_locations[location_index] = location
	_sync_selected_player_army_from_legacy()
	return save_campaign()


func transfer_unit_from_leyline_garrison(location_id: String, unit_index: int) -> bool:
	_sync_selected_player_army_from_legacy()
	if not can_manage_leyline_garrison(location_id) or player_units.size() >= ARMY_CAPACITY:
		return false
	var location_index := _find_leyline_location_index(location_id)
	if location_index < 0:
		return false
	var location: Dictionary = neutral_locations[location_index]
	var transfer := ConquestCatalogScript.transfer_from_leyline_garrison(
		location.get("garrison", []), player_units, [unit_index], ARMY_CAPACITY
	)
	if not bool(transfer.get("success", false)):
		return false
	location["garrison"] = ConquestCatalogScript.normalize_leyline_garrison(transfer.get("source_units", []))
	player_units = _read_unit_records(transfer.get("destination_units", []))
	neutral_locations[location_index] = location
	_sync_selected_player_army_from_legacy()
	return save_campaign()


func transfer_unit_to_active_city_garrison(unit_index: int) -> bool:
	# Keep at least one field squad so the player cannot accidentally strand
	# the campaign by moving the entire army into a city.
	if not can_manage_active_city_garrison() or player_units.size() <= 1:
		return false
	_save_active_city()
	var transfer := ConquestCatalogScript.transfer_to_garrison(player_units, city_garrison, [unit_index])
	if not bool(transfer.get("success", false)):
		return false
	player_units = _read_unit_records(transfer.get("source_units", []))
	city_garrison = ConquestCatalogScript.normalize_garrison(transfer.get("destination_units", []))
	_sync_selected_player_army_from_legacy()
	_save_active_city()
	return save_campaign()


func transfer_unit_from_active_city_garrison(unit_index: int) -> bool:
	if not can_manage_active_city_garrison():
		return false
	_save_active_city()
	var transfer := ConquestCatalogScript.transfer_from_garrison(city_garrison, player_units, [unit_index], ARMY_CAPACITY)
	if not bool(transfer.get("success", false)):
		return false
	city_garrison = ConquestCatalogScript.normalize_garrison(transfer.get("source_units", []))
	player_units = _read_unit_records(transfer.get("destination_units", []))
	_sync_selected_player_army_from_legacy()
	_save_active_city()
	return save_campaign()

func get_city_owner_at(cell: Vector2i) -> int:
	var best := -1
	var best_distance := 99
	for i in range(cities.size()):
		var xy: Array = cities[i].get("cell", [])
		if xy.size() < 2:
			continue
		var c := Vector2i(int(xy[0]), int(xy[1]))
		var d: int = WorldGeneratorScript.hex_distance(cell, c)
		if d <= 1 and d < best_distance:
			best = i
			best_distance = d
	return best

func _has_settler_order() -> bool:
	for c in cities:
		for order in c.get("build_queue", []):
			if str(order.get("kind", "")) == "settler":
				return true
	for order in city_build_queue:
		if str(order.get("kind", "")) == "settler":
			return true
	return false

func can_queue_settler() -> bool:
	var cost := get_settler_cost_preview()
	return (
		not is_campaign_finished()
		and city_population >= int(cost.get("minimum_population", SettlementCatalogScript.SETTLER_MIN_POPULATION))
		and city_gold >= int(cost.get("gold", SettlementCatalogScript.SETTLER_BASE_GOLD_COST))
		and not settler_active
		and not _has_settler_order()
	)


func queue_settler() -> bool:
	if not can_queue_settler():
		return false
	var cost := get_settler_cost_preview()
	var gold_cost := int(cost.get("gold", SettlementCatalogScript.SETTLER_BASE_GOLD_COST))
	var production_cost := int(cost.get("production", SettlementCatalogScript.SETTLER_BASE_PRODUCTION_COST))
	city_gold -= gold_cost
	city_population = maxi(1, city_population - int(cost.get("population", SettlementCatalogScript.SETTLER_POPULATION_COST)))
	city_build_queue.append({
		"kind": "settler", "id": "settler", "name": "Поселенец",
		"production_cost": production_cost, "origin_city_id": active_city_id,
	})
	city_last_event = "Поселенец добавлен в очередь. Стоимость: %d золота и %d производства." % [gold_cost, production_cost]
	save_campaign()
	return true


func _is_settlement_cell_valid(cell: Vector2i) -> bool:
	if not WorldGeneratorScript.is_inside_world(cell):
		return false
	if WorldGeneratorScript.terrain_at(cell, world_seed, world_generation_version) == "water":
		return false
	if get_city_index_at(cell) >= 0 or get_outpost_index_at(cell) >= 0:
		return false
	if not get_player_army_at(cell).is_empty() or cell == enemy_cell:
		return false
	if WorldLocationCatalogScript.has_location_at(neutral_locations, cell):
		return false
	for kingdom in kingdoms:
		if WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []), Vector2i(9999, 9999)) == cell:
			return false
		for ai_city in kingdom.get("cities", []):
			if WorldGeneratorScript.array_to_cell(ai_city.get("cell", []), Vector2i(9999, 9999)) == cell:
				return false
		for ai_outpost in kingdom.get("outposts", []):
			if WorldGeneratorScript.array_to_cell(ai_outpost.get("cell", []), Vector2i(9999, 9999)) == cell:
				return false
	return true


func _is_settlement_spacing_valid(cell: Vector2i, settlement_type: String) -> bool:
	for city_record in cities:
		var c := WorldGeneratorScript.array_to_cell(city_record.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.hex_distance(cell, c) < SettlementCatalogScript.get_minimum_spacing(settlement_type, SettlementCatalogScript.TYPE_CITY):
			return false
	for outpost_record in outposts:
		var other := WorldGeneratorScript.array_to_cell(outpost_record.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.hex_distance(cell, other) < SettlementCatalogScript.get_minimum_spacing(settlement_type, SettlementCatalogScript.TYPE_OUTPOST):
			return false
	for kingdom in kingdoms:
		for ai_city in kingdom.get("cities", []):
			var ai_city_cell := WorldGeneratorScript.array_to_cell(ai_city.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.hex_distance(cell, ai_city_cell) < SettlementCatalogScript.get_minimum_spacing(settlement_type, SettlementCatalogScript.TYPE_CITY):
				return false
		for ai_outpost in kingdom.get("outposts", []):
			var ai_outpost_cell := WorldGeneratorScript.array_to_cell(ai_outpost.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.hex_distance(cell, ai_outpost_cell) < SettlementCatalogScript.get_minimum_spacing(settlement_type, SettlementCatalogScript.TYPE_OUTPOST):
				return false
	return true


func can_found_settlement(cell: Vector2i, settlement_type: String) -> bool:
	if not settler_active or is_campaign_finished() or battle_in_progress or not SettlementCatalogScript.is_valid_settlement_type(settlement_type):
		return false
	if cities.size() + outposts.size() >= SettlementCatalogScript.MAX_PLAYER_SETTLEMENTS:
		return false
	if not _is_settlement_cell_valid(cell) or not _is_settlement_spacing_valid(cell, settlement_type):
		return false
	var territory_owner := get_world_owner_at(cell)
	if settlement_type == SettlementCatalogScript.TYPE_CITY:
		if territory_owner == TerritoryCatalogScript.OWNER_DISPUTED or territory_owner >= 0:
			return false
	else:
		if territory_owner == TerritoryCatalogScript.OWNER_DISPUTED and not SettlementCatalogScript.OUTPOST_ALLOWED_ON_DISPUTED_TERRITORY:
			return false
		if territory_owner >= 0 and not SettlementCatalogScript.OUTPOST_ALLOWED_ON_ENEMY_TERRITORY:
			return false
		if territory_owner == TerritoryCatalogScript.OWNER_PLAYER and not SettlementCatalogScript.OUTPOST_ALLOWED_ON_PLAYER_TERRITORY:
			return false
		if territory_owner == TerritoryCatalogScript.OWNER_UNCLAIMED and not SettlementCatalogScript.OUTPOST_ALLOWED_ON_UNCLAIMED_TERRITORY:
			return false
		if territory_owner != TerritoryCatalogScript.OWNER_PLAYER and territory_owner != TerritoryCatalogScript.OWNER_UNCLAIMED and territory_owner != TerritoryCatalogScript.OWNER_DISPUTED and territory_owner < 0:
			return false
	var origin_index := _get_settler_origin_city_index()
	var cost := SettlementCatalogScript.get_foundation_cost(settlement_type)
	return _can_spend_city_resources(origin_index, int(cost.get("gold", 0)), int(cost.get("production", 0)))


func can_found_city(cell: Vector2i) -> bool:
	return can_found_settlement(cell, SettlementCatalogScript.TYPE_CITY)


func can_found_outpost(cell: Vector2i) -> bool:
	return can_found_settlement(cell, SettlementCatalogScript.TYPE_OUTPOST)


func found_settlement(cell: Vector2i, settlement_type: String) -> bool:
	if not can_found_settlement(cell, settlement_type):
		return false
	var origin_index := _get_settler_origin_city_index()
	var cost := SettlementCatalogScript.get_foundation_cost(settlement_type)
	if not _spend_city_resources(origin_index, int(cost.get("gold", 0)), int(cost.get("production", 0))):
		return false
	_save_active_city()
	if settlement_type == SettlementCatalogScript.TYPE_CITY:
		var names := ["Сосновый Дол", "Серебряный Ручей", "Солнечный Холм", "Тихая Гавань"]
		var new_id := cities.size()
		var city_name_new: String = str(names[(new_id - 1) % names.size()])
		cities.append(_make_city_record(new_id, city_name_new, cell, 2, 0, 35, 0, [], [], "", {}, []))
		active_city_id = new_id
		_load_active_city()
		city_last_event = "Основан новый город: " + city_name_new
	else:
		var outpost_names := ["Пограничный Дозор", "Старая Переправа", "Лесной Пост", "Каменный Форт", "Тихая Застава"]
		var new_outpost_id := outposts.size()
		var outpost_name: String = str(outpost_names[new_outpost_id % outpost_names.size()])
		outposts.append(_make_outpost_record(new_outpost_id, outpost_name, cell))
		_load_active_city()
		city_last_event = "Основана застава: %s." % outpost_name
	settler_active = false
	settler_cell = Vector2i.ZERO
	settler_moves_left = 1
	settler_origin_city_id = -1
	save_campaign()
	return true


func found_city(cell: Vector2i) -> bool:
	return found_settlement(cell, SettlementCatalogScript.TYPE_CITY)


func found_outpost(cell: Vector2i) -> bool:
	return found_settlement(cell, SettlementCatalogScript.TYPE_OUTPOST)


func _find_outpost_merge_target(outpost_index: int) -> int:
	if outpost_index < 0 or outpost_index >= outposts.size():
		return -1
	var outpost_cell := WorldGeneratorScript.array_to_cell(outposts[outpost_index].get("cell", []), Vector2i(9999, 9999))
	var best_index := -1
	var best_distance := SettlementCatalogScript.OUTPOST_MERGE_MAX_DISTANCE + 1
	for city_index in range(cities.size()):
		var city_cell_value := WorldGeneratorScript.array_to_cell(cities[city_index].get("cell", []), Vector2i(9999, 9999))
		var distance := WorldGeneratorScript.hex_distance(outpost_cell, city_cell_value)
		if distance < best_distance:
			best_distance = distance
			best_index = city_index
	return best_index if best_distance <= SettlementCatalogScript.OUTPOST_MERGE_MAX_DISTANCE else -1


func _get_outpost_transfer_improvements(outpost: Dictionary, target_city: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var existing_cells: Dictionary = {}
	for improvement in target_city.get("province_improvements", []):
		var cell := WorldGeneratorScript.array_to_cell(improvement.get("cell", []), Vector2i(9999, 9999))
		existing_cells["%d:%d" % [cell.x, cell.y]] = true
	for improvement in outpost.get("province_improvements", []):
		if not improvement is Dictionary:
			continue
		var cell := WorldGeneratorScript.array_to_cell(improvement.get("cell", []), Vector2i(9999, 9999))
		var key := "%d:%d" % [cell.x, cell.y]
		if existing_cells.has(key):
			continue
		result.append(improvement.duplicate(true))
		existing_cells[key] = true
	return result


func _city_province_slot_capacity(city: Dictionary) -> int:
	var level := CityDevelopmentCatalogScript.get_city_level(clampi(int(city.get("population", 2)), 1, 20))
	var faction_effects := FactionCatalogScript.get_effects(player_faction)
	return mini(SettlementCatalogScript.MAX_CITY_PROVINCE_SLOTS, CityDevelopmentCatalogScript.get_province_slots(level) + int(faction_effects.get("province_slot_bonus", 0)))


func can_annex_outpost(outpost_index: int, mode: String = "merge") -> bool:
	if is_campaign_finished() or battle_in_progress or outpost_index < 0 or outpost_index >= outposts.size():
		return false
	if mode != "merge" and mode != "upgrade":
		return false
	var outpost: Dictionary = outposts[outpost_index]
	var payer_index := _find_nearest_player_city_index(WorldGeneratorScript.array_to_cell(outpost.get("cell", [])))
	if payer_index < 0:
		return false
	var payer := _get_city_resource_balance(payer_index)
	var gold_cost := SettlementCatalogScript.ANNEX_MERGE_GOLD_COST if mode == "merge" else SettlementCatalogScript.ANNEX_UPGRADE_GOLD_COST
	var production_cost := SettlementCatalogScript.ANNEX_MERGE_PRODUCTION_COST if mode == "merge" else SettlementCatalogScript.ANNEX_UPGRADE_PRODUCTION_COST
	if int(payer.get("gold", 0)) < gold_cost or int(payer.get("production", 0)) < production_cost:
		return false
	if mode == "merge":
		var target_index := _find_outpost_merge_target(outpost_index)
		if target_index < 0:
			return false
		var target_city: Dictionary = cities[target_index]
		var improvements := _get_outpost_transfer_improvements(outpost, target_city)
		var queued_slots := 0
		for order in target_city.get("build_queue", []):
			if str(order.get("kind", "")) == "province_improvement":
				queued_slots += 1
		return target_city.get("province_improvements", []).size() + queued_slots + improvements.size() <= _city_province_slot_capacity(target_city)
	# Преобразование заставы в город требует соблюдения городской дистанции.
	var outpost_cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []), Vector2i(9999, 9999))
	if cities.size() >= SettlementCatalogScript.MAX_PLAYER_SETTLEMENTS:
		return false
	var territory_owner := get_world_owner_at(outpost_cell)
	if territory_owner == TerritoryCatalogScript.OWNER_DISPUTED or territory_owner >= 0:
		return false
	for city in cities:
		var other_city_cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.hex_distance(outpost_cell, other_city_cell) < SettlementCatalogScript.CITY_MIN_CITY_DISTANCE:
			return false
	for other_index in range(outposts.size()):
		if other_index == outpost_index:
			continue
		var other_outpost_cell := WorldGeneratorScript.array_to_cell(outposts[other_index].get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.hex_distance(outpost_cell, other_outpost_cell) < SettlementCatalogScript.CITY_MIN_OUTPOST_DISTANCE:
			return false
	var outpost_improvements_value: Variant = outpost.get("province_improvements", [])
	var outpost_improvements: Array = outpost_improvements_value if outpost_improvements_value is Array else []
	var new_city_record := _make_city_record(cities.size(), str(outpost.get("name", "Новый город")), outpost_cell, 2, 0, 0, 0, [], [], "", {}, outpost_improvements)
	if outpost_improvements.size() > _city_province_slot_capacity(new_city_record):
		return false
	for kingdom in kingdoms:
		for ai_city in kingdom.get("cities", []):
			var ai_city_cell := WorldGeneratorScript.array_to_cell(ai_city.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.hex_distance(outpost_cell, ai_city_cell) < SettlementCatalogScript.CITY_MIN_CITY_DISTANCE:
				return false
		for ai_outpost in kingdom.get("outposts", []):
			var ai_outpost_cell := WorldGeneratorScript.array_to_cell(ai_outpost.get("cell", []), Vector2i(9999, 9999))
			if WorldGeneratorScript.hex_distance(outpost_cell, ai_outpost_cell) < SettlementCatalogScript.CITY_MIN_OUTPOST_DISTANCE:
				return false
	return true


func annex_outpost(outpost_index: int, mode: String = "merge") -> bool:
	if not can_annex_outpost(outpost_index, mode):
		return false
	_save_active_city()
	var outpost: Dictionary = outposts[outpost_index].duplicate(true)
	var outpost_cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []), Vector2i(9999, 9999))
	var payer_index := _find_nearest_player_city_index(outpost_cell)
	var gold_cost := SettlementCatalogScript.ANNEX_MERGE_GOLD_COST if mode == "merge" else SettlementCatalogScript.ANNEX_UPGRADE_GOLD_COST
	var production_cost := SettlementCatalogScript.ANNEX_MERGE_PRODUCTION_COST if mode == "merge" else SettlementCatalogScript.ANNEX_UPGRADE_PRODUCTION_COST
	if not _spend_city_resources(payer_index, gold_cost, production_cost):
		return false
	if mode == "merge":
		var target_index := _find_outpost_merge_target(outpost_index)
		var target_city: Dictionary = cities[target_index].duplicate(true)
		var improvements := _get_outpost_transfer_improvements(outpost, target_city)
		var city_improvements: Array = target_city.get("province_improvements", []).duplicate(true)
		for improvement in improvements:
			city_improvements.append(improvement.duplicate(true))
		target_city["province_improvements"] = CityDevelopmentCatalogScript.normalize_province_improvements(city_improvements)
		target_city["food"] = maxi(0, int(target_city.get("food", 0)) + int(outpost.get("food", 0)))
		target_city["gold"] = maxi(0, int(target_city.get("gold", 0)) + int(outpost.get("gold", 0)))
		target_city["production_bank"] = maxi(0, int(target_city.get("production_bank", 0)) + int(outpost.get("production_bank", 0)))
		target_city["last_event"] = "Застава «%s» присоединена. Ресурсы и улучшения переданы городу." % str(outpost.get("name", "Застава"))
		cities[target_index] = target_city
		outposts.remove_at(outpost_index)
		for index in range(outposts.size()):
			outposts[index]["id"] = index
		if target_index == active_city_id:
			_load_active_city()
			city_last_event = str(target_city.get("last_event", "Застава присоединена."))
	else:
		var upgraded_city := _make_city_record(
			cities.size(), str(outpost.get("name", "Новый город")), outpost_cell, 2,
			int(outpost.get("food", 0)), maxi(0, int(outpost.get("gold", 0))),
			maxi(0, int(outpost.get("production_bank", 0))), [], [], "", {}, outpost.get("province_improvements", [])
		)
		upgraded_city["last_event"] = "Застава преобразована в полноценный город."
		cities.append(upgraded_city)
		outposts.remove_at(outpost_index)
		for index in range(outposts.size()):
			outposts[index]["id"] = index
		active_city_id = cities.size() - 1
		_load_active_city()
		city_last_event = "Застава преобразована в город: %s." % str(upgraded_city.get("name", "Город"))
	save_campaign()
	return true


func can_collect_outpost_income(outpost_index: int) -> bool:
	if is_campaign_finished() or outpost_index < 0 or outpost_index >= outposts.size() or cities.is_empty():
		return false
	var outpost: Dictionary = outposts[outpost_index]
	return int(outpost.get("food", 0)) > 0 or int(outpost.get("gold", 0)) > 0 or int(outpost.get("production_bank", 0)) > 0


func collect_outpost_income(outpost_index: int) -> bool:
	if not can_collect_outpost_income(outpost_index):
		return false
	_save_active_city()
	var outpost: Dictionary = outposts[outpost_index].duplicate(true)
	var outpost_cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []), Vector2i(9999, 9999))
	var target_index := _find_nearest_player_city_index(outpost_cell)
	if target_index < 0 or target_index >= cities.size():
		return false
	var target_city: Dictionary = cities[target_index].duplicate(true)
	var food_amount := maxi(0, int(outpost.get("food", 0)))
	var gold_amount := maxi(0, int(outpost.get("gold", 0)))
	var production_amount := maxi(0, int(outpost.get("production_bank", 0)))
	if food_amount + gold_amount + production_amount <= 0:
		return false
	target_city["food"] = maxi(0, int(target_city.get("food", 0))) + food_amount
	target_city["gold"] = maxi(0, int(target_city.get("gold", 0))) + gold_amount
	target_city["production_bank"] = maxi(0, int(target_city.get("production_bank", 0))) + production_amount
	target_city["last_event"] = "Собраны запасы заставы «%s»: +%d еды, +%d золота, +%d производства." % [str(outpost.get("name", "Застава")), food_amount, gold_amount, production_amount]
	cities[target_index] = target_city
	outpost["food"] = 0
	outpost["gold"] = 0
	outpost["production_bank"] = 0
	outpost["last_event"] = "Запасы переданы ближайшему городу."
	outposts[outpost_index] = outpost
	if target_index == active_city_id:
		_load_active_city()
		city_last_event = str(target_city.get("last_event", "Запасы заставы собраны."))
	save_campaign()
	return true


func _pay_gold_from_city_treasuries(amount: int, preferred_city_index: int = -1) -> int:
	var remaining := maxi(0, amount)
	if remaining <= 0 or cities.is_empty():
		return 0
	var order: Array[int] = []
	if preferred_city_index >= 0 and preferred_city_index < cities.size():
		order.append(preferred_city_index)
	for index in range(cities.size()):
		if index != preferred_city_index:
			order.append(index)
	for city_index in order:
		if remaining <= 0:
			break
		var city: Dictionary = cities[city_index]
		var available := maxi(0, int(city.get("gold", 0)))
		var payment := mini(available, remaining)
		city["gold"] = available - payment
		remaining -= payment
		cities[city_index] = city
	return amount - remaining


func get_settlement_upkeep_per_turn() -> int:
	return int(SettlementCatalogScript.get_upkeep(cities.size(), outposts.size()).get("total", 0))


func get_settlement_upkeep_summary() -> String:
	var due := get_settlement_upkeep_per_turn()
	return "Содержание поселений: −%d зол./ход" % due


func _advance_one_outpost_turn() -> void:
	for index in range(outposts.size()):
		var outpost: Dictionary = outposts[index]
		var improvements_value: Variant = outpost.get("province_improvements", [])
		var improvements: Array = improvements_value if improvements_value is Array else []
		var income := SettlementCatalogScript.get_outpost_income(improvements)
		outpost["food"] = maxi(0, int(outpost.get("food", 0)) + int(income.get("food", 0)))
		var current_outpost_gold := maxi(0, int(outpost.get("gold", 0)))
		outpost["gold"] = current_outpost_gold + CityDevelopmentCatalogScript.get_city_treasury_income(current_outpost_gold, int(income.get("gold", 0)))
		outpost["production_bank"] = maxi(0, int(outpost.get("production_bank", 0)) + int(income.get("production", 0)))
		outposts[index] = outpost


func _charge_settlement_upkeep() -> void:
	var upkeep := SettlementCatalogScript.get_upkeep(cities.size(), outposts.size())
	settlement_upkeep_last_due = int(upkeep.get("total", 0))
	settlement_upkeep_last_paid = 0

	var city_upkeep_left := int(upkeep.get("cities", 0))
	for city_index in range(SettlementCatalogScript.SOFT_CITY_LIMIT, cities.size()):
		if city_upkeep_left <= 0:
			break
		var city: Dictionary = cities[city_index]
		var available := maxi(0, int(city.get("gold", 0)))
		var payment := mini(available, SettlementCatalogScript.CITY_UPKEEP_PER_TURN_ABOVE_SOFT_LIMIT)
		city["gold"] = available - payment
		city_upkeep_left -= payment
		settlement_upkeep_last_paid += payment
		cities[city_index] = city
	if city_upkeep_left > 0:
		settlement_upkeep_last_paid += _pay_gold_from_city_treasuries(city_upkeep_left, 0)

	var outpost_upkeep_left := int(upkeep.get("outposts", 0))
	for outpost_index in range(outposts.size()):
		if outpost_upkeep_left <= 0:
			break
		var outpost: Dictionary = outposts[outpost_index]
		var available_gold := maxi(0, int(outpost.get("gold", 0)))
		var payment := mini(available_gold, SettlementCatalogScript.OUTPOST_UPKEEP_PER_TURN)
		outpost["gold"] = available_gold - payment
		settlement_upkeep_last_paid += payment
		outpost_upkeep_left -= payment
		outposts[outpost_index] = outpost
		if payment < SettlementCatalogScript.OUTPOST_UPKEEP_PER_TURN:
			var shortfall := SettlementCatalogScript.OUTPOST_UPKEEP_PER_TURN - payment
			var outpost_cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []), Vector2i(9999, 9999))
			var sponsor_index := _find_nearest_player_city_index(outpost_cell)
			var sponsored_payment := _pay_gold_from_city_treasuries(shortfall, sponsor_index)
			settlement_upkeep_last_paid += sponsored_payment
	if active_city_id >= 0 and active_city_id < cities.size():
		_load_active_city()


func _charge_army_upkeep() -> void:
	var remaining := get_army_upkeep_per_turn()
	army_upkeep_last_due = remaining
	army_upkeep_last_paid = 0
	for city_index in range(cities.size()):
		if remaining <= 0:
			break
		var city: Dictionary = cities[city_index]
		var available := maxi(0, int(city.get("gold", 0)))
		var payment := mini(available, remaining)
		city["gold"] = available - payment
		army_upkeep_last_paid += payment
		remaining -= payment
		cities[city_index] = city


func _advance_one_city_turn() -> void:
	var income := get_city_income()
	var active_city_record: Dictionary = cities[active_city_id] if active_city_id >= 0 and active_city_id < cities.size() and cities[active_city_id] is Dictionary else {}
	var siege_state_value: Variant = active_city_record.get("siege_state", {})
	var city_is_besieged: bool = siege_state_value is Dictionary and not siege_state_value.is_empty()
	city_food += int(income["food"])
	city_gold += CityDevelopmentCatalogScript.get_city_treasury_income(city_gold, int(income["gold"]))
	city_production_bank += int(income["production"])
	if city_is_besieged:
		city_food = maxi(0, city_food - CitySiegeCatalogScript.SIEGE_FOOD_COST_PER_TURN)
	elif city_population < 20 and city_food >= 12:
		city_food -= 12
		city_population += 1
	_process_city_queue()

# -----------------------------------------------------------------------------
# City economy and production queue
# -----------------------------------------------------------------------------

func city_has_building(building_id: String) -> bool:
	return building_id in city_buildings


func city_is_building_queued(building_id: String) -> bool:
	for order in city_build_queue:
		if str(order.get("kind", "")) == "building" and str(order.get("id", "")) == building_id:
			return true
	return false


func get_city_building_data(building_id: String) -> Dictionary:
	if not CITY_BUILDINGS.has(building_id):
		return {}
	var building_data: Dictionary = CITY_BUILDINGS[building_id]
	return building_data.duplicate(true)


func get_city_level() -> int:
	return CityDevelopmentCatalogScript.get_city_level(city_population)


func get_city_level_name() -> String:
	return str(CityDevelopmentCatalogScript.CITY_LEVELS[get_city_level()].get("name", "Поселение"))


func can_choose_city_specialization(specialization_id: String) -> bool:
	return not is_campaign_finished() and city_specialization.is_empty() and get_city_level() >= 2 and CityDevelopmentCatalogScript.is_valid_specialization(specialization_id)


func choose_city_specialization(specialization_id: String) -> bool:
	if not can_choose_city_specialization(specialization_id):
		return false
	city_specialization = specialization_id
	var data: Dictionary = CityDevelopmentCatalogScript.SPECIALIZATIONS[specialization_id]
	city_last_event = "Город специализируется: %s." % str(data.get("name", specialization_id))
	save_campaign()
	return true


func get_city_building_level(building_id: String) -> int:
	if not city_has_building(building_id):
		return 0
	return clampi(int(city_building_levels.get(building_id, 1)), 1, 3)


func get_next_city_building_upgrade_data(building_id: String) -> Dictionary:
	var current_level := get_city_building_level(building_id)
	if current_level <= 0:
		return {}
	return CityDevelopmentCatalogScript.get_building_upgrade_data(building_id, current_level + 1)


func city_building_upgrade_is_queued(building_id: String) -> bool:
	for order in city_build_queue:
		if str(order.get("kind", "")) == "building_upgrade" and str(order.get("id", "")) == building_id:
			return true
	return false


func can_queue_city_building_upgrade(building_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress or city_building_upgrade_is_queued(building_id):
		return false
	var target_level := get_city_building_level(building_id) + 1
	var data := CityDevelopmentCatalogScript.get_building_upgrade_data(building_id, target_level)
	if data.is_empty() or get_city_level() < target_level:
		return false
	return city_gold >= int(data.get("gold_cost", 0))


func queue_city_building_upgrade(building_id: String) -> bool:
	if not can_queue_city_building_upgrade(building_id):
		return false
	var target_level := get_city_building_level(building_id) + 1
	var data := CityDevelopmentCatalogScript.get_building_upgrade_data(building_id, target_level)
	city_gold -= int(data.get("gold_cost", 0))
	city_build_queue.append({
		"kind": "building_upgrade", "id": building_id,
		"name": "%s · уровень %d" % [str(data.get("building_name", "Здание")), target_level],
		"target_level": target_level,
		"production_cost": int(data.get("production_cost", 1)),
	})
	city_last_event = "Улучшение здания добавлено в очередь."
	save_campaign()
	return true


func get_city_province_slots() -> int:
	var base_slots := CityDevelopmentCatalogScript.get_province_slots(get_city_level())
	var effects := FactionCatalogScript.get_effects(player_faction)
	return mini(6, base_slots + int(effects.get("province_slot_bonus", 0)))


func get_city_available_province_slots() -> int:
	var queued := 0
	for order in city_build_queue:
		if str(order.get("kind", "")) == "province_improvement":
			queued += 1
	return maxi(0, get_city_province_slots() - city_province_improvements.size() - queued)


func get_next_province_cell(improvement_id: String) -> Vector2i:
	var data := CityDevelopmentCatalogScript.get_improvement_data(improvement_id)
	if data.is_empty():
		return Vector2i(9999, 9999)
	var used: Dictionary = {}
	for improvement in city_province_improvements:
		var cell: Vector2i = WorldGeneratorScript.array_to_cell(improvement.get("cell", []))
		used["%d:%d" % [cell.x, cell.y]] = true
	for order in city_build_queue:
		if str(order.get("kind", "")) == "province_improvement":
			var cell: Vector2i = WorldGeneratorScript.array_to_cell(order.get("cell", []))
			used["%d:%d" % [cell.x, cell.y]] = true
	for offset in WorldGeneratorScript.neighbors():
		var candidate := city_cell + offset
		var key := "%d:%d" % [candidate.x, candidate.y]
		if used.has(key) or not WorldGeneratorScript.is_inside_world(candidate):
			continue
		if get_city_owner_at(candidate) != active_city_id:
			continue
		var terrain := get_world_terrain(candidate)
		if (data.get("terrain", []) as Array).has(terrain):
			return candidate
	return Vector2i(9999, 9999)


func can_queue_province_improvement(improvement_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress or get_city_available_province_slots() <= 0:
		return false
	var data := CityDevelopmentCatalogScript.get_improvement_data(improvement_id)
	if data.is_empty() or city_gold < int(data.get("gold_cost", 0)):
		return false
	return get_next_province_cell(improvement_id) != Vector2i(9999, 9999)


func queue_province_improvement(improvement_id: String) -> bool:
	if not can_queue_province_improvement(improvement_id):
		return false
	var data := CityDevelopmentCatalogScript.get_improvement_data(improvement_id)
	var cell := get_next_province_cell(improvement_id)
	city_gold -= int(data.get("gold_cost", 0))
	city_build_queue.append({
		"kind": "province_improvement", "id": improvement_id,
		"name": str(data.get("name", "Улучшение провинции")),
		"cell": [cell.x, cell.y],
		"production_cost": int(data.get("production_cost", 1)),
	})
	city_last_event = "%s строится в провинции." % str(data.get("name", "Улучшение"))
	save_campaign()
	return true


func get_city_garrison_upkeep_per_turn() -> int:
	_save_active_city()
	var total_upkeep := 0.0
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var garrison_value: Variant = city_value.get("garrison", [])
		if not garrison_value is Array:
			continue
		for unit_value in garrison_value:
			if not unit_value is Dictionary:
				continue
			var role_id := str(unit_value.get("role", ROLE_MELEE))
			var unit_data := UNIT_CATALOG_SCRIPT.get_data(role_id)
			total_upkeep += float(unit_data.get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(role_id, player_faction) * ConquestCatalogScript.GARRISON_UPKEEP_MULTIPLIER
	return ceili(total_upkeep)


func get_army_upkeep_per_turn() -> int:
	_sync_selected_player_army_from_legacy()
	var total_upkeep := 0.0
	if player_armies.is_empty():
		for unit in player_units:
			var role_id := str(unit.get("role", ROLE_MELEE))
			var unit_data := UNIT_CATALOG_SCRIPT.get_data(role_id)
			total_upkeep += float(unit_data.get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(role_id, player_faction)
	else:
		for army in player_armies:
			var units_value: Variant = army.get("units", [])
			if not units_value is Array:
				continue
			for unit_value in units_value:
				if not unit_value is Dictionary:
					continue
				var role_id := str(unit_value.get("role", ROLE_MELEE))
				var unit_data := UNIT_CATALOG_SCRIPT.get_data(role_id)
				total_upkeep += float(unit_data.get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(role_id, player_faction)
	return ceili(total_upkeep + _get_garrison_upkeep_fractional())


func _get_garrison_upkeep_fractional() -> float:
	_save_active_city()
	var total_upkeep := 0.0
	for city_value in cities:
		if not city_value is Dictionary:
			continue
		var garrison_value: Variant = city_value.get("garrison", [])
		if not garrison_value is Array:
			continue
		for unit_value in garrison_value:
			if not unit_value is Dictionary:
				continue
			var role_id := str(unit_value.get("role", ROLE_MELEE))
			var unit_data := UNIT_CATALOG_SCRIPT.get_data(role_id)
			total_upkeep += float(unit_data.get("upkeep", 0.0)) * FactionCatalogScript.get_upkeep_multiplier(role_id, player_faction) * ConquestCatalogScript.GARRISON_UPKEEP_MULTIPLIER
	for location in neutral_locations:
		total_upkeep += get_leyline_garrison_upkeep_for_location(location)
	return total_upkeep


func get_army_upkeep_summary() -> String:
	var due := get_army_upkeep_per_turn()
	if army_upkeep_last_due <= 0:
		return "Содержание армии и гарнизонов: −%d зол./ход" % due
	return "Армия и гарнизоны: −%d зол./ход · оплачено %d/%d" % [due, army_upkeep_last_paid, army_upkeep_last_due]


func get_economy_snapshot() -> Dictionary:
	var treasury_gold := 0
	var treasury_food := 0
	var treasury_production := 0
	var income_food := 0
	var income_gold := 0
	var income_production := 0
	var low_treasury_cities := 0
	var poor_outposts := 0
	for city_index in range(cities.size()):
		var city_value: Variant = cities[city_index]
		if not city_value is Dictionary:
			continue
		var city: Dictionary = city_value
		var buildings_value: Variant = city.get("buildings", [])
		var buildings: Array = buildings_value if buildings_value is Array else []
		var levels_value: Variant = city.get("building_levels", {})
		var levels: Dictionary = levels_value if levels_value is Dictionary else {}
		var improvements_value: Variant = city.get("province_improvements", [])
		var improvements: Array = improvements_value if improvements_value is Array else []
		var base_income := CityDevelopmentCatalogScript.get_city_income(buildings, levels, improvements, str(city.get("specialization", "")))
		base_income["gold"] = int(base_income.get("gold", 0)) + get_city_trade_income(city_index)
		var city_income := FactionCatalogScript.apply_income_modifiers(base_income, buildings, player_faction)
		city_income = _apply_siege_income_modifiers(city_income, city)
		city_income["gold"] = CityDevelopmentCatalogScript.get_city_treasury_income(int(city.get("gold", 0)), int(city_income.get("gold", 0)))
		treasury_gold += maxi(0, int(city.get("gold", 0)))
		treasury_food += maxi(0, int(city.get("food", 0)))
		treasury_production += maxi(0, int(city.get("production_bank", 0)))
		income_food += int(city_income.get("food", 0))
		income_gold += int(city_income.get("gold", 0))
		income_production += int(city_income.get("production", 0))
		if int(city.get("gold", 0)) < 5:
			low_treasury_cities += 1
	for outpost_value in outposts:
		if not outpost_value is Dictionary:
			continue
		var outpost: Dictionary = outpost_value
		var outpost_improvements_value: Variant = outpost.get("province_improvements", [])
		var outpost_improvements: Array = outpost_improvements_value if outpost_improvements_value is Array else []
		var outpost_income := SettlementCatalogScript.get_outpost_income(outpost_improvements)
		outpost_income["gold"] = CityDevelopmentCatalogScript.get_city_treasury_income(int(outpost.get("gold", 0)), int(outpost_income.get("gold", 0)))
		treasury_gold += maxi(0, int(outpost.get("gold", 0)))
		treasury_food += maxi(0, int(outpost.get("food", 0)))
		treasury_production += maxi(0, int(outpost.get("production_bank", 0)))
		income_food += int(outpost_income.get("food", 0))
		income_gold += int(outpost_income.get("gold", 0))
		income_production += int(outpost_income.get("production", 0))
		if int(outpost.get("gold", 0)) < SettlementCatalogScript.OUTPOST_UPKEEP_PER_TURN:
			poor_outposts += 1
	var army_upkeep := get_army_upkeep_per_turn()
	var garrison_upkeep := get_city_garrison_upkeep_per_turn()
	var settlement_upkeep := get_settlement_upkeep_per_turn()
	var net_gold := income_gold - army_upkeep - settlement_upkeep
	return {
		"city_count": cities.size(),
		"outpost_count": outposts.size(),
		"settlement_count": cities.size() + outposts.size(),
		"gold": treasury_gold,
		"food": treasury_food,
		"production": treasury_production,
		"income_gold": income_gold,
		"income_food": income_food,
		"income_production": income_production,
		"army_upkeep": army_upkeep,
		"garrison_upkeep": garrison_upkeep,
		"settlement_upkeep": settlement_upkeep,
		"net_gold_per_turn": net_gold,
		"low_treasury_cities": low_treasury_cities,
		"poor_outposts": poor_outposts,
		"cash_pressure": net_gold < 0 or low_treasury_cities > 0 or poor_outposts > 0,
	}


func get_economy_summary() -> String:
	var economy := get_economy_snapshot()
	var net_gold := int(economy.get("net_gold_per_turn", 0))
	var net_label := "+%d" % net_gold if net_gold >= 0 else "−%d" % absi(net_gold)
	return "Чистый баланс: %s зол./ход · поселений: %d · застав: %d" % [net_label, int(economy.get("settlement_count", 0)), int(economy.get("outpost_count", 0))]


func get_city_trade_route_count(city_id: int) -> int:
	if city_id < 0 or city_id >= cities.size():
		return 0
	var count := 0
	for route in trade_routes:
		if int(route.get("from_city_id", -1)) == city_id or int(route.get("to_city_id", -1)) == city_id:
			count += 1
	return count


func _trade_route_pair_key(first_city_id: int, second_city_id: int) -> String:
	return "%d:%d" % [mini(first_city_id, second_city_id), maxi(first_city_id, second_city_id)]


func get_trade_route_quote(from_city_id: int, to_city_id: int) -> Dictionary:
	var quote := {"valid": false, "reason": "Выбери другой основанный город.", "distance": 0, "gold_cost": 0, "production_cost": 0, "cells": []}
	if is_campaign_finished() or battle_in_progress:
		quote["reason"] = "Строительство дорог сейчас недоступно."
		return quote
	if from_city_id < 0 or to_city_id < 0 or from_city_id >= cities.size() or to_city_id >= cities.size() or from_city_id == to_city_id:
		return quote
	var start_cell := WorldGeneratorScript.array_to_cell(cities[from_city_id].get("cell", []))
	var end_cell := WorldGeneratorScript.array_to_cell(cities[to_city_id].get("cell", []))
	var distance := StrategicMapDetailsScript.axial_distance(start_cell, end_cell)
	quote["distance"] = distance
	if distance < 2:
		quote["reason"] = "Города должны находиться минимум в двух гексах друг от друга."
		return quote
	if distance > MAX_TRADE_ROUTE_DISTANCE:
		quote["reason"] = "Маршрут слишком длинный: максимум %d гексов." % MAX_TRADE_ROUTE_DISTANCE
		return quote
	var pair_key := _trade_route_pair_key(from_city_id, to_city_id)
	for existing_route in trade_routes:
		if _trade_route_pair_key(int(existing_route.get("from_city_id", -1)), int(existing_route.get("to_city_id", -1))) == pair_key:
			quote["reason"] = "Между этими городами уже есть дорога."
			return quote
	if get_city_trade_route_count(from_city_id) >= MAX_TRADE_ROUTES_PER_CITY or get_city_trade_route_count(to_city_id) >= MAX_TRADE_ROUTES_PER_CITY:
		quote["reason"] = "У одного из городов уже достигнут лимит торговых путей."
		return quote
	var path: Array[Vector2i] = StrategicMapDetailsScript.axial_line(start_cell, end_cell)
	if path.size() != distance + 1:
		quote["reason"] = "Не удалось рассчитать путь между городами."
		return quote
	for cell in path:
		if not WorldGeneratorScript.is_inside_world(cell):
			quote["reason"] = "Путь выходит за границы известного мира."
			return quote
		if not is_cell_explored(cell):
			quote["reason"] = "Сначала исследуй все гексы будущей дороги."
			return quote
		if get_world_terrain(cell) == "water":
			quote["reason"] = "Дорога не может проходить через воду."
			return quote
		var owner_id := get_world_owner_at(cell)
		if owner_id != TerritoryCatalogScript.OWNER_PLAYER and owner_id != TerritoryCatalogScript.OWNER_UNCLAIMED:
			quote["reason"] = "Путь проходит через спорную или чужую территорию."
			return quote
	var gold_cost := TRADE_ROUTE_BASE_GOLD_COST + distance * TRADE_ROUTE_GOLD_PER_HEX
	var production_cost := TRADE_ROUTE_BASE_PRODUCTION_COST + distance * TRADE_ROUTE_PRODUCTION_PER_HEX
	quote["gold_cost"] = gold_cost
	quote["production_cost"] = production_cost
	quote["cells"] = path
	var balance := _get_city_resource_balance(from_city_id)
	if int(balance.get("gold", 0)) < gold_cost or int(balance.get("production", 0)) < production_cost:
		quote["reason"] = "В казне города не хватает золота или производства."
		return quote
	quote["valid"] = true
	quote["reason"] = "Дорога даст каждому городу +%d золота за ход." % TRADE_ROUTE_GOLD_PER_CITY
	return quote


func create_trade_route(target_city_id: int) -> bool:
	var source_city_id := active_city_id
	var quote := get_trade_route_quote(source_city_id, target_city_id)
	if not bool(quote.get("valid", false)):
		return false
	var gold_cost := int(quote.get("gold_cost", 0))
	var production_cost := int(quote.get("production_cost", 0))
	if not _spend_city_resources(source_city_id, gold_cost, production_cost):
		return false
	var path_value: Variant = quote.get("cells", [])
	var path: Array = path_value if path_value is Array else []
	var cells: Array = []
	for cell_value in path:
		if cell_value is Vector2i:
			var cell: Vector2i = cell_value
			cells.append([cell.x, cell.y])
	trade_routes.append({"id": trade_routes.size(), "from_city_id": source_city_id, "to_city_id": target_city_id, "cells": cells, "distance": int(quote.get("distance", 0)), "created_turn": turn_number})
	update_live_world_revisions_from_turn_state({})
	_save_active_city()
	save_campaign()
	return true


func is_trade_route_operational(route: Dictionary) -> bool:
	var cells_value: Variant = route.get("cells", [])
	if not cells_value is Array or cells_value.size() < 2:
		return false
	for cell_value in cells_value:
		var cell := WorldGeneratorScript.array_to_cell(cell_value, Vector2i(9999, 9999))
		if not WorldGeneratorScript.is_inside_world(cell) or get_world_terrain(cell) == "water":
			return false
		var owner_id := get_world_owner_at(cell)
		if owner_id != TerritoryCatalogScript.OWNER_PLAYER and owner_id != TerritoryCatalogScript.OWNER_UNCLAIMED:
			return false
	return true


func get_city_trade_income(city_id: int) -> int:
	if city_id < 0 or city_id >= cities.size():
		return 0
	var income := 0
	for route in trade_routes:
		if int(route.get("from_city_id", -1)) != city_id and int(route.get("to_city_id", -1)) != city_id:
			continue
		if is_trade_route_operational(route):
			income += TRADE_ROUTE_GOLD_PER_CITY
	return income


func get_city_trade_route_summary(city_id: int) -> String:
	if city_id < 0 or city_id >= cities.size():
		return "Торговые пути недоступны."
	var lines: Array[String] = []
	for route in trade_routes:
		var from_id := int(route.get("from_city_id", -1))
		var to_id := int(route.get("to_city_id", -1))
		if from_id != city_id and to_id != city_id:
			continue
		var other_id := to_id if from_id == city_id else from_id
		if other_id < 0 or other_id >= cities.size():
			continue
		var other_name := str(cities[other_id].get("name", "Город"))
		if is_trade_route_operational(route):
			lines.append("↔ %s · +%d зол./ход" % [other_name, TRADE_ROUTE_GOLD_PER_CITY])
		else:
			lines.append("↔ %s · дорога перекрыта" % other_name)
	if lines.is_empty():
		return "Пока нет построенных торговых дорог. Каждый маршрут приносит обоим городам +%d золота за ход." % TRADE_ROUTE_GOLD_PER_CITY
	return "\n".join(lines)


func _read_trade_routes(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	var used_pairs: Dictionary = {}
	var route_counts_by_city: Dictionary = {}
	for raw_value in value:
		if not raw_value is Dictionary:
			continue
		var from_id_value: Variant = raw_value.get("from_city_id", -1)
		var to_id_value: Variant = raw_value.get("to_city_id", -1)
		if not SaveDataValidatorScript.is_integer_number(from_id_value) or not SaveDataValidatorScript.is_integer_number(to_id_value):
			continue
		var from_id := int(from_id_value)
		var to_id := int(to_id_value)
		if from_id < 0 or to_id < 0 or from_id >= cities.size() or to_id >= cities.size() or from_id == to_id:
			continue
		if int(route_counts_by_city.get(from_id, 0)) >= MAX_TRADE_ROUTES_PER_CITY or int(route_counts_by_city.get(to_id, 0)) >= MAX_TRADE_ROUTES_PER_CITY:
			continue
		var pair_key := _trade_route_pair_key(from_id, to_id)
		if used_pairs.has(pair_key) or result.size() >= 24:
			continue
		var start_cell := WorldGeneratorScript.array_to_cell(cities[from_id].get("cell", []))
		var end_cell := WorldGeneratorScript.array_to_cell(cities[to_id].get("cell", []))
		var distance := StrategicMapDetailsScript.axial_distance(start_cell, end_cell)
		if distance < 2 or distance > MAX_TRADE_ROUTE_DISTANCE:
			continue
		var path: Array[Vector2i] = StrategicMapDetailsScript.axial_line(start_cell, end_cell)
		var valid_path := path.size() == distance + 1
		for cell in path:
			if not WorldGeneratorScript.is_inside_world(cell) or get_world_terrain(cell) == "water":
				valid_path = false
				break
		if not valid_path:
			continue
		var cells: Array = []
		for cell in path:
			cells.append([cell.x, cell.y])
		result.append({"id": result.size(), "from_city_id": from_id, "to_city_id": to_id, "cells": cells, "distance": distance, "created_turn": maxi(1, int(raw_value.get("created_turn", 1)))})
		used_pairs[pair_key] = true
		route_counts_by_city[from_id] = int(route_counts_by_city.get(from_id, 0)) + 1
		route_counts_by_city[to_id] = int(route_counts_by_city.get(to_id, 0)) + 1
	return result


func get_city_income() -> Dictionary:
	var base_income := CityDevelopmentCatalogScript.get_city_income(
		city_buildings, city_building_levels, city_province_improvements, city_specialization
	)
	base_income["gold"] = int(base_income.get("gold", 0)) + get_city_trade_income(active_city_id)
	var income := FactionCatalogScript.apply_income_modifiers(base_income, city_buildings, player_faction)
	var active_city_record: Dictionary = cities[active_city_id] if active_city_id >= 0 and active_city_id < cities.size() and cities[active_city_id] is Dictionary else {}
	return _apply_siege_income_modifiers(income, active_city_record)


func _apply_siege_income_modifiers(income_source: Dictionary, city_record: Dictionary) -> Dictionary:
	var result := income_source.duplicate(true)
	var siege_value: Variant = city_record.get("siege_state", {})
	if not siege_value is Dictionary or siege_value.is_empty():
		return result
	result["food"] = floori(float(result.get("food", 0)) * CitySiegeCatalogScript.SIEGE_FOOD_INCOME_MULTIPLIER)
	result["gold"] = floori(float(result.get("gold", 0)) * CitySiegeCatalogScript.SIEGE_GOLD_INCOME_MULTIPLIER)
	result["production"] = floori(float(result.get("production", 0)) * CitySiegeCatalogScript.SIEGE_PRODUCTION_INCOME_MULTIPLIER)
	return result


func can_queue_building(building_id: String) -> bool:
	if is_campaign_finished() or not city_founded or not CITY_BUILDINGS.has(building_id):
		return false
	if city_has_building(building_id) or city_is_building_queued(building_id):
		return false
	if (building_id == "archery_range" or building_id == "stable") and not city_has_building("barracks"):
		return false
	if building_id == CitySiegeCatalogScript.WALL_BUILDING_ID and get_city_level() < CitySiegeCatalogScript.WALL_UNLOCK_CITY_LEVEL:
		return false
	var data: Dictionary = CITY_BUILDINGS[building_id]
	return city_gold >= int(data["gold_cost"])


func queue_building(building_id: String) -> bool:
	if not can_queue_building(building_id):
		return false
	var data: Dictionary = CITY_BUILDINGS[building_id]
	city_gold -= int(data["gold_cost"])
	city_build_queue.append({
		"kind": "building",
		"id": building_id,
		"name": str(data["name"]),
		"production_cost": int(data["production_cost"]),
	})
	city_last_event = "%s добавлена в очередь строительства." % str(data["name"])
	save_campaign()
	return true


func get_recruit_data(role_name: String) -> Dictionary:
	var data := UNIT_CATALOG_SCRIPT.get_data(role_name)
	if data.is_empty():
		return data
	var unlock_building := str(data.get("unlock_building", "barracks"))
	var multiplier := CityDevelopmentCatalogScript.get_recruit_gold_multiplier(city_specialization, unlock_building, city_building_levels)
	multiplier *= FactionCatalogScript.get_recruit_multiplier(role_name, player_faction)
	data["gold_cost"] = maxi(1, roundi(float(data.get("gold_cost", 0)) * multiplier))
	return data


func can_queue_recruit(role_name: String) -> bool:
	if is_campaign_finished() or not city_founded:
		return false
	var data: Dictionary = get_recruit_data(role_name)
	if data.is_empty():
		return false
	var unlock_building := str(data.get("unlock_building", "barracks"))
	if not city_has_building(unlock_building):
		return false
	_sync_selected_player_army_from_legacy()
	if _count_queued_recruits(selected_player_army_id) + player_units.size() >= ARMY_CAPACITY:
		return false
	return city_gold >= int(data.get("gold_cost", 0))


func queue_recruit(role_name: String) -> bool:
	if not can_queue_recruit(role_name):
		return false
	var data: Dictionary = get_recruit_data(role_name)
	var recruit_name := str(data.get("name", "Отряд"))
	city_gold -= int(data.get("gold_cost", 0))
	city_build_queue.append({
		"kind": "recruit",
		"id": role_name,
		"name": recruit_name,
		"production_cost": int(data.get("production_cost", 1)),
		"army_id": selected_player_army_id,
	})
	city_last_event = "%s добавлен в очередь найма выбранной армии." % recruit_name
	save_campaign()
	return true


func get_army_upgrade_rank(role_id: String) -> int:
	return clampi(int(army_upgrades.get(role_id, 0)), 0, ArmyUpgradeCatalogScript.MAX_RANK)


func get_next_army_upgrade_data(role_id: String) -> Dictionary:
	return ArmyUpgradeCatalogScript.get_rank_data(role_id, get_army_upgrade_rank(role_id) + 1)


func can_purchase_army_upgrade(role_id: String) -> bool:
	if is_campaign_finished() or battle_in_progress:
		return false
	var upgrade_data := get_next_army_upgrade_data(role_id)
	if upgrade_data.is_empty():
		return false
	if not city_has_building(str(upgrade_data.get("building_id", "barracks"))):
		return false
	return city_gold >= int(upgrade_data.get("gold_cost", 0))


func purchase_army_upgrade(role_id: String) -> bool:
	if not can_purchase_army_upgrade(role_id):
		return false
	var upgrade_data := get_next_army_upgrade_data(role_id)
	var next_rank := get_army_upgrade_rank(role_id) + 1
	city_gold -= int(upgrade_data.get("gold_cost", 0))
	army_upgrades[role_id] = next_rank
	city_last_event = "%s: %s (ранг %d/%d)." % [
		str(upgrade_data.get("role_name", "Войска")),
		str(upgrade_data.get("name", "Улучшение")),
		next_rank,
		ArmyUpgradeCatalogScript.MAX_RANK,
	]
	save_campaign()
	return true


func get_army_veterancy_summary() -> String:
	var counts := [0, 0, 0, 0]
	for unit_record in player_units:
		var rank := UNIT_CATALOG_SCRIPT.get_veterancy_rank(int(unit_record.get("experience", 0)))
		counts[clampi(rank, 0, 3)] += 1
	return "Новобранцы %d · обученные %d · ветераны %d · элита %d" % [counts[0], counts[1], counts[2], counts[3]]


func _summarize_unit_progression(records: Array[Dictionary]) -> Dictionary:
	var xp_awarded := 0
	var promotions := 0
	for record in records:
		xp_awarded += maxi(0, int(record.get("battle_xp_gained", 0)))
		var before_rank := clampi(int(record.get("previous_veterancy_rank", 0)), 0, 3)
		var after_rank := UNIT_CATALOG_SCRIPT.get_veterancy_rank(int(record.get("experience", 0)))
		if after_rank > before_rank:
			promotions += 1
	return {"xp_awarded": xp_awarded, "promotions": promotions}


func _read_army_upgrades(value: Variant) -> Dictionary:
	var result := {"melee": 0, "ranged": 0, "spear": 0, "cavalry": 0}
	if not value is Dictionary:
		return result
	for role_id in ArmyUpgradeCatalogScript.role_ids():
		result[role_id] = clampi(int(value.get(role_id, 0)), 0, ArmyUpgradeCatalogScript.MAX_RANK)
	return result


func get_city_queue_summary() -> String:
	if city_build_queue.is_empty():
		return "Очередь пуста"
	var current: Dictionary = city_build_queue[0]
	var item_name := str(current.get("name", "Заказ"))
	var required := maxi(1, int(current.get("production_cost", 1)))
	return "В очереди: %s · производство %d/%d · заказов: %d" % [
		item_name,
		mini(city_production_bank, required),
		required,
		city_build_queue.size(),
	]


func set_city_defense_mode(mode: String) -> bool:
	if is_campaign_finished() or not ["auto", "manual"].has(mode):
		return false
	if city_defense_mode == mode:
		return true
	city_defense_mode = mode
	save_campaign()
	return true


func get_city_defense_mode_label() -> String:
	return "Ручной бой" if city_defense_mode == "manual" else "Автобой"


func _has_player_capital_city() -> bool:
	for city_value in cities:
		if WorldGeneratorScript.array_to_cell(city_value.get("cell", []), Vector2i(9999, 9999)) == player_capital_cell:
			return true
	return false


func _begin_pending_player_city_defense_battle() -> bool:
	if is_campaign_finished() or player_capital_lost or city_defense_mode != "manual" or battle_in_progress:
		return false
	for kingdom_id in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_id]
		var pending_value: Variant = kingdom.get("pending_player_siege", {})
		if not pending_value is Dictionary or pending_value.is_empty():
			continue
		var relation := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id)
		if str(relation.get("treaty", "peace")) != "war":
			kingdom.erase("pending_player_siege")
			kingdoms[kingdom_id] = kingdom
			continue
		var city_index := int(pending_value.get("city_index", -1))
		if begin_player_city_defense_battle(kingdom_id, city_index):
			if not battle_in_progress:
				kingdom = kingdoms[kingdom_id]
				kingdom.erase("pending_player_siege")
				kingdoms[kingdom_id] = kingdom
				return false
			last_kingdom_events.append("%s осадил твой город. Открывается ручная оборона." % str(kingdom.get("name", "Вражеская держава")))
			return true
	return false


func resume_pending_player_city_defense_battle() -> bool:
	return _begin_pending_player_city_defense_battle()


func _remove_pending_offers_for_kingdom(kingdom_id: int) -> void:
	for offer_index in range(pending_diplomacy_offers.size() - 1, -1, -1):
		var offer: Dictionary = pending_diplomacy_offers[offer_index]
		if int(offer.get("kingdom_id", -99)) == kingdom_id or int(offer.get("enemy_kingdom_id", -99)) == kingdom_id:
			pending_diplomacy_offers.remove_at(offer_index)


func _apply_forced_truces_to_player_sieges(raw_forced_truces: Variant) -> void:
	if not raw_forced_truces is Array:
		return
	var changed := false
	for truce_value in raw_forced_truces:
		if not truce_value is Dictionary:
			continue
		var truce: Dictionary = truce_value
		var first_id := int(truce.get("first_id", -999))
		var second_id := int(truce.get("second_id", -999))
		if first_id != DiplomacyCatalogScript.PLAYER_ID and second_id != DiplomacyCatalogScript.PLAYER_ID:
			continue
		var player_enemy_id := second_id if first_id == DiplomacyCatalogScript.PLAYER_ID else first_id
		for city_index in range(cities.size()):
			if not cities[city_index] is Dictionary:
				continue
			var city: Dictionary = cities[city_index]
			var siege_value: Variant = city.get("siege_state", {})
			if siege_value is Dictionary and not siege_value.is_empty() and int(siege_value.get("attacker_id", -999)) == player_enemy_id:
				city["siege_state"] = {}
				cities[city_index] = city
				changed = true
	if changed and active_city_id >= 0 and active_city_id < cities.size():
		_load_active_city()


func _cleanup_pending_offers_for_eliminated_kingdoms() -> void:
	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			_remove_pending_offers_for_kingdom(kingdom_id)


func advance_campaign_turn() -> void:
	if is_campaign_finished() or player_capital_lost:
		return
	if turn_number < 1 or turn_number >= SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER:
		EmberDiagnostics.record_warning_once("campaign-turn-limit", "Кампания остановлена: достигнут недопустимый предел номера хода.", "CampaignState.advance_campaign_turn")
		return
	_sync_selected_player_army_from_legacy()
	turn_number += 1
	_recover_campaign_heroes()
	for army_index in range(player_armies.size()):
		var army_record: Dictionary = player_armies[army_index]
		army_record["moves_left"] = 1
		player_armies[army_index] = army_record
	_load_selected_player_army_to_legacy()
	settler_moves_left = 1
	var previous_city_id := active_city_id
	_save_active_city()
	for i in range(cities.size()):
		active_city_id = i
		_load_active_city()
		city_last_event = ""
		_advance_one_city_turn()
		_save_active_city()
	_advance_one_outpost_turn()
	_apply_neutral_mine_income()
	_charge_settlement_upkeep()
	_charge_army_upkeep()
	active_city_id = previous_city_id
	_load_active_city()
	var player_city_cells: Array[Vector2i] = []
	for city_record in cities:
		player_city_cells.append(WorldGeneratorScript.array_to_cell(city_record.get("cell", [])))
	var player_outpost_cells: Array[Vector2i] = []
	for outpost_record in outposts:
		player_outpost_cells.append(WorldGeneratorScript.array_to_cell(outpost_record.get("cell", [])))
	var neutral_location_cells: Array[Vector2i] = []
	for location in neutral_locations:
		neutral_location_cells.append(WorldGeneratorScript.array_to_cell(location.get("cell", [])))
	var diplomacy_result := DiplomacyCatalogScript.process_turn(
		diplomacy_relations,
		kingdoms,
		turn_number,
		world_seed,
		get_player_army_total_power(),
		pending_diplomacy_offers,
		_get_player_diplomacy_sources(),
		player_diplomacy_profile,
		player_outpost_cells
	)
	_apply_forced_truces_to_player_sieges(diplomacy_result.get("forced_truces", []))
	last_diplomacy_events.clear()
	for event_text in diplomacy_result.get("events", []):
		last_diplomacy_events.append(str(event_text))
	for gift_transfer_value in diplomacy_result.get("gift_transfers", []):
		if not gift_transfer_value is Dictionary:
			continue
		var gift_transfer: Dictionary = gift_transfer_value
		var gift_gold := clampi(int(gift_transfer.get("gold", 0)), 0, 1000)
		if gift_gold > 0:
			_capital_gold_change(cities, gift_gold)
		_load_active_city()
	var active_city_cell_before_ai := city_cell
	var player_city_count_before_ai := cities.size()
	last_kingdom_events = KingdomAIScript.process_turns(
		kingdoms,
		turn_number,
		player_cell,
		player_city_cells,
		world_seed,
		world_generation_version,
		neutral_location_cells,
		diplomacy_relations,
		neutral_locations,
		player_outpost_cells,
		cities,
		city_defense_mode,
		difficulty_id
	)
	if cities.size() < player_city_count_before_ai:
		_increment_campaign_stat("cities_lost", player_city_count_before_ai - cities.size())
	if cities.is_empty():
		active_city_id = -1
		_load_active_city()
	else:
		var retained_city_index := get_city_index_at(active_city_cell_before_ai)
		if retained_city_index >= 0:
			active_city_id = retained_city_index
		else:
			active_city_id = clampi(active_city_id, 0, cities.size() - 1)
		_load_active_city()
	_cleanup_pending_offers_for_eliminated_kingdoms()
	_advance_player_led_city_sieges()
	if not _has_player_capital_city():
		player_capital_lost = true
	evaluate_campaign_end_state()
	if is_campaign_finished():
		_sync_primary_kingdom()
		refresh_fog_of_war()
		save_campaign()
		return
	_begin_pending_player_city_defense_battle()
	evaluate_campaign_end_state()
	if is_campaign_finished():
		_sync_primary_kingdom()
		refresh_fog_of_war()
		return
	_apply_affinity_improvement_claims()
	_advance_arcane_victory_race()
	evaluate_campaign_end_state()
	if is_campaign_finished():
		_sync_primary_kingdom()
		refresh_fog_of_war()
		save_campaign()
		return
	_apply_diplomacy_economy()
	_sync_primary_kingdom()
	refresh_fog_of_war()
	_queue_world_event_if_due()



func get_arcane_victory_race_status() -> Dictionary:
	var leader_id := DiplomacyCatalogScript.PLAYER_ID
	var leader_progress := arcane_victory_progress
	var leader_name := str(player_faction.get("kingdom_name", "Твоя держава"))
	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			continue
		var progress := int(kingdoms[kingdom_id].get("arcane_victory_progress", 0))
		if progress > leader_progress:
			leader_progress = progress
			leader_id = kingdom_id
			leader_name = str(kingdoms[kingdom_id].get("name", "Держава"))

	var normalized_progress := clampi(leader_progress, 0, ArcaneVictoryCatalogScript.VICTORY_THRESHOLD)
	var player_progress := clampi(arcane_victory_progress, 0, ArcaneVictoryCatalogScript.VICTORY_THRESHOLD)
	var containment_active := ArcaneVictoryCatalogScript.needs_containment(normalized_progress)
	var player_gap := maxi(0, normalized_progress - player_progress)
	var player_claim_active := false
	if leader_id >= 0 and leader_id < kingdoms.size():
		var leader_relation := get_diplomacy_record(leader_id)
		player_claim_active = DiplomacyCatalogScript.has_active_casus_belli(
			leader_relation,
			turn_number,
			DiplomacyCatalogScript.PLAYER_ID
		)

	var containment_hint := ""
	if normalized_progress >= ArcaneVictoryCatalogScript.VICTORY_THRESHOLD:
		containment_hint = "Порог магической победы достигнут."
	elif containment_active:
		if leader_id == DiplomacyCatalogScript.PLAYER_ID:
			containment_hint = "Ты лидируешь. Державы с отставанием 18+ очков могут получить повод к войне и собрать коалицию против тебя."
		elif player_claim_active:
			containment_hint = "У тебя есть действующий повод к войне за сдерживание магического лидера."
		elif player_gap >= ArcaneVictoryCatalogScript.CONTAINMENT_LEAD_MARGIN:
			containment_hint = "Ты отстаёшь на %d очков. Доступно сдерживание лидера магической гонки." % player_gap
		else:
			containment_hint = "Сдерживание активно с 72/120. Повод к войне появляется при отставании не менее 18 очков."
	else:
		var remaining_to_containment := maxi(0, ArcaneVictoryCatalogScript.CONTAINMENT_THRESHOLD - normalized_progress)
		containment_hint = "Сдерживание включится с 72/120 очков. До порога осталось: %d." % remaining_to_containment

	return {
		"leader_id": leader_id,
		"leader_name": leader_name,
		"leader_progress": normalized_progress,
		"leader_progress_label": ArcaneVictoryCatalogScript.get_progress_label(normalized_progress),
		"player_progress": player_progress,
		"player_progress_label": ArcaneVictoryCatalogScript.get_progress_label(player_progress),
		"victory_threshold": ArcaneVictoryCatalogScript.VICTORY_THRESHOLD,
		"containment_threshold": ArcaneVictoryCatalogScript.CONTAINMENT_THRESHOLD,
		"containment_lead_margin": ArcaneVictoryCatalogScript.CONTAINMENT_LEAD_MARGIN,
		"containment_active": containment_active,
		"player_gap": player_gap,
		"player_containment_claim_active": player_claim_active,
		"containment_hint": containment_hint,
	}


func get_arcane_victory_summary() -> String:
	var race_status := get_arcane_victory_race_status()
	return "МАГИЯ %s · ЛИДЕР: %s %s" % [
		str(race_status.get("player_progress_label", "0/120")),
		str(race_status.get("leader_name", "Твоя держава")),
		str(race_status.get("leader_progress_label", "0/120")),
	]


func get_campaign_winner_name() -> String:
	if campaign_winner_id == DiplomacyCatalogScript.PLAYER_ID:
		return str(player_faction.get("kingdom_name", "Твоя держава"))
	if campaign_winner_id >= 0 and campaign_winner_id < kingdoms.size():
		return str(kingdoms[campaign_winner_id].get("name", "Держава"))
	return ""


func _advance_arcane_victory_race() -> void:
	if campaign_winner_id != -2:
		return
	last_arcane_power_gain = ArcaneVictoryCatalogScript.calculate_turn_power(
		neutral_locations,
		cities,
		player_diplomacy_profile,
		DiplomacyCatalogScript.PLAYER_ID,
		outposts
	)
	arcane_victory_progress = ArcaneVictoryCatalogScript.advance_progress(
		arcane_victory_progress,
		last_arcane_power_gain
	)
	for kingdom_id in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_id]
		if not bool(kingdom.get("alive", true)):
			continue
		var profile_value: Variant = kingdom.get("diplomacy_profile", {})
		var profile: Dictionary = profile_value if profile_value is Dictionary else {}
		var power_gain := ArcaneVictoryCatalogScript.calculate_turn_power(
			neutral_locations,
			kingdom.get("cities", []),
			profile,
			kingdom_id,
			kingdom.get("outposts", [])
	)
		kingdom["arcane_victory_progress"] = ArcaneVictoryCatalogScript.advance_progress(
			int(kingdom.get("arcane_victory_progress", 0)),
			power_gain
		)
		kingdoms[kingdom_id] = kingdom
	_apply_arcane_containment_pressure()

	var winner_progress := -1
	var winner_id := -2
	if arcane_victory_progress >= ArcaneVictoryCatalogScript.VICTORY_THRESHOLD:
		winner_progress = arcane_victory_progress
		winner_id = DiplomacyCatalogScript.PLAYER_ID
	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			continue
		var progress := int(kingdoms[kingdom_id].get("arcane_victory_progress", 0))
		if progress < ArcaneVictoryCatalogScript.VICTORY_THRESHOLD:
			continue
		if progress > winner_progress:
			winner_progress = progress
			winner_id = kingdom_id
	if winner_id != -2:
		campaign_winner_id = winner_id
		campaign_end_reason = "magic_ascension" if winner_id == DiplomacyCatalogScript.PLAYER_ID else "opponent_magic_ascension"
		var winner_name := get_campaign_winner_name()
		if winner_id == DiplomacyCatalogScript.PLAYER_ID:
			last_world_event_text = "Магическое восхождение завершено. Твоя держава объединила силу узлов лей-линий и одержала победу."
		else:
			last_world_event_text = "Держава «%s» завершила магическое восхождение и победила в гонке за мировое господство." % winner_name
		last_diplomacy_events.append(last_world_event_text)
		save_campaign()


func _apply_arcane_containment_pressure() -> void:
	var leader_id := -2
	var leader_progress := -1
	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			continue
		var progress := int(kingdoms[kingdom_id].get("arcane_victory_progress", 0))
		if progress > leader_progress:
			leader_progress = progress
			leader_id = kingdom_id
	if arcane_victory_progress > leader_progress:
		leader_progress = arcane_victory_progress
		leader_id = DiplomacyCatalogScript.PLAYER_ID
	var containment_active := leader_id != -2 and ArcaneVictoryCatalogScript.needs_containment(leader_progress)
	if not containment_active:
		_clear_all_containment_coalitions()
		return
	_clear_stale_containment_coalitions(leader_id)
	var target_profile := player_diplomacy_profile if leader_id == DiplomacyCatalogScript.PLAYER_ID else _get_kingdom_diplomacy_profile(leader_id)
	var target_affinity := ArcaneVictoryCatalogScript.get_dominant_affinity(target_profile)
	var target_power := get_player_army_total_power() if leader_id == DiplomacyCatalogScript.PLAYER_ID else _get_army_power(kingdoms[leader_id].get("army", []))
	var eligible_members: Array[int] = []
	for claimant_id in range(DiplomacyCatalogScript.PLAYER_ID, kingdoms.size()):
		if claimant_id == leader_id:
			continue
		if claimant_id >= 0 and not bool(kingdoms[claimant_id].get("alive", true)):
			continue
		var claimant_progress := arcane_victory_progress if claimant_id == DiplomacyCatalogScript.PLAYER_ID else int(kingdoms[claimant_id].get("arcane_victory_progress", 0))
		var progress_lead := leader_progress - claimant_progress
		if progress_lead < ArcaneVictoryCatalogScript.CONTAINMENT_LEAD_MARGIN:
			continue
		var created_claim := DiplomacyCatalogScript.create_casus_belli(
			diplomacy_relations,
			claimant_id,
			leader_id,
			"victory_race",
			turn_number,
			3
		)
		if not created_claim.is_empty() and int(created_claim.get("created_turn", -1)) == turn_number:
			var target_name := "Твоя держава" if leader_id == DiplomacyCatalogScript.PLAYER_ID else str(kingdoms[leader_id].get("name", "Держава"))
			var claimant_name := "Ты" if claimant_id == DiplomacyCatalogScript.PLAYER_ID else str(kingdoms[claimant_id].get("name", "Соперник"))
			last_diplomacy_events.append("%s выдвигает претензию на сдерживание магического лидера «%s»." % [claimant_name, target_name])
		if claimant_id >= 0:
			eligible_members.append(claimant_id)
		if turn_number % 3 == posmod(absi(claimant_id) + absi(leader_id), 3):
			var relation_record := DiplomacyCatalogScript.get_record(diplomacy_relations, claimant_id, leader_id)
			if str(relation_record.get("treaty", "peace")) != "war":
				DiplomacyCatalogScript.change_relation(diplomacy_relations, claimant_id, leader_id, -3, turn_number)

	var joined_ids: Array[int] = []
	var scores: Dictionary = {}
	for member_id in eligible_members:
		var member_record := DiplomacyCatalogScript.get_record(diplomacy_relations, member_id, leader_id)
		var treaty := str(member_record.get("treaty", "peace"))
		if treaty == "alliance" and DiplomacyCatalogScript.treaty_is_active(member_record, turn_number):
			continue
		var already_at_war := treaty == "war"
		var candidate_profile := _get_kingdom_diplomacy_profile(member_id)
		var candidate_power := _get_army_power(kingdoms[member_id].get("army", []))
		var common_ally_ids := _get_containment_common_allies(member_id, leader_id, joined_ids)
		var score := DiplomacyCatalogScript.calculate_containment_join_score(
			candidate_profile,
			target_profile,
			int(member_record.get("relation", 0)),
			candidate_power,
			target_power,
			common_ally_ids.size(),
			already_at_war,
			leader_progress - int(kingdoms[member_id].get("arcane_victory_progress", 0)),
			target_affinity
		)
		scores[member_id] = score
		if already_at_war or score >= 54:
			joined_ids.append(member_id)
			DiplomacyCatalogScript.set_containment_coalition(
				diplomacy_relations,
				member_id,
				leader_id,
				turn_number,
				score,
				common_ally_ids
			)

	# A second pass lets a ruler join after one of its formal allies has committed.
	for member_id in eligible_members:
		if joined_ids.has(member_id):
			continue
		var member_record := DiplomacyCatalogScript.get_record(diplomacy_relations, member_id, leader_id)
		if str(member_record.get("treaty", "peace")) == "alliance" and DiplomacyCatalogScript.treaty_is_active(member_record, turn_number):
			continue
		var common_ally_ids := _get_containment_common_allies(member_id, leader_id, joined_ids)
		if common_ally_ids.is_empty():
			continue
		var candidate_profile := _get_kingdom_diplomacy_profile(member_id)
		var candidate_power := _get_army_power(kingdoms[member_id].get("army", []))
		var score := DiplomacyCatalogScript.calculate_containment_join_score(
			candidate_profile,
			target_profile,
			int(member_record.get("relation", 0)),
			candidate_power,
			target_power,
			common_ally_ids.size(),
			str(member_record.get("treaty", "peace")) == "war",
			leader_progress - int(kingdoms[member_id].get("arcane_victory_progress", 0)),
			target_affinity
		)
		scores[member_id] = score
		if score >= 54:
			joined_ids.append(member_id)
			DiplomacyCatalogScript.set_containment_coalition(diplomacy_relations, member_id, leader_id, turn_number, score, common_ally_ids)

	var combined_power := 0.0
	for member_id in joined_ids:
		combined_power += _get_army_power(kingdoms[member_id].get("army", []))
	var required_power := maxf(45.0, target_power * 1.15)
	if joined_ids.size() < 2 or combined_power < required_power:
		return
	for member_id in joined_ids:
		var member_record := DiplomacyCatalogScript.get_record(diplomacy_relations, member_id, leader_id)
		if str(member_record.get("treaty", "peace")) == "war":
			continue
		var member_power := _get_army_power(kingdoms[member_id].get("army", []))
		if member_power < maxf(1.0, target_power * 0.15) or int(scores.get(member_id, 0)) < 54:
			continue
		DiplomacyCatalogScript.set_treaty(diplomacy_relations, member_id, leader_id, "war", turn_number)
		var war_record := DiplomacyCatalogScript.get_record(diplomacy_relations, member_id, leader_id)
		war_record["war_reason"] = "victory_race"
		war_record["war_initiator_id"] = member_id
		war_record["war_target_id"] = leader_id
		war_record["war_join_reason"] = "containment_coalition"
		DiplomacyCatalogScript.set_record(diplomacy_relations, member_id, leader_id, war_record)
		DiplomacyCatalogScript.consume_casus_belli(diplomacy_relations, member_id, leader_id, turn_number, "victory_race")
		var member_name := str(kingdoms[member_id].get("name", "Держава"))
		var target_name := "твою державу" if leader_id == DiplomacyCatalogScript.PLAYER_ID else "державу «%s»" % str(kingdoms[leader_id].get("name", "соперник"))
		last_diplomacy_events.append("%s вступает в коалиционную войну против %s, чтобы сдержать магическое восхождение." % [member_name, target_name])


func _get_kingdom_diplomacy_profile(kingdom_id: int) -> Dictionary:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return {}
	var profile_value: Variant = kingdoms[kingdom_id].get("diplomacy_profile", {})
	return profile_value.duplicate(true) if profile_value is Dictionary else {}


func _get_containment_common_allies(member_id: int, target_id: int, joined_ids: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for ally_id in joined_ids:
		if ally_id == member_id or ally_id == target_id:
			continue
		var relation_record := DiplomacyCatalogScript.get_record(diplomacy_relations, member_id, ally_id)
		if str(relation_record.get("treaty", "peace")) == "alliance" and DiplomacyCatalogScript.treaty_is_active(relation_record, turn_number):
			result.append(ally_id)
	return result


func _clear_all_containment_coalitions() -> void:
	for member_id in range(DiplomacyCatalogScript.PLAYER_ID, kingdoms.size()):
		for target_id in range(DiplomacyCatalogScript.PLAYER_ID, kingdoms.size()):
			if member_id == target_id:
				continue
			DiplomacyCatalogScript.clear_containment_coalition(diplomacy_relations, member_id, target_id)


func _clear_stale_containment_coalitions(active_target_id: int) -> void:
	for member_id in range(DiplomacyCatalogScript.PLAYER_ID, kingdoms.size()):
		for target_id in range(DiplomacyCatalogScript.PLAYER_ID, kingdoms.size()):
			if member_id == target_id or target_id == active_target_id:
				continue
			DiplomacyCatalogScript.clear_containment_coalition(diplomacy_relations, member_id, target_id)


func _get_faction_settlement_cells(faction_id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var settlement_records: Array = []
	if faction_id == DiplomacyCatalogScript.PLAYER_ID:
		settlement_records.append_array(cities)
		settlement_records.append_array(outposts)
	elif faction_id >= 0 and faction_id < kingdoms.size():
		settlement_records.append_array(kingdoms[faction_id].get("cities", []))
		settlement_records.append_array(kingdoms[faction_id].get("outposts", []))
	for settlement_value in settlement_records:
		if not settlement_value is Dictionary:
			continue
		var cell := WorldGeneratorScript.array_to_cell(settlement_value.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(cell) and not result.has(cell):
			result.append(cell)
	return result


func _append_affinity_improvement_sources(result: Array[Dictionary], owner_id: int, settlement_records: Array) -> void:
	for settlement_value in settlement_records:
		if not settlement_value is Dictionary:
			continue
		var improvements_value: Variant = settlement_value.get("province_improvements", [])
		if not improvements_value is Array:
			continue
		for improvement_value in improvements_value:
			if not improvement_value is Dictionary:
				continue
			var improvement_id := str(improvement_value.get("id", ""))
			if improvement_id != ArcaneVictoryCatalogScript.CONDUIT_IMPROVEMENT_ID:
				continue
			var cell_value: Variant = improvement_value.get("cell", [])
			if not cell_value is Array or cell_value.size() < 2:
				continue
			result.append({
				"owner_id": owner_id,
				"improvement_id": improvement_id,
				"cell": [int(cell_value[0]), int(cell_value[1])],
			})


func _apply_affinity_improvement_claims() -> void:
	var sources: Array[Dictionary] = []
	var player_settlements: Array = []
	player_settlements.append_array(cities)
	player_settlements.append_array(outposts)
	_append_affinity_improvement_sources(sources, DiplomacyCatalogScript.PLAYER_ID, player_settlements)
	for owner_id in range(kingdoms.size()):
		if not bool(kingdoms[owner_id].get("alive", true)):
			continue
		var owner_settlements: Array = []
		owner_settlements.append_array(kingdoms[owner_id].get("cities", []))
		owner_settlements.append_array(kingdoms[owner_id].get("outposts", []))
		_append_affinity_improvement_sources(sources, owner_id, owner_settlements)
	for source in sources:
		var owner_id := int(source.get("owner_id", -99))
		var source_cell_value: Variant = source.get("cell", [])
		if not source_cell_value is Array or source_cell_value.size() < 2:
			continue
		var source_cell := Vector2i(int(source_cell_value[0]), int(source_cell_value[1]))
		var owner_profile := player_diplomacy_profile if owner_id == DiplomacyCatalogScript.PLAYER_ID else _get_kingdom_diplomacy_profile(owner_id)
		var affinity_id := ArcaneVictoryCatalogScript.get_dominant_affinity(owner_profile)
		var owner_name := "Твоя держава" if owner_id == DiplomacyCatalogScript.PLAYER_ID else str(kingdoms[owner_id].get("name", "Держава"))
		for claimant_id in range(DiplomacyCatalogScript.PLAYER_ID, kingdoms.size()):
			if claimant_id == owner_id:
				continue
			if claimant_id >= 0 and not bool(kingdoms[claimant_id].get("alive", true)):
				continue
			var nearest_distance := 999999
			for settlement_cell in _get_faction_settlement_cells(claimant_id):
				nearest_distance = mini(nearest_distance, WorldGeneratorScript.hex_distance(settlement_cell, source_cell))
			if nearest_distance > 8:
				continue
			var relation_record := DiplomacyCatalogScript.get_record(diplomacy_relations, claimant_id, owner_id)
			var treaty := str(relation_record.get("treaty", "peace"))
			if treaty in ["alliance", "vassal"] and DiplomacyCatalogScript.treaty_is_active(relation_record, turn_number):
				continue
			var claimant_profile := player_diplomacy_profile if claimant_id == DiplomacyCatalogScript.PLAYER_ID else _get_kingdom_diplomacy_profile(claimant_id)
			var reaction := DiplomacyCatalogScript.calculate_action_reaction(
				claimant_profile,
				["affinity_improvement", affinity_id],
				owner_profile
			)
			var claimant_affinities_value: Variant = claimant_profile.get("affinities", {})
			var claimant_affinities: Dictionary = claimant_affinities_value if claimant_affinities_value is Dictionary else {}
			var affinity_score := int(claimant_affinities.get(affinity_id, 0))
			if treaty != "war" and int(relation_record.get("relation", 0)) > 25 and reaction > -2 and affinity_score < 5:
				continue
			var created_claim := DiplomacyCatalogScript.create_casus_belli(
				diplomacy_relations,
				claimant_id,
				owner_id,
				"affinity_improvement",
				turn_number,
				3 if nearest_distance <= 3 else 2 if nearest_distance <= 5 else 1,
				[int(source_cell.x), int(source_cell.y)],
				true,
				str(source.get("improvement_id", ArcaneVictoryCatalogScript.CONDUIT_IMPROVEMENT_ID)),
				affinity_id
			)
			if not created_claim.is_empty() and int(created_claim.get("created_turn", -1)) == turn_number:
				var claimant_name := "Ты" if claimant_id == DiplomacyCatalogScript.PLAYER_ID else str(kingdoms[claimant_id].get("name", "Соперник"))
				last_diplomacy_events.append("%s выдвигает постоянную претензию к %s из-за арканного обелиска с аффинностью «%s»." % [claimant_name, owner_name, affinity_id])


func get_containment_coalition_member_names(target_id: int) -> Array[String]:
	var result: Array[String] = []
	for member_id in range(kingdoms.size()):
		if member_id == target_id or not bool(kingdoms[member_id].get("alive", true)):
			continue
		var record := DiplomacyCatalogScript.get_record(diplomacy_relations, member_id, target_id)
		var coalition := DiplomacyCatalogScript.get_containment_coalition(record, target_id)
		if not coalition.is_empty():
			result.append(str(kingdoms[member_id].get("name", "Держава")))
	return result


func _get_player_diplomacy_sources() -> Array[Vector2i]:
	_sync_selected_player_army_from_legacy()
	var sources: Array[Vector2i] = []
	for army in player_armies:
		var army_cell := WorldGeneratorScript.array_to_cell(army.get("cell", []), Vector2i(9999, 9999))
		if WorldGeneratorScript.is_inside_world(army_cell) and not sources.has(army_cell):
			sources.append(army_cell)
	if sources.is_empty():
		sources.append(player_cell)
	for city_record in cities:
		var city_cell_value := WorldGeneratorScript.array_to_cell(city_record.get("cell", []))
		if WorldGeneratorScript.is_inside_world(city_cell_value) and not sources.has(city_cell_value):
			sources.append(city_cell_value)
	for outpost_record in outposts:
		var outpost_cell_value := WorldGeneratorScript.array_to_cell(outpost_record.get("cell", []))
		if WorldGeneratorScript.is_inside_world(outpost_cell_value) and not sources.has(outpost_cell_value):
			sources.append(outpost_cell_value)
	return sources


func get_diplomacy_record(kingdom_id: int) -> Dictionary:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return {}
	return DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id)


func get_diplomacy_action_preview(kingdom_id: int, action_id: String) -> Dictionary:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size() or not bool(kingdoms[kingdom_id].get("alive", true)):
		return {"available": false, "reason": "Держава больше не существует.", "chance": 0}
	var record := get_diplomacy_record(kingdom_id)
	var treaty := str(record.get("treaty", "peace"))
	var relation := int(record.get("relation", 0))
	var player_power := _get_army_power(player_units)
	var target_power := _get_army_power(kingdoms[kingdom_id].get("army", []))
	var player_claims := DiplomacyCatalogScript.get_active_casus_belli(record, turn_number, DiplomacyCatalogScript.PLAYER_ID)
	var rival_claims := DiplomacyCatalogScript.get_active_casus_belli(record, turn_number, kingdom_id)
	var available := true
	var reason := ""
	match action_id:
		"declare_war":
			available = treaty != "war" and turn_number >= int(record.get("truce_until", 0)) and treaty != "vassal"
			if treaty == "vassal":
				reason = "Вассал защищён договором. Сначала договор должен закончиться."
			elif turn_number < int(record.get("truce_until", 0)):
				reason = "Перемирие действует ещё %d ход(а)." % (int(record.get("truce_until", 0)) - turn_number)
			elif not player_claims.is_empty():
				reason = "Есть действующий повод для войны: %s. Дипломатический штраф будет меньше." % str(player_claims[0].get("cause", "территориальная претензия"))
			elif not rival_claims.is_empty():
				reason = "Соперник уже выдвинул претензию против твоей державы: %s." % str(rival_claims[0].get("cause", "территориальный спор"))
			else:
				reason = "Формального повода нет. Объявление войны ухудшит отношение на 35 пунктов."
		"offer_trade":
			available = treaty == "peace" and int(record.get("truce_until", 0)) <= turn_number
			reason = "Договор на 6 ходов: +2 золота каждый ход обеим сторонам." if available else "Торговля возможна только в мирное время."
		"offer_alliance":
			available = treaty == "trade" and relation >= 35
			reason = "Союз на 8 ходов и общий торговый доход." if available else "Нужен торговый договор и отношение не ниже 35."
		"offer_peace":
			available = treaty == "war"
			reason = "При успехе война закончится и начнётся перемирие на 4 хода." if available else "Сейчас между державами нет войны."
		"demand_tribute":
			available = treaty == "peace" and player_power >= target_power * 1.15
			reason = "Дань: до 3 золота за ход в течение 5 ходов." if available else "Нужно мирное время и военное превосходство хотя бы 15%."
		"demand_vassalage":
			available = treaty != "vassal" and player_power >= target_power * 1.65 and (treaty == "war" or relation <= 25 or int(record.get("war_exhaustion", 0)) >= 50)
			reason = "Вассал платит до 3 золота за ход в течение 10 ходов." if available else "Нужно превосходство 65% и ослабленный или недоверчивый соперник."
		"send_gift_small", "send_gift_medium", "send_gift_large":
			var gift_data := DiplomacyCatalogScript.get_gift_data(action_id)
			var gift_cost := int(gift_data.get("cost", 0))
			var available_gold := 0
			for city_value in cities:
				if city_value is Dictionary:
					available_gold += maxi(0, int(city_value.get("gold", 0)))
			var last_gift_turn := int(record.get("last_gift_turn", 0))
			var gift_cooldown := maxi(0, DiplomacyCatalogScript.GIFT_COOLDOWN_TURNS - (turn_number - last_gift_turn)) if last_gift_turn > 0 else 0
			available = not gift_data.is_empty() and treaty not in ["war", "vassal"] and relation < 100 and gift_cooldown == 0 and int(record.get("gift_relation_gained", 0)) < DiplomacyCatalogScript.MAX_GIFT_RELATION_GAIN and available_gold >= gift_cost
			if treaty in ["war", "vassal"]:
				reason = "Подарки недоступны во время войны или вассалитета."
			elif gift_cooldown > 0:
				reason = "Правитель сможет принять новый подарок через %d ход(а/ов)." % gift_cooldown
			elif int(record.get("gift_relation_gained", 0)) >= DiplomacyCatalogScript.MAX_GIFT_RELATION_GAIN or relation >= 100:
				reason = "Ты уже исчерпал дипломатический эффект подарков для этой державы."
			elif available_gold < gift_cost:
				reason = "В городских казнах недостаточно золота. Нужно: %d." % gift_cost
			else:
				reason = "%s · стоимость %d золота · базовый эффект +%d к отношению. Подарки дают не более %d положительных пунктов за всю кампанию." % [str(gift_data.get("name", "Подарок")), gift_cost, int(gift_data.get("relation", 0)), DiplomacyCatalogScript.MAX_GIFT_RELATION_GAIN]
		_:
			available = false
			reason = "Неизвестное дипломатическое действие."
	var chance := 100
	if action_id in ["offer_trade", "offer_alliance", "offer_peace", "demand_tribute", "demand_vassalage"]:
		var target_profile_value: Variant = kingdoms[kingdom_id].get("diplomacy_profile", {})
		var target_profile: Dictionary = target_profile_value if target_profile_value is Dictionary else {}
		chance = DiplomacyCatalogScript.acceptance_chance(
			action_id,
			record,
			kingdom_id,
			player_power,
			target_power,
			target_profile
		)
	return {"available": available, "reason": reason, "chance": chance, "relation": relation, "treaty": treaty}


func perform_diplomacy_action(action_id: String, kingdom_id: int) -> Dictionary:
	if is_campaign_finished() or battle_in_progress or faction_setup_pending:
		return {"ok": false, "message": "Дипломатия сейчас недоступна."}
	var preview := get_diplomacy_action_preview(kingdom_id, action_id)
	if not bool(preview.get("available", false)):
		return {"ok": false, "message": str(preview.get("reason", "Действие недоступно."))}
	var kingdom_name := str(kingdoms[kingdom_id].get("name", "Королевство"))
	var target_profile_value: Variant = kingdoms[kingdom_id].get("diplomacy_profile", {})
	var target_profile: Dictionary = target_profile_value if target_profile_value is Dictionary else {}
	if action_id.begins_with("send_gift_"):
		var gift_data := DiplomacyCatalogScript.get_gift_data(action_id)
		var gift_cost := int(gift_data.get("cost", 0))
		var paid_gold := _pay_gold_from_city_treasuries(gift_cost)
		if gift_cost <= 0 or paid_gold != gift_cost:
			if paid_gold > 0:
				_capital_gold_change(cities, paid_gold)
			_load_active_city()
			return {"ok": false, "message": "Не удалось оплатить подарок из городских казн."}
		_load_active_city()
		var gift_message := "Ты отправил державе «%s» подарок «%s» за %d золота." % [kingdom_name, str(gift_data.get("name", "Подарок")), gift_cost]
		var gift_result := DiplomacyCatalogScript.apply_relationship_action(
			diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id, turn_number,
			"gift_" + action_id, ["gift", "generous", "trade_focused"], int(gift_data.get("relation", 0)),
			gift_message, target_profile, "gift_relation_gained", DiplomacyCatalogScript.MAX_GIFT_RELATION_GAIN, player_diplomacy_profile
		)
		var gift_record := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id)
		gift_record["last_gift_turn"] = turn_number
		DiplomacyCatalogScript.set_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id, gift_record)
		_record_diplomacy_event(gift_message)
		save_campaign()
		return {"ok": true, "accepted": true, "message": gift_message, "chance": 100, "gold_cost": gift_cost, "relation_delta": int(gift_result.get("delta", 0))}
	if action_id == "declare_war":
		var war_previous_treaty := str(get_diplomacy_record(kingdom_id).get("treaty", "peace"))
		var player_claims := DiplomacyCatalogScript.get_active_casus_belli(get_diplomacy_record(kingdom_id), turn_number, DiplomacyCatalogScript.PLAYER_ID)
		DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "war", turn_number)
		var declared_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
		var war_reason := str(player_claims[0].get("cause", "border_encroachment")) if not player_claims.is_empty() else "player_declaration"
		declared_record["war_reason"] = war_reason
		declared_record["war_initiator_id"] = DiplomacyCatalogScript.PLAYER_ID
		declared_record["war_target_id"] = kingdom_id
		DiplomacyCatalogScript.set_record(diplomacy_relations, -1, kingdom_id, declared_record)
		if not player_claims.is_empty():
			DiplomacyCatalogScript.consume_casus_belli(diplomacy_relations, -1, kingdom_id, turn_number)
		var relation_penalty := -18 if not player_claims.is_empty() else -35
		var war_tags: Array = ["war_declared"]
		if war_previous_treaty in ["trade", "alliance"]:
			war_tags.append("treaty_breach")
		var reason_text := " по обоснованной претензии" if not player_claims.is_empty() else " без формального повода"
		var message := "Ты объявил войну державе «%s»%s." % [kingdom_name, reason_text]
		DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "war_declared", war_tags, relation_penalty, message, target_profile, "", 0, player_diplomacy_profile)
		_record_diplomacy_event(message)
		save_campaign()
		return {"ok": true, "accepted": true, "message": message, "chance": 100}
	var chance := int(preview.get("chance", 0))
	var accepted := DiplomacyCatalogScript.deterministic_acceptance(action_id, kingdom_id, turn_number, world_seed, chance)
	var message := ""
	if accepted:
		match action_id:
			"offer_trade":
				DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "trade", turn_number, DiplomacyCatalogScript.TRADE_DURATION)
				message = "%s приняло торговый договор на 6 ходов." % kingdom_name
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "trade_accepted", ["trade_focused", "keeps_treaties"], 8, message, target_profile, "", 0, player_diplomacy_profile)
			"offer_alliance":
				DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "alliance", turn_number, DiplomacyCatalogScript.ALLIANCE_DURATION)
				message = "%s заключило с тобой союз на 8 ходов." % kingdom_name
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "alliance_accepted", ["ally_support", "keeps_treaties"], 12, message, target_profile, "", 0, player_diplomacy_profile)
			"offer_peace":
				DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "peace", turn_number, 0)
				var peace_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
				peace_record["truce_until"] = turn_number + DiplomacyCatalogScript.TRUCE_DURATION
				peace_record["war_reason"] = "resolved"
				DiplomacyCatalogScript.set_record(diplomacy_relations, -1, kingdom_id, peace_record)
				_clear_player_ai_peace_siege_state(kingdom_id)
				message = "С %s заключён мир. Перемирие действует 4 хода." % kingdom_name
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "peace_made", ["peace_made", "keeps_treaties"], 15, message, target_profile, "", 0, player_diplomacy_profile)
			"demand_tribute":
				DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "tribute", turn_number, DiplomacyCatalogScript.TRIBUTE_DURATION, -1)
				message = "%s согласилось платить дань до 3 золота за ход в течение 5 ходов." % kingdom_name
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "tribute_agreed", ["coercion"], -10, message, target_profile, "", 0, player_diplomacy_profile)
			"demand_vassalage":
				DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "vassal", turn_number, DiplomacyCatalogScript.VASSAL_DURATION, -1)
				message = "%s признало твоё верховенство на 10 ходов." % kingdom_name
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "vassalage_agreed", ["coercion"], -8, message, target_profile, "", 0, player_diplomacy_profile)
	else:
		message = "%s отклонило предложение. Шанс принятия был %d%%." % [kingdom_name, chance]
		DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "offer_rejected", ["rejected_offer"], -3, message, target_profile, "", 0, player_diplomacy_profile)
	_record_diplomacy_event(message)
	save_campaign()
	return {"ok": true, "accepted": accepted, "message": message, "chance": chance}


func respond_to_diplomacy_offer(offer_id: String, accept: bool) -> Dictionary:
	if is_campaign_finished():
		return {"ok": false, "message": "Кампания уже завершена."}
	for offer_index in range(pending_diplomacy_offers.size()):
		var offer: Dictionary = pending_diplomacy_offers[offer_index]
		if str(offer.get("offer_id", "")) != offer_id:
			continue
		var kingdom_id := int(offer.get("kingdom_id", -1))
		var action_id := str(offer.get("action", ""))
		if kingdom_id < 0 or kingdom_id >= kingdoms.size():
			pending_diplomacy_offers.remove_at(offer_index)
			save_campaign()
			return {"ok": false, "message": "Предложение больше не действительно."}
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			pending_diplomacy_offers.remove_at(offer_index)
			save_campaign()
			return {"ok": false, "message": "Держава больше не существует. Предложение отменено."}
		var offer_profile_value: Variant = kingdoms[kingdom_id].get("diplomacy_profile", {})
		var offer_profile: Dictionary = offer_profile_value if offer_profile_value is Dictionary else {}
		if action_id == "call_to_war":
			var enemy_id := int(offer.get("enemy_kingdom_id", -1))
			var caller_record := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id)
			var enemy_record := DiplomacyCatalogScript.get_record(diplomacy_relations, kingdom_id, enemy_id) if enemy_id >= 0 and enemy_id < kingdoms.size() else {}
			var call_is_valid := enemy_id >= 0 and enemy_id < kingdoms.size() and enemy_id != kingdom_id
			call_is_valid = call_is_valid and str(caller_record.get("treaty", "peace")) == "alliance" and DiplomacyCatalogScript.treaty_is_active(caller_record, turn_number)
			call_is_valid = call_is_valid and str(enemy_record.get("treaty", "peace")) == "war"
			call_is_valid = call_is_valid and bool(kingdoms[enemy_id].get("alive", true))
			call_is_valid = call_is_valid and str(DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, enemy_id).get("treaty", "peace")) != "war"
			var expired_call := turn_number > int(offer.get("expires_turn", 0))
			if expired_call:
				DiplomacyCatalogScript._apply_war_call_refusal(diplomacy_relations, kingdom_id, turn_number)
				pending_diplomacy_offers.remove_at(offer_index)
				_record_diplomacy_event("Срок ответа на призыв державы «%s» истёк. Это сочтено отказом." % str(kingdoms[kingdom_id].get("name", "Держава")))
				save_campaign()
				return {"ok": true, "message": "Срок ответа истёк. Отношение союзника ухудшилось."}
			if not call_is_valid:
				pending_diplomacy_offers.remove_at(offer_index)
				save_campaign()
				return {"ok": false, "message": "Призыв больше недействителен: союз или война уже завершились."}
			var enemy_name := str(kingdoms[enemy_id].get("name", "Держава"))
			var response_message := ""
			if accept:
				DiplomacyCatalogScript.set_treaty(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, enemy_id, "war", turn_number)
				var joined_record := DiplomacyCatalogScript.get_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, enemy_id)
				var original_cause := str(offer.get("war_cause", enemy_record.get("war_reason", "ally_attacked")))
				joined_record["war_reason"] = original_cause if DiplomacyCatalogScript.CASUS_BELLI_CAUSES.has(original_cause) else "ally_attacked"
				joined_record["war_join_reason"] = "ally_call"
				var original_initiator := int(enemy_record.get("war_initiator_id", kingdom_id))
				joined_record["war_initiator_id"] = original_initiator
				joined_record["war_target_id"] = int(enemy_record.get("war_target_id", enemy_id))
				DiplomacyCatalogScript.set_record(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, enemy_id, joined_record)
				var enemy_profile_value: Variant = kingdoms[enemy_id].get("diplomacy_profile", {})
				var enemy_profile: Dictionary = enemy_profile_value if enemy_profile_value is Dictionary else {}
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, enemy_id, turn_number, "joined_ally_war", ["war_declared", "ally_support"], -8, "Ты вступил в войну против «%s» по призыву союзника." % enemy_name, enemy_profile, "", 0, player_diplomacy_profile)
				DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_id, turn_number, "supported_ally", ["ally_support", "keeps_treaties"], 5, "Ты поддержал призыв союзника к войне.", offer_profile, "", 0, player_diplomacy_profile)
				response_message = "Ты откликнулся на призыв «%s» и вступил в войну против «%s»." % [str(kingdoms[kingdom_id].get("name", "Держава")), enemy_name]
			else:
				DiplomacyCatalogScript._apply_war_call_refusal(diplomacy_relations, kingdom_id, turn_number)
				response_message = "Ты отказался поддержать «%s». Отношение союзника ухудшилось на %d пунктов." % [str(kingdoms[kingdom_id].get("name", "Держава")), DiplomacyCatalogScript.WAR_CALL_REFUSAL_PENALTY]
			pending_diplomacy_offers.remove_at(offer_index)
			_record_diplomacy_event(response_message)
			save_campaign()
			return {"ok": true, "message": response_message}
		var current_record := get_diplomacy_record(kingdom_id)
		var current_treaty := str(current_record.get("treaty", "peace"))
		var offer_still_valid := (action_id == "offer_trade" and current_treaty == "peace" and int(current_record.get("truce_until", 0)) <= turn_number) or (action_id == "offer_alliance" and current_treaty == "trade") or (action_id == "offer_peace" and current_treaty == "war")
		if accept and not offer_still_valid:
			pending_diplomacy_offers.remove_at(offer_index)
			save_campaign()
			return {"ok": false, "message": "Условия изменились. Предложение больше недействительно."}
		var kingdom_name := str(kingdoms[kingdom_id].get("name", "Королевство"))
		var message := ""
		if accept:
			match action_id:
				"offer_trade":
					DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "trade", turn_number, DiplomacyCatalogScript.TRADE_DURATION)
					message = "Ты принял торговое предложение державы «%s»." % kingdom_name
					DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "trade_accepted", ["trade_focused", "keeps_treaties"], 8, message, offer_profile, "", 0, player_diplomacy_profile)
				"offer_alliance":
					DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "alliance", turn_number, DiplomacyCatalogScript.ALLIANCE_DURATION)
					message = "Ты заключил союз с державой «%s»." % kingdom_name
					DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "alliance_accepted", ["ally_support", "keeps_treaties"], 12, message, offer_profile, "", 0, player_diplomacy_profile)
				"offer_peace":
					DiplomacyCatalogScript.set_treaty(diplomacy_relations, -1, kingdom_id, "peace", turn_number, 0)
					var peace_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
					peace_record["truce_until"] = turn_number + DiplomacyCatalogScript.TRUCE_DURATION
					peace_record["war_reason"] = "resolved"
					DiplomacyCatalogScript.set_record(diplomacy_relations, -1, kingdom_id, peace_record)
					_clear_player_ai_peace_siege_state(kingdom_id)
					message = "Ты заключил мир с державой «%s»." % kingdom_name
					DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "peace_made", ["peace_made", "keeps_treaties"], 15, message, offer_profile, "", 0, player_diplomacy_profile)
		else:
			message = "Ты отклонил предложение державы «%s»." % kingdom_name
			DiplomacyCatalogScript.apply_relationship_action(diplomacy_relations, -1, kingdom_id, turn_number, "offer_declined", ["rejected_offer"], -2, message, offer_profile, "", 0, player_diplomacy_profile)
		pending_diplomacy_offers.remove_at(offer_index)
		_record_diplomacy_event(message)
		save_campaign()
		return {"ok": true, "message": message}
	return {"ok": false, "message": "Предложение уже истекло или было обработано."}


func _record_diplomacy_event(message: String) -> void:
	last_diplomacy_events.append(message)
	while last_diplomacy_events.size() > 8:
		last_diplomacy_events.pop_front()


func _get_army_power(army_value: Variant) -> float:
	if not army_value is Array:
		return 1.0
	var total := 0.0
	for unit_value in army_value:
		if not unit_value is Dictionary:
			continue
		var role_id := str(unit_value.get("role", ROLE_MELEE))
		var unit_data := UNIT_CATALOG_SCRIPT.get_data(role_id)
		var max_health := maxf(1.0, float(unit_data.get("max_health", 100.0)))
		var current_health := clampf(float(unit_value.get("health", max_health)), 0.0, max_health)
		var veteran_rank := UNIT_CATALOG_SCRIPT.get_veterancy_rank(int(unit_value.get("experience", 0)))
		var unit_power := float(unit_data.get("damage", 10.0)) * 1.8 + max_health * 0.12 + float(unit_data.get("armor", 0.0)) * 3.0 + float(veteran_rank) * 4.0
		total += unit_power * (current_health / max_health)
	return maxf(1.0, total)


func _capital_gold_change(city_records: Array, delta: int) -> int:
	if city_records.is_empty() or delta == 0:
		return 0
	var capital: Dictionary = city_records[0]
	var before := maxi(0, int(capital.get("gold", 0)))
	var after := maxi(0, before + delta)
	capital["gold"] = after
	city_records[0] = capital
	return after - before


func _apply_diplomacy_economy() -> void:
	if cities.is_empty():
		return
	_save_active_city()
	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			continue
		var player_relation_record := DiplomacyCatalogScript.get_record(diplomacy_relations, -1, kingdom_id)
		if not DiplomacyCatalogScript.treaty_is_active(player_relation_record, turn_number):
			continue
		var player_treaty := str(player_relation_record.get("treaty", "peace"))
		var ai_cities: Array = kingdoms[kingdom_id].get("cities", [])
		if player_treaty == "trade" or player_treaty == "alliance":
			_capital_gold_change(cities, 2)
			_capital_gold_change(ai_cities, 2)
		elif player_treaty == "tribute" or player_treaty == "vassal":
			if int(player_relation_record.get("overlord_id", -99)) == -1:
				var paid := -_capital_gold_change(ai_cities, -3)
				_capital_gold_change(cities, paid)
		kingdoms[kingdom_id]["cities"] = ai_cities
	for first_id in range(kingdoms.size()):
		if not bool(kingdoms[first_id].get("alive", true)):
			continue
		for second_id in range(first_id + 1, kingdoms.size()):
			if not bool(kingdoms[second_id].get("alive", true)):
				continue
			var ai_relation_record := DiplomacyCatalogScript.get_record(diplomacy_relations, first_id, second_id)
			if not DiplomacyCatalogScript.treaty_is_active(ai_relation_record, turn_number):
				continue
			var ai_treaty := str(ai_relation_record.get("treaty", "peace"))
			var first_cities: Array = kingdoms[first_id].get("cities", [])
			var second_cities: Array = kingdoms[second_id].get("cities", [])
			if ai_treaty == "trade" or ai_treaty == "alliance":
				_capital_gold_change(first_cities, 2)
				_capital_gold_change(second_cities, 2)
			elif ai_treaty == "tribute" or ai_treaty == "vassal":
				var overlord_id := int(ai_relation_record.get("overlord_id", -99))
				if overlord_id == first_id:
					var second_paid := -_capital_gold_change(second_cities, -3)
					_capital_gold_change(first_cities, second_paid)
				elif overlord_id == second_id:
					var first_paid := -_capital_gold_change(first_cities, -3)
					_capital_gold_change(second_cities, first_paid)
			kingdoms[first_id]["cities"] = first_cities
			kingdoms[second_id]["cities"] = second_cities
	_load_active_city()


func _apply_neutral_mine_income() -> void:
	if cities.is_empty() and outposts.is_empty():
		return
	for location in neutral_locations:
		if not bool(location.get("cleared", false)) or int(location.get("cleared_by", -1)) != -1 or str(location.get("type", "")) != "abandoned_mine":
			continue
		var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
		var nearest_city_index := -1
		var nearest_distance := 999999
		for city_index in range(cities.size()):
			var nearby_city_cell := WorldGeneratorScript.array_to_cell(cities[city_index].get("cell", []))
			var city_distance := WorldGeneratorScript.hex_distance(location_cell, nearby_city_cell)
			if city_distance < nearest_distance:
				nearest_distance = city_distance
				nearest_city_index = city_index
		var nearest_outpost_index := -1
		for outpost_index in range(outposts.size()):
			var outpost_cell := WorldGeneratorScript.array_to_cell(outposts[outpost_index].get("cell", []))
			var outpost_distance := WorldGeneratorScript.hex_distance(location_cell, outpost_cell)
			if outpost_distance < nearest_distance:
				nearest_distance = outpost_distance
				nearest_outpost_index = outpost_index
				nearest_city_index = -1
		if nearest_outpost_index >= 0:
			var target_outpost: Dictionary = outposts[nearest_outpost_index]
			target_outpost["production_bank"] = maxi(0, int(target_outpost.get("production_bank", 0))) + 2
			outposts[nearest_outpost_index] = target_outpost
		elif nearest_city_index >= 0:
			var target_city: Dictionary = cities[nearest_city_index]
			target_city["production_bank"] = maxi(0, int(target_city.get("production_bank", 0))) + 2
			cities[nearest_city_index] = target_city


func _queue_world_event_if_due() -> void:
	if not pending_world_event.is_empty():
		return
	var active_wars := 0
	for kingdom_index in range(kingdoms.size()):
		var relation := DiplomacyCatalogScript.get_record(
			diplomacy_relations, DiplomacyCatalogScript.PLAYER_ID, kingdom_index
		)
		if str(relation.get("treaty", "peace")) == "war":
			active_wars += 1
	var snapshot := {
		"gold": city_gold,
		"food": city_food,
		"production": city_production_bank,
		"population": city_population,
		"army_count": get_player_army_total_units(),
		"war_count": active_wars,
		"city_count": cities.size(),
		"explored_cells": get_explored_cell_count(),
		"turn_number": turn_number,
	}
	var decision := WorldEventDirectorScript.evaluate(
		snapshot, world_event_director_state, world_seed, turn_number
	)
	if not bool(decision.get("trigger", false)):
		return
	var event_id := str(decision.get("event_id", ""))
	var event_data := WorldEventCatalogScript.get_event_by_id(event_id)
	if event_data.is_empty():
		return
	pending_world_event = event_data
	var next_state: Variant = decision.get("state", {})
	if next_state is Dictionary:
		world_event_director_state = next_state


func can_resolve_world_event(choice_id: String) -> bool:
	if is_campaign_finished() or pending_world_event.is_empty():
		return false
	var choice := WorldEventCatalogScript.get_choice(pending_world_event, choice_id)
	if choice.is_empty():
		return false
	var effect: Dictionary = choice.get("effect", {})
	if city_gold < int(effect.get("gold_cost", 0)) or city_food < int(effect.get("food_cost", 0)):
		return false
	if int(effect.get("population_gain", 0)) > 0 and city_population >= 20:
		return false
	return true


func resolve_world_event(choice_id: String) -> bool:
	if not can_resolve_world_event(choice_id):
		return false
	var choice := WorldEventCatalogScript.get_choice(pending_world_event, choice_id)
	var effect: Dictionary = choice.get("effect", {})
	city_gold = maxi(0, city_gold - int(effect.get("gold_cost", 0)) + int(effect.get("gold_gain", 0)))
	city_food = maxi(0, city_food - int(effect.get("food_cost", 0)) + int(effect.get("food_gain", 0)))
	city_production_bank = maxi(0, city_production_bank + int(effect.get("production_gain", 0)))
	city_population = clampi(city_population + int(effect.get("population_gain", 0)), 1, 20)
	var unit_xp_gain := maxi(0, int(effect.get("unit_xp_gain", 0)))
	if unit_xp_gain > 0:
		for unit in player_units:
			unit["experience"] = clampi(int(unit.get("experience", 0)) + unit_xp_gain, 0, 999999)
	var reveal_radius := clampi(int(effect.get("reveal_radius", 0)), 0, 8)
	var reveal_distance := clampi(int(effect.get("reveal_distance", 0)), 0, 24)
	if reveal_radius > 0:
		var reveal_origin := player_cell
		if reveal_distance > 0:
			reveal_origin = _find_scout_reveal_origin(player_cell, reveal_distance, reveal_radius)
		_reveal_fog_area(reveal_origin, reveal_radius)
	last_world_event_text = str(choice.get("result", "Событие завершено."))
	pending_world_event.clear()
	world_events_resolved += 1
	_save_active_city()
	_sync_primary_kingdom()
	save_campaign()
	return true


func refresh_fog_of_war() -> void:
	visible_cells.clear()
	if not campaign_started:
		return
	_sync_selected_player_army_from_legacy()
	var faction_effects := FactionCatalogScript.get_effects(player_faction)
	var army_vision := clampi(ARMY_VISION_RADIUS + int(faction_effects.get("army_vision_bonus", 0)), ARMY_VISION_RADIUS, 12)
	var armies_with_units := 0
	for army in player_armies:
		var units_value: Variant = army.get("units", [])
		var army_cell := WorldGeneratorScript.array_to_cell(army.get("cell", []), Vector2i(9999, 9999))
		if units_value is Array and not units_value.is_empty() and WorldGeneratorScript.is_inside_world(army_cell):
			_reveal_fog_area(army_cell, army_vision)
			armies_with_units += 1
	if armies_with_units == 0:
		_reveal_fog_area(city_cell, CITY_VISION_RADIUS)
	for city_record in cities:
		var cell := WorldGeneratorScript.array_to_cell(city_record.get("cell", []))
		_reveal_fog_area(cell, CITY_VISION_RADIUS)
	for outpost in outposts:
		var cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []), Vector2i(9999, 9999))
		_reveal_fog_area(cell, SettlementCatalogScript.OUTPOST_VISION_RADIUS)
	if settler_active:
		_reveal_fog_area(settler_cell, SETTLER_VISION_RADIUS)


func _find_scout_reveal_origin(origin: Vector2i, distance: int, radius: int) -> Vector2i:
	var directions := WorldGeneratorScript.neighbors()
	if directions.is_empty():
		return origin
	var start_index := posmod(world_seed + turn_number, directions.size())
	var best_cell := origin
	var best_unexplored_count := -1
	for step in range(directions.size()):
		var direction_index := posmod(start_index + step, directions.size())
		var candidate := origin + directions[direction_index] * distance
		if not WorldGeneratorScript.is_inside_world(candidate):
			continue
		var unexplored_count := 0
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var offset := Vector2i(q, r)
				if WorldGeneratorScript.hex_distance(Vector2i.ZERO, offset) > radius:
					continue
				var sample := candidate + offset
				if WorldGeneratorScript.is_inside_world(sample) and not is_cell_explored(sample):
					unexplored_count += 1
		if unexplored_count > best_unexplored_count:
			best_unexplored_count = unexplored_count
			best_cell = candidate
	return best_cell


func _reveal_fog_area(origin: Vector2i, radius: int) -> void:
	for q in range(-radius, radius + 1):
		for r in range(-radius, radius + 1):
			var offset := Vector2i(q, r)
			if WorldGeneratorScript.hex_distance(Vector2i.ZERO, offset) > radius:
				continue
			var cell := origin + offset
			if not WorldGeneratorScript.is_inside_world(cell):
				continue
			var encoded := WorldGeneratorScript.encode_cell(cell)
			if encoded < 0:
				continue
			visible_cells[encoded] = true
			explored_cells[encoded] = true


func is_cell_visible(cell: Vector2i) -> bool:
	if live_world_observer_mode:
		return WorldGeneratorScript.is_inside_world(cell)
	var encoded := WorldGeneratorScript.encode_cell(cell)
	return encoded >= 0 and visible_cells.has(encoded)


func is_cell_explored(cell: Vector2i) -> bool:
	if live_world_observer_mode:
		return WorldGeneratorScript.is_inside_world(cell)
	var encoded := WorldGeneratorScript.encode_cell(cell)
	return encoded >= 0 and explored_cells.has(encoded)


func get_explored_cell_count() -> int:
	return explored_cells.size()


func _serialize_explored_cells() -> Array[int]:
	var result: Array[int] = []
	for value in explored_cells.keys():
		result.append(int(value))
	result.sort()
	return result


func _load_explored_cells(value: Variant) -> void:
	explored_cells.clear()
	visible_cells.clear()
	if value is Array:
		for raw_value in value:
			var encoded := int(raw_value)
			var cell := WorldGeneratorScript.decode_cell(encoded)
			if cell != Vector2i(9999, 9999):
				explored_cells[encoded] = true


func get_world_terrain(cell: Vector2i) -> String:
	return WorldGeneratorScript.terrain_at(cell, world_seed, world_generation_version)


func get_kingdom_field_army_units(kingdom_id: int) -> Array[Dictionary]:
	if kingdom_id < 0 or kingdom_id >= kingdoms.size():
		return []
	var kingdom: Dictionary = kingdoms[kingdom_id]
	return _read_unit_records(kingdom.get("army", []))


func get_kingdom_index_at_army(cell: Vector2i) -> int:
	for index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[index]
		if not bool(kingdom.get("alive", true)) or kingdom.get("army", []).is_empty():
			continue
		if WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", [])) == cell:
			return index
	return -1




func get_player_army_total_power() -> float:
	_sync_selected_player_army_from_legacy()
	var total_power := 0.0
	for army_record in player_armies:
		total_power += _get_army_power(army_record.get("units", []))
	return total_power

func get_total_enemy_units() -> int:
	# Preserve the legacy meaning: squads currently assigned to field armies.
	var total := 0
	for kingdom in kingdoms:
		var army_value: Variant = kingdom.get("army", [])
		if army_value is Array:
			total += army_value.size()
	return total


func get_total_enemy_force_units() -> int:
	# Count every surviving hostile squad, whether it is on campaign march
	# or assigned to a city garrison after a successful siege.
	var total := 0
	for kingdom in kingdoms:
		if not bool(kingdom.get("alive", true)):
			continue
		var army_value: Variant = kingdom.get("army", [])
		if army_value is Array:
			total += army_value.size()
		var cities_value: Variant = kingdom.get("cities", [])
		if cities_value is Array:
			for city_value in cities_value:
				if not city_value is Dictionary:
					continue
				var garrison_value: Variant = city_value.get("garrison", [])
				if garrison_value is Array:
					total += garrison_value.size()
	return total


func get_world_owner_at(cell: Vector2i) -> int:
	_sync_selected_player_army_from_legacy()
	return TerritoryCatalogScript.get_owner_at(cell, cities, player_cell, player_units, kingdoms, player_armies, outposts)


func _sync_primary_kingdom() -> void:
	if kingdoms.is_empty():
		enemy_present = false
		enemy_units.clear()
		return
	var primary: Dictionary = kingdoms[0]
	enemy_cell = WorldGeneratorScript.array_to_cell(primary.get("army_cell", [2, 0]))
	enemy_units = _read_unit_records(primary.get("army", []))
	enemy_present = not enemy_units.is_empty()
	var fallback := _make_hero_record(str(primary.get("ruler", "Варг")), "Правитель " + str(primary.get("name", "Королевства")))
	enemy_hero = _read_hero_record(primary.get("hero", fallback), fallback)


func _find_settler_spawn_cell(origin: Vector2i) -> Vector2i:
	# Find a nearby passable spawn anywhere in the expanded world.
	var offsets: Array[Vector2i] = [
		Vector2i(0, 1),
		Vector2i(1, 0),
		Vector2i(1, -1),
		Vector2i(0, -1),
		Vector2i(-1, 0),
		Vector2i(-1, 1),
	]
	for offset in offsets:
		var candidate: Vector2i = origin + offset
		if not WorldGeneratorScript.is_inside_world(candidate) or WorldGeneratorScript.terrain_at(candidate, world_seed, world_generation_version) == "water" or get_city_index_at(candidate) >= 0 or get_outpost_index_at(candidate) >= 0:
			continue
		if WorldLocationCatalogScript.has_location_at(neutral_locations, candidate):
			continue
		if candidate == player_cell or candidate == enemy_cell or not get_player_army_at(candidate).is_empty():
			continue
		var occupied_by_kingdom := false
		for kingdom in kingdoms:
			if WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", [])) == candidate:
				occupied_by_kingdom = true
			for ai_city in kingdom.get("cities", []):
				if WorldGeneratorScript.array_to_cell(ai_city.get("cell", [])) == candidate:
					occupied_by_kingdom = true
		if occupied_by_kingdom:
			continue
		return candidate
	return origin


func _process_city_queue() -> void:
	# Bound queue processing so malformed save data can never lock the main thread.
	var orders_to_check: int = mini(city_build_queue.size(), 32)
	for _index in range(orders_to_check):
		if city_build_queue.is_empty():
			break
		var order: Dictionary = city_build_queue[0]
		var required: int = maxi(1, int(order.get("production_cost", 1)))
		if city_production_bank < required:
			break
		city_production_bank -= required
		city_build_queue.pop_front()
		var order_kind := str(order.get("kind", ""))
		var order_id := str(order.get("id", ""))
		var order_name := str(order.get("name", "Заказ"))
		if order_kind == "building":
			if CITY_BUILDINGS.has(order_id) and not city_has_building(order_id):
				city_buildings.append(order_id)
				city_building_levels[order_id] = 1
				city_last_event += "%s построена. " % order_name
		elif order_kind == "building_upgrade":
			var target_level := clampi(int(order.get("target_level", 1)), 2, 3)
			if city_has_building(order_id) and target_level == get_city_building_level(order_id) + 1 and get_city_level() >= target_level:
				city_building_levels[order_id] = target_level
				city_last_event += "%s улучшено до уровня %d. " % [order_name, target_level]
		elif order_kind == "province_improvement":
			var cell := WorldGeneratorScript.array_to_cell(order.get("cell", []))
			var data := CityDevelopmentCatalogScript.get_improvement_data(order_id)
			if not data.is_empty() and WorldGeneratorScript.hex_distance(cell, city_cell) == 1 and city_province_improvements.size() < get_city_province_slots():
				var valid_terrain: Array = data.get("terrain", [])
				if valid_terrain.has(get_world_terrain(cell)):
					city_province_improvements.append({"id": order_id, "cell": [cell.x, cell.y]})
					city_last_event += "%s завершено. " % order_name
		elif order_kind == "recruit":
			var target_army_id := str(order.get("army_id", PRIMARY_PLAYER_ARMY_ID))
			var target_army_index := _get_player_army_index(target_army_id)
			if target_army_index >= 0 and UNIT_CATALOG_SCRIPT.is_valid_role(order_id):
				var target_army: Dictionary = player_armies[target_army_index]
				var target_units := _read_unit_records(target_army.get("units", []))
				if target_units.size() < ARMY_CAPACITY:
					var max_health: float = UNIT_CATALOG_SCRIPT.get_max_health(order_id)
					target_units.append({"role": order_id, "health": max_health, "experience": 0})
					target_army["units"] = target_units
					player_armies[target_army_index] = target_army
					if target_army_id == selected_player_army_id:
						_load_selected_player_army_to_legacy()
					city_last_event += "%s прибыл в армию «%s». " % [order_name, str(target_army.get("name", "Армия"))]
		elif order_kind == "settler" and not settler_active:
			settler_active = true
			settler_cell = _find_settler_spawn_cell(city_cell)
			settler_origin_city_id = clampi(int(order.get("origin_city_id", active_city_id)), 0, maxi(0, cities.size() - 1))
			city_last_event += "Поселенец готов к основанию города или заставы. "

	if city_last_event.is_empty():
		city_last_event = "Город получил ресурсы за ход."

func _count_queued_recruits(army_id: String = "") -> int:
	var target_army_id := army_id if not army_id.is_empty() else selected_player_army_id
	var count := 0
	for i in range(cities.size()):
		var orders: Array = city_build_queue if i == active_city_id else cities[i].get("build_queue", [])
		for order_value in orders:
			if not order_value is Dictionary:
				continue
			var order: Dictionary = order_value
			if str(order.get("kind", "")) != "recruit":
				continue
			var queued_army_id := str(order.get("army_id", PRIMARY_PLAYER_ARMY_ID))
			if queued_army_id == target_army_id:
				count += 1
	return count


func _remove_conflicting_neutral_locations() -> void:
	var occupied: Dictionary = {}
	_sync_selected_player_army_from_legacy()
	for army_record in player_armies:
		var player_army_cell := WorldGeneratorScript.array_to_cell(army_record.get("cell", []))
		occupied["%d:%d" % [player_army_cell.x, player_army_cell.y]] = true
	for city in cities:
		var city_cell_value := WorldGeneratorScript.array_to_cell(city.get("cell", []))
		occupied["%d:%d" % [city_cell_value.x, city_cell_value.y]] = true
	for outpost in outposts:
		var outpost_cell_value := WorldGeneratorScript.array_to_cell(outpost.get("cell", []))
		occupied["%d:%d" % [outpost_cell_value.x, outpost_cell_value.y]] = true
	for kingdom in kingdoms:
		var army_cell_value := WorldGeneratorScript.array_to_cell(kingdom.get("army_cell", []))
		occupied["%d:%d" % [army_cell_value.x, army_cell_value.y]] = true
		for city in kingdom.get("cities", []):
			var city_cell_value := WorldGeneratorScript.array_to_cell(city.get("cell", []))
			occupied["%d:%d" % [city_cell_value.x, city_cell_value.y]] = true
		for outpost in kingdom.get("outposts", []):
			var ai_outpost_cell := WorldGeneratorScript.array_to_cell(outpost.get("cell", []))
			occupied["%d:%d" % [ai_outpost_cell.x, ai_outpost_cell.y]] = true
	if settler_active:
		occupied["%d:%d" % [settler_cell.x, settler_cell.y]] = true
	var filtered: Array[Dictionary] = []
	for location in neutral_locations:
		var location_cell := WorldGeneratorScript.array_to_cell(location.get("cell", []))
		# Cleared sites are inert map history and may share the player's hex after victory.
		if occupied.has("%d:%d" % [location_cell.x, location_cell.y]) and not bool(location.get("cleared", false)):
			continue
		filtered.append(location)
	neutral_locations = filtered


func save_campaign() -> bool:
	# Keep the selected army and active commander compatibility fields synchronized.
	_sync_selected_player_army_from_legacy()
	_sync_active_hero_to_roster()
	var primary_army := _get_primary_player_army()
	var primary_cell := WorldGeneratorScript.array_to_cell(primary_army.get("cell", []), player_cell)
	var primary_units := _read_unit_records(primary_army.get("units", []))
	var primary_moves_left := clampi(int(primary_army.get("moves_left", 1)), 0, 1)
	var primary_upgrades := _read_army_upgrades(primary_army.get("upgrades", {}))
	# Do not overwrite the last safe strategic state during an unfinished tactical battle
	# or when a damaged save could not be preserved during startup.
	if battle_in_progress or _prevent_save_overwrite:
		return false
	_save_active_city()
	refresh_fog_of_war()
	var save_data := {
		"version": SAVE_VERSION,
		"world_seed": world_seed,
		"world_size_id": world_size_id,
		"difficulty_id": difficulty_id,
		"tutorial_completed": tutorial_completed,
		"world_generation_version": world_generation_version,
		"battle_reward_counter": battle_reward_counter,
		"explored_cells": _serialize_explored_cells(),
		"neutral_locations": neutral_locations,
		"pending_world_event": pending_world_event,
		"last_world_event_text": last_world_event_text,
		"world_events_resolved": world_events_resolved,
		"world_event_director_state": world_event_director_state,
		"kingdoms": kingdoms,
		"player_diplomacy_profile": player_diplomacy_profile,
		"arcane_victory_progress": arcane_victory_progress,
		"last_arcane_power_gain": last_arcane_power_gain,
		"campaign_winner_id": campaign_winner_id,
		"campaign_end_reason": campaign_end_reason,
		"campaign_statistics": campaign_statistics,
		"diplomacy_relations": diplomacy_relations,
		"pending_diplomacy_offers": pending_diplomacy_offers,
		"campaign_lost": campaign_lost,
		"city_defense_mode": city_defense_mode,
		"player_capital_cell": [player_capital_cell.x, player_capital_cell.y],
		"player_capital_lost": player_capital_lost,
		"turn_number": turn_number,
		"player_moves_left": primary_moves_left,
		"player_cell": [primary_cell.x, primary_cell.y],
		"enemy_cell": [enemy_cell.x, enemy_cell.y],
		"enemy_present": enemy_present,
		"player_units": primary_units,
		"army_upgrades": primary_upgrades,
		"player_armies": player_armies,
		"selected_player_army_id": selected_player_army_id,
		"army_upkeep_last_due": army_upkeep_last_due,
		"army_upkeep_last_paid": army_upkeep_last_paid,
		"enemy_units": enemy_units,
		"player_hero": player_hero,
		"hero_roster": hero_roster,
		"active_hero_id": active_hero_id,
		"player_faction": player_faction,
		"enemy_hero": enemy_hero,
		"last_battle_result": last_battle_result,
		"last_battle_report_pending": last_battle_report_pending,
		"city_founded": city_founded,
		"city_name": city_name,
		"city_cell": [city_cell.x, city_cell.y],
		"city_population": city_population,
		"city_food": city_food,
		"city_gold": city_gold,
		"city_production_bank": city_production_bank,
		"city_buildings": city_buildings,
		"city_build_queue": city_build_queue,
		"cities": cities,
		"trade_routes": trade_routes,
		"outposts": outposts,
		"active_city_id": active_city_id,
		"settler_active": settler_active,
		"settler_cell": [settler_cell.x, settler_cell.y],
		"settler_moves_left": settler_moves_left,
		"settler_origin_city_id": settler_origin_city_id,
		"settlement_upkeep_last_due": settlement_upkeep_last_due,
		"settlement_upkeep_last_paid": settlement_upkeep_last_paid,
	}
	if not _is_valid_campaign_save_dictionary(save_data):
		EmberDiagnostics.record_error_once("campaign-save-validation", "Текущие данные кампании не прошли проверку перед записью. Предыдущее сохранение оставлено нетронутым.", "CampaignState.save_campaign", true)
		push_warning("Project Ember: campaign data failed validation before serialization.")
		return false
	var file := FileAccess.open(SAVE_TEMP_PATH, FileAccess.WRITE)
	if file == null:
		EmberDiagnostics.record_error_once("campaign-save-open", "Не удалось открыть временный файл сохранения. Проверь свободное место и доступность памяти приложения.", "CampaignState.save_campaign", true)
		push_warning("Project Ember: could not open temporary campaign save.")
		return false
	file.store_string(JSON.stringify(save_data))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH))
		EmberDiagnostics.record_error_once("campaign-save-write", "Ошибка записи временного файла кампании. Последняя исправная копия сохранения не удалялась.", "CampaignState.save_campaign", true)
		push_warning("Project Ember: temporary campaign save write failed.")
		return false

	var verification := _read_save_dictionary(SAVE_TEMP_PATH)
	if verification.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TEMP_PATH))
		EmberDiagnostics.record_error_once("campaign-save-verify", "Временное сохранение не прошло повторную проверку. Предыдущее сохранение оставлено без изменения.", "CampaignState.save_campaign", true)
		push_warning("Project Ember: temporary campaign save did not validate.")
		return false

	var main_absolute := ProjectSettings.globalize_path(SAVE_PATH)
	var temporary_absolute := ProjectSettings.globalize_path(SAVE_TEMP_PATH)
	var backup_absolute := ProjectSettings.globalize_path(SAVE_BACKUP_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		# Keep a lone backup intact when the primary is missing. It may be the only
		# known-good save if the promotion of this temporary file is interrupted.
		if FileAccess.file_exists(SAVE_BACKUP_PATH):
			var remove_backup_error: Error = DirAccess.remove_absolute(backup_absolute)
			if remove_backup_error != OK:
				DirAccess.remove_absolute(temporary_absolute)
				push_warning("Project Ember: could not rotate the previous backup.")
				return false
		var rotate_error: Error = DirAccess.rename_absolute(main_absolute, backup_absolute)
		if rotate_error != OK:
			DirAccess.remove_absolute(temporary_absolute)
			push_warning("Project Ember: could not preserve the previous campaign save.")
			return false

	var replace_error: Error = DirAccess.rename_absolute(temporary_absolute, main_absolute)
	if replace_error != OK:
		if FileAccess.file_exists(SAVE_BACKUP_PATH) and not FileAccess.file_exists(SAVE_PATH):
			DirAccess.rename_absolute(backup_absolute, main_absolute)
		EmberDiagnostics.record_error_once("campaign-save-replace", "Не удалось заменить основной файл кампании. Предыдущая версия сохранения восстановлена, если это было возможно.", "CampaignState.save_campaign", true)
		push_warning("Project Ember: could not atomically replace the campaign save.")
		return false
	return true


func _is_valid_campaign_save_dictionary(data: Dictionary) -> bool:
	if not SaveDataValidatorScript.is_safe_json_tree(data):
		return false
	if not SaveDataValidatorScript.has_expected_optional_field_types(
		data,
		SAVE_ARRAY_FIELDS,
		SAVE_DICTIONARY_FIELDS,
		SAVE_BOOLEAN_FIELDS,
		SAVE_STRING_FIELDS,
		SAVE_INTEGER_FIELDS
	):
		return false
	for field_name in SAVE_DICTIONARY_ARRAY_FIELDS:
		if data.has(field_name) and not SaveDataValidatorScript.is_dictionary_array(data[field_name]):
			return false
	for field_name in SAVE_STRING_ARRAY_FIELDS:
		if data.has(field_name) and not SaveDataValidatorScript.is_string_array(data[field_name]):
			return false
	for field_name in SAVE_INTEGER_ARRAY_FIELDS:
		if data.has(field_name) and not SaveDataValidatorScript.is_integer_number_array(data[field_name]):
			return false
	if not SaveDataValidatorScript.is_integer_number(data.get("version", -1)) or int(data.get("version", -1)) != SAVE_VERSION:
		return false
	if data.has("campaign_winner_id"):
		var winner_value: Variant = data["campaign_winner_id"]
		if not SaveDataValidatorScript.is_integer_number(winner_value):
			return false
		var winner_id := int(winner_value)
		if winner_id not in [-2, DiplomacyCatalogScript.PLAYER_ID] and (winner_id < 0 or winner_id >= KINGDOM_COUNT):
			return false
	if data.has("turn_number"):
		var saved_turn_value: Variant = data["turn_number"]
		if float(saved_turn_value) < 1.0 or float(saved_turn_value) > float(SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER):
			return false
	if not SaveDataValidatorScript.is_valid_cell_array(data.get("player_cell", [])):
		return false
	if not SaveDataValidatorScript.is_valid_cell_array(data.get("enemy_cell", [])):
		return false
	for optional_cell_key in ["city_cell", "player_capital_cell", "settler_cell"]:
		if data.has(optional_cell_key) and not SaveDataValidatorScript.is_valid_cell_array(data[optional_cell_key]):
			return false
	return true


func _read_save_dictionary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	var parse_error: Error = parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		return {}
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		return {}
	var data: Dictionary = parsed
	return data if _is_valid_campaign_save_dictionary(data) else {}


func load_campaign() -> bool:
	var data: Dictionary = {}
	var loaded_from_backup := false
	if not _startup_campaign_preloaded_data.is_empty():
		data = _startup_campaign_preloaded_data
		loaded_from_backup = _startup_campaign_preloaded_from_backup
		_startup_campaign_preloaded_data = {}
		_startup_campaign_preloaded_from_backup = false
	else:
		data = _read_save_dictionary(SAVE_PATH)
		if data.is_empty():
			data = _read_save_dictionary(SAVE_BACKUP_PATH)
			loaded_from_backup = not data.is_empty()
	if data.is_empty():
		return false
	if loaded_from_backup:
		# Preserve an unreadable primary file before attempting recovery.
		if FileAccess.file_exists(SAVE_PATH):
			if not _preserve_unreadable_save():
				_prevent_save_overwrite = true
		EmberDiagnostics.record_warning_once("campaign-backup-recovery", "Основное сохранение повреждено. Кампания восстановлена из резервной копии.", "CampaignState.load_campaign", true)
		if not _prevent_save_overwrite:
			var primary_absolute := ProjectSettings.globalize_path(SAVE_PATH)
			if FileAccess.file_exists(SAVE_PATH):
				var remove_primary_error: Error = DirAccess.remove_absolute(primary_absolute)
				if remove_primary_error != OK:
					_prevent_save_overwrite = true
			if not _prevent_save_overwrite:
				var restore_error: Error = DirAccess.copy_absolute(
					ProjectSettings.globalize_path(SAVE_BACKUP_PATH),
					primary_absolute
				)
				if restore_error != OK:
					_prevent_save_overwrite = true
					push_warning("Project Ember: loaded the backup in memory; restoring the primary save failed.")
	# Saves predating the campaign setup menu keep the original 89-hex world.
	world_size_id = CampaignSetupCatalogScript.normalize_world_size_id(data.get("world_size_id", CampaignSetupCatalogScript.DEFAULT_WORLD_SIZE_ID))
	difficulty_id = CampaignSetupCatalogScript.normalize_difficulty_id(data.get("difficulty_id", CampaignSetupCatalogScript.DEFAULT_DIFFICULTY_ID))
	tutorial_completed = bool(data.get("tutorial_completed", true))
	WorldGeneratorScript.set_active_world_radius(CampaignSetupCatalogScript.get_world_radius(world_size_id))
	world_seed = int(data.get("world_seed", WorldGeneratorScript.DEFAULT_SEED))
	var player_cell_data: Variant = data.get("player_cell", [])
	var enemy_cell_data: Variant = data.get("enemy_cell", [])
	var loaded_player := _read_unit_records(data.get("player_units", []))
	var loaded_enemy := _read_unit_records(data.get("enemy_units", []))
	# Preserve terminal victories/losses during migration, but re-evaluate legacy
	# no-army defeats against the corrected city-and-army rule after loading.
	var saved_campaign_end_state := (
		bool(data.get("campaign_lost", false))
		or bool(data.get("player_capital_lost", false))
		or int(data.get("campaign_winner_id", -2)) != -2
	)
	var lost := bool(data.get("player_capital_lost", false))
	var saved_armies_value: Variant = data.get("player_armies", [])
	var has_saved_army_units := false
	if saved_armies_value is Array:
		for saved_army_value in saved_armies_value:
			if saved_army_value is Dictionary and saved_army_value.get("units", []) is Array and not saved_army_value.get("units", []).is_empty():
				has_saved_army_units = true
				break
	if loaded_player.is_empty() and not has_saved_army_units and not saved_campaign_end_state:
		return false

	campaign_started = true
	campaign_lost = lost
	arcane_victory_progress = clampi(int(data.get("arcane_victory_progress", 0)), 0, ArcaneVictoryCatalogScript.VICTORY_THRESHOLD)
	last_arcane_power_gain = clampi(int(data.get("last_arcane_power_gain", 0)), 0, ArcaneVictoryCatalogScript.MAX_TURN_POWER)
	campaign_winner_id = int(data.get("campaign_winner_id", -2))
	campaign_end_reason = str(data.get("campaign_end_reason", ""))
	campaign_statistics = _normalize_campaign_statistics(data.get("campaign_statistics", {}))
	turn_number = clampi(int(data.get("turn_number", 1)), 1, SaveDataValidatorScript.MAX_SUPPORTED_TURN_NUMBER)
	player_moves_left = clampi(int(data.get("player_moves_left", 1)), 0, 1)
	player_cell = Vector2i(int(player_cell_data[0]), int(player_cell_data[1]))
	enemy_cell = Vector2i(int(enemy_cell_data[0]), int(enemy_cell_data[1]))
	player_units = loaded_player
	enemy_units = loaded_enemy
	army_upkeep_last_due = maxi(0, int(data.get("army_upkeep_last_due", 0)))
	army_upkeep_last_paid = clampi(int(data.get("army_upkeep_last_paid", 0)), 0, army_upkeep_last_due)
	army_upgrades = _read_army_upgrades(data.get("army_upgrades", {}))
	var player_hero_fallback := _make_hero_record("Эдрик", "Правитель Каменного Брода")
	player_hero_fallback["id"] = "hero_ruler"
	player_hero_fallback["kind"] = "ruler"
	var loaded_active_hero := _read_hero_record(
		data.get("player_hero", player_hero_fallback),
		player_hero_fallback
	)
	hero_roster = _read_hero_roster(data.get("hero_roster", []), loaded_active_hero)
	active_hero_id = str(data.get("active_hero_id", loaded_active_hero.get("id", "hero_ruler")))
	player_hero = _get_hero_record(active_hero_id)
	if player_hero.is_empty():
		active_hero_id = str(hero_roster[0].get("id", "hero_ruler"))
		player_hero = hero_roster[0].duplicate(true)
	var legacy_primary_army := {
		"id": PRIMARY_PLAYER_ARMY_ID,
		"name": "Первая армия",
		"cell": [player_cell.x, player_cell.y],
		"units": loaded_player,
		"hero_id": active_hero_id,
		"upgrades": army_upgrades,
		"moves_left": player_moves_left,
	}
	player_armies = _read_player_armies(data.get("player_armies", []), legacy_primary_army)
	selected_player_army_id = str(data.get("selected_player_army_id", PRIMARY_PLAYER_ARMY_ID))
	if _get_player_army_index(selected_player_army_id) < 0:
		selected_player_army_id = PRIMARY_PLAYER_ARMY_ID
	if not _load_selected_player_army_to_legacy():
		selected_player_army_id = str(player_armies[0].get("id", PRIMARY_PLAYER_ARMY_ID))
		_load_selected_player_army_to_legacy()
	player_faction = FactionCatalogScript.normalize_selection(data.get("player_faction", {}))
	faction_setup_pending = false
	var enemy_hero_fallback := _make_hero_record("Варг", "Воевода Красного Отряда")
	enemy_hero = _read_hero_record(data.get("enemy_hero", enemy_hero_fallback), enemy_hero_fallback)
	enemy_present = bool(data.get("enemy_present", true)) and not enemy_units.is_empty()
	battle_reward_counter = maxi(0, int(data.get("battle_reward_counter", 0)))
	# Saves without this field were made with the original per-cell terrain algorithm.
	world_generation_version = clampi(
		int(data.get("world_generation_version", 1)),
		1,
		WorldGeneratorScript.WORLD_GENERATION_VERSION
	)
	neutral_locations = WorldLocationCatalogScript.normalize_locations(
		data.get("neutral_locations", []), world_seed, world_generation_version
	)
	pending_world_event = WorldEventCatalogScript.normalize_event(data.get("pending_world_event", {}))
	last_world_event_text = str(data.get("last_world_event_text", ""))
	world_events_resolved = maxi(0, int(data.get("world_events_resolved", 0)))
	world_event_director_state = WorldEventDirectorScript.normalize_state(
		data.get("world_event_director_state", {}), turn_number
	)
	var default_kingdoms: Array[Dictionary] = KingdomAIScript.create_initial_kingdoms(world_seed)
	kingdoms.clear()
	var kingdom_city_index_remaps: Array[Dictionary] = []
	var saved_kingdoms: Variant = data.get("kingdoms", [])
	if saved_kingdoms is Array and saved_kingdoms.size() >= KINGDOM_COUNT:
		for index in range(KINGDOM_COUNT):
			var fallback: Dictionary = default_kingdoms[index]
			var city_index_remap: Dictionary = {}
			if saved_kingdoms[index] is Dictionary:
				kingdoms.append(KingdomAIScript.normalize_kingdom(
				saved_kingdoms[index], fallback, world_seed, world_generation_version, city_index_remap
				))
			else:
				kingdoms.append(fallback.duplicate(true))
				var fallback_cities: Variant = fallback.get("cities", [])
				if fallback_cities is Array:
					for city_index in range(fallback_cities.size()):
						city_index_remap[city_index] = city_index
			kingdom_city_index_remaps.append(city_index_remap)
	else:
		# v0.9.x saves have no kingdom data. Preserve the existing enemy army
		# as realm zero and create the remaining realms around the current campaign.
		kingdoms = default_kingdoms
		for fallback_kingdom in kingdoms:
			var city_index_remap: Dictionary = {}
			var fallback_cities: Variant = fallback_kingdom.get("cities", [])
			if fallback_cities is Array:
				for city_index in range(fallback_cities.size()):
					city_index_remap[city_index] = city_index
			kingdom_city_index_remaps.append(city_index_remap)
		var migrated_primary: Dictionary = kingdoms[0]
		migrated_primary["army_cell"] = WorldGeneratorScript.cell_to_array(enemy_cell)
		migrated_primary["army"] = _copy_unit_records(enemy_units) if enemy_present else []
		migrated_primary["hero"] = enemy_hero.duplicate(true)
		kingdoms[0] = migrated_primary
	player_diplomacy_profile = DiplomacyCatalogScript.normalize_leader_profile(
		data.get("player_diplomacy_profile", {}),
		DiplomacyCatalogScript.PLAYER_ID,
		player_faction,
		0,
		world_seed
	)
	diplomacy_relations = DiplomacyCatalogScript.normalize_relations(
		data.get("diplomacy_relations", {}),
		kingdoms.size(),
		world_seed,
		kingdoms,
		player_diplomacy_profile
	)
	pending_diplomacy_offers.clear()
	var saved_diplomacy_offers: Variant = data.get("pending_diplomacy_offers", [])
	if saved_diplomacy_offers is Array:
		for offer_value in saved_diplomacy_offers:
			if not offer_value is Dictionary or pending_diplomacy_offers.size() >= DiplomacyCatalogScript.MAX_PENDING_OFFERS:
				continue
			var offer_kingdom_id := int(offer_value.get("kingdom_id", -1))
			var offer_action := str(offer_value.get("action", ""))
			if offer_kingdom_id < 0 or offer_kingdom_id >= kingdoms.size() or not ["offer_trade", "offer_alliance", "offer_peace", "call_to_war"].has(offer_action):
				continue
			if offer_action == "call_to_war":
				var enemy_id := int(offer_value.get("enemy_kingdom_id", -1))
				if enemy_id < 0 or enemy_id >= kingdoms.size() or enemy_id == offer_kingdom_id:
					continue
			pending_diplomacy_offers.append(offer_value.duplicate(true))
	# A legacy save may retain a negotiation from/to a realm that was already
	# eliminated. Filter only after restoring the offer list and kingdom states.
	_cleanup_pending_offers_for_eliminated_kingdoms()
	last_diplomacy_events.clear()
	battle_kingdom_id = -1
	battle_target_type = "kingdom"
	battle_location_id = ""
	battle_city_index = -1
	battle_defender_units.clear()
	last_kingdom_events.clear()
	var loaded_result: Variant = data.get("last_battle_result", {})
	if loaded_result is Dictionary:
		last_battle_result = loaded_result
	else:
		last_battle_result.clear()
	last_battle_report_pending = bool(data.get("last_battle_report_pending", false))

	# Older v0.3.0 saves do not contain city fields. Supply the initial city data
	# when loading those saves so existing campaigns remain usable.
	city_founded = bool(data.get("city_founded", true))
	city_name = str(data.get("city_name", "Каменный Брод"))
	var city_cell_data: Variant = data.get("city_cell", [-3, 1])
	if city_cell_data is Array and city_cell_data.size() >= 2:
		city_cell = Vector2i(int(city_cell_data[0]), int(city_cell_data[1]))
	else:
		city_cell = Vector2i(-3, 1)
	var capital_cell_data: Variant = data.get("player_capital_cell", [city_cell.x, city_cell.y])
	if capital_cell_data is Array and capital_cell_data.size() >= 2:
		player_capital_cell = Vector2i(int(capital_cell_data[0]), int(capital_cell_data[1]))
	else:
		player_capital_cell = city_cell
	player_capital_lost = bool(data.get("player_capital_lost", false))
	var saved_defense_mode := str(data.get("city_defense_mode", "auto"))
	city_defense_mode = saved_defense_mode if saved_defense_mode in ["auto", "manual"] else "auto"
	city_population = clampi(int(data.get("city_population", 5)), 1, 20)
	city_food = maxi(0, int(data.get("city_food", 8)))
	city_gold = maxi(0, int(data.get("city_gold", 120)))
	city_production_bank = maxi(0, int(data.get("city_production_bank", 0)))
	city_buildings.clear()
	var loaded_buildings: Variant = data.get("city_buildings", [])
	if loaded_buildings is Array:
		for building_id in loaded_buildings:
			if CITY_BUILDINGS.has(str(building_id)) and not city_buildings.has(str(building_id)):
				city_buildings.append(str(building_id))
	city_build_queue = _read_city_queue(data.get("city_build_queue", []))
	city_last_event = ""
	var saved_active_city_value: Variant = data.get("active_city_id", 0)
	cities.clear()
	var loaded_cities: Variant = data.get("cities", [])
	var city_load_result := _read_player_city_records(loaded_cities)
	var saved_city_index_map: Dictionary = city_load_result.get("index_map", {})
	var normalized_cities: Variant = city_load_result.get("cities", [])
	if normalized_cities is Array:
		for city_value in normalized_cities:
			if city_value is Dictionary:
				cities.append(city_value)
	if cities.is_empty() and not data.has("cities") and city_founded:
		# Older saves stored only the legacy single-city fields. Migrate those
		# fields only when the multi-city key is absent; an explicit empty array
		# must remain empty so a modern eliminated campaign is not resurrected.
		cities.append(_make_city_record(0, city_name, city_cell, city_population, city_food, city_gold, city_production_bank, city_buildings, city_build_queue))
		saved_city_index_map[0] = 0
	var has_saved_city_records: bool = false
	if loaded_cities is Array:
		has_saved_city_records = loaded_cities.size() > 0
	var saved_city_records_were_rejected: bool = has_saved_city_records and cities.is_empty()
	if saved_city_records_were_rejected:
		# A non-empty city array that normalizes to nothing is corrupt, not a
		# legitimate elimination save. Recover the legacy active city only when
		# its mirrored coordinate is still a valid land cell; otherwise leave the
		# source save untouched by aborting before end-state auto-save.
		if city_founded and WorldGeneratorScript.is_inside_world(city_cell) and get_world_terrain(city_cell) != "water":
			city_build_queue = _read_city_queue(data.get("city_build_queue", []), 0)
			cities.append(_make_city_record(0, city_name, city_cell, city_population, city_food, city_gold, city_production_bank, city_buildings, city_build_queue))
			if SaveDataValidatorScript.is_integer_number(saved_active_city_value):
				saved_city_index_map[int(saved_active_city_value)] = 0
		else:
			EmberDiagnostics.record_error_once("campaign-city-restore-failed", "Сохранение содержит города с некорректными координатами; исходный файл оставлен без перезаписи.", "CampaignState.load_campaign", true)
			return false
	outposts = _read_outposts(data.get("outposts", []))
	trade_routes = _read_trade_routes(_remap_saved_trade_route_city_indices(data.get("trade_routes", []), saved_city_index_map))
	var saved_active_city_index := int(saved_active_city_value) if SaveDataValidatorScript.is_integer_number(saved_active_city_value) else 0
	# The top-level legacy cell mirrors the active city. It is the safe fallback
	# when the source record was discarded during coordinate normalization.
	active_city_id = _resolve_saved_active_city_index(saved_active_city_value, saved_city_index_map, city_cell)
	settler_active = bool(data.get("settler_active", false))
	var settler_xy: Variant = data.get("settler_cell", [city_cell.x, city_cell.y + 1])
	if settler_xy is Array and settler_xy.size() >= 2:
		settler_cell = Vector2i(int(settler_xy[0]), int(settler_xy[1]))
	settler_moves_left = clampi(int(data.get("settler_moves_left", 1)), 0, 1)
	var saved_settler_origin_value: Variant = data.get("settler_origin_city_id", saved_active_city_index)
	settler_origin_city_id = _remap_saved_city_index(saved_settler_origin_value, saved_city_index_map, active_city_id) if settler_active and not cities.is_empty() else -1
	settlement_upkeep_last_due = maxi(0, int(data.get("settlement_upkeep_last_due", 0)))
	settlement_upkeep_last_paid = clampi(int(data.get("settlement_upkeep_last_paid", 0)), 0, settlement_upkeep_last_due)
	_load_active_city()
	KingdomAIScript.normalize_loaded_kingdom_references(
		kingdoms,
		player_cell,
		cities,
		saved_city_index_map,
		kingdom_city_index_remaps,
		diplomacy_relations,
		player_armies,
		turn_number
	)
	# Generated neutral points must not overlap locations already occupied in older campaigns.
	_remove_conflicting_neutral_locations()
	# Old saves predate the world map. Their player capital and army remain in place;
	# the new world and the eight additional realms are generated around them.
	if kingdoms.size() == KINGDOM_COUNT:
		_sync_primary_kingdom()
	_load_explored_cells(data.get("explored_cells", []))
	# Old campaigns have no exploration array; reveal the area around current
	# player sources while keeping all prior save fields and campaign data intact.
	refresh_fog_of_war()
	battle_in_progress = false
	evaluate_campaign_end_state()
	if is_campaign_finished():
		save_campaign()
	return true


func _read_city_queue(value: Variant, default_origin_city_id: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	for item in value:
		if not item is Dictionary:
			continue
		var kind := str(item.get("kind", ""))
		var item_id := str(item.get("id", ""))
		var valid_building := kind == "building" and CITY_BUILDINGS.has(item_id)
		var valid_recruit := kind == "recruit" and UNIT_CATALOG_SCRIPT.is_valid_role(item_id)
		var valid_settler := kind == "settler" and item_id == "settler"
		var valid_building_upgrade: bool = kind == "building_upgrade" and CityDevelopmentCatalogScript.BUILDING_UPGRADES.has(item_id) and int(item.get("target_level", 0)) in [2, 3]
		var province_cell_value: Variant = item.get("cell", [])
		var province_cell_array: Array = province_cell_value if province_cell_value is Array else []
		var valid_province: bool = kind == "province_improvement" and CityDevelopmentCatalogScript.PROVINCE_IMPROVEMENTS.has(item_id) and province_cell_value is Array and province_cell_array.size() >= 2
		if not valid_building and not valid_recruit and not valid_settler and not valid_building_upgrade and not valid_province:
			continue
		var record := {
			"kind": kind,
			"id": item_id,
			"name": str(item.get("name", "Заказ")),
			"production_cost": maxi(1, int(item.get("production_cost", 1))),
		}
		if valid_building_upgrade:
			record["target_level"] = clampi(int(item.get("target_level", 2)), 2, 3)
		if valid_settler:
			var fallback_origin_city_id := default_origin_city_id if default_origin_city_id >= 0 else active_city_id
			record["origin_city_id"] = maxi(0, int(item.get("origin_city_id", fallback_origin_city_id)))
		if valid_province:
			record["cell"] = [int(province_cell_array[0]), int(province_cell_array[1])]
		result.append(record)
	return result


func _read_unit_records(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	for item in value:
		if not item is Dictionary:
			continue
		var role_name := str(item.get("role", ROLE_MELEE))
		if not UNIT_CATALOG_SCRIPT.is_valid_role(role_name):
			continue
		var max_health: float = UNIT_CATALOG_SCRIPT.get_max_health(role_name)
		var default_health := max_health
		var health_value := clampf(float(item.get("health", default_health)), 0.0, max_health)
		var experience_value := clampi(int(item.get("experience", 0)), 0, 999999)
		if health_value > 0.0:
			result.append({"role": role_name, "health": health_value, "experience": experience_value})
	return result