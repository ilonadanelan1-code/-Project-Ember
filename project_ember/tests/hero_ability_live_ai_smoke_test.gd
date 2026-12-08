extends SceneTree

const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const Policy = preload("res://scripts/hero_ability_battle_policy.gd")
const AbilitySystemScript = preload("res://scripts/hero_ability_system.gd")
const BattleUnitScript = preload("res://scripts/battle_unit.gd")

var _checks: int = 0
var _failures: int = 0
var _arena: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		push_error("TEST FAILED: " + label)


func _make_unit(team: int, role: int, position_value: Vector3, health_ratio: float = 1.0) -> BattleUnit:
	var unit := BattleUnitScript.new() as BattleUnit
	unit.team = team
	unit.role = role
	unit.position = position_value
	_arena.add_child(unit)
	if health_ratio < 1.0:
		unit.health = unit.max_health * health_ratio
		unit.call("_update_health_bar")
	return unit


func _make_system(skills: Dictionary) -> HeroAbilitySystem:
	var system := AbilitySystemScript.new() as HeroAbilitySystem
	system.begin_battle({"id":"live-ai-test", "skills":skills})
	return system


func _choose(commander: BattleUnit, system: HeroAbilitySystem) -> String:
	var own: Array = []
	var enemies: Array = []
	for node in _arena.get_children():
		if not node is BattleUnit or node.health <= 0.0:
			continue
		if node.team == commander.team:
			own.append(node)
		else:
			enemies.append(node)
	return Policy.choose_live_activation(commander, system, own, enemies)


