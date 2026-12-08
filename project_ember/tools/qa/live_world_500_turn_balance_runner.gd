extends SceneTree

const CampaignStateScript = preload("res://scripts/campaign_state.gd")
const LiveWorldSimulatorScript = preload("res://scripts/live_world_simulator.gd")
const DiplomacyCatalogScript = preload("res://scripts/diplomacy_catalog.gd")
const SettlementCatalogScript = preload("res://scripts/settlement_catalog.gd")
const CityDevelopmentCatalogScript = preload("res://scripts/city_development_catalog.gd")
const WorldGeneratorScript = preload("res://scripts/world_generator.gd")

const SIMULATION_TURNS := 500
const SAMPLE_INTERVAL := 25
const CITY_STAGNATION_TURNS := 100
const LONG_WAR_TURNS := 100
const WAR_NO_ACTIVITY_TURNS := 50
const BLOCKED_ARMY_STALL_THRESHOLD := 5
const HASH_ALGORITHM := HashingContext.HASH_SHA256
const INVALID_CELL := Vector2i(999999, 999999)

const DEFAULT_SEEDS: Array[int] = [
	104729,
	130363,
	155921,
	196613,
	250007,
	314159,
	451523,
	589823,
	786433,
	1048583,
]

const BALANCE_CSV_HEADER: Array[String] = [
	"seed",
	"simulated_turn",
	"world_turn",
	"kingdom_id",
	"kingdom_name",
	"is_observer",
	"alive",
	"population",
	"cities",
	"outposts",
	"settlements",
	"armies",
	"army_units",
	"garrison_units",
	"treasury_gold",
]

const DIAGNOSTICS_CSV_HEADER: Array[String] = [
	"seed",
	"simulated_turn",
	"world_turn",
	"alive_kingdoms",
	"eliminated_kingdoms",
	"early_eliminations_le_100",
	"total_population",
	"total_cities",
	"total_outposts",
	"max_settlements_in_kingdom",
	"ai_kingdoms_over_settlement_limit",
	"ai_kingdoms_at_city_limit",
	"total_armies",
	"total_army_units",
	"total_garrison_units",
	"total_treasury_gold",
	"max_kingdom_treasury_gold",
	"active_wars",
	"wars_age_100_plus",
	"wars_age_180_plus",
	"stale_wars_100_no_battle_or_capture_50",
	"blocked_war_armies",
	"battles_last_25_turns",
	"city_transfers_last_25_turns",
	"random_events_last_25_turns",
	"random_eventless_turns",
	"max_random_eventless_turns",
	"cities_below_level_3_without_levelup_100_turns",
	"level_1_stagnant_cities",
	"level_2_stagnant_cities",
]

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var output_dir := _get_argument_value(args, "--output-dir=", "user://live_world_balance")
	var verify_determinism := not args.has("--no-determinism-check")
	var absolute_output_dir := _resolve_output_directory(output_dir)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_output_dir)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("Не удалось создать каталог CSV: %s (код %d)" % [absolute_output_dir, int(directory_error)])
		quit(2)
		return

	var balance_path := absolute_output_dir.path_join("live_world_balance.csv")
	var diagnostics_path := absolute_output_dir.path_join("live_world_balance_diagnostics.csv")
	var balance_file := FileAccess.open(balance_path, FileAccess.WRITE)
	if balance_file == null:
		push_error("Не удалось открыть CSV результатов: %s" % balance_path)
		quit(2)
		return
	var diagnostics_file := FileAccess.open(diagnostics_path, FileAccess.WRITE)
	if diagnostics_file == null:
		push_error("Не удалось открыть CSV диагностики: %s" % diagnostics_path)
		balance_file.close()
		quit(2)
		return

	balance_file.store_string("\uFEFF")
	diagnostics_file.store_string("\uFEFF")
	_store_csv_line(balance_file, BALANCE_CSV_HEADER)
	_store_csv_line(diagnostics_file, DIAGNOSTICS_CSV_HEADER)

	var reference_fingerprint := ""
	var failed_runs := 0
	print("Project Ember · Live World headless balance run")
	print("Ходы: %d · seed: %d · замер каждые %d ходов" % [SIMULATION_TURNS, DEFAULT_SEEDS.size(), SAMPLE_INTERVAL])
	print("Каталог результатов: %s" % absolute_output_dir)

	for seed_index in range(DEFAULT_SEEDS.size()):
		var world_seed := DEFAULT_SEEDS[seed_index]
		var seed_result := _run_seed(world_seed, balance_file, diagnostics_file)
		if not bool(seed_result.get("ok", false)):
			failed_runs += 1
			push_error("Seed %d завершился ошибкой: %s" % [world_seed, str(seed_result.get("error", "неизвестная ошибка"))])
			continue
		var fingerprint := str(seed_result.get("fingerprint", ""))
		if seed_index == 0:
			reference_fingerprint = fingerprint
		print("Seed %d завершён · SHA-256: %s" % [world_seed, fingerprint])

	var determinism_ok := true
	if verify_determinism and failed_runs == 0 and not reference_fingerprint.is_empty():
		print("Проверка детерминизма: повторный прогон seed %d…" % DEFAULT_SEEDS[0])
		var repeat_result := _run_seed(DEFAULT_SEEDS[0], null, null)
		if not bool(repeat_result.get("ok", false)):
			determinism_ok = false
			push_error("Повторный прогон seed завершился ошибкой: %s" % str(repeat_result.get("error", "неизвестная ошибка")))
		else:
			determinism_ok = str(repeat_result.get("fingerprint", "")) == reference_fingerprint
		if determinism_ok:
			print("Детерминизм подтверждён: повторный SHA-256 совпадает.")
		else:
			push_error("Детерминизм не подтверждён: SHA-256 двух прогонов одного seed различается.")
	else:
		print("Проверка детерминизма пропущена.")

	balance_file.flush()
	diagnostics_file.flush()
	balance_file.close()
	diagnostics_file.close()
	print("CSV сохранены:")
	print("  %s" % balance_path)
	print("  %s" % diagnostics_path)
	print("Успешных seed: %d/%d" % [DEFAULT_SEEDS.size() - failed_runs, DEFAULT_SEEDS.size()])
	if failed_runs > 0 or not determinism_ok:
		quit(1)
	else:
		quit(0)


