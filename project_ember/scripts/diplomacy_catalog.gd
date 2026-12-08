extends RefCounted
class_name EmberDiplomacyCatalog

const World = preload("res://scripts/world_generator.gd")
const FactionCatalog = preload("res://scripts/faction_catalog.gd")
const SaveDataValidatorScript = preload("res://scripts/save_data_validator.gd")

## Lightweight, deterministic diplomacy rules for the single-player campaign.
## Pair records are stored under canonical "lower_id:higher_id" keys;
## player id is -1 and AI kingdoms keep their existing 0..8 IDs.

const PLAYER_ID := -1
const RELATION_MIN := -100
const RELATION_MAX := 100
const TRADE_DURATION := 6
const ALLIANCE_DURATION := 8
const TRIBUTE_DURATION := 5
const VASSAL_DURATION := 10
const TRUCE_DURATION := 4
const FORCE_TRUCE_WAR_EXHAUSTION := 100
const FORCE_TRUCE_MAX_WAR_DURATION_TURNS := 240
const FORCE_TRUCE_RELATION_BONUS := 8
const OFFER_LIFETIME := 3
const WAR_CALL_RESPONSE_TURNS := 3
const WAR_CALL_COOLDOWN := 6
const WAR_CALL_REFUSAL_PENALTY := 12
const MAX_PENDING_OFFERS := 4
const CASUS_BELLI_LIFETIME := 8
const CASUS_BELLI_CAUSES := ["border_encroachment", "outpost_encroachment", "ally_attacked", "treaty_breach", "victory_race", "affinity_improvement"]
const BORDER_TENSION_DISTANCE := 4
const BORDER_TENSION_INTERVAL := 5
# Autonomous Live World states compete across broad strategic regions. The
# normal human campaign keeps its original local border-tension rules.
const AUTONOMOUS_RIVALRY_DISTANCE := 58
const AUTONOMOUS_RIVALRY_CLAIM_RELATION := -30
const AUTONOMOUS_WAR_DECLARE_RELATION := -48
const AUTONOMOUS_RIVALRY_INTERVAL := 4
const AUTONOMOUS_WAR_EXHAUSTION_PER_TURN := 1
const AUTONOMOUS_WAR_MIN_DISTANCE_MULTIPLIER := 3
const AUTONOMOUS_WAR_MIN_DURATION_MIN := 48
const AUTONOMOUS_WAR_MIN_DURATION_MAX := 180
const TREATIES := ["peace", "war", "trade", "alliance", "tribute", "vassal"]
const ALIGNMENTS := ["good", "neutral", "evil"]
const AFFINITY_IDS := ["order", "chaos", "nature", "astral", "shadow", "materium"]
const PERSONALITY_IDS := ["aggressor", "merchant", "isolationist", "honorable", "expansionist"]
const PROFILE_VERSION := 1
const COMMON_ENEMY_OPINION_BONUS := 3
const MAX_COMMON_ENEMY_BONUS := 6
const COMMON_ALLY_OPINION_BONUS := 2
const MAX_COMMON_ALLY_BONUS := 4
const MAX_RELATIONSHIP_HISTORY := 12
const GIFT_COOLDOWN_TURNS := 6
const MAX_GIFT_RELATION_GAIN := 24
const AI_GIFT_COOLDOWN_TURNS := 12
const MAX_AI_GIFT_RELATION_GAIN := 18
const AI_GIFT_GOLD := 20
const GIFT_ACTIONS := {
	"send_gift_small": {"cost": 25, "relation": 4, "name": "Небольшой подарок"},
	"send_gift_medium": {"cost": 50, "relation": 8, "name": "Щедрый подарок"},
	"send_gift_large": {"cost": 90, "relation": 12, "name": "Королевский дар"},
}

const PERSONALITIES := {
	"aggressor": {
		"name": "Завоеватель",
		"description": "Ценит силу, чаще угрожает войной и неохотно вступает в союзы.",
		"trade": -8, "alliance": -12, "peace": -3, "tribute": 4, "vassal": 8,
		"peace_drift": -2,
		"likes": ["evil", "chaos", "aggressor", "expansionist", "strong"],
		"dislikes": ["good", "order", "honorable", "merchant"],
	},
	"merchant": {
		"name": "Торговец",
		"description": "Предпочитает торговые договоры, стабильность и взаимную выгоду.",
		"trade": 20, "alliance": 8, "peace": 8, "tribute": -8, "vassal": -15,
		"peace_drift": 1,
		"likes": ["neutral", "materium", "merchant", "honorable", "trade_focused"],
		"dislikes": ["aggressor", "chaos", "war_focused"],
	},
	"isolationist": {
		"name": "Изоляционист",
		"description": "Держится в стороне, редко предлагает союзы и ценит собственные границы.",
		"trade": -5, "alliance": -18, "peace": 2, "tribute": -4, "vassal": -12,
		"peace_drift": 0,
		"likes": ["neutral", "nature", "shadow", "isolationist"],
		"dislikes": ["expansionist", "aggressor", "war_focused"],
	},
	"honorable": {
		"name": "Хранитель клятв",
		"description": "Уважает договоры, надёжных соседей и мирные соглашения.",
		"trade": 8, "alliance": 18, "peace": 15, "tribute": -10, "vassal": -18,
		"peace_drift": 1,
		"likes": ["good", "order", "honorable", "nature", "keeps_treaties"],
		"dislikes": ["evil", "aggressor", "chaos", "breaks_treaties"],
	},
	"expansionist": {
		"name": "Покоритель рубежей",
		"description": "Стремится расширять влияние, но уважает явное военное превосходство.",
		"trade": 0, "alliance": -4, "peace": -5, "tribute": 8, "vassal": 12,
		"peace_drift": -1,
		"likes": ["nature", "chaos", "expansionist", "strong"],
		"dislikes": ["isolationist", "honorable", "blocks_expansion"],
	},
}


static func pair_key(first_id: int, second_id: int) -> String:
	var low_id := mini(first_id, second_id)
	var high_id := maxi(first_id, second_id)
	return "%d:%d" % [low_id, high_id]


static func personality_id_for_kingdom(kingdom_id: int) -> String:
	var order := ["aggressor", "merchant", "isolationist", "honorable", "expansionist", "merchant", "honorable", "aggressor", "isolationist"]
	return str(order[posmod(kingdom_id, order.size())])


static func get_personality(kingdom_id: int) -> Dictionary:
	var value: Variant = PERSONALITIES.get(personality_id_for_kingdom(kingdom_id), {})
	return value.duplicate(true) if value is Dictionary else {}


static func get_personality_name(kingdom_id: int) -> String:
	return str(get_personality(kingdom_id).get("name", "Неизвестный характер"))


static func create_leader_profile(
		leader_id: int,
		faction_value: Variant,
		military_doctrine: int,
		world_seed: int
) -> Dictionary:
	var faction := FactionCatalog.normalize_selection(faction_value)
	var people_id := str(faction.get("people_id", FactionCatalog.LEGACY_ID))
	var culture_id := str(faction.get("culture_id", FactionCatalog.LEGACY_ID))
	var trait_value: Variant = faction.get("trait_ids", [])
	var traits: Array = trait_value if trait_value is Array else []
	var doctrine := clampi(military_doctrine, 0, 3)
	var token := "%d:%d:%s:%s" % [world_seed, leader_id, people_id, culture_id]

	var affinities := {
		"order": 0,
		"chaos": 0,
		"nature": 0,
		"astral": 0,
		"shadow": 0,
		"materium": 0,
	}
	match people_id:
		"riverfolk":
			affinities["nature"] += 1
		"stoneborn":
			affinities["materium"] += 2
			affinities["order"] += 1
		"steppe_clans":
			affinities["chaos"] += 2
		"woodland_kin":
			affinities["nature"] += 1
			affinities["shadow"] += 1
	match culture_id:
		"agrarian":
			affinities["nature"] += 2
		"mercantile":
			affinities["materium"] += 2
		"artisan":
			affinities["materium"] += 2
		"warrior":
			affinities["order"] += 1
			affinities["chaos"] += 1
	match doctrine:
		0:
			affinities["order"] += 1
		1:
			affinities["nature"] += 1
		2:
			affinities["astral"] += 1
		3:
			affinities["chaos"] += 1
	for trait_value_item in traits:
		match str(trait_value_item):
			"disciplined", "veteran_cadre":
				affinities["order"] += 1
			"frontier_guides", "public_granaries":
				affinities["nature"] += 1
			"provincial_charters", "guild_charters":
				affinities["materium"] += 1

	var first_bonus: String = str(AFFINITY_IDS[posmod((token + ":affinity_a").hash(), AFFINITY_IDS.size())])
	var second_bonus: String = str(AFFINITY_IDS[posmod((token + ":affinity_b").hash(), AFFINITY_IDS.size())])
	affinities[first_bonus] += 1
	if second_bonus != first_bonus:
		affinities[second_bonus] += 1

	var alignment_roll := posmod((token + ":alignment").hash(), 9) - 4
	if culture_id == "agrarian" or traits.has("public_granaries"):
		alignment_roll += 1
	if culture_id == "warrior":
		alignment_roll -= 1
	var alignment := "neutral"
	if alignment_roll >= 3:
		alignment = "good"
	elif alignment_roll <= -3:
		alignment = "evil"

	var personality_id := _choose_personality(alignment, affinities, culture_id, traits, doctrine, token)
	var personality: Dictionary = PERSONALITIES[personality_id]
	return {
		"profile_version": PROFILE_VERSION,
		"leader_id": leader_id,
		"alignment": alignment,
		"affinities": affinities,
		"personality_id": personality_id,
		"likes": personality.get("likes", []).duplicate(),
		"dislikes": personality.get("dislikes", []).duplicate(),
	}


static func normalize_leader_profile(
		raw_value: Variant,
		leader_id: int,
		faction_value: Variant,
		military_doctrine: int,
		world_seed: int
) -> Dictionary:
	var generated := create_leader_profile(leader_id, faction_value, military_doctrine, world_seed)
	if not raw_value is Dictionary:
		return generated
	var raw: Dictionary = raw_value
	if str(raw.get("alignment", "")) in ALIGNMENTS:
		generated["alignment"] = str(raw.get("alignment", generated["alignment"]))
	var raw_affinities: Variant = raw.get("affinities", {})
	if raw_affinities is Dictionary:
		var normalized_affinities: Dictionary = generated["affinities"].duplicate(true)
		for affinity_id in AFFINITY_IDS:
			if raw_affinities.has(affinity_id):
				normalized_affinities[affinity_id] = clampi(int(raw_affinities.get(affinity_id, 0)), 0, 8)
		generated["affinities"] = normalized_affinities
	var personality_id := str(raw.get("personality_id", generated["personality_id"]))
	if PERSONALITY_IDS.has(personality_id):
		generated["personality_id"] = personality_id
	var personality: Dictionary = PERSONALITIES[str(generated["personality_id"])]
	generated["likes"] = _normalize_preference_tags(raw.get("likes", personality.get("likes", [])), personality.get("likes", []))
	generated["dislikes"] = _normalize_preference_tags(raw.get("dislikes", personality.get("dislikes", [])), personality.get("dislikes", []))
	generated["profile_version"] = PROFILE_VERSION
	generated["leader_id"] = leader_id
	return generated


static func get_personality_for_profile(profile: Dictionary) -> Dictionary:
	var personality_id := str(profile.get("personality_id", ""))
	var value: Variant = PERSONALITIES.get(personality_id, {})
	return value.duplicate(true) if value is Dictionary else {}


