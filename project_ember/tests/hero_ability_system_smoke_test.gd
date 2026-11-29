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
    var ally := _unit(arena, 0, BattleUnit.UnitRole.MELEE)
    var enemy := _unit(arena, 1, BattleUnit.UnitRole.MELEE)
    await process_frame
    var hero := {"id":"test_hero", "skills":{"leadership":3,"tactics":2,"might":2}}
    var units: Array = [commander, ally, enemy]
    var system := AbilitySystemScript.new()
    system.begin_battle(hero)
    _check(is_equal_approx(system.resource, 80.0), "resource begins at 80")
    _check(system.can_activate(Catalog.ABILITY_RALLY, commander, units), "Rally is available")
    _check(system.activate(Catalog.ABILITY_RALLY, commander, units), "Rally activates")
    _check(is_equal_approx(system.resource, 50.0), "Rally costs 30")
    _check(system.get_cooldown(Catalog.ABILITY_RALLY) > 0.0, "Rally starts its own cooldown")
    _check(not system.can_activate(Catalog.ABILITY_RALLY, commander, units), "Rally cannot be repeated during cooldown")
    _check(system.activate(Catalog.ABILITY_BREAKTHROUGH, commander, units), "Breakthrough activates independently")
    _check(is_equal_approx(system.resource, 15.0), "Breakthrough costs 35")
    system.tick(40.0, commander)
    _check(is_equal_approx(system.resource, 100.0), "resource regeneration is capped at 100")
    _check(is_equal_approx(system.get_cooldown(Catalog.ABILITY_RALLY), 0.0), "cooldown recovers during battle time")
    var no_hero := AbilitySystemScript.new()
    no_hero.begin_battle({})
    _check(no_hero.resource == 0.0, "army without a hero starts with zero resource")
    _check(not no_hero.activate(Catalog.ABILITY_RALLY, commander, units), "army without a hero cannot activate an ability")
    no_hero.tick(10.0, commander)
    _check(no_hero.resource == 0.0, "army without a hero does not regenerate resource")
    var dead := _unit(arena, 0, BattleUnit.UnitRole.COMMANDER)
    dead.health = 0.0
    var dead_system := AbilitySystemScript.new()
    dead_system.begin_battle(hero)
    var before := dead_system.resource
    _check(not dead_system.can_activate(Catalog.ABILITY_RALLY, dead, units), "dead commander disables ability")
    _check(not dead_system.activate(Catalog.ABILITY_RALLY, dead, units), "dead commander cannot activate ability")
    _check(is_equal_approx(dead_system.resource, before), "dead commander does not spend resource")
    dead_system.tick(5.0, dead)
    _check(is_equal_approx(dead_system.resource, before), "dead commander stops resource regeneration")
    arena.queue_free()
    await process_frame
    if failures > 0:
        print("hero ability system failed: %d" % failures)
    else:
        print("All hero ability system tests passed.")
    quit(1 if failures > 0 else 0)