func _run_seed(world_seed: int, balance_file: FileAccess, diagnostics_file: FileAccess) -> Dictionary:
	var campaign: Node = CampaignStateScript.new()
	campaign.set("world_size_id", "large")
	campaign.set("difficulty_id", "standard")
	campaign.call("new_campaign", false, world_seed)
	campaign.set("_prevent_save_overwrite", true)

	var observer: Dictionary = LiveWorldSimulatorScript.create_observer_kingdom(campaign)
	LiveWorldSimulatorScript.initialize_diplomacy(campaign, observer)

	var hasher := HashingContext.new()
	var hash_start_error := hasher.start(HASH_ALGORITHM)
	if hash_start_error != OK:
		campaign.free()
		return {"ok": false, "error": "не удалось инициализировать SHA-256"}

	var initial_kingdoms: Array[Dictionary] = LiveWorldSimulatorScript.build_combined_kingdoms(campaign, observer)
	var previous_city_owners := _build_city_owner_map(initial_kingdoms)
	var city_progress: Dictionary = {}
	_update_city_level_tracking(initial_kingdoms, city_progress, 0)
	var elimination_turns: Dictionary = {}
	var war_activity: Dictionary = {}
	var battle_count_window := 0
	var city_transfer_count_window := 0
	var random_event_count_window := 0
	var max_random_eventless_turns := 0

	for simulated_turn in range(1, SIMULATION_TURNS + 1):
		var turn_result: Dictionary = LiveWorldSimulatorScript.advance_turn(campaign, observer)
		if not bool(turn_result.get("success", false)):
			campaign.free()
			return {
				"ok": false,
				"error": str(turn_result.get("message", "симулятор вернул success=false")),
			}

		var observer_value: Variant = turn_result.get("observer_kingdom", {})
		if not observer_value is Dictionary:
			campaign.free()
			return {"ok": false, "error": "симулятор не вернул словарь observer_kingdom"}
		observer = observer_value

		var combined: Array[Dictionary] = LiveWorldSimulatorScript.build_combined_kingdoms(campaign, observer)
		var current_city_owners := _build_city_owner_map(combined)
		var transfers: Array[Vector2i] = _get_city_owner_transfers(previous_city_owners, current_city_owners)
		city_transfer_count_window += transfers.size()
		previous_city_owners = current_city_owners

		var battles_value: Variant = turn_result.get("battles", [])
		var battles: Array = battles_value if battles_value is Array else []
		battle_count_window += battles.size()
		var random_events_value: Variant = turn_result.get("random_events", [])
		var random_events: Array = random_events_value if random_events_value is Array else []
		random_event_count_window += random_events.size()

		_update_elimination_tracking(combined, simulated_turn, elimination_turns)
		_update_city_level_tracking(combined, city_progress, simulated_turn)
		_update_war_activity(
			campaign,
			combined,
			simulated_turn,
			battles,
			transfers,
			war_activity
		)

		var random_state_value: Variant = campaign.get("live_world_random_event_state")
		var random_state: Dictionary = random_state_value if random_state_value is Dictionary else {}
		var eventless_turns := int(random_state.get("events_without_trigger", 0))
		max_random_eventless_turns = maxi(max_random_eventless_turns, eventless_turns)

		var signature_data := {
			"simulated_turn": simulated_turn,
			"world_turn": int(campaign.get("turn_number")),
			"kingdoms": combined,
			"diplomacy_relations": campaign.get("diplomacy_relations"),
			"neutral_locations": campaign.get("neutral_locations"),
			"random_event_state": random_state,
			"last_diplomacy_events": campaign.get("last_diplomacy_events"),
			"last_kingdom_events": campaign.get("last_kingdom_events"),
			"events": turn_result.get("events", []),
			"random_events": random_events,
			"battles": battles,
		}
		var hash_error := hasher.update(_canonical_json(signature_data).to_utf8_buffer())
		if hash_error != OK:
			campaign.free()
			return {"ok": false, "error": "ошибка обновления SHA-256"}

		if simulated_turn % SAMPLE_INTERVAL == 0:
			var world_turn := int(campaign.get("turn_number"))
			if balance_file != null:
				_write_kingdom_snapshot_rows(balance_file, world_seed, simulated_turn, world_turn, combined)
			if diagnostics_file != null:
				var diagnostics := _collect_diagnostics(
					campaign,
					combined,
					world_seed,
					simulated_turn,
					world_turn,
					elimination_turns,
					city_progress,
					war_activity,
					battle_count_window,
					city_transfer_count_window,
					random_event_count_window,
					max_random_eventless_turns
				)
				_write_diagnostics_row(diagnostics_file, diagnostics)
			battle_count_window = 0
			city_transfer_count_window = 0
			random_event_count_window = 0

	if balance_file != null:
		balance_file.flush()
	if diagnostics_file != null:
		diagnostics_file.flush()
	var fingerprint := hasher.finish().hex_encode()
	campaign.free()
	return {"ok": true, "fingerprint": fingerprint}


