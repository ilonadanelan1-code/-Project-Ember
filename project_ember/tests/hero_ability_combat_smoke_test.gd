extends SceneTree

const Catalog = preload("res://scripts/hero_ability_catalog.gd")
const AbilitySystemScript = preload("res://scripts/hero_ability_system.gd")
const UnitScript = preload("res://scripts/battle_unit.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    if ok:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("TEST FAILED: " + label)

func _unit(parent: Node, team: int, role: int) -> BattleUnit:
    var unit := UnitScript.new() as BattleUnit
    unit.team = team
    unit.role = role
    parent.add_child(unit)
    return unit

func _system(hero: Dictionary) -> HeroAbilitySystem:
    var system := AbilitySystemScript.new() as HeroAbilitySystem
    system.begin_battle(hero)
    return system

func _run() -> void:
    var test_settings := ConfigFile.new()
    test_settings.set_value("gameplay", "hero_abilities_enabled_v2", true)
    test_settings.save("user://settings.cfg")
    var main_tree := Engine.get_main_loop() as SceneTree
    var settings_node := main_tree.root.get_node_or_null("GameSettings") if is_instance_valid(main_tree) else null
    if is_instance_valid(settings_node):
        settings_node.call("set_hero_abilities_enabled", true)
    ProjectSettings.set_setting(Catalog.FEATURE_SETTING, true)
    var arena := Node3D.new()
    root.add_child(arena)
    var commander := _unit(arena, 0, BattleUnit.UnitRole.COMMANDER)
    var infantry := _unit(arena, 0, BattleUnit.UnitRole.MELEE)
    var spear := _unit(arena, 0, BattleUnit.UnitRole.SPEAR)
    var cavalry := _unit(arena, 0, BattleUnit.UnitRole.CAVALRY)
    var enemy := _unit(arena, 1, BattleUnit.UnitRole.MELEE)
    var downed := _unit(arena, 0, BattleUnit.UnitRole.MELEE)
    await process_frame
    infantry.health = infantry.max_health * 0.5
    spear.health = spear.max_health * 0.5
    cavalry.health = cavalry.max_health * 0.5
    downed.health = 0.0
    var hero := {"id":"combat_test", "skills":{"leadership":3,"tactics":2,"might":2}}
    var units: Array = [commander, infantry, spear, cavalry, enemy, downed]

    var rally := _system(hero)
    _check(rally.activate(Catalog.ABILITY_RALLY, commander, units), "Rally can be applied")
    _check(infantry.hero_ability_effects.has(Catalog.ABILITY_RALLY), "Rally installs a timed allied effect")
    _check(is_equal_approx(infantry.get_hero_ability_multiplier("damage_multiplier"), 1.25), "Rally increases damage by 25 percent")
    _check(is_equal_approx(infantry.get_hero_ability_multiplier("attack_speed_multiplier"), 1.20), "Rally increases attack tempo by 20 percent")
    infantry.tick_hero_ability_effects(6.0)
    _check(not infantry.hero_ability_effects.has(Catalog.ABILITY_RALLY), "Rally timed effect expires")

    var breakthrough := _system(hero)
    _check(breakthrough.activate(Catalog.ABILITY_BREAKTHROUGH, commander, units), "Breakthrough can be applied")
    _check(infantry.hero_ability_effects.has(Catalog.ABILITY_BREAKTHROUGH) and cavalry.hero_ability_effects.has(Catalog.ABILITY_BREAKTHROUGH), "Breakthrough affects infantry and cavalry")
    _check(is_equal_approx(cavalry.get_hero_ability_multiplier("move_speed_multiplier"), 1.25), "Breakthrough increases movement by 25 percent")
    _check(is_equal_approx(infantry.get_hero_ability_multiplier("damage_multiplier"), 1.25), "Breakthrough increases infantry damage by 25 percent")

    var fear := _system(hero)
    _check(fear.activate(Catalog.ABILITY_FEAR, commander, units), "Fear can be applied")
    _check(enemy.hero_ability_effects.has(Catalog.ABILITY_FEAR), "Fear adds an enemy debuff")
    _check(is_equal_approx(enemy.get_hero_ability_multiplier("move_speed_multiplier"), 0.75), "Fear slows enemy movement by 25 percent")
    _check(is_equal_approx(enemy.get_hero_ability_multiplier("attack_speed_multiplier"), 0.80), "Fear slows enemy attack tempo by 20 percent")

    var heal := _system(hero)
    var health_before := infantry.health
    _check(heal.activate(Catalog.ABILITY_HEAL, commander, units), "Army Heal can be applied")
    _check(infantry.health > health_before, "Army Heal restores health to living allies")
    _check(downed.health == 0.0, "Army Heal never revives a defeated unit")
    _check(not heal.can_activate(Catalog.ABILITY_HEAL, commander, units), "Army Heal cannot be used a second time in one battle")
    arena.queue_free()
    await process_frame
    if failures > 0:
        print("hero ability combat failed: %d" % failures)
    else:
        print("All hero ability combat tests passed.")
    quit(1 if failures > 0 else 0)
