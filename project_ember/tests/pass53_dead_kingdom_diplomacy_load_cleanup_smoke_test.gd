extends SceneTree

const World = preload("res://scripts/world_generator.gd")
const KingdomAI = preload("res://scripts/kingdom_ai.gd")
const Diplomacy = preload("res://scripts/diplomacy_catalog.gd")
const CampaignState = preload("res://scripts/campaign_state.gd")

const TEST_SEED := 530053
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("TEST FAILED: " + label)

func _run() -> void:
	World.set_active_world_radius(World.WORLD_RADIUS)
	var kingdoms: Array[Dictionary] = KingdomAI.create_initial_kingdoms(TEST_SEED, "standard")
	var dead_id := 1
	var dead: Dictionary = kingdoms[dead_id]
	dead["alive"] = false
	dead["cities"] = []
	kingdoms[dead_id] = dead
	var relations := Diplomacy.create_initial_relations(kingdoms.size(), TEST_SEED, kingdoms, {})
	Diplomacy.set_treaty(relations, 0, dead_id, "war", 12)
	Diplomacy.set_treaty(relations, dead_id, 2, "alliance", 12)
	Diplomacy.set_treaty(relations, 3, 4, "alliance", 12)
	var pair_03 := Diplomacy.get_record(relations, 3, 4)
	pair_03["containment_coalition"] = {"target_id": 4, "joined_turn": 9, "score": 80, "ally_ids": [dead_id, 0, 2]}
	Diplomacy.set_record(relations, 3, 4, pair_03)
	var pair_02 := Diplomacy.get_record(relations, 0, dead_id)
	pair_02["war_initiator_id"] = 0
	pair_02["war_target_id"] = dead_id
	pair_02["casus_belli"] = [{"claimant_id": 0, "target_id": dead_id, "cause": "border_incursion", "created_turn": 10, "expires_turn": 99}]
	Diplomacy.set_record(relations, 0, dead_id, pair_02)

	# Mirror CampaignState.load_campaign(): persisted relation records are first
	# shape-normalized, then cross-references are reconciled against realm life state.
	relations = Diplomacy.normalize_relations(relations, kingdoms.size(), TEST_SEED, kingdoms, {})
	var empty_remaps: Array[Dictionary] = []
	for index in range(kingdoms.size()):
		empty_remaps.append({})
	KingdomAI.normalize_loaded_kingdom_references(
		kingdoms, Vector2i(9999, 9999), [], {}, empty_remaps, relations, []
	)
	var dead_record := Diplomacy.get_record(relations, 0, dead_id)
	_check(str(dead_record.get("treaty", "peace")) == "peace", "loaded dead realm no longer retains an active war")
	_check(int(dead_record.get("war_initiator_id", -99)) == -99 and int(dead_record.get("war_target_id", -99)) == -99, "loaded dead realm is removed from war initiator/target metadata")
	_check((dead_record.get("casus_belli", []) as Array).is_empty(), "loaded dead realm is removed from casus belli")
	_check(str(Diplomacy.get_record(relations, dead_id, 2).get("treaty", "peace")) == "peace", "loaded dead realm no longer retains an alliance")
	var surviving_pair := Diplomacy.get_record(relations, 3, 4)
	var coalition: Dictionary = surviving_pair.get("containment_coalition", {})
	var allies: Array = coalition.get("ally_ids", [])
	_check(not allies.has(dead_id), "loaded dead realm is removed from surviving coalition ally list")
	_check(allies.has(0) and allies.has(2), "unrelated living coalition allies remain intact")
	_check(str(surviving_pair.get("treaty", "peace")) == "alliance", "unrelated living alliance remains intact")

	var campaign := CampaignState.new()
	campaign.kingdoms = kingdoms.duplicate(true)
	campaign.pending_diplomacy_offers = [
		{"kingdom_id": dead_id, "action": "offer_alliance"},
		{"kingdom_id": 0, "action": "call_to_war", "enemy_kingdom_id": dead_id},
		{"kingdom_id": 0, "action": "offer_trade"},
	]
	campaign._cleanup_pending_offers_for_eliminated_kingdoms()
	_check(campaign.pending_diplomacy_offers.size() == 1, "offers from or targeting eliminated realms are removed on load")
	_check(str(campaign.pending_diplomacy_offers[0].get("action", "")) == "offer_trade", "unrelated pending diplomacy offer remains available")
	campaign.free()
	print("Pass53 dead kingdom diplomacy load cleanup: %d PASS / %d FAIL" % [checks - failures, failures])
	quit(0 if failures == 0 else 1)