func _write_kingdom_snapshot_rows(
	file: FileAccess,
	world_seed: int,
	simulated_turn: int,
	world_turn: int,
	kingdoms: Array[Dictionary]
) -> void:
	for kingdom in kingdoms:
		var kingdom_id := int(kingdom.get("id", -1))
		var cities_value: Variant = kingdom.get("cities", [])
		var cities: Array = cities_value if cities_value is Array else []
		var outposts_value: Variant = kingdom.get("outposts", [])
		var outposts: Array = outposts_value if outposts_value is Array else []
		var army_value: Variant = kingdom.get("army", [])
		var army: Array = army_value if army_value is Array else []
		var population := 0
		var treasury := 0
		var garrison_units := 0
		for city_value in cities:
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			population += maxi(0, int(city.get("population", 0)))
			treasury += int(city.get("gold", 0))
			var garrison_value: Variant = city.get("garrison", [])
			if garrison_value is Array:
				garrison_units += _count_dictionary_records(garrison_value)
		for outpost_value in outposts:
			if outpost_value is Dictionary:
				treasury += int(outpost_value.get("gold", 0))
		var army_units := _count_dictionary_records(army)
		var active_armies := 1 if army_units > 0 else 0
		_store_csv_line(file, [
			world_seed,
			simulated_turn,
			world_turn,
			kingdom_id,
			str(kingdom.get("name", "Держава %d" % kingdom_id)),
			kingdom_id == LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID,
			bool(kingdom.get("alive", true)),
			population,
			_count_dictionary_records(cities),
			_count_dictionary_records(outposts),
			_count_dictionary_records(cities) + _count_dictionary_records(outposts),
			active_armies,
			army_units,
			garrison_units,
			treasury,
		])


