extends Node

const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const AbilitySystemScript = preload("res://scripts/hero_ability_system.gd")
const CombatScene = preload("res://scenes/combat_test.tscn")
var checks := 0
var failures := 0

func _ready() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    checks += 1
    if ok:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("TEST FAILED: " + label)

func _run() -> void:
    ProjectSettings.set_setting(Catalog.FEATURE_SETTING, false)
    _check(not Catalog.is_feature_enabled(), "feature flag is false")
    var campaign: Node = get_tree().root.get_node("CampaignState")
    campaign.call("new_campaign", false, 20261129)
    var combat := CombatScene.instantiate()
    get_tree().root.add_child(combat)
    await get_tree().process_frame
    _check(combat.get("_ability_dock") == null, "feature-off battle creates no ability dock or buttons")
    _check(combat.get("_hero_ability_system") == null, "feature-off battle creates no ability-system instance")
    var commander := combat.call("_get_commander", 0) as BattleUnit
    var ally: BattleUnit
    for node in get_tree().get_nodes_in_group("battle_units"):
        if node is BattleUnit and node.team == 0 and node.role != BattleUnit.UnitRole.COMMANDER and node.health > 0.0:
            ally = node
            break
    _check(is_instance_valid(commander) and commander.health > 0.0, "test battle has a living commander")
    _check(is_instance_valid(ally), "test battle has a living ally")
    if is_instance_valid(commander) and is_instance_valid(ally):
        ally.health = ally.max_health * 0.5
        ally.call("_update_health_bar")
        var before := ally.health
        combat.call("_activate_commander_rally")
        _check(commander.rally_cooldown_timer > 0.0, "feature-off Rally retains the legacy cooldown")
        _check(ally.rally_timer > 0.0 and ally.rally_damage_bonus >= 0.12 and ally.rally_speed_bonus >= 0.08, "feature-off Rally retains legacy combat bonuses")
        _check(ally.health > before, "feature-off Rally retains legacy healing pulse")
        _check(ally.hero_ability_effects.is_empty(), "legacy Rally does not use B1 effect modifiers")
        _check(is_equal_approx(ally.get_hero_ability_multiplier("damage_multiplier"), 1.0) and is_equal_approx(ally.get_hero_ability_multiplier("attack_speed_multiplier"), 1.0) and is_equal_approx(ally.get_hero_ability_multiplier("move_speed_multiplier"), 1.0), "feature-off combat multipliers remain neutral as in v0.42-rc3")
    var system := AbilitySystemScript.new()
    system.begin_battle({"id":"hero", "skills":{"leadership":3,"tactics":2,"might":2}})
    var resource_before := system.resource
    _check(not system.can_activate(Catalog.ABILITY_RALLY, commander, get_tree().get_nodes_in_group("battle_units")), "feature-off system rejects activation")
    _check(not system.activate(Catalog.ABILITY_RALLY, commander, get_tree().get_nodes_in_group("battle_units")), "feature-off activation returns false")
    _check(is_equal_approx(system.resource, resource_before), "feature-off activation spends no resource")
    system.tick(10.0, commander)
    _check(is_equal_approx(system.resource, resource_before), "feature-off system does not regenerate resource")
    var strategy_source := FileAccess.get_file_as_string("res://scripts/strategy_map.gd")
    _check(strategy_source.contains("_hero_ability_summary_container.visible = HeroAbilityCatalogScript.is_feature_enabled()"), "strategic ability overview is also hidden by this flag")
    combat.queue_free()
    await get_tree().process_frame
    if failures > 0:
        print("hero ability feature flag failed: %d" % failures)
    else:
        print("All hero ability feature flag tests passed.")
    get_tree().quit(1 if failures > 0 else 0)