static func get_profile_behavior_tags(profile: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var alignment := str(profile.get("alignment", "neutral"))
	if ALIGNMENTS.has(alignment):
		result.append(alignment)
	var personality_id := str(profile.get("personality_id", ""))
	if PERSONALITY_IDS.has(personality_id):
		result.append(personality_id)
	var affinities_value: Variant = profile.get("affinities", {})
	var affinities: Dictionary = affinities_value if affinities_value is Dictionary else {}
	var best_affinity := ""
	var best_value := -1
	for affinity_id in AFFINITY_IDS:
		var value := int(affinities.get(affinity_id, 0))
		if value > best_value:
			best_value = value
			best_affinity = affinity_id
	if not best_affinity.is_empty():
		result.append(best_affinity)
	match personality_id:
		"aggressor":
			result.append_array(["strong", "war_focused"])
		"merchant":
			result.append("trade_focused")
		"honorable":
			result.append("keeps_treaties")
		"expansionist":
			result.append_array(["strong", "expansion_focused"])
	return result


static func calculate_relationship_modifiers(
		first_profile: Dictionary,
		second_profile: Dictionary,
		relations: Dictionary = {},
		first_id: int = -99,
		second_id: int = -99
) -> Dictionary:
	var alignment_score := 0
	var first_alignment := str(first_profile.get("alignment", "neutral"))
	var second_alignment := str(second_profile.get("alignment", "neutral"))
	if first_alignment == second_alignment:
		alignment_score = 5
	elif (first_alignment == "good" and second_alignment == "evil") or (first_alignment == "evil" and second_alignment == "good"):
		alignment_score = -8
	else:
		alignment_score = 1

	var affinity_score := 0
	var first_affinities_value: Variant = first_profile.get("affinities", {})
	var second_affinities_value: Variant = second_profile.get("affinities", {})
	var first_affinities: Dictionary = first_affinities_value if first_affinities_value is Dictionary else {}
	var second_affinities: Dictionary = second_affinities_value if second_affinities_value is Dictionary else {}
	var first_top := _get_top_affinities(first_affinities, 2)
	var second_top := _get_top_affinities(second_affinities, 2)
	for affinity_id in first_top:
		if second_top.has(affinity_id):
			affinity_score += 3
	if first_top.size() > 0 and second_top.size() > 0 and str(first_top[0]) == str(second_top[0]):
		affinity_score += 2
	var opposed_pairs := [["order", "chaos"], ["astral", "shadow"]]
	for pair in opposed_pairs:
		var first_value := int(first_affinities.get(pair[0], 0))
		var second_opposed := int(second_affinities.get(pair[1], 0))
		var second_value := int(second_affinities.get(pair[0], 0))
		var first_opposed := int(first_affinities.get(pair[1], 0))
		if first_value >= 2 and second_opposed >= 2:
			affinity_score -= 2
		if second_value >= 2 and first_opposed >= 2:
			affinity_score -= 2
	affinity_score = clampi(affinity_score, -8, 8)

	var personality_score := 0
	var first_personality := str(first_profile.get("personality_id", ""))
	var second_personality := str(second_profile.get("personality_id", ""))
	if not first_personality.is_empty() and first_personality == second_personality:
		personality_score += 3
	if (first_personality == "aggressor" and second_personality == "honorable") or (first_personality == "honorable" and second_personality == "aggressor"):
		personality_score -= 5
	if (first_personality == "merchant" and second_personality == "aggressor") or (first_personality == "aggressor" and second_personality == "merchant"):
		personality_score -= 2
	if (first_personality == "isolationist" and second_personality == "expansionist") or (first_personality == "expansionist" and second_personality == "isolationist"):
		personality_score -= 2

	var first_tags := get_profile_behavior_tags(first_profile)
	var second_tags := get_profile_behavior_tags(second_profile)
	var preference_score := _score_profile_preferences(first_profile, second_tags)
	preference_score += _score_profile_preferences(second_profile, first_tags)
	preference_score = clampi(preference_score, -8, 8)

	var shared_enemy_score := 0
	var shared_ally_score := 0
	if not relations.is_empty() and first_id != -99 and second_id != -99:
		for other_id in range(9):
			if other_id == first_id or other_id == second_id:
				continue
			var first_record := get_record(relations, first_id, other_id)
			var second_record := get_record(relations, second_id, other_id)
			var first_treaty := str(first_record.get("treaty", "peace"))
			var second_treaty := str(second_record.get("treaty", "peace"))
			if first_treaty == "war" and second_treaty == "war":
				shared_enemy_score += COMMON_ENEMY_OPINION_BONUS
			elif first_treaty == "alliance" and second_treaty == "alliance":
				shared_ally_score += COMMON_ALLY_OPINION_BONUS
	shared_enemy_score = mini(shared_enemy_score, MAX_COMMON_ENEMY_BONUS)
	shared_ally_score = mini(shared_ally_score, MAX_COMMON_ALLY_BONUS)

	var total := clampi(alignment_score + affinity_score + personality_score + preference_score + shared_enemy_score + shared_ally_score, -24, 24)
	return {
		"alignment": alignment_score,
		"affinity": affinity_score,
		"personality": personality_score,
		"preferences": preference_score,
		"shared_enemies": shared_enemy_score,
		"shared_allies": shared_ally_score,
		"total": total,
	}


static func refresh_player_relationships(
		relations: Dictionary,
		kingdoms: Array[Dictionary],
		player_profile: Dictionary
) -> void:
	for kingdom_id in range(kingdoms.size()):
		var kingdom_profile := _get_profile_for_id(kingdoms, kingdom_id, {})
		if kingdom_profile.is_empty():
			continue
		var record := get_record(relations, PLAYER_ID, kingdom_id)
		var base_relation := _initial_player_profile_relation(kingdom_profile)
		var modifiers := calculate_relationship_modifiers(
			player_profile,
			kingdom_profile,
			relations,
			PLAYER_ID,
			kingdom_id
		)
		record["relation"] = clampi(base_relation + int(modifiers.get("total", 0)), RELATION_MIN, RELATION_MAX)
		record["opinion_modifiers"] = modifiers
		set_record(relations, PLAYER_ID, kingdom_id, record)


static func refresh_relationship_modifiers(
		relations: Dictionary,
		kingdoms: Array[Dictionary],
		player_profile: Dictionary = {}
) -> void:
	for first_id in range(PLAYER_ID, kingdoms.size()):
		for second_id in range(first_id + 1, kingdoms.size()):
			var first_profile := _get_profile_for_id(kingdoms, first_id, player_profile)
			var second_profile := _get_profile_for_id(kingdoms, second_id, player_profile)
			if first_profile.is_empty() or second_profile.is_empty():
				continue
			var record := get_record(relations, first_id, second_id)
			var previous_value: Variant = record.get("opinion_modifiers", {})
			var previous: Dictionary = previous_value if previous_value is Dictionary else {}
			var previous_total := int(previous.get("total", 0))
			var next_modifiers := calculate_relationship_modifiers(first_profile, second_profile, relations, first_id, second_id)
			var next_total := int(next_modifiers.get("total", 0))
			record["relation"] = clampi(int(record.get("relation", 0)) + next_total - previous_total, RELATION_MIN, RELATION_MAX)
			record["opinion_modifiers"] = next_modifiers
			set_record(relations, first_id, second_id, record)


static func _get_profile_for_id(
		kingdoms: Array[Dictionary],
		kingdom_id: int,
		player_profile: Dictionary
) -> Dictionary:
	if kingdom_id == PLAYER_ID:
		return player_profile.duplicate(true)
	for kingdom in kingdoms:
		if int(kingdom.get("id", -99)) == kingdom_id:
			var value: Variant = kingdom.get("diplomacy_profile", {})
			return value.duplicate(true) if value is Dictionary else {}
	return {}


static func _get_top_affinities(affinities: Dictionary, count: int) -> Array[String]:
	var remaining: Array[String] = []
	for affinity_id in AFFINITY_IDS:
		remaining.append(str(affinity_id))
	var result: Array[String] = []
	for _rank in range(mini(count, remaining.size())):
		var best_id := ""
		var best_value := -999
		for affinity_id in remaining:
			var value := int(affinities.get(affinity_id, 0))
			if value > best_value:
				best_value = value
				best_id = affinity_id
		if best_id.is_empty():
			break
		result.append(best_id)
		remaining.erase(best_id)
	return result


static func _score_profile_preferences(profile: Dictionary, other_tags: Array[String]) -> int:
	var score := 0
	var likes_value: Variant = profile.get("likes", [])
	var dislikes_value: Variant = profile.get("dislikes", [])
	var likes: Array = likes_value if likes_value is Array else []
	var dislikes: Array = dislikes_value if dislikes_value is Array else []
	for tag in likes:
		if other_tags.has(str(tag)):
			score += 2
	for tag in dislikes:
		if other_tags.has(str(tag)):
			score -= 2
	return score


static func _normalize_preference_tags(raw_value: Variant, fallback_value: Variant) -> Array[String]:
	var allowed := [
		"good", "neutral", "evil", "order", "chaos", "nature", "astral", "shadow", "materium",
		"aggressor", "merchant", "isolationist", "honorable", "expansionist", "strong",
		"war_focused", "trade_focused", "expansion_focused", "keeps_treaties", "breaks_treaties",
		"blocks_expansion", "generous", "gift", "border_expansion", "outpost_expansion",
		"treaty_breach", "ally_support", "coercion", "rejected_offer", "peace_made",
	]
	var source: Variant = raw_value if raw_value is Array else fallback_value
	var result: Array[String] = []
	if source is Array:
		for value in source:
			var tag := str(value)
			if allowed.has(tag) and not result.has(tag) and result.size() < 8:
				result.append(tag)
	return result


static func _choose_personality(
		alignment: String,
		affinities: Dictionary,
		culture_id: String,
		traits: Array,
		doctrine: int,
		token: String
) -> String:
	var scores := {
		"aggressor": int(affinities.get("chaos", 0)) * 2 + int(affinities.get("shadow", 0)) + (4 if alignment == "evil" else 0) + (2 if doctrine == 3 else 0),
		"merchant": int(affinities.get("materium", 0)) * 2 + int(affinities.get("astral", 0)) + (4 if culture_id == "mercantile" else 0),
		"isolationist": int(affinities.get("nature", 0)) + int(affinities.get("shadow", 0)) * 2 + (2 if culture_id == "agrarian" else 0),
		"honorable": int(affinities.get("order", 0)) * 2 + (4 if alignment == "good" else 0) + (2 if traits.has("disciplined") else 0),
		"expansionist": int(affinities.get("nature", 0)) + int(affinities.get("chaos", 0)) * 2 + (2 if doctrine in [1, 3] else 0) + (1 if alignment == "neutral" else 0),
	}
	var best_id := "honorable"
	var best_score := -999999
	var tie_seed := posmod((token + ":personality").hash(), PERSONALITY_IDS.size())
	for index in range(PERSONALITY_IDS.size()):
		var personality_id: String = str(PERSONALITY_IDS[posmod(index + tie_seed, PERSONALITY_IDS.size())])
		var score := int(scores.get(personality_id, 0))
		if score > best_score:
			best_score = score
			best_id = personality_id
	return best_id


static func _make_record(initial_relation: int = 0) -> Dictionary:
	return {
		"relation": clampi(initial_relation, RELATION_MIN, RELATION_MAX),
		"treaty": "peace",
		"treaty_until": 0,
		"war_exhaustion": 0,
		"war_started_turn": 0,
		"war_initial_distance": 0,
		"overlord_id": -99,
		"war_reason": "none",
		"war_initiator_id": -99,
		"war_target_id": -99,
		"war_join_reason": "none",
		"casus_belli": [],
		"containment_coalition": {},
		"last_war_call_turn": 0,
		"truce_until": 0,
		"last_offer_turn": 0,
		"last_change_turn": 1,
		"relationship_history": [],
		"last_gift_turn": 0,
		"gift_relation_gained": 0,
		"last_received_gift_turn": 0,
		"ai_gift_relation_gained": 0,
		"public_statement": {"type": "none", "text": "", "turn": 0},
		"last_statement_turn": 0,
	}


static func _initial_player_relation(kingdom_id: int) -> int:
	match personality_id_for_kingdom(kingdom_id):
		"aggressor": return -14
		"merchant": return 18
		"isolationist": return -2
		"honorable": return 15
		"expansionist": return -8
	return 0


static func _initial_ai_relation(first_id: int, second_id: int, world_seed: int) -> int:
	var token := "diplomacy:%d:%d:%d" % [world_seed, first_id, second_id]
	var score := int(posmod(token.hash(), 31)) - 15
	var first_personality := personality_id_for_kingdom(first_id)
	var second_personality := personality_id_for_kingdom(second_id)
	if first_personality == second_personality:
		score += 8
	elif first_personality == "aggressor" or second_personality == "aggressor":
		score -= 7
	return clampi(score, -30, 30)


static func _initial_player_profile_relation(profile: Dictionary) -> int:
	match str(profile.get("personality_id", "")):
		"aggressor": return -14
		"merchant": return 18
		"isolationist": return -2
		"honorable": return 15
		"expansionist": return -8
	return 0


static func _initial_ai_profile_relation(
		first_id: int,
		second_id: int,
		world_seed: int,
		first_profile: Dictionary,
		second_profile: Dictionary
) -> int:
	var token := "diplomacy-profile:%d:%d:%d" % [world_seed, first_id, second_id]
	var score := int(posmod(token.hash(), 31)) - 15
	var first_personality := str(first_profile.get("personality_id", ""))
	var second_personality := str(second_profile.get("personality_id", ""))
	if first_personality == second_personality:
		score += 8
	elif first_personality == "aggressor" or second_personality == "aggressor":
		score -= 7
	return clampi(score, -30, 30)


static func create_initial_relations(
		kingdom_count: int,
		world_seed: int,
		kingdoms: Array[Dictionary] = [],
		player_profile: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {}
	for kingdom_id in range(kingdom_count):
		var kingdom_profile := _get_profile_for_id(kingdoms, kingdom_id, {})
		var player_relation := _initial_player_relation(kingdom_id)
		if not player_profile.is_empty():
			player_relation = _initial_player_profile_relation(kingdom_profile)
		result[pair_key(PLAYER_ID, kingdom_id)] = _make_record(player_relation)
		for other_id in range(kingdom_id + 1, kingdom_count):
			var relation_value := _initial_ai_relation(kingdom_id, other_id, world_seed)
			if kingdoms.size() == kingdom_count:
				var first_profile := _get_profile_for_id(kingdoms, kingdom_id, {})
				var second_profile := _get_profile_for_id(kingdoms, other_id, {})
				if not first_profile.is_empty() and not second_profile.is_empty():
					relation_value = _initial_ai_profile_relation(kingdom_id, other_id, world_seed, first_profile, second_profile)
			result[pair_key(kingdom_id, other_id)] = _make_record(relation_value)
	if kingdoms.size() == kingdom_count:
		refresh_relationship_modifiers(result, kingdoms, player_profile)
	return result


static func _normalize_kingdom_reference_id(raw_value: Variant, kingdom_count: int) -> int:
	if not SaveDataValidatorScript.is_integer_number(raw_value):
		return -99
	var kingdom_id := int(raw_value)
	if kingdom_id == -99 or kingdom_id == PLAYER_ID:
		return kingdom_id
	if kingdom_id >= 0 and kingdom_id < kingdom_count:
		return kingdom_id
	return -99


static func normalize_relations(
		raw: Variant,
		kingdom_count: int,
		world_seed: int,
		kingdoms: Array[Dictionary] = [],
		player_profile: Dictionary = {}
) -> Dictionary:
	var result := create_initial_relations(kingdom_count, world_seed, kingdoms, player_profile)
	if raw is Dictionary:
		for key_value in result.keys():
			var key := str(key_value)
			var raw_record: Variant = raw.get(key, {})
			if not raw_record is Dictionary:
				continue
			var record: Dictionary = result[key]
			var raw_relation := clampi(int(raw_record.get("relation", record.get("relation", 0))), RELATION_MIN, RELATION_MAX)
			if raw_record.has("opinion_modifiers"):
				record["relation"] = raw_relation
				var modifiers_value: Variant = raw_record.get("opinion_modifiers", {})
				var modifiers: Dictionary = modifiers_value if modifiers_value is Dictionary else {}
				record["opinion_modifiers"] = {
					"alignment": clampi(int(modifiers.get("alignment", 0)), -12, 12),
					"affinity": clampi(int(modifiers.get("affinity", 0)), -8, 8),
					"personality": clampi(int(modifiers.get("personality", 0)), -8, 8),
					"preferences": clampi(int(modifiers.get("preferences", 0)), -8, 8),
					"shared_enemies": clampi(int(modifiers.get("shared_enemies", 0)), 0, MAX_COMMON_ENEMY_BONUS),
					"shared_allies": clampi(int(modifiers.get("shared_allies", 0)), 0, MAX_COMMON_ALLY_BONUS),
					"total": clampi(int(modifiers.get("total", 0)), -24, 24),
				}
			else:
				# Legacy saves stored a single raw relation score. Apply the new
				# profile modifiers once and persist the breakdown to prevent stacking.
				var default_modifiers_value: Variant = record.get("opinion_modifiers", {})
				var default_modifiers: Dictionary = default_modifiers_value if default_modifiers_value is Dictionary else {}
				record["relation"] = clampi(
					raw_relation + int(default_modifiers.get("total", 0)),
					RELATION_MIN,
					RELATION_MAX
				)
			var treaty := str(raw_record.get("treaty", "peace"))
			record["treaty"] = treaty if TREATIES.has(treaty) else "peace"
			record["treaty_until"] = clampi(int(raw_record.get("treaty_until", 0)), 0, 100000000)
			record["war_exhaustion"] = clampi(int(raw_record.get("war_exhaustion", 0)), 0, 100)
			var pair_parts := key.split(":")
			var normalized_overlord_id := _normalize_kingdom_reference_id(raw_record.get("overlord_id", -99), kingdom_count)
			if pair_parts.size() != 2 or normalized_overlord_id not in [int(pair_parts[0]), int(pair_parts[1])]:
				normalized_overlord_id = -99
			record["overlord_id"] = normalized_overlord_id
			var war_reason := str(raw_record.get("war_reason", "none"))
			var allowed_war_reasons := ["none", "player_declaration", "battle_provocation", "border_tension", "resolved"] + CASUS_BELLI_CAUSES + ["ally_call", "unjustified_declaration"]
			record["war_reason"] = war_reason if allowed_war_reasons.has(war_reason) else "none"
			var war_initiator_id := _normalize_kingdom_reference_id(raw_record.get("war_initiator_id", -99), kingdom_count)
			var war_target_id := _normalize_kingdom_reference_id(raw_record.get("war_target_id", -99), kingdom_count)
			if war_initiator_id != -99 and war_initiator_id == war_target_id:
				war_initiator_id = -99
				war_target_id = -99
			record["war_initiator_id"] = war_initiator_id
			record["war_target_id"] = war_target_id
			var war_join_reason := str(raw_record.get("war_join_reason", "none"))
			record["war_join_reason"] = war_join_reason if war_join_reason in ["none", "ally_call", "containment_coalition"] else "none"
			if pair_parts.size() == 2:
				record["casus_belli"] = _normalize_casus_belli(raw_record.get("casus_belli", []), int(pair_parts[0]), int(pair_parts[1]), kingdom_count)
			var raw_coalition_value: Variant = raw_record.get("containment_coalition", {})
			var coalition: Dictionary = {}
			if raw_coalition_value is Dictionary and pair_parts.size() == 2:
				var raw_coalition: Dictionary = raw_coalition_value
				var coalition_target := _normalize_kingdom_reference_id(raw_coalition.get("target_id", -99), kingdom_count)
				var coalition_member := int(pair_parts[0]) if coalition_target == int(pair_parts[1]) else int(pair_parts[1]) if coalition_target == int(pair_parts[0]) else -99
				if coalition_member >= PLAYER_ID and coalition_member < kingdom_count and coalition_target >= PLAYER_ID and coalition_target < kingdom_count and coalition_member != coalition_target:
					var raw_ally_ids: Variant = raw_coalition.get("ally_ids", [])
					var ally_ids: Array[int] = []
					if raw_ally_ids is Array:
						for ally_value in raw_ally_ids:
							if not SaveDataValidatorScript.is_integer_number(ally_value):
								continue
							var ally_id := int(ally_value)
							if ally_id >= 0 and ally_id < kingdom_count and ally_id not in [coalition_member, coalition_target] and not ally_ids.has(ally_id):
								ally_ids.append(ally_id)
					coalition = {
						"target_id": coalition_target,
						"joined_turn": clampi(int(raw_coalition.get("joined_turn", 1)), 1, 100000000),
						"score": clampi(int(raw_coalition.get("score", 0)), 0, 100),
						"ally_ids": ally_ids,
					}
			record["containment_coalition"] = coalition
			record["last_war_call_turn"] = clampi(int(raw_record.get("last_war_call_turn", 0)), 0, 100000000)
			record["truce_until"] = clampi(int(raw_record.get("truce_until", 0)), 0, 100000000)
			record["last_offer_turn"] = clampi(int(raw_record.get("last_offer_turn", 0)), 0, 100000000)
			record["last_change_turn"] = clampi(int(raw_record.get("last_change_turn", 1)), 1, 100000000)
			# Старые сохранения без даты начала войны получают нулевой маркер.
			# _tick_record установит дату первым ходом после загрузки.
			record["war_started_turn"] = clampi(int(raw_record.get("war_started_turn", 0)), 0, 100000000)
			record["war_initial_distance"] = clampi(int(raw_record.get("war_initial_distance", 0)), 0, 180)
			record["relationship_history"] = _normalize_relationship_history(raw_record.get("relationship_history", []), int(pair_parts[0]), int(pair_parts[1])) if pair_parts.size() == 2 else []
			record["last_gift_turn"] = clampi(int(raw_record.get("last_gift_turn", 0)), 0, 100000000)
			record["gift_relation_gained"] = clampi(int(raw_record.get("gift_relation_gained", 0)), 0, MAX_GIFT_RELATION_GAIN)
			record["last_received_gift_turn"] = clampi(int(raw_record.get("last_received_gift_turn", 0)), 0, 100000000)
			record["ai_gift_relation_gained"] = clampi(int(raw_record.get("ai_gift_relation_gained", 0)), 0, MAX_AI_GIFT_RELATION_GAIN)
			var statement_value: Variant = raw_record.get("public_statement", {})
			var statement: Dictionary = statement_value if statement_value is Dictionary else {}
			var statement_type := str(statement.get("type", "none"))
			if statement_type not in ["none", "friendship", "hostility", "neutral"]:
				statement_type = "none"
			record["public_statement"] = {"type": statement_type, "text": str(statement.get("text", "")).left(240), "turn": clampi(int(statement.get("turn", 0)), 0, 100000000)}
			record["last_statement_turn"] = clampi(int(raw_record.get("last_statement_turn", statement.get("turn", 0))), 0, 100000000)
			if record["treaty"] != "tribute" and record["treaty"] != "vassal":
				record["overlord_id"] = -99
			result[key] = record
	if kingdoms.size() == kingdom_count:
		refresh_relationship_modifiers(result, kingdoms, player_profile)
	return result


static func get_gift_data(action_id: String) -> Dictionary:
	var value: Variant = GIFT_ACTIONS.get(action_id, {})
	return value.duplicate(true) if value is Dictionary else {}

static func calculate_action_reaction(target_profile: Dictionary, action_tags: Array, actor_profile: Dictionary = {}) -> int:
	var score := 0
	var evaluated_tags: Array = action_tags.duplicate()
	if not actor_profile.is_empty():
		evaluated_tags.append_array(get_profile_behavior_tags(actor_profile))
	var likes_value: Variant = target_profile.get("likes", [])
	var dislikes_value: Variant = target_profile.get("dislikes", [])
	var likes: Array = likes_value if likes_value is Array else []
	var dislikes: Array = dislikes_value if dislikes_value is Array else []
	for tag_value in evaluated_tags:
		var tag := str(tag_value)
		if likes.has(tag):
			score += 2
		if dislikes.has(tag):
			score -= 2
	var personality_id := str(target_profile.get("personality_id", ""))
	for tag_value in evaluated_tags:
		match str(tag_value):
			"gift":
				if personality_id in ["merchant", "honorable"]:
					score += 2
				elif personality_id in ["aggressor", "isolationist"]:
					score -= 1
			"border_expansion":
				if personality_id == "expansionist":
					score += 2
				elif personality_id == "aggressor":
					score += 1
				elif personality_id == "isolationist":
					score -= 3
				elif personality_id == "honorable":
					score -= 2
			"war_declared":
				if personality_id == "aggressor":
					score += 2
				elif personality_id == "expansionist":
					score += 1
				elif personality_id == "honorable":
					score -= 3
				elif personality_id in ["merchant", "isolationist"]:
					score -= 2
			"treaty_breach":
				if personality_id == "honorable":
					score -= 5
				elif personality_id == "merchant":
					score -= 3
			"ally_support":
				if personality_id == "honorable":
					score += 3
				elif personality_id in ["aggressor", "expansionist"]:
					score += 1
			"coercion":
				if personality_id in ["merchant", "honorable", "isolationist"]:
					score -= 2
			"keeps_treaties":
				if personality_id == "honorable":
					score += 2
	return clampi(score, -8, 8)

static func _append_history_to_record(record: Dictionary, actor_id: int, target_id: int, turn_number: int, action_id: String, message: String, relation_delta: int) -> void:
	var history_value: Variant = record.get("relationship_history", [])
	var history: Array = history_value if history_value is Array else []
	var event_id := "%d:%d:%s:%d" % [actor_id, target_id, action_id, turn_number]
	for existing_value in history:
		if existing_value is Dictionary and str(existing_value.get("id", "")) == event_id:
			return
	history.append({
		"id": event_id, "actor_id": actor_id, "target_id": target_id,
		"turn": maxi(1, turn_number), "action": action_id, "message": message.left(240),
		"relation_delta": relation_delta, "relation_after": int(record.get("relation", 0)),
	})
	while history.size() > MAX_RELATIONSHIP_HISTORY:
		history.pop_front()
	record["relationship_history"] = history

static func append_relationship_event(relations: Dictionary, actor_id: int, target_id: int, turn_number: int, action_id: String, message: String, relation_delta: int = 0) -> Dictionary:
	var record := get_record(relations, actor_id, target_id)
	_append_history_to_record(record, actor_id, target_id, turn_number, action_id, message, relation_delta)
	set_record(relations, actor_id, target_id, record)
	return record.duplicate(true)

static func apply_relationship_action(relations: Dictionary, actor_id: int, target_id: int, turn_number: int, action_id: String, action_tags: Array, base_delta: int, message: String, target_profile: Dictionary = {}, gain_cap_field: String = "", gain_cap: int = 0, actor_profile: Dictionary = {}) -> Dictionary:
	var record := get_record(relations, actor_id, target_id)
	var event_id := "%d:%d:%s:%d" % [actor_id, target_id, action_id, turn_number]
	var history_value: Variant = record.get("relationship_history", [])
	var history: Array = history_value if history_value is Array else []
	for existing_value in history:
		if existing_value is Dictionary and str(existing_value.get("id", "")) == event_id:
			return {"applied": false, "delta": 0, "relation": int(record.get("relation", 0)), "reaction": 0}
	var reaction := calculate_action_reaction(target_profile, action_tags, actor_profile)
	var delta := base_delta + reaction
	var previous_gift_gain := clampi(int(record.get(gain_cap_field, 0)), 0, gain_cap) if gain_cap > 0 and not gain_cap_field.is_empty() else 0
	if gain_cap > 0 and not gain_cap_field.is_empty() and delta > 0:
		delta = mini(delta, maxi(0, gain_cap - previous_gift_gain))
	var previous_relation := int(record.get("relation", 0))
	var next_relation := clampi(previous_relation + delta, RELATION_MIN, RELATION_MAX)
	delta = next_relation - previous_relation
	if gain_cap > 0 and not gain_cap_field.is_empty():
		record[gain_cap_field] = previous_gift_gain + maxi(0, delta)
	record["relation"] = next_relation
	record["last_change_turn"] = turn_number
	_append_history_to_record(record, actor_id, target_id, turn_number, action_id, message, delta)
	set_record(relations, actor_id, target_id, record)
	return {"applied": true, "delta": delta, "reaction": reaction, "relation": next_relation}

static func update_public_statement(relations: Dictionary, actor_id: int, target_id: int, turn_number: int, actor_name: String, target_name: String) -> Dictionary:
	var record := get_record(relations, actor_id, target_id)
	var statement_value: Variant = record.get("public_statement", {})
	var statement: Dictionary = statement_value if statement_value is Dictionary else {}
	var current_type := str(statement.get("type", "none"))
	var relation := int(record.get("relation", 0))
	var next_type := ""
	if relation >= 65 and current_type != "friendship":
		next_type = "friendship"
	elif relation <= -45 and current_type != "hostility":
		next_type = "hostility"
	elif current_type == "friendship" and relation < 45:
		next_type = "neutral"
	elif current_type == "hostility" and relation > -25:
		next_type = "neutral"
	if next_type.is_empty() or turn_number - int(record.get("last_statement_turn", 0)) < 6:
		return {}
	var message := ""
	match next_type:
		"friendship": message = "%s публично заявил о дружбе с державой «%s»." % [actor_name, target_name]
		"hostility": message = "%s публично объявил державу «%s» своим противником." % [actor_name, target_name]
		"neutral": message = "%s пересмотрел свою публичную позицию по отношению к державе «%s»." % [actor_name, target_name]
	var next_statement := {"type": next_type, "text": message, "turn": turn_number}
	record["public_statement"] = next_statement
	record["last_statement_turn"] = turn_number
	_append_history_to_record(record, actor_id, target_id, turn_number, "statement_" + next_type, message, 0)
	set_record(relations, actor_id, target_id, record)
	return next_statement.duplicate(true)

static func _normalize_relationship_history(raw_value: Variant, first_id: int, second_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not raw_value is Array:
		return result
	for value in raw_value:
		if not value is Dictionary:
			continue
		var event: Dictionary = value
		var actor_id := int(event.get("actor_id", -99))
		var target_id := int(event.get("target_id", -99))
		if [actor_id, target_id] not in [[first_id, second_id], [second_id, first_id]]:
			continue
		var action_id := str(event.get("action", ""))
		if action_id.is_empty():
			continue
		result.append({
			"id": str(event.get("id", "%d:%d:%s:%d" % [actor_id, target_id, action_id, int(event.get("turn", 1))])).left(160),
			"actor_id": actor_id, "target_id": target_id,
			"turn": clampi(int(event.get("turn", 1)), 1, 100000000),
			"action": action_id.left(48), "message": str(event.get("message", "")).left(240),
			"relation_delta": clampi(int(event.get("relation_delta", 0)), -100, 100),
			"relation_after": clampi(int(event.get("relation_after", 0)), RELATION_MIN, RELATION_MAX),
		})
	while result.size() > MAX_RELATIONSHIP_HISTORY:
		result.pop_front()
	return result

static func get_record(relations: Dictionary, first_id: int, second_id: int) -> Dictionary:
	var value: Variant = relations.get(pair_key(first_id, second_id), _make_record())
	return value.duplicate(true) if value is Dictionary else _make_record()


static func set_record(relations: Dictionary, first_id: int, second_id: int, record: Dictionary) -> void:
	relations[pair_key(first_id, second_id)] = record.duplicate(true)



static func create_casus_belli(
		relations: Dictionary,
		claimant_id: int,
		target_id: int,
		cause: String,
		turn_number: int,
		severity: int = 1,
		source_cell: Array = [],
		permanent: bool = false,
		source_improvement_id: String = "",
		source_affinity_id: String = ""
) -> Dictionary:
	if claimant_id == target_id or not CASUS_BELLI_CAUSES.has(cause):
		return {}
	var is_permanent := permanent or cause == "affinity_improvement"
	var normalized_cell: Array = []
	if source_cell.size() >= 2:
		normalized_cell = [int(source_cell[0]), int(source_cell[1])]
	var record := get_record(relations, claimant_id, target_id)
	var claims_value: Variant = record.get("casus_belli", [])
	var claims: Array = claims_value if claims_value is Array else []
	for existing_value in claims:
		if not existing_value is Dictionary:
			continue
		var existing: Dictionary = existing_value
		if int(existing.get("claimant_id", -99)) != claimant_id or str(existing.get("cause", "")) != cause:
			continue
		if cause == "affinity_improvement":
			if existing.get("source_cell", []) == normalized_cell and str(existing.get("source_improvement_id", "")) == source_improvement_id:
				return existing.duplicate(true)
		elif bool(existing.get("permanent", false)) or int(existing.get("expires_turn", 0)) >= turn_number:
			return existing.duplicate(true)
	if claims.size() >= 24:
		var removable_index := -1
		for claim_index in range(claims.size()):
			if claims[claim_index] is Dictionary and not bool(claims[claim_index].get("permanent", false)):
				removable_index = claim_index
				break
		if removable_index >= 0:
			claims.remove_at(removable_index)
		else:
			return {}
	var claim := {
		"id": "%d:%d:%s:%d:%d:%d" % [claimant_id, target_id, cause, turn_number, int(normalized_cell[0]) if normalized_cell.size() >= 2 else 0, int(normalized_cell[1]) if normalized_cell.size() >= 2 else 0],
		"claimant_id": claimant_id,
		"target_id": target_id,
		"cause": cause,
		"created_turn": maxi(1, turn_number),
		"expires_turn": 0 if is_permanent else turn_number + CASUS_BELLI_LIFETIME,
		"permanent": is_permanent,
		"severity": clampi(severity, 1, 3),
		"source_cell": normalized_cell,
		"source_improvement_id": source_improvement_id.left(48),
		"source_affinity_id": source_affinity_id if AFFINITY_IDS.has(source_affinity_id) else "",
	}
	claims.append(claim)
	record["casus_belli"] = claims
	set_record(relations, claimant_id, target_id, record)
	return claim.duplicate(true)


static func get_active_casus_belli(
		record: Dictionary,
		turn_number: int,
		claimant_id: int = -99
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var claims_value: Variant = record.get("casus_belli", [])
	if not claims_value is Array:
		return result
	for value in claims_value:
		if not value is Dictionary:
			continue
		var claim: Dictionary = value
		if not bool(claim.get("permanent", false)) and int(claim.get("expires_turn", 0)) < turn_number:
			continue
		if claimant_id != -99 and int(claim.get("claimant_id", -99)) != claimant_id:
			continue
		result.append(claim.duplicate(true))
	return result


static func has_active_casus_belli(record: Dictionary, turn_number: int, claimant_id: int = -99) -> bool:
	return not get_active_casus_belli(record, turn_number, claimant_id).is_empty()


static func consume_casus_belli(
		relations: Dictionary,
		claimant_id: int,
		target_id: int,
		turn_number: int,
		cause_filter: String = ""
) -> Dictionary:
	var record := get_record(relations, claimant_id, target_id)
	var claims: Array = []
	var consumed: Dictionary = {}
	var claims_value: Variant = record.get("casus_belli", [])
	if claims_value is Array:
		for value in claims_value:
			if not value is Dictionary:
				continue
			var claim: Dictionary = value
			var permanent_claim := bool(claim.get("permanent", false))
			var claim_is_active := permanent_claim or int(claim.get("expires_turn", 0)) >= turn_number
			var cause_matches := cause_filter.is_empty() or str(claim.get("cause", "")) == cause_filter
			var eligible_to_consume := not cause_filter.is_empty() or not permanent_claim
			if consumed.is_empty() and claim_is_active and cause_matches and eligible_to_consume and int(claim.get("claimant_id", -99)) == claimant_id:
				consumed = claim.duplicate(true)
				if not permanent_claim:
					continue
			if claim_is_active:
				claims.append(claim.duplicate(true))
	record["casus_belli"] = claims
	set_record(relations, claimant_id, target_id, record)
	return consumed


static func _normalize_casus_belli(raw_value: Variant, first_id: int, second_id: int, kingdom_count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not raw_value is Array:
		return result
	for value in raw_value:
		if not value is Dictionary or result.size() >= 24:
			continue
		var raw_claim: Dictionary = value
		var claimant_id := _normalize_kingdom_reference_id(raw_claim.get("claimant_id", -99), kingdom_count)
		var target_id := _normalize_kingdom_reference_id(raw_claim.get("target_id", -99), kingdom_count)
		if claimant_id not in [first_id, second_id] or target_id not in [first_id, second_id] or claimant_id == target_id:
			continue
		if claimant_id < PLAYER_ID or claimant_id >= kingdom_count or target_id < PLAYER_ID or target_id >= kingdom_count:
			continue
		var cause := str(raw_claim.get("cause", ""))
		if not CASUS_BELLI_CAUSES.has(cause):
			continue
		var cell_value: Variant = raw_claim.get("source_cell", [])
		var cell: Array = []
		if cell_value is Array and cell_value.size() >= 2:
			cell = [clampi(int(cell_value[0]), -999, 999), clampi(int(cell_value[1]), -999, 999)]
		var is_permanent := bool(raw_claim.get("permanent", false)) or cause == "affinity_improvement"
		var affinity_id := str(raw_claim.get("source_affinity_id", ""))
		if not AFFINITY_IDS.has(affinity_id):
			affinity_id = ""
		result.append({
			"id": str(raw_claim.get("id", "%d:%d:%s:%d" % [claimant_id, target_id, cause, int(raw_claim.get("created_turn", 1))])),
			"claimant_id": claimant_id,
			"target_id": target_id,
			"cause": cause,
			"created_turn": clampi(int(raw_claim.get("created_turn", 1)), 1, 100000000),
			"expires_turn": 0 if is_permanent else clampi(int(raw_claim.get("expires_turn", 1)), 1, 100000000),
			"permanent": is_permanent,
			"severity": clampi(int(raw_claim.get("severity", 1)), 1, 3),
			"source_cell": cell,
			"source_improvement_id": str(raw_claim.get("source_improvement_id", "")).left(48),
			"source_affinity_id": affinity_id,
		})
	return result


static func set_containment_coalition(
		relations: Dictionary,
		member_id: int,
		target_id: int,
		turn_number: int,
		score: int,
		ally_ids: Array = []
) -> void:
	if member_id == target_id:
		return
	var record := get_record(relations, member_id, target_id)
	var normalized_allies: Array[int] = []
	for ally_value in ally_ids:
		var ally_id := int(ally_value)
		if ally_id >= 0 and ally_id not in [member_id, target_id] and not normalized_allies.has(ally_id):
			normalized_allies.append(ally_id)
	record["containment_coalition"] = {
		"target_id": target_id,
		"joined_turn": maxi(1, turn_number),
		"score": clampi(score, 0, 100),
		"ally_ids": normalized_allies,
	}
	set_record(relations, member_id, target_id, record)


static func get_containment_coalition(record: Dictionary, target_id: int) -> Dictionary:
	var value: Variant = record.get("containment_coalition", {})
	if not value is Dictionary or int(value.get("target_id", -99)) != target_id:
		return {}
	return value.duplicate(true)


static func clear_containment_coalition(relations: Dictionary, member_id: int, target_id: int) -> void:
	var record := get_record(relations, member_id, target_id)
	var coalition := get_containment_coalition(record, target_id)
	if coalition.is_empty():
		return
	record["containment_coalition"] = {}
	set_record(relations, member_id, target_id, record)


static func calculate_containment_join_score(
		candidate_profile: Dictionary,
		target_profile: Dictionary,
		relation: int,
		candidate_power: float,
		target_power: float,
		common_ally_count: int,
		already_at_war: bool,
		progress_lead: int,
		target_affinity_id: String
) -> int:
	var score := 20
	score += clampi(roundi(float(20 - relation) * 0.30), -10, 36)
	var personality_id := str(candidate_profile.get("personality_id", ""))
	match personality_id:
		"aggressor": score += 16
		"expansionist": score += 14
		"honorable": score += 7
		"isolationist": score -= 6
		"merchant": score -= 3
	var affinity_reaction := calculate_action_reaction(
		candidate_profile,
		["containment", "war_declared", target_affinity_id],
		target_profile
	)
	score += affinity_reaction * 2
	var ratio := candidate_power / maxf(1.0, target_power)
	if ratio >= 1.10:
		score += 15
	elif ratio >= 0.70:
		score += 10
	elif ratio >= 0.40:
		score += 5
	else:
		score -= 8
	score += mini(16, maxi(0, common_ally_count) * 8)
	if already_at_war:
		score += 30
	score += clampi(floori(float(progress_lead - 18) / 2.0), 0, 14)
	return clampi(score, 0, 100)


static func _maybe_create_player_war_call(
		pending_offers: Array[Dictionary],
		relations: Dictionary,
		kingdoms: Array[Dictionary],
		first_id: int,
		second_id: int,
		turn_number: int
) -> Dictionary:
	var first_record := get_record(relations, PLAYER_ID, first_id)
	var second_record := get_record(relations, PLAYER_ID, second_id)
	var first_allied := str(first_record.get("treaty", "peace")) == "alliance" and treaty_is_active(first_record, turn_number)
	var second_allied := str(second_record.get("treaty", "peace")) == "alliance" and treaty_is_active(second_record, turn_number)
	if first_allied == second_allied:
		return {}
	var caller_id := first_id if first_allied else second_id
	var enemy_id := second_id if first_allied else first_id
	if caller_id < 0 or caller_id >= kingdoms.size() or enemy_id < 0 or enemy_id >= kingdoms.size():
		return {}
	if not bool(kingdoms[caller_id].get("alive", true)) or not bool(kingdoms[enemy_id].get("alive", true)):
		return {}
	var player_enemy_record := get_record(relations, PLAYER_ID, enemy_id)
	if str(player_enemy_record.get("treaty", "peace")) == "war":
		return {}
	for offer in pending_offers:
		if int(offer.get("kingdom_id", -99)) == caller_id and int(offer.get("enemy_kingdom_id", -99)) == enemy_id and str(offer.get("action", "")) == "call_to_war":
			return {}
	if pending_offers.size() >= MAX_PENDING_OFFERS:
		return {}
	var caller_record := get_record(relations, PLAYER_ID, caller_id)
	var last_war_call_turn := int(caller_record.get("last_war_call_turn", 0))
	if last_war_call_turn > 0 and turn_number - last_war_call_turn < WAR_CALL_COOLDOWN:
		return {}
	var claim_record := get_record(relations, caller_id, enemy_id)
	var active_claims := get_active_casus_belli(claim_record, turn_number, caller_id)
	var cause := str(active_claims[0].get("cause", claim_record.get("war_reason", "ally_attacked"))) if not active_claims.is_empty() else str(claim_record.get("war_reason", "ally_attacked"))
	if not CASUS_BELLI_CAUSES.has(cause):
		cause = "ally_attacked"
	var offer := {
		"offer_id": "%d:call_to_war:%d:%d" % [caller_id, enemy_id, turn_number],
		"kingdom_id": caller_id,
		"enemy_kingdom_id": enemy_id,
		"action": "call_to_war",
		"war_cause": cause,
		"created_turn": turn_number,
		"expires_turn": turn_number + WAR_CALL_RESPONSE_TURNS,
	}
	pending_offers.append(offer)
	caller_record["last_war_call_turn"] = turn_number
	set_record(relations, PLAYER_ID, caller_id, caller_record)
	return offer.duplicate(true)


static func _apply_war_call_refusal(
		relations: Dictionary,
		caller_id: int,
		turn_number: int
) -> int:
	if caller_id < 0:
		return 0
	var next_relation := change_relation(relations, PLAYER_ID, caller_id, -WAR_CALL_REFUSAL_PENALTY, turn_number)
	append_relationship_event(relations, PLAYER_ID, caller_id, turn_number, "war_call_refused", "Ты отказался поддержать союзника или не ответил на призыв к войне.", -WAR_CALL_REFUSAL_PENALTY)
	var record := get_record(relations, PLAYER_ID, caller_id)
	if str(record.get("treaty", "peace")) == "alliance" and next_relation <= -45:
		set_treaty(relations, PLAYER_ID, caller_id, "peace", turn_number)
		var broken_record := get_record(relations, PLAYER_ID, caller_id)
		broken_record["truce_until"] = turn_number + TRUCE_DURATION
		set_record(relations, PLAYER_ID, caller_id, broken_record)
	return next_relation


static func set_treaty(
		relations: Dictionary,
		first_id: int,
		second_id: int,
		treaty_id: String,
		turn_number: int,
		duration: int = 0,
		overlord_id: int = -99
) -> void:
	if not TREATIES.has(treaty_id):
		return
	var record := get_record(relations, first_id, second_id)
	var previous_treaty := str(record.get("treaty", "peace"))
	record["treaty"] = treaty_id
	record["treaty_until"] = turn_number + duration if duration > 0 else 0
	record["overlord_id"] = overlord_id if treaty_id == "tribute" or treaty_id == "vassal" else -99
	record["last_change_turn"] = turn_number
	if treaty_id == "war" and previous_treaty != "war":
		record["war_exhaustion"] = 0
		record["war_started_turn"] = turn_number
		record["war_initial_distance"] = 0
	if treaty_id != "war":
		record["war_exhaustion"] = 0
		record["war_started_turn"] = 0
		record["war_initial_distance"] = 0
		record["war_initiator_id"] = -99
		record["war_target_id"] = -99
		record["war_join_reason"] = "none"
	set_record(relations, first_id, second_id, record)


static func eliminate_kingdom(relations: Dictionary, kingdom_id: int, kingdom_count: int, turn_number: int) -> void:
	if kingdom_id < 0 or kingdom_id >= kingdom_count:
		return
	# Break every formal tie, including alliances, vassalage, active wars and
	# claims that refer to the eliminated realm. Keep relation history neutral.
	for other_id in range(PLAYER_ID, kingdom_count):
		if other_id == kingdom_id:
			continue
		var record := get_record(relations, kingdom_id, other_id)
		record["treaty"] = "peace"
		record["treaty_until"] = 0
		record["truce_until"] = 0
		record["overlord_id"] = -99
		record["war_exhaustion"] = 0
		record["war_started_turn"] = 0
		record["war_initial_distance"] = 0
		record["war_initiator_id"] = -99
		record["war_target_id"] = -99
		record["war_join_reason"] = "none"
		record["casus_belli"] = []
		record["containment_coalition"] = {}
		record["relation"] = 0
		record["last_change_turn"] = turn_number
		set_record(relations, kingdom_id, other_id, record)

	# Remove the eliminated realm from coalitions and claims recorded between
	# the surviving factions as well.
	for pair_value in relations.keys():
		var record_value: Variant = relations[pair_value]
		if not record_value is Dictionary:
			continue
		var record: Dictionary = record_value.duplicate(true)
		var war_initiator_id := int(record.get("war_initiator_id", -99))
		var war_target_id := int(record.get("war_target_id", -99))
		if war_initiator_id == kingdom_id or war_target_id == kingdom_id:
			record["war_initiator_id"] = -99
			record["war_target_id"] = -99
		var claims_value: Variant = record.get("casus_belli", [])
		var filtered_claims: Array = []
		if claims_value is Array:
			for claim_value in claims_value:
				if not claim_value is Dictionary:
					continue
				if int(claim_value.get("claimant_id", -99)) == kingdom_id or int(claim_value.get("target_id", -99)) == kingdom_id:
					continue
				filtered_claims.append(claim_value)
		record["casus_belli"] = filtered_claims
		var coalition_value: Variant = record.get("containment_coalition", {})
		if coalition_value is Dictionary and not coalition_value.is_empty():
			var coalition: Dictionary = coalition_value.duplicate(true)
			if int(coalition.get("target_id", -99)) == kingdom_id:
				coalition.clear()
			else:
				var allies_value: Variant = coalition.get("ally_ids", [])
				var allies: Array = []
				if allies_value is Array:
					for ally_value in allies_value:
						if int(ally_value) != kingdom_id and not allies.has(int(ally_value)):
							allies.append(int(ally_value))
				coalition["ally_ids"] = allies
			record["containment_coalition"] = coalition
		relations[pair_value] = record


static func change_relation(relations: Dictionary, first_id: int, second_id: int, delta: int, turn_number: int) -> int:
	var record := get_record(relations, first_id, second_id)
	var next_value := clampi(int(record.get("relation", 0)) + delta, RELATION_MIN, RELATION_MAX)
	record["relation"] = next_value
	record["last_change_turn"] = turn_number
	set_record(relations, first_id, second_id, record)
	return next_value


static func relation_label(value: int) -> String:
	if value >= 60:
		return "Дружба"
	if value >= 25:
		return "Расположение"
	if value >= -24:
		return "Нейтралитет"
	if value >= -59:
		return "Недоверие"
	return "Враждебность"


static func treaty_label(treaty_id: String) -> String:
	match treaty_id:
		"war": return "Война"
		"trade": return "Торговый договор"
		"alliance": return "Союз"
		"tribute": return "Выплата дани"
		"vassal": return "Вассалитет"
	return "Мир"


static func acceptance_chance(
		action_id: String,
		record: Dictionary,
		kingdom_id: int,
		player_power: float,
		target_power: float,
		leader_profile: Dictionary = {}
) -> int:
	var personality := get_personality_for_profile(leader_profile) if not leader_profile.is_empty() else get_personality(kingdom_id)
	var relation := int(record.get("relation", 0))
	var ratio := player_power / maxf(1.0, target_power)
	var pressure := clampf((ratio - 1.0) * 20.0, -18.0, 25.0)
	var score := 45.0 + float(relation) * 0.35
	match action_id:
		"offer_trade":
			score += float(personality.get("trade", 0))
		"offer_alliance":
			score = 30.0 + float(relation) * 0.52 + float(personality.get("alliance", 0))
			score += clampf((ratio - 1.0) * 8.0, -8.0, 10.0)
		"offer_peace":
			score = 20.0 + float(record.get("war_exhaustion", 0)) * 0.62 + float(relation) * 0.20
			score += clampf((ratio - 1.0) * 12.0, -12.0, 16.0) + float(personality.get("peace", 0))
		"demand_tribute":
			score = 22.0 + float(relation) * 0.18 + pressure * 1.35 + float(personality.get("tribute", 0))
		"demand_vassalage":
			score = 8.0 + float(relation) * 0.14 + pressure * 1.8
			score += float(record.get("war_exhaustion", 0)) * 0.28 + float(personality.get("vassal", 0))
	return clampi(roundi(score), 5, 95)


static func deterministic_acceptance(action_id: String, kingdom_id: int, turn_number: int, world_seed: int, chance: int) -> bool:
	var token := "%s:%d:%d:%d" % [action_id, kingdom_id, turn_number, world_seed]
	var roll := int(posmod(token.hash(), 100))
	return roll < clampi(chance, 0, 100)


static func process_turn(
		relations: Dictionary,
		kingdoms: Array[Dictionary],
		turn_number: int,
		world_seed: int,
		_player_power: float,
		pending_offers: Array[Dictionary],
		player_sources: Array[Vector2i] = [],
		player_profile: Dictionary = {},
		player_outpost_sources: Array[Vector2i] = [],
		autonomous_world: bool = false
) -> Dictionary:
	refresh_relationship_modifiers(relations, kingdoms, player_profile)
	var events: Array[String] = []
	var gift_transfers: Array[Dictionary] = []
	var forced_truces: Array[Dictionary] = []
	for offer_index in range(pending_offers.size() - 1, -1, -1):
		if int(pending_offers[offer_index].get("expires_turn", 0)) < turn_number:
			var expired_offer: Dictionary = pending_offers[offer_index]
			if str(expired_offer.get("action", "")) == "call_to_war":
				var caller_id := int(expired_offer.get("kingdom_id", -1))
				if caller_id >= 0 and caller_id < kingdoms.size():
					_apply_war_call_refusal(relations, caller_id, turn_number)
					events.append("Ты не ответил на призыв державы «%s». Союзники сочли молчание отказом." % str(kingdoms[caller_id].get("name", "Держава")))
			pending_offers.remove_at(offer_index)

	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			continue
		var player_record := get_record(relations, PLAYER_ID, kingdom_id)
		_tick_record(player_record, turn_number)
		set_record(relations, PLAYER_ID, kingdom_id, player_record)
		var kingdom_profile := _get_profile_for_id(kingdoms, kingdom_id, {})
		var personality_id := str(kingdom_profile.get("personality_id", personality_id_for_kingdom(kingdom_id)))
		var personality := get_personality_for_profile(kingdom_profile)
		if personality.is_empty():
			personality = get_personality(kingdom_id)
		var current_treaty := str(player_record.get("treaty", "peace"))
		if current_treaty == "war" and _should_force_truce(player_record, turn_number, false):
			_apply_forced_truce(relations, kingdoms, PLAYER_ID, kingdom_id, turn_number, events, forced_truces)
			player_record = get_record(relations, PLAYER_ID, kingdom_id)
			current_treaty = str(player_record.get("treaty", "peace"))
		if current_treaty == "peace":
			if turn_number % 3 == 0:
				var drift := int(personality.get("peace_drift", 0))
				if drift != 0:
					change_relation(relations, PLAYER_ID, kingdom_id, drift, turn_number)
					player_record = get_record(relations, PLAYER_ID, kingdom_id)
			var player_border_distance := _nearest_sources_to_cities(player_sources, kingdoms[kingdom_id].get("cities", []))
			var player_outpost_distance := _nearest_sources_to_cities(player_outpost_sources, kingdoms[kingdom_id].get("cities", []))
			var is_aggressive := personality_id in ["aggressor", "expansionist"]
			if is_aggressive and player_border_distance <= BORDER_TENSION_DISTANCE:
				var claim_cause := "outpost_encroachment" if player_outpost_distance <= 3 else "border_encroachment"
				var created_claim := create_casus_belli(relations, kingdom_id, PLAYER_ID, claim_cause, turn_number, 2 if player_border_distance <= 2 else 1)
				if not created_claim.is_empty() and int(created_claim.get("created_turn", -1)) == turn_number:
					var border_message := "%s осудило расширение твоей державы и выдвинуло претензию: %s." % [str(kingdoms[kingdom_id].get("name", "Королевство")), claim_cause]
					var border_tags: Array = ["border_expansion"]
					if claim_cause == "outpost_encroachment":
						border_tags.append("outpost_expansion")
					apply_relationship_action(relations, PLAYER_ID, kingdom_id, turn_number, "border_expansion", border_tags, 0, border_message, kingdom_profile, "", 0, player_profile)
					events.append(border_message)
				player_record = get_record(relations, PLAYER_ID, kingdom_id)
			if is_aggressive and player_border_distance <= BORDER_TENSION_DISTANCE and turn_number % BORDER_TENSION_INTERVAL == posmod(kingdom_id, BORDER_TENSION_INTERVAL):
				var player_border_penalty := 2 if player_border_distance <= 2 else 1
				change_relation(relations, PLAYER_ID, kingdom_id, -player_border_penalty, turn_number)
				player_record = get_record(relations, PLAYER_ID, kingdom_id)
		if current_treaty == "peace" and int(player_record.get("relation", 0)) <= -55 and personality_id in ["aggressor", "expansionist"] and has_active_casus_belli(player_record, turn_number, kingdom_id) and turn_number % 4 == posmod(kingdom_id, 4):
			if turn_number >= int(player_record.get("truce_until", 0)):
				var active_claims := get_active_casus_belli(player_record, turn_number, kingdom_id)
				var war_cause := str(active_claims[0].get("cause", "border_encroachment")) if not active_claims.is_empty() else "unjustified_declaration"
				set_treaty(relations, PLAYER_ID, kingdom_id, "war", turn_number)
				var war_record := get_record(relations, PLAYER_ID, kingdom_id)
				war_record["war_reason"] = war_cause
				war_record["war_initiator_id"] = kingdom_id
				war_record["war_target_id"] = PLAYER_ID
				set_record(relations, PLAYER_ID, kingdom_id, war_record)
				consume_casus_belli(relations, kingdom_id, PLAYER_ID, turn_number)
				var ai_war_message := "%s объявило тебе войну по причине: %s." % [str(kingdoms[kingdom_id].get("name", "Королевство")), war_cause]
				apply_relationship_action(relations, kingdom_id, PLAYER_ID, turn_number, "ai_declared_war", ["war_declared"], -8, ai_war_message, player_profile, "", 0, kingdom_profile)
				events.append(ai_war_message)
				player_record = get_record(relations, PLAYER_ID, kingdom_id)
		var gifting_kingdom: Dictionary = kingdoms[kingdom_id]
		var gift_transfer := _maybe_send_ai_gift(gifting_kingdom, kingdom_id, relations, turn_number, player_profile)
		kingdoms[kingdom_id] = gifting_kingdom
		if not gift_transfer.is_empty():
			gift_transfers.append(gift_transfer)
			events.append("%s отправило тебе дипломатический подарок." % str(kingdoms[kingdom_id].get("name", "Королевство")))
		_maybe_create_player_offer(
				pending_offers,
				relations,
				kingdoms[kingdom_id],
				kingdom_id,
				turn_number,
				kingdom_profile
		)

	var pair_profiles: Array[Dictionary] = []
	var pair_personalities: Array[Dictionary] = []
	var pair_militarism_scores: Array[float] = []
	var pair_city_cells: Array[Array] = []
	for kingdom_id in range(kingdoms.size()):
		var profile: Dictionary = {}
		var personality: Dictionary = {}
		if bool(kingdoms[kingdom_id].get("alive", true)):
			profile = _get_profile_for_id(kingdoms, kingdom_id, {})
			personality = get_personality_for_profile(profile)
			if personality.is_empty():
				personality = get_personality(kingdom_id)
		pair_profiles.append(profile)
		pair_personalities.append(personality)
		pair_militarism_scores.append(_ai_militarism_score(profile) if autonomous_world and not profile.is_empty() else 0.0)
		var city_cells: Array[Vector2i] = []
		var cities_value: Variant = kingdoms[kingdom_id].get("cities", [])
		if cities_value is Array:
			for city_value in cities_value:
				if city_value is Dictionary:
					city_cells.append(World.array_to_cell((city_value as Dictionary).get("cell", [])))
		pair_city_cells.append(city_cells)

	for first_id in range(kingdoms.size()):
		if not bool(kingdoms[first_id].get("alive", true)):
			continue
		for second_id in range(first_id + 1, kingdoms.size()):
			if not bool(kingdoms[second_id].get("alive", true)):
				continue
			var record := get_record(relations, first_id, second_id)
			_tick_record(record, turn_number, AUTONOMOUS_WAR_EXHAUSTION_PER_TURN if autonomous_world else 5)
			var first_profile: Dictionary = pair_profiles[first_id]
			var second_profile: Dictionary = pair_profiles[second_id]
			var first_personality: Dictionary = pair_personalities[first_id]
			var second_personality: Dictionary = pair_personalities[second_id]
			if turn_number % 3 == 0:
				var drift_total := int(first_personality.get("peace_drift", 0)) + int(second_personality.get("peace_drift", 0))
				if drift_total != 0:
					record["relation"] = clampi(int(record.get("relation", 0)) + signi(drift_total), RELATION_MIN, RELATION_MAX)
			var rival_border_distance := 999999
			if str(record.get("treaty", "peace")) == "peace":
				rival_border_distance = _nearest_city_distance_from_cells(pair_city_cells[first_id], pair_city_cells[second_id])
				if autonomous_world:
					var first_militarism := pair_militarism_scores[first_id]
					var second_militarism := pair_militarism_scores[second_id]
					var dominant_militarism := maxf(first_militarism, second_militarism)
					var autonomous_rivalry := dominant_militarism >= 1.5 and rival_border_distance <= AUTONOMOUS_RIVALRY_DISTANCE
					if autonomous_rivalry:
						if turn_number % AUTONOMOUS_RIVALRY_INTERVAL == posmod(first_id * 7 + second_id * 3, AUTONOMOUS_RIVALRY_INTERVAL):
							var pressure := 1
							if dominant_militarism >= 2.0:
								pressure += 1
							if rival_border_distance <= 36:
								pressure += 1
							if first_militarism >= 2.0 and second_militarism >= 2.0:
								pressure += 1
							if int(record.get("relation", 0)) < 0:
								pressure += 1
							record["relation"] = clampi(int(record.get("relation", 0)) - pressure, RELATION_MIN, RELATION_MAX)
							record["last_rivalry_pressure_turn"] = turn_number
					if int(record.get("relation", 0)) <= AUTONOMOUS_RIVALRY_CLAIM_RELATION:
						set_record(relations, first_id, second_id, record)
						var claimant_id := first_id if first_militarism >= second_militarism else second_id
						var severity := 2 if rival_border_distance <= 36 else 1
						create_casus_belli(relations, claimant_id, second_id if claimant_id == first_id else first_id, "border_encroachment", turn_number, severity)
						record = get_record(relations, first_id, second_id)
				else:
					var first_is_aggressive := str(first_profile.get("personality_id", personality_id_for_kingdom(first_id))) in ["aggressor", "expansionist"]
					var second_is_aggressive := str(second_profile.get("personality_id", personality_id_for_kingdom(second_id))) in ["aggressor", "expansionist"]
					var local_rivalry := first_is_aggressive or second_is_aggressive
					if local_rivalry and rival_border_distance <= BORDER_TENSION_DISTANCE and int(record.get("relation", 0)) <= -50:
						set_record(relations, first_id, second_id, record)
						var claimant_id := first_id if first_is_aggressive else second_id
						var disputed_id := second_id if claimant_id == first_id else first_id
						create_casus_belli(relations, claimant_id, disputed_id, "border_encroachment", turn_number, 2 if rival_border_distance <= 2 else 1)
						record = get_record(relations, first_id, second_id)
					if local_rivalry and rival_border_distance <= BORDER_TENSION_DISTANCE and turn_number % BORDER_TENSION_INTERVAL == posmod(first_id * 7 + second_id * 3, BORDER_TENSION_INTERVAL):
						var ai_border_penalty := 2 if rival_border_distance <= 2 else 1
						record["relation"] = clampi(int(record.get("relation", 0)) - ai_border_penalty, RELATION_MIN, RELATION_MAX)
			# Persist the just-ticked record before set_treaty reads and updates it.
			set_record(relations, first_id, second_id, record)
			var ai_treaty := str(record.get("treaty", "peace"))
			var ai_relation := int(record.get("relation", 0))
			if ai_treaty == "war" and _should_force_truce(record, turn_number, autonomous_world):
				_apply_forced_truce(relations, kingdoms, first_id, second_id, turn_number, events, forced_truces)
			elif ai_treaty == "peace" and ai_relation >= 35 and turn_number > 1 and posmod(turn_number + first_id * 7 + second_id * 11, 13) == 0:
				set_treaty(relations, first_id, second_id, "trade", turn_number, TRADE_DURATION)
				events.append("%s и %s заключили торговый договор." % [str(kingdoms[first_id].get("name", "Держава")), str(kingdoms[second_id].get("name", "Держава"))])
			elif ai_treaty == "trade" and ai_relation >= 60 and posmod(turn_number + first_id * 5 + second_id * 3, 17) == 0:
				set_treaty(relations, first_id, second_id, "alliance", turn_number, ALLIANCE_DURATION)
				events.append("%s и %s заключили союз." % [str(kingdoms[first_id].get("name", "Держава")), str(kingdoms[second_id].get("name", "Держава"))])
			elif ai_treaty == "peace" and ai_relation <= (AUTONOMOUS_WAR_DECLARE_RELATION if autonomous_world else -60) and turn_number >= int(record.get("truce_until", 0)) and turn_number % 4 == posmod(first_id + second_id, 4) and has_active_casus_belli(record, turn_number) and (not autonomous_world or (not _kingdom_has_autonomous_war(relations, first_id, kingdoms.size()) and not _kingdom_has_autonomous_war(relations, second_id, kingdoms.size()))):
				var active_claims := get_active_casus_belli(record, turn_number)
				var war_claim: Dictionary = active_claims[0] if not active_claims.is_empty() else {}
				var claimant_id := int(war_claim.get("claimant_id", first_id))
				var war_cause := str(war_claim.get("cause", "unjustified_declaration"))
				var war_target_id := second_id if claimant_id == first_id else first_id
				set_treaty(relations, first_id, second_id, "war", turn_number)
				var war_record := get_record(relations, first_id, second_id)
				war_record["war_reason"] = war_cause
				war_record["war_started_turn"] = turn_number
				war_record["war_initial_distance"] = clampi(rival_border_distance, 0, 180) if autonomous_world else 0
				war_record["war_initiator_id"] = claimant_id
				war_record["war_target_id"] = war_target_id
				set_record(relations, first_id, second_id, war_record)
				consume_casus_belli(relations, claimant_id, war_target_id, turn_number)
				change_relation(relations, first_id, second_id, -8, turn_number)
				var war_call := _maybe_create_player_war_call(pending_offers, relations, kingdoms, first_id, second_id, turn_number)
				if not war_call.is_empty():
					events.append("%s призывает тебя вступить в войну против державы «%s». Ответ нужен за 3 хода." % [str(kingdoms[int(war_call.get("kingdom_id", first_id))].get("name", "Держава")), str(kingdoms[int(war_call.get("enemy_kingdom_id", second_id))].get("name", "Держава"))])
				events.append("%s и %s начали войну по причине: %s." % [str(kingdoms[first_id].get("name", "Держава")), str(kingdoms[second_id].get("name", "Держава")), war_cause])
			elif ai_treaty == "war" and int(record.get("war_exhaustion", 0)) >= 50 and turn_number % 4 == posmod(first_id + second_id, 4):
				var war_started_turn := int(record.get("war_started_turn", record.get("last_change_turn", turn_number)))
				var war_age := maxi(0, turn_number - war_started_turn)
				var minimum_war_duration := 0
				if autonomous_world:
					minimum_war_duration = clampi(int(record.get("war_initial_distance", 0)) * AUTONOMOUS_WAR_MIN_DISTANCE_MULTIPLIER + 12, AUTONOMOUS_WAR_MIN_DURATION_MIN, AUTONOMOUS_WAR_MIN_DURATION_MAX)
				if not autonomous_world or war_age >= minimum_war_duration:
					var first_peace := float(first_personality.get("peace", 0))
					var second_peace := float(second_personality.get("peace", 0))
					var peace_score := 25.0 + float(record.get("war_exhaustion", 0)) * 0.55 + float(ai_relation) * 0.12 + (first_peace + second_peace) * 0.5
					var peace_chance := clampi(roundi(peace_score), 5, 95)
					if deterministic_acceptance("ai_peace", second_id, turn_number + first_id * 13, world_seed, peace_chance):
						set_treaty(relations, first_id, second_id, "peace", turn_number)
						var peace_record := get_record(relations, first_id, second_id)
						peace_record["truce_until"] = turn_number + TRUCE_DURATION
						peace_record["war_reason"] = "resolved"
						set_record(relations, first_id, second_id, peace_record)
						_clear_pair_war_state(kingdoms, first_id, second_id)
						change_relation(relations, first_id, second_id, 8, turn_number)
						events.append("%s и %s заключили мир после истощительной войны." % [str(kingdoms[first_id].get("name", "Держава")), str(kingdoms[second_id].get("name", "Держава"))])

	for kingdom_id in range(kingdoms.size()):
		if not bool(kingdoms[kingdom_id].get("alive", true)):
			continue
		var statement := update_public_statement(relations, kingdom_id, PLAYER_ID, turn_number, str(kingdoms[kingdom_id].get("name", "Королевство")), "твоей державой")
		if not statement.is_empty():
			events.append(str(statement.get("text", "")))
	return {"events": events, "offers": pending_offers, "gift_transfers": gift_transfers, "forced_truces": forced_truces}


static func _should_force_truce(record: Dictionary, turn_number: int, autonomous_world: bool = false) -> bool:
	if str(record.get("treaty", "peace")) != "war":
		return false
	var war_started_turn := int(record.get("war_started_turn", 0))
	if war_started_turn <= 0:
		war_started_turn = turn_number
		record["war_started_turn"] = war_started_turn
	var war_age := maxi(0, turn_number - war_started_turn)
	if war_age > FORCE_TRUCE_MAX_WAR_DURATION_TURNS:
		return true
	if int(record.get("war_exhaustion", 0)) < FORCE_TRUCE_WAR_EXHAUSTION:
		return false
	# В автономном Live World сохраняем существующий минимум длительности
	# дальнего конфликта. Истощение уже достигло 100, но перемирие не может
	# нарушить ранее заданный минимальный срок; предел в 240 ходов выше него.
	if autonomous_world:
		var minimum_war_duration := clampi(
			int(record.get("war_initial_distance", 0)) * AUTONOMOUS_WAR_MIN_DISTANCE_MULTIPLIER + 12,
			AUTONOMOUS_WAR_MIN_DURATION_MIN,
			AUTONOMOUS_WAR_MIN_DURATION_MAX
		)
		return war_age >= minimum_war_duration
	return true


static func _apply_forced_truce(
		relations: Dictionary,
		kingdoms: Array[Dictionary],
		first_id: int,
		second_id: int,
		turn_number: int,
		events: Array[String],
		forced_truces: Array[Dictionary]
) -> void:
	var record := get_record(relations, first_id, second_id)
	var exhaustion := int(record.get("war_exhaustion", 0))
	var war_started_turn := int(record.get("war_started_turn", turn_number))
	var war_age := maxi(0, turn_number - war_started_turn)
	var reason := "боевого истощения" if exhaustion >= FORCE_TRUCE_WAR_EXHAUSTION else "продолжительности войны"
	var first_name := "твоей державой" if first_id == PLAYER_ID else _kingdom_name_for_id(kingdoms, first_id)
	var second_name := "твоей державой" if second_id == PLAYER_ID else _kingdom_name_for_id(kingdoms, second_id)
	var message := "Из-за %s державы «%s» и «%s» заключили принудительное перемирие." % [reason, first_name, second_name]
	set_treaty(relations, first_id, second_id, "peace", turn_number)
	var peace_record := get_record(relations, first_id, second_id)
	peace_record["truce_until"] = turn_number + TRUCE_DURATION
	peace_record["war_reason"] = "resolved"
	set_record(relations, first_id, second_id, peace_record)
	var relation_before := int(peace_record.get("relation", 0))
	var relation_after := change_relation(relations, first_id, second_id, FORCE_TRUCE_RELATION_BONUS, turn_number)
	append_relationship_event(relations, first_id, second_id, turn_number, "peace_made", message, relation_after - relation_before)
	_clear_pair_war_state(kingdoms, first_id, second_id)
	events.append(message)
	forced_truces.append({
		"first_id": first_id,
		"second_id": second_id,
		"turn": turn_number,
		"war_age": war_age,
		"war_exhaustion": exhaustion,
	})


static func _kingdom_name_for_id(kingdoms: Array[Dictionary], kingdom_id: int) -> String:
	for kingdom in kingdoms:
		if int(kingdom.get("id", -999)) == kingdom_id:
			return str(kingdom.get("name", "Держава"))
	return "Держава %d" % kingdom_id


static func _clear_pair_war_state(kingdoms: Array[Dictionary], first_id: int, second_id: int) -> void:
	for kingdom_index in range(kingdoms.size()):
		var kingdom: Dictionary = kingdoms[kingdom_index]
		var kingdom_id := int(kingdom.get("id", kingdom_index))
		if kingdom_id not in [first_id, second_id]:
			continue
		var enemy_id := second_id if kingdom_id == first_id else first_id
		var target_id := int(kingdom.get("war_target_kingdom_id", -99))
		if target_id == enemy_id:
			kingdom["war_target_kingdom_id"] = -99
			kingdom["war_target_kind"] = ""
			kingdom["war_target_city_index"] = -1
			kingdom["war_target_cell"] = []
			kingdom["war_target_key"] = ""
			kingdom["war_target_lock_until_turn"] = 0
			kingdom["war_movement_status"] = "idle"
			kingdom["war_stall_count"] = 0
			kingdom["war_movement_reason"] = ""
			kingdom["army_route_target_key"] = ""
			kingdom["army_route_detour_active"] = false
			kingdom["army_route_path"] = []
			kingdom["army_route_path_target_cell"] = []
			kingdom["siege_retry_target_key"] = ""
			kingdom["siege_retry_after_turn"] = 0
			kingdom.erase("pending_player_siege")
			if int(kingdom.get("target_kingdom_id", -999)) == enemy_id:
				kingdom["target_kingdom_id"] = -99
		elif int(kingdom.get("target_kingdom_id", -999)) == enemy_id:
			kingdom["target_kingdom_id"] = -99
		var cities_value: Variant = kingdom.get("cities", [])
		if cities_value is Array:
			var cities: Array = cities_value
			var cities_changed := false
			for city_index in range(cities.size()):
				if not cities[city_index] is Dictionary:
					continue
				var city: Dictionary = cities[city_index]
				var siege_value: Variant = city.get("siege_state", {})
				if siege_value is Dictionary and not siege_value.is_empty() and int(siege_value.get("attacker_id", -999)) == enemy_id:
					city["siege_state"] = {}
					cities[city_index] = city
					cities_changed = true
			if cities_changed:
				kingdom["cities"] = cities
		kingdoms[kingdom_index] = kingdom


static func _kingdom_has_autonomous_war(relations: Dictionary, kingdom_id: int, kingdom_count: int) -> bool:
	for other_id in range(kingdom_count):
		if other_id == kingdom_id:
			continue
		var pair_record := get_record(relations, kingdom_id, other_id)
		if str(pair_record.get("treaty", "peace")) == "war":
			return true
	return false


static func _ai_militarism_score(profile: Dictionary) -> float:
	var personality_id := str(profile.get("personality_id", ""))
	match personality_id:
		"aggressor":
			return 3.0
		"expansionist":
			return 2.0
		_:
			return 0.0


static func _nearest_sources_to_cities(sources: Array[Vector2i], city_values: Variant) -> int:
	if sources.is_empty() or not city_values is Array:
		return 999999
	var nearest := 999999
	for city_value in city_values:
		if not city_value is Dictionary:
			continue
		var city_cell := World.array_to_cell(city_value.get("cell", []))
		for source_cell in sources:
			nearest = mini(nearest, World.hex_distance(source_cell, city_cell))
	return nearest


static func _nearest_city_distance_from_cells(first_cells: Array, second_cells: Array) -> int:
	if first_cells.is_empty() or second_cells.is_empty():
		return 999999
	var nearest := 999999
	for first_cell_value in first_cells:
		var first_cell: Vector2i = first_cell_value
		for second_cell_value in second_cells:
			var second_cell: Vector2i = second_cell_value
			nearest = mini(nearest, World.hex_distance(first_cell, second_cell))
	return nearest


static func _nearest_city_distance(first_values: Variant, second_values: Variant) -> int:
	if not first_values is Array or not second_values is Array:
		return 999999
	var nearest := 999999
	for first_value in first_values:
		if not first_value is Dictionary:
			continue
		var first_cell := World.array_to_cell(first_value.get("cell", []))
		for second_value in second_values:
			if not second_value is Dictionary:
				continue
			var second_cell := World.array_to_cell(second_value.get("cell", []))
			nearest = mini(nearest, World.hex_distance(first_cell, second_cell))
	return nearest


static func _tick_record(record: Dictionary, turn_number: int, war_exhaustion_step: int = 5) -> void:
	var treaty := str(record.get("treaty", "peace"))
	var expires := int(record.get("treaty_until", 0))
	var raw_claims: Variant = record.get("casus_belli", [])
	var active_claims: Array[Dictionary] = []
	if raw_claims is Array:
		for claim_value in raw_claims:
			if claim_value is Dictionary and (bool(claim_value.get("permanent", false)) or int(claim_value.get("expires_turn", 0)) >= turn_number):
				active_claims.append(claim_value)
	record["casus_belli"] = active_claims
	if treaty != "war" and expires > 0 and turn_number > expires:
		record["treaty"] = "peace"
		record["treaty_until"] = 0
		record["overlord_id"] = -99
		record["last_change_turn"] = turn_number
		record["relation"] = clampi(int(record.get("relation", 0)) - 5, RELATION_MIN, RELATION_MAX)
		treaty = "peace"
	if treaty == "war":
		if int(record.get("war_started_turn", 0)) <= 0:
			record["war_started_turn"] = maxi(1, turn_number)
		record["war_exhaustion"] = clampi(int(record.get("war_exhaustion", 0)) + maxi(0, war_exhaustion_step), 0, 100)
	elif treaty == "trade":
		record["relation"] = clampi(int(record.get("relation", 0)) + 1, RELATION_MIN, RELATION_MAX)
	elif treaty == "alliance":
		record["relation"] = clampi(int(record.get("relation", 0)) + 2, RELATION_MIN, RELATION_MAX)
	elif treaty == "vassal":
		record["relation"] = clampi(int(record.get("relation", 0)) + 1, RELATION_MIN, RELATION_MAX)
	elif treaty == "tribute":
		record["relation"] = clampi(int(record.get("relation", 0)) + 1, RELATION_MIN, RELATION_MAX)


static func _maybe_send_ai_gift(kingdom: Dictionary, kingdom_id: int, relations: Dictionary, turn_number: int, player_profile: Dictionary) -> Dictionary:
	if player_profile.is_empty() or not bool(kingdom.get("alive", true)):
		return {}
	var record := get_record(relations, kingdom_id, PLAYER_ID)
	var treaty := str(record.get("treaty", "peace"))
	var relation := int(record.get("relation", 0))
	var profile_value: Variant = kingdom.get("diplomacy_profile", {})
	var profile: Dictionary = profile_value if profile_value is Dictionary else {}
	var personality_id := str(profile.get("personality_id", ""))
	if relation < 35 or treaty not in ["peace", "trade", "alliance"] or personality_id not in ["merchant", "honorable"]:
		return {}
	var last_received_gift_turn := int(record.get("last_received_gift_turn", 0))
	if (last_received_gift_turn > 0 and turn_number - last_received_gift_turn < AI_GIFT_COOLDOWN_TURNS) or posmod(turn_number + kingdom_id * 5, 13) != 0:
		return {}
	var remaining_gain := maxi(0, MAX_AI_GIFT_RELATION_GAIN - int(record.get("ai_gift_relation_gained", 0)))
	var gift_delta := mini(maxi(0, 3 + calculate_action_reaction(player_profile, ["gift", "generous", "trade_focused"], profile)), remaining_gain)
	if gift_delta <= 0:
		return {}
	var cities_value: Variant = kingdom.get("cities", [])
	var cities: Array = cities_value if cities_value is Array else []
	if cities.is_empty() or not cities[0] is Dictionary:
		return {}
	var capital: Dictionary = cities[0]
	var capital_gold := maxi(0, int(capital.get("gold", 0)))
	if capital_gold < AI_GIFT_GOLD:
		return {}
	capital["gold"] = capital_gold - AI_GIFT_GOLD
	cities[0] = capital
	kingdom["cities"] = cities
	var next_relation := clampi(relation + gift_delta, RELATION_MIN, RELATION_MAX)
	gift_delta = next_relation - relation
	record["relation"] = next_relation
	record["last_change_turn"] = turn_number
	record["last_received_gift_turn"] = turn_number
	record["ai_gift_relation_gained"] = int(record.get("ai_gift_relation_gained", 0)) + maxi(0, gift_delta)
	_append_history_to_record(record, kingdom_id, PLAYER_ID, turn_number, "ai_gift", "%s прислало тебе подарок: %d золота." % [str(kingdom.get("name", "Держава")), AI_GIFT_GOLD], gift_delta)
	set_record(relations, kingdom_id, PLAYER_ID, record)
	return {"kingdom_id": kingdom_id, "gold": AI_GIFT_GOLD}

static func _maybe_create_player_offer(
		pending_offers: Array[Dictionary],
		relations: Dictionary,
		kingdom: Dictionary,
		kingdom_id: int,
		turn_number: int,
		leader_profile: Dictionary = {}
) -> void:
	if pending_offers.size() >= MAX_PENDING_OFFERS:
		return
	for existing in pending_offers:
		if int(existing.get("kingdom_id", -1)) == kingdom_id:
			return
	var record := get_record(relations, PLAYER_ID, kingdom_id)
	var treaty := str(record.get("treaty", "peace"))
	var relation := int(record.get("relation", 0))
	var last_offer := int(record.get("last_offer_turn", 0))
	if turn_number - last_offer < 4:
		return
	var action_id := ""
	var personality := str(leader_profile.get("personality_id", ""))
	if personality.is_empty():
		personality = str(kingdom.get("diplomacy_profile", {}).get("personality_id", personality_id_for_kingdom(kingdom_id)))
	if treaty == "war" and int(record.get("war_exhaustion", 0)) >= 35 and turn_number % 2 == 0:
		action_id = "offer_peace"
	elif treaty == "trade" and relation >= 55 and turn_number % 5 == 2:
		action_id = "offer_alliance"
	elif treaty == "peace" and relation >= 18 and (personality == "merchant" or personality == "honorable") and turn_number % 4 == 1:
		action_id = "offer_trade"
	if action_id.is_empty():
		return
	var offer := {
		"offer_id": "%d:%s:%d" % [kingdom_id, action_id, turn_number],
		"kingdom_id": kingdom_id,
		"action": action_id,
		"created_turn": turn_number,
		"expires_turn": turn_number + OFFER_LIFETIME,
	}
	pending_offers.append(offer)
	record["last_offer_turn"] = turn_number
	set_record(relations, PLAYER_ID, kingdom_id, record)


static func treaty_is_active(record: Dictionary, turn_number: int) -> bool:
	var treaty := str(record.get("treaty", "peace"))
	if treaty == "war" or treaty == "peace":
		return true
	var expires := int(record.get("treaty_until", 0))
	return expires <= 0 or turn_number <= expires