func _collect_diagnostics(
	campaign: Node,
	kingdoms: Array[Dictionary],
	world_seed: int,
	simulated_turn: int,
	world_turn: int,
	elimination_turns: Dictionary,
	city_progress: Dictionary,
	war_activity: Dictionary,
	battles_last_25: int,
	city_transfers_last_25: int,
	random_events_last_25: int,
	max_random_eventless_turns: int
) -> Dictionary:
	var alive_kingdoms := 0
	var eliminated_kingdoms := 0
	var total_population := 0
	var total_cities := 0
	var total_outposts := 0
	var max_settlements := 0
	var ai_kingdoms_over_settlement_limit := 0
	var ai_kingdoms_at_city_limit := 0
	var total_armies := 0
	var total_army_units := 0
	var total_garrison_units := 0
	var total_treasury := 0
	var max_treasury := 0
	var blocked_war_armies := 0
	var relations_value: Variant = campaign.get("diplomacy_relations")
	var relations: Dictionary = relations_value if relations_value is Dictionary else {}

	for kingdom in kingdoms:
		var kingdom_id := int(kingdom.get("id", -1))
		var is_alive := bool(kingdom.get("alive", true))
		if is_alive:
			alive_kingdoms += 1
		else:
			eliminated_kingdoms += 1
		var cities_value: Variant = kingdom.get("cities", [])
		var cities: Array = cities_value if cities_value is Array else []
		var outposts_value: Variant = kingdom.get("outposts", [])
		var outposts: Array = outposts_value if outposts_value is Array else []
		var army_value: Variant = kingdom.get("army", [])
		var army: Array = army_value if army_value is Array else []
		var kingdom_population := 0
		var kingdom_treasury := 0
		for city_value in cities:
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			kingdom_population += maxi(0, int(city.get("population", 0)))
			kingdom_treasury += int(city.get("gold", 0))
			var garrison_value: Variant = city.get("garrison", [])
			if garrison_value is Array:
				total_garrison_units += _count_dictionary_records(garrison_value)
		for outpost_value in outposts:
			if outpost_value is Dictionary:
				kingdom_treasury += int(outpost_value.get("gold", 0))
		var kingdom_army_units := _count_dictionary_records(army)
		var settlements := _count_dictionary_records(cities) + _count_dictionary_records(outposts)
		if kingdom_army_units > 0:
			total_armies += 1
		total_army_units += kingdom_army_units
		total_population += kingdom_population
		total_cities += _count_dictionary_records(cities)
		total_outposts += _count_dictionary_records(outposts)
		total_treasury += kingdom_treasury
		max_treasury = maxi(max_treasury, kingdom_treasury)
		max_settlements = maxi(max_settlements, settlements)
		if kingdom_id != LiveWorldSimulatorScript.OBSERVER_KINGDOM_ID:
			if settlements > SettlementCatalogScript.MAX_AI_SETTLEMENTS:
				ai_kingdoms_over_settlement_limit += 1
			if _count_dictionary_records(cities) >= SettlementCatalogScript.MAX_AI_CITIES:
				ai_kingdoms_at_city_limit += 1
		var war_target_id := int(kingdom.get("war_target_kingdom_id", -99))
		if is_alive and str(kingdom.get("war_movement_status", "idle")) == "blocked" and int(kingdom.get("war_stall_count", 0)) >= BLOCKED_ARMY_STALL_THRESHOLD and war_target_id >= 0 and war_target_id < kingdoms.size():
			var target_relation := DiplomacyCatalogScript.get_record(relations, kingdom_id, war_target_id)
			if str(target_relation.get("treaty", "peace")) == "war":
				blocked_war_armies += 1

	var early_eliminations := 0
	for elimination_value in elimination_turns.values():
		if int(elimination_value) <= 100:
			early_eliminations += 1

	var war_metrics := _collect_war_metrics(campaign, kingdoms, world_turn, war_activity)
	var random_state_value: Variant = campaign.get("live_world_random_event_state")
	var random_state: Dictionary = random_state_value if random_state_value is Dictionary else {}
	var current_eventless := int(random_state.get("events_without_trigger", 0))
	var stagnant_level_1 := 0
	var stagnant_level_2 := 0
	for progress_value in city_progress.values():
		if not progress_value is Dictionary:
			continue
		var progress: Dictionary = progress_value
		var level := int(progress.get("level", 1))
		var last_level_change := int(progress.get("last_level_change_turn", 0))
		if simulated_turn - last_level_change < CITY_STAGNATION_TURNS:
			continue
		if level == 1:
			stagnant_level_1 += 1
		elif level == 2:
			stagnant_level_2 += 1

	return {
		"seed": world_seed,
		"simulated_turn": simulated_turn,
		"world_turn": world_turn,
		"alive_kingdoms": alive_kingdoms,
		"eliminated_kingdoms": eliminated_kingdoms,
		"early_eliminations": early_eliminations,
		"total_population": total_population,
		"total_cities": total_cities,
		"total_outposts": total_outposts,
		"max_settlements": max_settlements,
		"ai_kingdoms_over_settlement_limit": ai_kingdoms_over_settlement_limit,
		"ai_kingdoms_at_city_limit": ai_kingdoms_at_city_limit,
		"total_armies": total_armies,
		"total_army_units": total_army_units,
		"total_garrison_units": total_garrison_units,
		"total_treasury": total_treasury,
		"max_treasury": max_treasury,
		"active_wars": int(war_metrics.get("active_wars", 0)),
		"wars_100_plus": int(war_metrics.get("wars_100_plus", 0)),
		"wars_180_plus": int(war_metrics.get("wars_180_plus", 0)),
		"stale_wars": int(war_metrics.get("stale_wars", 0)),
		"blocked_war_armies": blocked_war_armies,
		"battles_last_25": battles_last_25,
		"city_transfers_last_25": city_transfers_last_25,
		"random_events_last_25": random_events_last_25,
		"eventless_turns": current_eventless,
		"max_eventless_turns": max_random_eventless_turns,
		"stagnant_level_1": stagnant_level_1,
		"stagnant_level_2": stagnant_level_2,
	}


