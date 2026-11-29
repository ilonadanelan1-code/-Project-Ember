extends SceneTree

const Catalog = preload("res://scripts/hero_ability_catalog.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    if ok:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("TEST FAILED: " + label)

func _run() -> void:
    ProjectSettings.set_setting(Catalog.FEATURE_SETTING, false)
    _check(not Catalog.is_feature_enabled(), "feature flag is disabled by default")
    var ids := Catalog.get_ability_ids()
    _check(ids.size() == 4, "catalog has four abilities")
    _check(Catalog.RALLY_COST == 30 and Catalog.BREAKTHROUGH_COST == 35 and Catalog.FEAR_COST == 40 and Catalog.HEAL_COST == 50, "ability costs are distinct")
    _check(Catalog.RESOURCE_INITIAL == 80.0 and Catalog.RESOURCE_MAX == 100.0 and Catalog.RESOURCE_REGEN_PER_SECOND == 3.0, "resource constants match B1 tuning")
    for ability_id in ids:
        var data := Catalog.get_data(ability_id)
        _check(not data.is_empty(), "%s has data" % ability_id)
        _check(float(data.get("cooldown", 0.0)) >= 10.0 and float(data.get("cooldown", 0.0)) <= 20.0, "%s cooldown is 10–20 seconds" % ability_id)
        _check(not str(data.get("short_name", "")).contains("\n"), "%s has a single-line HUD caption" % ability_id)
    _check(Catalog.is_unlocked({"leadership": 1}, Catalog.ABILITY_RALLY), "Leadership I unlocks Rally")
    _check(Catalog.is_unlocked({"leadership": 3}, Catalog.ABILITY_HEAL), "Leadership III unlocks Heal")
    _check(Catalog.is_unlocked({"tactics": 2}, Catalog.ABILITY_BREAKTHROUGH), "Tactics II unlocks Breakthrough")
    _check(Catalog.is_unlocked({"might": 2}, Catalog.ABILITY_FEAR), "Might II unlocks Fear")
    _check(Catalog.get_unlocked_ids({}).is_empty(), "unranked hero unlocks no abilities")
    if failures > 0:
        print("hero ability catalog failed: %d" % failures)
    else:
        print("All hero ability catalog tests passed.")
    quit(1 if failures > 0 else 0)