func _clear_arena() -> void:
	for child in _arena.get_children():
		child.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	var settings_node := root.get_node_or_null("GameSettings")
	var original_enabled := bool(settings_node.get("hero_abilities_enabled")) if is_instance_valid(settings_node) else false
	var original_project_gate := bool(ProjectSettings.get_setting(Catalog.FEATURE_SETTING, false))
	if is_instance_valid(settings_node):
		settings_node.call("set_hero_abilities_enabled", true)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, true)

	# Fresh kingdom rulers are stored with zero skill ranks. The live AI gets a
	# battle-only unlock curve, while persistent campaign data stays untouched.
	var fresh_enemy_record := {"skills":{"leadership":0,"tactics":0,"might":0}}
	var opening_profile := Policy.build_enemy_battle_hero_record(fresh_enemy_record, 1)
	var middle_profile := Policy.build_enemy_battle_hero_record(fresh_enemy_record, 16)
	var late_profile := Policy.build_enemy_battle_hero_record(fresh_enemy_record, 31)
	var opening_skills: Dictionary = opening_profile.get("skills", {})
	var middle_skills: Dictionary = middle_profile.get("skills", {})
	var late_skills: Dictionary = late_profile.get("skills", {})
	_check(
		Catalog.is_unlocked(opening_skills, Catalog.ABILITY_RALLY)
		and not Catalog.is_unlocked(opening_skills, Catalog.ABILITY_BREAKTHROUGH)
		and not Catalog.is_unlocked(opening_skills, Catalog.ABILITY_FEAR)
		and not Catalog.is_unlocked(opening_skills, Catalog.ABILITY_HEAL),
		"fresh enemy commander unlocks Rally from the first campaign turn"
	)
	_check(
		Catalog.is_unlocked(middle_skills, Catalog.ABILITY_RALLY)
		and Catalog.is_unlocked(middle_skills, Catalog.ABILITY_BREAKTHROUGH)
		and Catalog.is_unlocked(middle_skills, Catalog.ABILITY_FEAR)
		and not Catalog.is_unlocked(middle_skills, Catalog.ABILITY_HEAL),
		"enemy commander unlocks Breakthrough and Fear after turn 15"
	)
	_check(
		Catalog.get_unlocked_ids(late_profile).size() == Catalog.get_ability_ids().size(),
		"enemy commander unlocks all four abilities after turn 30"
	)
	_check(
		int(fresh_enemy_record["skills"]["leadership"]) == 0
		and int(fresh_enemy_record["skills"]["tactics"]) == 0
		and int(fresh_enemy_record["skills"]["might"]) == 0,
		"battle-only enemy skill progression does not mutate the campaign hero record"
	)
	var trained_profile := Policy.build_enemy_battle_hero_record(
		{"skills":{"leadership":4,"tactics":3,"might":2}},
		1
	)
	_check(
		int(trained_profile["skills"]["leadership"]) == 4
		and int(trained_profile["skills"]["tactics"]) == 3
		and int(trained_profile["skills"]["might"]) == 2,
		"existing enemy skill ranks are preserved by the battle-only profile"
	)

	_arena = Node3D.new()
	_arena.name = "LiveCommanderAbilityAITestArena"
	root.add_child(_arena)

	# Rally: leadership commander, three nearby allies, and at least two line
	# units already in contact. The AI should not spend this before engagement.
	var rally_commander := _make_unit(1, BattleUnitScript.UnitRole.COMMANDER, Vector3.ZERO)
	var rally_a := _make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(1.0, 0.0, 0.0))
	var rally_b := _make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(2.0, 0.0, 0.0))
	_make_unit(1, BattleUnitScript.UnitRole.RANGED, Vector3(0.0, 0.0, 2.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(3.0, 0.0, 0.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(4.0, 0.0, 1.0))
	await process_frame
	var rally_system := _make_system(opening_skills)
	_check(_choose(rally_commander, rally_system) == Catalog.ABILITY_RALLY, "live AI selects Rally only after its allied front engages")
	var rally_units: Array = _arena.get_children()
	_check(rally_system.activate(Catalog.ABILITY_RALLY, rally_commander, rally_units), "selected Rally is accepted by the same live ability system")
	await _clear_arena()

	# Fear: might-trained commander waits until at least three enemy units are
	# pressing friendly troops. Rally is locked for this profile.
	var fear_commander := _make_unit(1, BattleUnitScript.UnitRole.COMMANDER, Vector3.ZERO)
	_make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(1.0, 0.0, 0.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(2.0, 0.0, 0.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(3.0, 0.0, 1.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(4.0, 0.0, -1.0))
	await process_frame
	var fear_system := _make_system({"might":2})
	_check(_choose(fear_commander, fear_system) == Catalog.ABILITY_FEAR, "live AI chooses Fear when three or more enemies pressure the front")
	await _clear_arena()

	# Breakthrough: tactics-trained commander waits until two friendly line
	# units reach contact. Fear and Rally are locked in this loadout.
	var breakthrough_commander := _make_unit(1, BattleUnitScript.UnitRole.COMMANDER, Vector3.ZERO)
	_make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(1.0, 0.0, 0.0))
	_make_unit(1, BattleUnitScript.UnitRole.CAVALRY, Vector3(1.0, 0.0, 2.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(2.0, 0.0, 0.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(2.0, 0.0, 2.0))
	await process_frame
	var breakthrough_system := _make_system({"tactics":2})
	_check(_choose(breakthrough_commander, breakthrough_system) == Catalog.ABILITY_BREAKTHROUGH, "live AI chooses Breakthrough when two friendly combatants are engaged")
	await _clear_arena()

	# Heal: the profile unlocks only Leadership abilities. Two wounded allies
	# with meaningful aggregate missing health trigger the one-use heal.
	var heal_commander := _make_unit(1, BattleUnitScript.UnitRole.COMMANDER, Vector3.ZERO, 0.70)
	var heal_a := _make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(2.0, 0.0, 0.0), 0.50)
	var heal_b := _make_unit(1, BattleUnitScript.UnitRole.SPEAR, Vector3(3.0, 0.0, 0.0), 0.60)
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(18.0, 0.0, 0.0))
	await process_frame
	var heal_system := _make_system({"leadership":3})
	_check(heal_a.health < heal_a.max_health and heal_b.health < heal_b.max_health, "Heal test fixture applies the intended missing health before activation")
	_check(_choose(heal_commander, heal_system) == Catalog.ABILITY_HEAL, "live AI saves Army Heal until at least two allies are meaningfully wounded")
	var all_heal_units: Array = _arena.get_children()
	var health_before := heal_a.health + heal_b.health + heal_commander.health
	_check(heal_system.activate(Catalog.ABILITY_HEAL, heal_commander, all_heal_units), "AI-selected Army Heal activates through the shared system")
	_check(heal_a.health + heal_b.health + heal_commander.health > health_before, "AI-selected Army Heal restores commander and troop health")
	await _clear_arena()

	# Untrained or feature-disabled systems never issue an ability command.
	var no_skill_commander := _make_unit(1, BattleUnitScript.UnitRole.COMMANDER, Vector3.ZERO)
	_make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(1.0, 0.0, 0.0))
	_make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(2.0, 0.0, 0.0))
	_make_unit(1, BattleUnitScript.UnitRole.MELEE, Vector3(3.0, 0.0, 0.0))
	_make_unit(0, BattleUnitScript.UnitRole.MELEE, Vector3(4.0, 0.0, 0.0))
	await process_frame
	var no_skill_system := _make_system({})
	_check(_choose(no_skill_commander, no_skill_system).is_empty(), "live AI respects hero skill unlock requirements")
	if is_instance_valid(settings_node):
		settings_node.call("set_hero_abilities_enabled", original_enabled)
	ProjectSettings.set_setting(Catalog.FEATURE_SETTING, original_project_gate)
	if is_instance_valid(_arena):
		_arena.queue_free()
	await process_frame
	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager != null:
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout
	if _failures == 0:
		print("All %d live commander ability AI checks passed." % _checks)
	else:
		push_error("Live commander ability AI test failed: %d/%d" % [_failures, _checks])
	quit(1 if _failures > 0 else 0)