func _collect_war_metrics(
	campaign: Node,
	kingdoms: Array[Dictionary],
	world_turn: int,
	war_activity: Dictionary
) -> Dictionary:
	var relations_value: Variant = campaign.get("diplomacy_relations")
	var relations: Dictionary = relations_value if relations_value is Dictionary else {}
	var active_wars := 0
	var wars_100_plus := 0
	var wars_180_plus := 0
	var stale_wars := 0
	for first_id in range(kingdoms.size()):
		if not bool(kingdoms[first_id].get("alive", true)):
			continue
		for second_id in range(first_id + 1, kingdoms.size()):
			if not bool(kingdoms[second_id].get("alive", true)):
				continue
			var relation := DiplomacyCatalogScript.get_record(relations, first_id, second_id)
			if str(relation.get("treaty", "peace")) != "war":
				continue
			active_wars += 1
			var started_turn := int(relation.get("war_started_turn", relation.get("last_change_turn", world_turn)))
			var age := maxi(0, world_turn - started_turn)
			if age >= LONG_WAR_TURNS:
				wars_100_plus += 1
			if age >= 180:
				wars_180_plus += 1
			var key := _war_key(first_id, second_id)
			var activity_value: Variant = war_activity.get(key, {})
			if activity_value is Dictionary:
				var last_activity_turn := int(activity_value.get("last_activity_turn", started_turn))
				if age >= LONG_WAR_TURNS and world_turn - last_activity_turn >= WAR_NO_ACTIVITY_TURNS:
					stale_wars += 1
	return {
		"active_wars": active_wars,
		"wars_100_plus": wars_100_plus,
		"wars_180_plus": wars_180_plus,
		"stale_wars": stale_wars,
	}


func _update_war_activity(
	campaign: Node,
	kingdoms: Array[Dictionary],
	turn_number: int,
	battles: Array,
	city_transfers: Array[Vector2i],
	war_activity: Dictionary
) -> void:
	var relations_value: Variant = campaign.get("diplomacy_relations")
	var relations: Dictionary = relations_value if relations_value is Dictionary else {}
	var active_pairs: Dictionary = {}
	for first_id in range(kingdoms.size()):
		if not bool(kingdoms[first_id].get("alive", true)):
			continue
		for second_id in range(first_id + 1, kingdoms.size()):
			if not bool(kingdoms[second_id].get("alive", true)):
				continue
			var relation := DiplomacyCatalogScript.get_record(relations, first_id, second_id)
			if str(relation.get("treaty", "peace")) != "war":
				continue
			var key := _war_key(first_id, second_id)
			active_pairs[key] = Vector2i(first_id, second_id)
			if not war_activity.has(key):
				var started_turn := int(relation.get("war_started_turn", turn_number))
				war_activity[key] = {
					"first_id": first_id,
					"second_id": second_id,
					"started_turn": started_turn,
					"last_activity_turn": started_turn,
				}

	for battle_value in battles:
		if not battle_value is Dictionary:
			continue
		var battle: Dictionary = battle_value
		var attacker_name := str(battle.get("attacker_name", ""))
		var defender_name := str(battle.get("defender_name", ""))
		for key in active_pairs:
			var pair: Vector2i = active_pairs[key]
			var first_name := str(kingdoms[pair.x].get("name", ""))
			var second_name := str(kingdoms[pair.y].get("name", ""))
			var mentions_first := _name_is_in_battle(attacker_name, defender_name, first_name)
			var mentions_second := _name_is_in_battle(attacker_name, defender_name, second_name)
			if mentions_first and mentions_second:
				var activity: Dictionary = war_activity[key]
				activity["last_activity_turn"] = turn_number
				war_activity[key] = activity

	for transfer in city_transfers:
		if transfer.x < 0 or transfer.y < 0 or transfer.x == transfer.y:
			continue
		var key := _war_key(transfer.x, transfer.y)
		if war_activity.has(key):
			var activity: Dictionary = war_activity[key]
			activity["last_activity_turn"] = turn_number
			war_activity[key] = activity

	var obsolete_keys: Array[String] = []
	for key_value in war_activity.keys():
		var key := str(key_value)
		if not active_pairs.has(key):
			obsolete_keys.append(key)
	for key in obsolete_keys:
		war_activity.erase(key)


func _name_is_in_battle(attacker_name: String, defender_name: String, kingdom_name: String) -> bool:
	if kingdom_name.is_empty():
		return false
	return attacker_name == kingdom_name or defender_name == kingdom_name or attacker_name.contains(kingdom_name) or defender_name.contains(kingdom_name)


func _update_city_level_tracking(kingdoms: Array[Dictionary], tracking: Dictionary, turn_number: int) -> void:
	var seen_cells: Dictionary = {}
	for kingdom in kingdoms:
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_value in cities_value:
			if not city_value is Dictionary:
				continue
			var city: Dictionary = city_value
			var cell := WorldGeneratorScript.array_to_cell(city.get("cell", []), INVALID_CELL)
			if cell == INVALID_CELL:
				continue
			var key := _cell_key(cell)
			seen_cells[key] = true
			var level := CityDevelopmentCatalogScript.get_city_level(int(city.get("population", 1)))
			if not tracking.has(key):
				tracking[key] = {
					"level": level,
					"last_level_change_turn": turn_number,
				}
				continue
			var progress_value: Variant = tracking.get(key, {})
			if not progress_value is Dictionary:
				tracking[key] = {"level": level, "last_level_change_turn": turn_number}
				continue
			var progress: Dictionary = progress_value
			if level != int(progress.get("level", level)):
				progress["level"] = level
				progress["last_level_change_turn"] = turn_number
			tracking[key] = progress

	var removed_keys: Array[String] = []
	for key_value in tracking.keys():
		var key := str(key_value)
		if not seen_cells.has(key):
			removed_keys.append(key)
	for key in removed_keys:
		tracking.erase(key)


func _update_elimination_tracking(kingdoms: Array[Dictionary], turn_number: int, tracking: Dictionary) -> void:
	for kingdom in kingdoms:
		var kingdom_id := int(kingdom.get("id", -1))
		if kingdom_id < 0 or bool(kingdom.get("alive", true)):
			continue
		if not tracking.has(kingdom_id):
			tracking[kingdom_id] = turn_number


func _build_city_owner_map(kingdoms: Array[Dictionary]) -> Dictionary:
	var result: Dictionary = {}
	for kingdom in kingdoms:
		var kingdom_id := int(kingdom.get("id", -1))
		var cities_value: Variant = kingdom.get("cities", [])
		if not cities_value is Array:
			continue
		for city_value in cities_value:
			if not city_value is Dictionary:
				continue
			var cell := WorldGeneratorScript.array_to_cell(city_value.get("cell", []), INVALID_CELL)
			if cell == INVALID_CELL:
				continue
			result[_cell_key(cell)] = kingdom_id
	return result


func _get_city_owner_transfers(previous: Dictionary, current: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell_key in current:
		if not previous.has(cell_key):
			continue
		var previous_owner := int(previous[cell_key])
		var current_owner := int(current[cell_key])
		if previous_owner != current_owner:
			result.append(Vector2i(previous_owner, current_owner))
	return result


func _count_dictionary_records(value: Array) -> int:
	var count := 0
	for item in value:
		if item is Dictionary:
			count += 1
	return count


func _war_key(first_id: int, second_id: int) -> String:
	return "%d:%d" % [mini(first_id, second_id), maxi(first_id, second_id)]


func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]


func _resolve_output_directory(value: String) -> String:
	if value.begins_with("user://") or value.begins_with("res://"):
		return ProjectSettings.globalize_path(value).trim_suffix("/")
	if value.is_absolute_path():
		return value.trim_suffix("/")
	return ProjectSettings.globalize_path("res://" + value).trim_suffix("/")


func _get_argument_value(args: PackedStringArray, prefix: String, fallback: String) -> String:
	for argument in args:
		if argument.begins_with(prefix):
			return argument.substr(prefix.length())
	return fallback


func _store_csv_line(file: FileAccess, values: Array) -> void:
	var escaped_values: Array[String] = []
	for value in values:
		var text_value := str(value)
		if text_value.contains(",") or text_value.contains("\"") or text_value.contains("\n") or text_value.contains("\r"):
			text_value = "\"" + text_value.replace("\"", "\"\"") + "\""
		escaped_values.append(text_value)
	file.store_line(",".join(escaped_values))


func _write_diagnostics_row(file: FileAccess, values: Dictionary) -> void:
	_store_csv_line(file, [
		values.get("seed", 0),
		values.get("simulated_turn", 0),
		values.get("world_turn", 0),
		values.get("alive_kingdoms", 0),
		values.get("eliminated_kingdoms", 0),
		values.get("early_eliminations", 0),
		values.get("total_population", 0),
		values.get("total_cities", 0),
		values.get("total_outposts", 0),
		values.get("max_settlements", 0),
		values.get("ai_kingdoms_over_settlement_limit", 0),
		values.get("ai_kingdoms_at_city_limit", 0),
		values.get("total_armies", 0),
		values.get("total_army_units", 0),
		values.get("total_garrison_units", 0),
		values.get("total_treasury", 0),
		values.get("max_treasury", 0),
		values.get("active_wars", 0),
		values.get("wars_100_plus", 0),
		values.get("wars_180_plus", 0),
		values.get("stale_wars", 0),
		values.get("blocked_war_armies", 0),
		values.get("battles_last_25", 0),
		values.get("city_transfers_last_25", 0),
		values.get("random_events_last_25", 0),
		values.get("eventless_turns", 0),
		values.get("max_eventless_turns", 0),
		values.get("stagnant_level_1", 0) + values.get("stagnant_level_2", 0),
		values.get("stagnant_level_1", 0),
		values.get("stagnant_level_2", 0),
	])


func _canonical_json(value: Variant) -> String:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort_custom(func(first: Variant, second: Variant) -> bool:
			return str(first) < str(second)
		)
		var fields: Array[String] = []
		for key in keys:
			fields.append(JSON.stringify(str(key)) + ":" + _canonical_json(value[key]))
		return "{" + ",".join(fields) + "}"
	if value is Array:
		var items: Array[String] = []
		for item in value:
			items.append(_canonical_json(item))
		return "[" + ",".join(items) + "]"
	return JSON.stringify(value)
