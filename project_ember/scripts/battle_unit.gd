class_name BattleUnit
extends CharacterBody3D

const BattleUnitVisualsScript = preload("res://scripts/battle_unit_visuals.gd")
const CombatSpriteLibraryScript = preload("res://scripts/combat_sprite_library.gd")
const CommanderSpriteLibraryScript = preload("res://scripts/commander_sprite_library.gd")
const VisualCacheScript = preload("res://scripts/visual_cache.gd")
const Palette = preload("res://scripts/art_palette.gd")
const BattlefieldRulesScript = preload("res://scripts/battlefield_rules.gd")
const BattleFlankingScript = preload("res://scripts/battle_flanking.gd")
const CombatStatusCatalogScript = preload("res://scripts/combat_status_catalog.gd")
const HeroAbilityCatalogScript = preload("res://scripts/hero_ability_catalog.gd")
const BattleAITacticsScript = preload("res://scripts/battle_ai_tactics.gd")
const CommanderStatsScript = preload("res://scripts/commander_stats.gd")
const VisualAssetCatalogScript = preload("res://scripts/visual_asset_catalog.gd")

signal eliminated(unit: BattleUnit, killer: BattleUnit)

enum OrderMode {
	AUTO,
	MOVE,
	ATTACK,
	ATTACK_MOVE,
	HOLD,
	STOP,
	RETREAT,
}

enum UnitRole {
	MELEE,
	RANGED,
	SPEAR,
	CAVALRY,
	COMMANDER,
}

# Enemy units actively seek the opposing army across the tactical field.
# The player army gets a wider search only when the enemy commander is the
# last remaining opponent, preventing a battle from stalling after the army falls.
const ENEMY_AUTO_ENGAGEMENT_RANGE := 30.0
const LAST_ENEMY_COMMANDER_CHASE_RANGE := 32.0
const ENEMY_RETREAT_REENGAGE_DELAY := 12.0

const UNIT_CATALOG_SCRIPT = preload("res://scripts/unit_catalog.gd")
const ArmyUpgradeCatalogScript = preload("res://scripts/army_upgrade_catalog.gd")

@export var team: int = 0 # 0 = player, 1 = enemy
@export_enum("Мечник", "Лучник", "Копейщик", "Кавалерист", "Командир") var role: int = UnitRole.MELEE
@export var move_speed: float = 3.8
@export var max_health: float = 100.0
@export var attack_damage: float = 16.0
@export var attack_range: float = 1.55
@export var attack_cooldown: float = 1.0
@export var detection_range: float = 13.0
@export var preferred_range: float = 1.4
@export var projectile_speed: float = 12.0
var armor: float = 0.0
var territory_armor_bonus: float = 0.0
var anti_cavalry_multiplier: float = 1.0
var charge_multiplier: float = 1.0
var commander_level: int = 1
var commander_leadership: int = 0
var commander_tactics: int = 0
var commander_might: int = 0
var commander_equipment_modifiers: Dictionary = {}
var command_damage_bonus: float = 0.0
var command_speed_bonus: float = 0.0
var command_aura_timer: float = 0.0
var rally_damage_bonus: float = 0.0
var rally_speed_bonus: float = 0.0
var rally_timer: float = 0.0
var rally_cooldown_timer: float = 0.0
var hero_ability_effects: Dictionary = {}

var health: float
var starting_health: float = -1.0
var kills: int = 0
var damage_dealt: float = 0.0
var experience: int = 0
var army_upgrade_rank: int = 0
var _attack_timer: float = 0.0
var _charge_timer: float = 0.0
var _moving_fast: bool = false
var _charge_armed: bool = false
var _destination: Vector3 = Vector3.ZERO
var _order_mode: OrderMode = OrderMode.AUTO
var _target: BattleUnit
var _retreat_cooldown_timer: float = 0.0
var _retreat_reengage_after_arrival: bool = false
var _has_used_auto_retreat: bool = false
static var _active_corpse_count: int = 0
const CORPSE_KEEP_SECONDS := 8.0
const CORPSE_FADE_SECONDS := 2.0

var _selection_ring: MeshInstance3D
var _health_background: MeshInstance3D
var _health_fill: MeshInstance3D
var _health_fill_material: StandardMaterial3D
var _visual_root: Node3D
var _body_mesh: MeshInstance3D
var _action_mesh: MeshInstance3D
var _action_rest_position: Vector3 = Vector3.ZERO
var _action_rest_rotation: Vector3 = Vector3.ZERO
var _combat_sprite: AnimatedSprite3D
var visual_override_id: String = ""
var _active_attack_animation: StringName = &""
var _attack_variant: bool = false
var _hit_recoil_timer: float = 0.0
var _hit_recoil_direction: Vector3 = Vector3.ZERO
var _attack_lunge_direction: Vector3 = Vector3.ZERO
var _sprite_facing_flip: bool = false
var _pending_hit_target: BattleUnit
var _pending_hit_damage: float = 0.0
var _pending_hit_timer: float = -1.0
var _pending_hit_charge: bool = false
var _pending_projectile_target: BattleUnit
var _pending_projectile_timer: float = -1.0
var _animation_clock: float = 0.0
var _attack_animation_elapsed: float = -1.0
var _attack_animation_duration: float = 0.38
var _attack_animation_is_charge: bool = false
var _rally_animation_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _is_selected: bool = false
var _is_targeted: bool = false
var _is_corpse: bool = false
var _corpse_elapsed: float = 0.0
var _corpse_roll_direction: float = 1.0

# Tactical terrain is derived from the active battle and is never written to campaign saves.
var battlefield_biome_id: String = "grassland"
var battlefield_seed: int = 841207
var battlefield_field_size: Vector2 = Vector2(38.0, 26.0)
var combat_facing_direction: Vector3 = Vector3.RIGHT
var exposed_timer: float = 0.0
var flank_attack_count: int = 0
var _pending_hit_exposes_target: bool = false
var _status_marker: Label3D



func _ready() -> void:
	combat_facing_direction = Vector3.RIGHT if team == 0 else Vector3.LEFT
	_apply_role_stats()
	health = max_health if starting_health < 0.0 else clampf(starting_health, 0.0, max_health)
	collision_layer = 2
	collision_mask = 0
	add_to_group("battle_units")
	_build_visuals()
	_update_health_bar()


func _apply_role_stats() -> void:
	if role == UnitRole.COMMANDER:
		var commander_record := {
			"level": clampi(commander_level, 1, 30),
			"skills": {
				"leadership": clampi(commander_leadership, 0, 5),
				"tactics": clampi(commander_tactics, 0, 5),
				"might": clampi(commander_might, 0, 5),
			},
		}
		var commander_stats := CommanderStatsScript.calculate(commander_record, commander_equipment_modifiers, territory_armor_bonus)
		commander_level = int(commander_stats.get("level", 1))
		commander_leadership = int(commander_stats.get("leadership", 0))
		commander_tactics = int(commander_stats.get("tactics", 0))
		commander_might = int(commander_stats.get("might", 0))
		max_health = float(commander_stats.get("max_health", 210.0))
		move_speed = float(commander_stats.get("move_speed", 4.0))
		attack_damage = float(commander_stats.get("attack_damage", 24.0))
		attack_range = float(commander_stats.get("attack_range", 1.9))
		attack_cooldown = float(commander_stats.get("attack_cooldown", 0.88))
		detection_range = float(commander_stats.get("detection_range", 16.0))
		preferred_range = float(commander_stats.get("preferred_range", 1.7))
		projectile_speed = float(commander_stats.get("projectile_speed", 0.0))
		armor = float(commander_stats.get("armor", 4.0))
		anti_cavalry_multiplier = 1.0
		charge_multiplier = 1.0
		return
	var data: Dictionary = UNIT_CATALOG_SCRIPT.get_data(_get_role_id())
	max_health = float(data.get("max_health", 125.0))
	move_speed = float(data.get("move_speed", 3.8))
	attack_damage = float(data.get("damage", 19.0))
	attack_range = float(data.get("attack_range", 1.65))
	attack_cooldown = float(data.get("attack_cooldown", 0.9))
	detection_range = float(data.get("detection_range", 13.0))
	preferred_range = float(data.get("preferred_range", 1.4))
	projectile_speed = float(data.get("projectile_speed", 0.0))
	armor = float(data.get("armor", 0.0))
	anti_cavalry_multiplier = float(data.get("anti_cavalry_multiplier", 1.0))
	charge_multiplier = float(data.get("charge_multiplier", 1.0))
	var veterancy_data := UNIT_CATALOG_SCRIPT.get_veterancy_data(experience)
	attack_damage *= float(veterancy_data.get("damage_multiplier", 1.0))
	armor += float(veterancy_data.get("armor_bonus", 0.0))
	var upgrade_data := ArmyUpgradeCatalogScript.get_bonuses(_get_role_id(), army_upgrade_rank)
	attack_damage *= float(upgrade_data.get("damage_multiplier", 1.0))
	armor += float(upgrade_data.get("armor_bonus", 0.0))
	armor += territory_armor_bonus
	anti_cavalry_multiplier += float(upgrade_data.get("anti_cavalry_bonus", 0.0))
	charge_multiplier += float(upgrade_data.get("charge_bonus", 0.0))


func _get_role_id() -> String:
	return UNIT_CATALOG_SCRIPT.get_role_for_battle_index(role)

func _play_battle_feedback(effect_id: String, sound_id: String, world_position: Vector3, source_team: int, direction: Vector3 = Vector3.ZERO) -> void:
	var scene_tree := get_tree()
	if scene_tree == null:
		return
	var manager := scene_tree.get_first_node_in_group("battle_effects")
	if not is_instance_valid(manager):
		return
	if not effect_id.is_empty() and manager.has_method("spawn_effect"):
		manager.call("spawn_effect", effect_id, world_position, source_team, direction)
	if not sound_id.is_empty() and manager.has_method("play_sound"):
		manager.call("play_sound", sound_id, world_position)


func _get_damage_sound(attacker: BattleUnit) -> String:
	if not is_instance_valid(attacker):
		return "arrow_impact"
	match attacker.role:
		UnitRole.SPEAR:
			return "spear"
		UnitRole.CAVALRY:
			return "cavalry"
		UnitRole.RANGED:
			return "arrow_impact"
		_:
			return "melee"


func _build_visuals() -> void:
	var sprite_frames: SpriteFrames
	if visual_override_id == "red_knight":
		sprite_frames = VisualAssetCatalogScript.get_red_knight_frames()
	elif not visual_override_id.is_empty():
		sprite_frames = VisualAssetCatalogScript.get_monster_frames(visual_override_id)
	elif role == UnitRole.COMMANDER:
		# Prefer the dedicated commander set when it is supplied with a playable
		# owner build. Otherwise keep commanders visible using the same-faction
		# Tiny Swords warrior frames; no procedural or low-poly fallback is used.
		if CommanderSpriteLibraryScript.has_assets(team):
			sprite_frames = CommanderSpriteLibraryScript.get_frames(team)
		else:
			sprite_frames = CombatSpriteLibraryScript.get_frames(team, UnitRole.MELEE)
	else:
		sprite_frames = CombatSpriteLibraryScript.get_frames(team, role)
	if is_instance_valid(sprite_frames):
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)
		_combat_sprite = AnimatedSprite3D.new()
		_combat_sprite.name = "CombatSprite"
		_combat_sprite.sprite_frames = sprite_frames
		_combat_sprite.position.y = 1.12 if role == UnitRole.CAVALRY or (not visual_override_id.is_empty() and visual_override_id != "red_knight") else (0.70 if visual_override_id == "red_knight" else 0.80)
		_combat_sprite.pixel_size = 0.07 if not visual_override_id.is_empty() and visual_override_id != "red_knight" else (0.026 if role == UnitRole.CAVALRY or visual_override_id == "red_knight" else 0.0175)
		# Face the actual camera in both desktop OpenGL and Android GLES.
		# FIXED_Y can collapse the vertical sprite plane at shallow mobile
		# viewports; full billboard keeps the complete pixel frame readable.
		_combat_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_combat_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# Use ordinary alpha blending for mobile Compatibility drivers. Their
		# alpha-discard path can drop the entire AtlasTexture frame on some GPUs.
		_combat_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		_combat_sprite.shaded = false
		_combat_sprite.transparent = true
		_combat_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sprite_facing_flip = team == 1
		_combat_sprite.flip_h = _sprite_facing_flip
		if role == UnitRole.COMMANDER:
			_combat_sprite.scale = Vector3.ONE * 1.10
		elif role == UnitRole.SPEAR:
			# The lancer sheet includes a long pike; enlarge the sprite so the
			# soldier remains legible at the same zoom as other infantry.
			_combat_sprite.scale = Vector3(1.08, 1.42, 1.0)
		elif role == UnitRole.CAVALRY:
			_combat_sprite.scale = Vector3(1.05, 1.05, 1.0)
		_combat_sprite.play("idle")
		_visual_root.add_child(_combat_sprite)
	else:
		# The public source checkout intentionally omits the licensed Tiny Swords atlas.
		# Keep the stable visual-root contract but never replace pixel-art soldiers
		# with procedural low-poly models. A playable package must include the atlas.
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	# Keep the original gameplay collision capsule and its role-specific dimensions.
	var body_radius := 0.38
	var body_height := 1.65
	var body_y := 0.84
	if role == UnitRole.RANGED:
		body_radius = 0.32
		body_height = 1.55
		body_y = 0.78
	elif role == UnitRole.SPEAR:
		body_radius = 0.36
		body_height = 1.65
		body_y = 0.84
	elif role == UnitRole.CAVALRY:
		body_radius = 0.60
		body_height = 1.85
		body_y = 0.88
	elif role == UnitRole.COMMANDER:
		body_radius = 0.46
		body_height = 2.10
		body_y = 1.05

	var collision := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = body_radius
	capsule_shape.height = body_height
	collision.position.y = body_y
	collision.shape = capsule_shape
	add_child(collision)

	_create_selection_ring()
	_create_health_bar()


func _create_status_marker() -> void:
	_status_marker = Label3D.new()
	_status_marker.name = "StatusExposedMarker"
	_status_marker.text = "!"
	_status_marker.font_size = 64
	_status_marker.pixel_size = 0.0045
	_status_marker.outline_size = 12
	_status_marker.modulate = Color(1.0, 0.68, 0.20, 1.0)
	_status_marker.position = Vector3(0.0, 2.30, 0.0)
	_status_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_marker.visible = false
	add_child(_status_marker)


func apply_exposed(duration: float = BattleFlankingScript.EXPOSED_DURATION) -> void:
	if health <= 0.0 or _is_corpse:
		return
	exposed_timer = maxf(exposed_timer, duration)
	if not is_instance_valid(_status_marker):
		_create_status_marker()
	_status_marker.visible = true


func get_combat_facing_direction() -> Vector3:
	return combat_facing_direction


func get_terrain_effects() -> Dictionary:
	return BattlefieldRulesScript.get_effects_at_position(
		global_position,
		battlefield_biome_id,
		battlefield_field_size,
		battlefield_seed,
		role
	)


func _create_selection_ring() -> void:
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "SelectionRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.48
	ring_mesh.outer_radius = 0.58
	ring_mesh.rings = 6
	ring_mesh.ring_segments = 12
	_selection_ring.mesh = VisualCacheScript.get_mesh("unit:ring:shared_mesh", func() -> Mesh:
		return ring_mesh
	)
	_selection_ring.position.y = 0.055
	_selection_ring.material_override = VisualCacheScript.get_material("unit:ring:selection", func() -> Material:
		var material := StandardMaterial3D.new()
		material.albedo_color = Palette.GOLD_LIGHT
		material.emission_enabled = true
		material.emission = Palette.GOLD.darkened(0.55)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return material
	)
	_selection_ring.visible = false
	add_child(_selection_ring)


func _create_health_bar() -> void:
	var bar_y := 2.02 if role == UnitRole.CAVALRY else 1.82

	_health_background = MeshInstance3D.new()
	_health_background.name = "HealthBackground"
	var background_mesh := BoxMesh.new()
	background_mesh.size = Vector3(1.02, 0.10, 0.08)
	_health_background.mesh = VisualCacheScript.get_mesh("unit:health:background_mesh", func() -> Mesh:
		return background_mesh
	)
	_health_background.position.y = bar_y
	_health_background.material_override = VisualCacheScript.get_material("unit:health:background", func() -> Material:
		var material := StandardMaterial3D.new()
		material.albedo_color = Palette.UI_BRONZE_DARK
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return material
	)
	_health_background.visible = false
	add_child(_health_background)

	_health_fill = MeshInstance3D.new()
	_health_fill.name = "HealthFill"
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(0.92, 0.065, 0.09)
	_health_fill.mesh = VisualCacheScript.get_mesh("unit:health:fill_mesh", func() -> Mesh:
		return fill_mesh
	)
	_health_fill.position.y = bar_y
	_health_fill_material = _get_health_material("good")
	_health_fill.material_override = _health_fill_material
	_health_fill.visible = false
	add_child(_health_fill)


func _update_health_bar() -> void:
	if not is_instance_valid(_health_fill):
		return
	var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
	_health_fill.scale.x = maxf(ratio, 0.001)
	_health_fill.position.x = -0.46 * (1.0 - ratio)
	var health_band := "good"
	if ratio <= 0.25:
		health_band = "critical"
	elif ratio <= 0.55:
		health_band = "warning"
	_health_fill_material = _get_health_material(health_band)
	_health_fill.material_override = _health_fill_material
	var show_bar := _is_selected or _is_targeted or ratio < 0.999
	_health_background.visible = show_bar
	_health_fill.visible = show_bar


func _get_health_material(band: String) -> StandardMaterial3D:
	var color := Palette.HEALTH_GOOD
	if band == "warning":
		color = Palette.HEALTH_WARNING
	elif band == "critical":
		color = Palette.HEALTH_CRITICAL
	return VisualCacheScript.get_material("unit:health:" + band, func() -> Material:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return material
	) as StandardMaterial3D


func set_selected(value: bool) -> void:
	_is_selected = value
	_refresh_selection_visuals()


func set_targeted(value: bool) -> void:
	_is_targeted = value
	_refresh_selection_visuals()


func _refresh_selection_visuals() -> void:
	if is_instance_valid(_selection_ring):
		_selection_ring.visible = _is_selected or _is_targeted
		var target_material := _is_targeted
		_selection_ring.material_override = VisualCacheScript.get_material(
			"unit:ring:target" if target_material else "unit:ring:selection",
			func() -> Material:
				var material := StandardMaterial3D.new()
				material.albedo_color = Palette.WARNING if target_material else Palette.GOLD_LIGHT
				material.emission_enabled = true
				material.emission = Palette.WARNING.darkened(0.3) if target_material else Palette.GOLD.darkened(0.55)
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				return material
		)
		_selection_ring.scale = Vector3.ONE * (1.18 if _is_targeted else 1.0)
	_update_health_bar()


func play_attack_animation(is_charge_attack: bool = false) -> void:
	if health <= 0.0:
		return
	if is_instance_valid(_combat_sprite) and role == UnitRole.COMMANDER and _combat_sprite.sprite_frames.has_animation(&"strike"):
		_play_sprite_one_shot(&"strike", 1.0)
		_attack_variant = not _attack_variant
		return
	_attack_animation_elapsed = 0.0
	_attack_animation_is_charge = is_charge_attack
	if is_instance_valid(_combat_sprite):
		_active_attack_animation = CombatSpriteLibraryScript.get_attack_animation(role, _attack_variant, is_charge_attack, visual_override_id)
		if role == UnitRole.MELEE or role == UnitRole.COMMANDER:
			_attack_variant = not _attack_variant
		_combat_sprite.speed_scale = 1.18 if is_charge_attack else 1.0
		_attack_animation_duration = CombatSpriteLibraryScript.get_animation_duration(
			_combat_sprite.sprite_frames,
			_active_attack_animation
		)
		_combat_sprite.play(_active_attack_animation)
	else:
		_attack_animation_duration = 0.48 if is_charge_attack else (0.42 if role == UnitRole.SPEAR else 0.36)


func play_commander_ability_animation(ability_id: String) -> bool:
	if role != UnitRole.COMMANDER or health <= 0.0 or not is_instance_valid(_combat_sprite):
		return false
	var animation_name := CommanderSpriteLibraryScript.get_ability_animation(ability_id)
	if not animation_name.is_empty() and _combat_sprite.sprite_frames.has_animation(animation_name):
		return _play_sprite_one_shot(animation_name, 1.0)
	# The dedicated commander strips are optional in the owner test package.
	# The same-faction warrior fallback still provides real authored animations.
	match ability_id:
		"hero_rally", "hero_heal":
			return _play_sprite_one_shot(&"guard", 1.0)
		"hero_breakthrough", "hero_fear":
			return _play_sprite_one_shot(&"attack_b", 1.0)
	return false


func _play_sprite_one_shot(animation_name: StringName, playback_speed: float = 1.0) -> bool:
	if not is_instance_valid(_combat_sprite) or not _combat_sprite.sprite_frames.has_animation(animation_name):
		return false
	var duration := CommanderSpriteLibraryScript.get_animation_duration(_combat_sprite.sprite_frames, animation_name)
	if duration <= 0.0:
		return false
	_attack_animation_elapsed = 0.0
	_attack_animation_is_charge = false
	_active_attack_animation = animation_name
	_combat_sprite.speed_scale = maxf(0.1, playback_speed)
	_attack_animation_duration = duration / maxf(0.1, playback_speed)
	_combat_sprite.play(animation_name)
	return true


func _trigger_rally_animation() -> void:
	_rally_animation_timer = 0.95
	if role != UnitRole.COMMANDER or not is_instance_valid(_combat_sprite):
		return
	if _combat_sprite.sprite_frames.has_animation(&"magic_cast"):
		_play_sprite_one_shot(&"magic_cast", 1.0)
	elif _combat_sprite.sprite_frames.has_animation(&"guard"):
		_play_sprite_one_shot(&"guard", 1.0)


func _trigger_hit_flash(attacker: BattleUnit = null) -> void:
	if is_instance_valid(_combat_sprite):
		_combat_sprite.modulate = Color(1.28, 1.20, 1.10, 1.0)
		_hit_recoil_timer = 0.17
		_hit_recoil_direction = Vector3.ZERO
		if is_instance_valid(attacker) and attacker != self:
			var recoil := global_position - attacker.global_position
			recoil.y = 0.0
			if recoil.length_squared() > 0.001:
				_hit_recoil_direction = recoil.normalized()
	elif is_instance_valid(_body_mesh) or is_instance_valid(_action_mesh):
		# Legacy/debug-only mesh probes. Production units use pixel sprites;
		# source-only checkouts without licensed art remain mesh-free.
		var flash_material := BattleUnitVisualsScript.get_hit_flash_material()
		if is_instance_valid(_body_mesh):
			_body_mesh.material_overlay = flash_material
		if is_instance_valid(_action_mesh):
			_action_mesh.material_overlay = flash_material
	_hit_flash_timer = 0.13


func _clear_hit_flash() -> void:
	if is_instance_valid(_body_mesh):
		_body_mesh.material_overlay = null
	if is_instance_valid(_action_mesh):
		_action_mesh.material_overlay = null
	if is_instance_valid(_combat_sprite):
		_combat_sprite.modulate = Color.WHITE
	_hit_flash_timer = 0.0
	_hit_recoil_timer = 0.0


func _cancel_pending_combat() -> void:
	_pending_hit_target = null
	_pending_hit_damage = 0.0
	_pending_hit_timer = -1.0
	_pending_hit_charge = false
	_pending_hit_exposes_target = false
	_pending_projectile_target = null
	_pending_projectile_timer = -1.0
	_attack_animation_elapsed = -1.0
	_attack_animation_is_charge = false
	_active_attack_animation = &""
	if is_instance_valid(_combat_sprite):
		_combat_sprite.speed_scale = 1.0
		_combat_sprite.play("idle")


# Attack timing is gameplay state, not presentation state. It must advance in
# headless/source-only builds where neither the licensed sprite atlas nor a
# procedural mesh is available.
func _tick_attack_animation(delta: float) -> void:
	if _attack_animation_elapsed < 0.0:
		return
	_attack_animation_elapsed += delta
	if _attack_animation_elapsed < _attack_animation_duration:
		return
	_attack_animation_elapsed = -1.0
	_attack_animation_is_charge = false
	_active_attack_animation = &""
	if is_instance_valid(_combat_sprite):
		_combat_sprite.speed_scale = 1.0


func _tick_pending_combat(delta: float) -> void:
	if _pending_hit_timer >= 0.0:
		_pending_hit_timer -= delta
		if _pending_hit_timer <= 0.0:
			var enemy := _pending_hit_target
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.health > 0.0 and not enemy._is_corpse:
				var hit_offset := enemy.global_position - global_position
				hit_offset.y = 0.0
				# Once a melee swing starts inside attack range, its hit is committed.
				# Rechecking a tiny radius at the later contact frame caused valid
				# attacks to disappear when the target moved during the wind-up.
				if _pending_hit_charge:
					_charge_timer = 4.5
					_charge_armed = false
					_play_battle_feedback("charge", "cavalry", global_position + Vector3(0.0, 0.35, 0.0), team, hit_offset.normalized())
				enemy.take_damage(_pending_hit_damage, self)
				if _pending_hit_exposes_target:
					flank_attack_count += 1
					enemy.apply_exposed(BattleFlankingScript.EXPOSED_DURATION)
			_pending_hit_target = null
			_pending_hit_damage = 0.0
			_pending_hit_timer = -1.0
			_pending_hit_charge = false
			_pending_hit_exposes_target = false
	if _pending_projectile_timer >= 0.0:
		_pending_projectile_timer -= delta
		if _pending_projectile_timer <= 0.0:
			var enemy := _pending_projectile_target
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.health > 0.0 and not enemy._is_corpse:
				_fire_projectile(enemy)
			_pending_projectile_target = null
			_pending_projectile_timer = -1.0


func _get_melee_engagement_range() -> float:
	# Keep the original role range; animation timing must not shorten gameplay reach.
	return attack_range


func _begin_melee_attack(enemy: BattleUnit, damage: float, charge_attack: bool, exposes_target: bool = false) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.health <= 0.0 or enemy._is_corpse:
		return
	var direction := enemy.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		_attack_lunge_direction = direction.normalized()
		_update_combat_facing(direction)
	play_attack_animation(charge_attack)
	_pending_hit_target = enemy
	_pending_hit_damage = damage
	_pending_hit_charge = charge_attack
	_pending_hit_exposes_target = exposes_target
	_pending_hit_timer = CombatSpriteLibraryScript.get_contact_time(role) if is_instance_valid(_combat_sprite) else (0.205 if role == UnitRole.CAVALRY else (0.13 if role == UnitRole.SPEAR else 0.155))


func _begin_ranged_attack(enemy: BattleUnit) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.health <= 0.0 or enemy._is_corpse:
		return
	var direction := enemy.global_position - global_position
	direction.y = 0.0
	_update_combat_facing(direction)
	play_attack_animation()
	_pending_projectile_target = enemy
	_pending_projectile_timer = CombatSpriteLibraryScript.get_contact_time(role) if is_instance_valid(_combat_sprite) else 0.20


func _update_combat_facing(direction: Vector3) -> void:
	if direction.length_squared() <= 0.001:
		return
	var flat_direction := direction
	flat_direction.y = 0.0
	flat_direction = flat_direction.normalized()
	combat_facing_direction = flat_direction
	if is_instance_valid(_combat_sprite):
		var screen_right := Vector3.RIGHT
		var active_camera := get_viewport().get_camera_3d()
		if is_instance_valid(active_camera):
			screen_right = active_camera.global_transform.basis.x
			screen_right.y = 0.0
			if screen_right.length_squared() > 0.001:
				screen_right = screen_right.normalized()
		var side := flat_direction.dot(screen_right)
		if absf(side) > 0.04:
			_sprite_facing_flip = side < 0.0
			_combat_sprite.flip_h = _sprite_facing_flip
	elif is_instance_valid(_visual_root):
		var desired_angle := atan2(-flat_direction.z, flat_direction.x)
		if team == 1:
			desired_angle -= PI
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, desired_angle, 0.42)


func order_move(point: Vector3) -> void:
	_cancel_pending_combat()
	_retreat_reengage_after_arrival = false
	_target = null
	_destination = Vector3(point.x, 0.0, point.z)
	_order_mode = OrderMode.MOVE


func order_attack(enemy: BattleUnit) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.health <= 0.0 or enemy._is_corpse or enemy.team == team:
		return
	_cancel_pending_combat()
	_retreat_reengage_after_arrival = false
	_target = enemy
	_order_mode = OrderMode.ATTACK
	# An explicit player order should not inherit a long cooldown from the previous skirmish.
	_attack_timer = minf(_attack_timer, 0.10)
	velocity = Vector3.ZERO

func order_attack_move(point: Vector3) -> void:
	_cancel_pending_combat()
	_retreat_reengage_after_arrival = false
	_target = null
	_destination = Vector3(point.x, 0.0, point.z)
	_order_mode = OrderMode.ATTACK_MOVE


func order_hold() -> void:
	_cancel_pending_combat()
	_retreat_reengage_after_arrival = false
	_target = null
	_order_mode = OrderMode.HOLD
	velocity = Vector3.ZERO


func order_stop() -> void:
	_cancel_pending_combat()
	_retreat_reengage_after_arrival = false
	_target = null
	_order_mode = OrderMode.STOP
	velocity = Vector3.ZERO


func order_retreat() -> void:
	_cancel_pending_combat()
	_retreat_reengage_after_arrival = team == 1
	_target = null
	var retreat_x := -16.0 if team == 0 else 16.0
	_destination = Vector3(retreat_x, 0.0, clampf(global_position.z, -11.0, 11.0))
	_order_mode = OrderMode.RETREAT


func apply_hero_ability_effect(ability_id: String, duration: float, effect_data: Dictionary) -> void:
	if health <= 0.0 or _is_corpse or ability_id.is_empty() or duration <= 0.0:
		return
	var effect := effect_data.duplicate(true)
	var previous: Dictionary = hero_ability_effects.get(ability_id, {})
	effect["remaining"] = maxf(duration, float(previous.get("remaining", 0.0)))
	hero_ability_effects[ability_id] = effect


func tick_hero_ability_effects(delta: float) -> void:
	if delta <= 0.0 or hero_ability_effects.is_empty():
		return
	for ability_id in hero_ability_effects.keys():
		var effect: Dictionary = hero_ability_effects[ability_id].duplicate(true)
		var remaining := maxf(0.0, float(effect.get("remaining", 0.0)) - delta)
		if remaining <= 0.0:
			hero_ability_effects.erase(ability_id)
		else:
			effect["remaining"] = remaining
			hero_ability_effects[ability_id] = effect


func get_hero_ability_multiplier(stat_key: String) -> float:
	var result := 1.0
	for effect_value in hero_ability_effects.values():
		if not effect_value is Dictionary:
			continue
		var effect: Dictionary = effect_value
		if float(effect.get("remaining", 0.0)) > 0.0:
			result *= float(effect.get(stat_key, 1.0))
	return result


func apply_rally(duration: float, damage_bonus: float, speed_bonus: float) -> void:
	rally_timer = maxf(rally_timer, duration)
	rally_damage_bonus = maxf(rally_damage_bonus, damage_bonus)
	rally_speed_bonus = maxf(rally_speed_bonus, speed_bonus)
	if health > 0.0:
		health = minf(max_health, health + max_health * 0.12)
		_update_health_bar()


func activate_rally() -> bool:
	if role != UnitRole.COMMANDER or rally_cooldown_timer > 0.0 or health <= 0.0:
		return false
	var radius := 8.0 + float(commander_leadership) * 0.85
	var duration := 6.0 + float(commander_tactics) * 1.5
	var damage_bonus := 0.12 + float(commander_tactics) * 0.025
	var speed_bonus := 0.08 + float(commander_tactics) * 0.015
	var affected := 0
	for node in get_tree().get_nodes_in_group("battle_units"):
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var ally := node as BattleUnit
		if ally.team != team or ally.health <= 0.0:
			continue
		if global_position.distance_to(ally.global_position) <= radius:
			ally.apply_rally(duration, damage_bonus, speed_bonus)
			affected += 1
	if affected <= 0:
		return false
	_trigger_rally_animation()
	rally_cooldown_timer = maxf(14.0, 28.0 - float(commander_tactics) * 2.5)
	_play_battle_feedback("rally", "rally", global_position + Vector3(0.0, 0.85, 0.0), team)
	return true


func _refresh_commander_aura() -> void:
	if role != UnitRole.COMMANDER or health <= 0.0:
		return
	var radius := 7.0 + float(commander_leadership) * 0.85
	var damage_bonus := 0.04 + float(commander_leadership) * 0.025
	var speed_bonus := 0.035 + float(commander_leadership) * 0.018
	for node in get_tree().get_nodes_in_group("battle_units"):
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var ally := node as BattleUnit
		if ally.team != team or ally.health <= 0.0:
			continue
		if global_position.distance_to(ally.global_position) <= radius:
			ally.command_aura_timer = 0.35
			ally.command_damage_bonus = maxf(ally.command_damage_bonus, damage_bonus)
			ally.command_speed_bonus = maxf(ally.command_speed_bonus, speed_bonus)


func _try_auto_rally() -> void:
	if role != UnitRole.COMMANDER or team == 0 or rally_cooldown_timer > 0.0:
		return
	var radius := 8.0 + float(commander_leadership) * 0.85
	var nearby_allies := 0
	var wounded_allies := 0
	for node in get_tree().get_nodes_in_group("battle_units"):
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var ally := node as BattleUnit
		if ally.team != team or ally.health <= 0.0:
			continue
		if global_position.distance_to(ally.global_position) <= radius:
			nearby_allies += 1
			if ally.health <= ally.max_health * 0.72:
				wounded_allies += 1
	if nearby_allies >= 3 and wounded_allies >= 2:
		activate_rally()


func take_damage(amount: float, attacker: BattleUnit = null, is_ranged: bool = false) -> void:
	if health <= 0.0 or _is_corpse:
		return
	var effective_armor := armor
	if _order_mode == OrderMode.HOLD and is_instance_valid(attacker) and attacker != self:
		if BattleFlankingScript.classify_attack(attacker, self) == BattleFlankingScript.FRONT:
			effective_armor += 1.0
	var mitigated_damage := maxf(1.0, amount - effective_armor)
	if is_ranged:
		var terrain_effects := get_terrain_effects()
		mitigated_damage *= float(terrain_effects.get("ranged_damage_taken_multiplier", 1.0))
	if exposed_timer > 0.0:
		var exposed_data := CombatStatusCatalogScript.get_data(CombatStatusCatalogScript.EXPOSED)
		mitigated_damage *= float(exposed_data.get("incoming_damage_multiplier", 1.10))
	var applied_damage := minf(health, maxf(1.0, mitigated_damage))
	health = maxf(0.0, health - applied_damage)
	if is_instance_valid(attacker) and attacker != self:
		attacker.damage_dealt += applied_damage
	_update_health_bar()
	if health <= 0.0:
		if is_instance_valid(attacker) and attacker != self:
			attacker.kills += 1
		_play_battle_feedback("death", "death", global_position + Vector3(0.0, 0.65, 0.0), team)
		eliminated.emit(self, attacker)
		_begin_death()
	elif is_instance_valid(_combat_sprite) or is_instance_valid(_body_mesh) or is_instance_valid(_action_mesh):
		_trigger_hit_flash(attacker)
		var source_team := attacker.team if is_instance_valid(attacker) else team
		_play_battle_feedback("impact", _get_damage_sound(attacker), global_position + Vector3(0.0, 0.95, 0.0), source_team)
func _begin_death() -> void:
	remove_from_group("battle_units")
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	_attack_animation_elapsed = -1.0
	_cancel_pending_combat()
	_rally_animation_timer = 0.0
	_hit_flash_timer = 0.0
	_clear_hit_flash()
	if is_instance_valid(_selection_ring):
		_selection_ring.visible = false
	if is_instance_valid(_status_marker):
		_status_marker.queue_free()
		_status_marker = null
	if is_instance_valid(_health_background):
		_health_background.visible = false
	if is_instance_valid(_health_fill):
		_health_fill.visible = false

	var corpse_limit := 7
	# Resolve the settings autoload dynamically. This script is also loaded by
	# headless --script smoke tests before project autoloads are registered.
	var settings_node := get_node_or_null("/root/GameSettings")
	if is_instance_valid(settings_node):
		var graphics_quality := int(settings_node.get("graphics_quality"))
		if graphics_quality == 0: # LOW
			corpse_limit = 3
		elif graphics_quality == 2: # HIGH
			corpse_limit = 12
	if _active_corpse_count >= corpse_limit:
		queue_free()
		return
	_is_corpse = true
	_corpse_elapsed = 0.0
	_corpse_roll_direction = -1.0 if velocity.x >= 0.0 else 1.0
	_active_corpse_count += 1
	set_process(true)


func _process_corpse(delta: float) -> void:
	_corpse_elapsed += delta
	if not is_instance_valid(_visual_root):
		queue_free()
		return
	var fall := clampf(_corpse_elapsed / 0.42, 0.0, 1.0)
	var fall_eased := fall * fall * (3.0 - 2.0 * fall)
	_visual_root.rotation.z = _corpse_roll_direction * (PI * 0.48) * fall_eased
	_visual_root.position.y = -0.08 * fall_eased
	if _corpse_elapsed > CORPSE_KEEP_SECONDS:
		var sink := clampf((_corpse_elapsed - CORPSE_KEEP_SECONDS) / CORPSE_FADE_SECONDS, 0.0, 1.0)
		_visual_root.position.y = lerpf(-0.08, -1.45, sink)
		_visual_root.scale = Vector3.ONE * (1.0 - sink * 0.72)
	if _corpse_elapsed >= CORPSE_KEEP_SECONDS + CORPSE_FADE_SECONDS:
		queue_free()


func _exit_tree() -> void:
	if _is_corpse:
		_active_corpse_count = maxi(0, _active_corpse_count - 1)
		_is_corpse = false


func _process(delta: float) -> void:
	if _is_corpse:
		_process_corpse(delta)
		return
	if health <= 0.0 or not is_instance_valid(_visual_root):
		return
	var moving := velocity.length_squared() > 0.08
	_animation_clock += delta * (7.0 if moving else 1.8)
	var low_lod := false
	var active_camera := get_viewport().get_camera_3d()
	if is_instance_valid(active_camera):
		low_lod = active_camera.size >= 34.0 or active_camera.global_position.distance_to(global_position) >= 42.0
	var recoil_offset := Vector3.ZERO
	if _hit_recoil_timer > 0.0:
		_hit_recoil_timer = maxf(0.0, _hit_recoil_timer - delta)
		var recoil_progress := 1.0 - (_hit_recoil_timer / 0.17)
		recoil_offset = _hit_recoil_direction * (sin(recoil_progress * PI) * 0.20)
	var lunge_offset := Vector3.ZERO
	if _attack_animation_elapsed >= 0.0 and _attack_animation_duration > 0.01:
		var attack_progress := clampf(_attack_animation_elapsed / _attack_animation_duration, 0.0, 1.0)
		lunge_offset = _attack_lunge_direction * (sin(attack_progress * PI) * 0.10)
	var bob_amount := 0.006 if low_lod else (0.042 if moving else 0.010)
	_visual_root.position = Vector3(recoil_offset.x + lunge_offset.x, sin(_animation_clock) * bob_amount, recoil_offset.z + lunge_offset.z)
	var breathing := 1.0 + sin(_animation_clock * 0.48) * (0.003 if low_lod else 0.008)
	if is_instance_valid(_body_mesh):
		_body_mesh.scale.y = breathing
	var facing_direction := velocity
	if _has_valid_target():
		facing_direction = _target.global_position - global_position
		facing_direction.y = 0.0
	if facing_direction.length_squared() > 0.03:
		_update_combat_facing(facing_direction)
		if not is_instance_valid(_combat_sprite) and role == UnitRole.CAVALRY and not low_lod:
			_visual_root.rotation.z = lerpf(_visual_root.rotation.z, -0.045 if _moving_fast else -0.018, minf(delta * 5.0, 1.0))
	elif not is_instance_valid(_combat_sprite):
		_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, minf(delta * 4.0, 1.0))
	if is_instance_valid(_combat_sprite):
		_update_combat_sprite_animation(delta, moving)
	else:
		_update_action_animation(delta, moving, low_lod)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _hit_flash_timer <= 0.0:
			_clear_hit_flash()

func _update_combat_sprite_animation(delta: float, moving: bool) -> void:
	if not is_instance_valid(_combat_sprite):
		return
	_rally_animation_timer = maxf(0.0, _rally_animation_timer - delta)
	if _attack_animation_elapsed >= 0.0:
		if _attack_animation_elapsed < _attack_animation_duration:
			return
	if _rally_animation_timer > 0.0 and role == UnitRole.COMMANDER and _combat_sprite.sprite_frames.has_animation("guard"):
		_set_combat_sprite_animation(&"guard")
	elif role == UnitRole.COMMANDER and _order_mode == OrderMode.HOLD and _combat_sprite.sprite_frames.has_animation("guard"):
		_set_combat_sprite_animation(&"guard")
	elif moving:
		_set_combat_sprite_animation(&"run")
	elif _attack_timer > 0.28:
		var recovery := CombatSpriteLibraryScript.get_recovery_animation(role, _combat_sprite.sprite_frames)
		_set_combat_sprite_animation(recovery)
	else:
		_set_combat_sprite_animation(&"idle")

func _set_combat_sprite_animation(animation_name: StringName) -> void:
	if not is_instance_valid(_combat_sprite) or not _combat_sprite.sprite_frames.has_animation(animation_name):
		return
	if _combat_sprite.animation != animation_name or not _combat_sprite.is_playing():
		_combat_sprite.play(animation_name)


func _update_action_animation(delta: float, moving: bool, low_lod: bool) -> void:
	if not is_instance_valid(_action_mesh):
		return
	var action_rotation := 0.0
	var action_offset := Vector3.ZERO
	if moving and not low_lod:
		action_rotation = sin(_animation_clock) * (0.075 if role != UnitRole.CAVALRY else 0.12)

	if _attack_animation_elapsed >= 0.0:
		var progress := clampf(_attack_animation_elapsed / maxf(_attack_animation_duration, 0.01), 0.0, 1.0)
		var pulse := sin(progress * PI)
		if not low_lod:
			match role:
				UnitRole.MELEE:
					action_rotation += -0.88 * pulse * (1.15 if _attack_animation_is_charge else 1.0)
				UnitRole.SPEAR:
					action_offset.x += (1.15 if _attack_animation_is_charge else 0.62) * pulse * (1.0 if team == 0 else -1.0)
				UnitRole.RANGED:
					action_rotation += -0.42 * pulse
					action_offset.x -= 0.10 * pulse * (1.0 if team == 0 else -1.0)
				UnitRole.CAVALRY:
					action_rotation += -1.0 * pulse * (1.25 if _attack_animation_is_charge else 0.8)
				UnitRole.COMMANDER:
					action_rotation += -0.62 * pulse


	if _rally_animation_timer > 0.0:
		_rally_animation_timer = maxf(0.0, _rally_animation_timer - delta)
		if not low_lod:
			var rally_progress := 1.0 - (_rally_animation_timer / 0.95)
			action_rotation += -0.48 * sin(rally_progress * PI)

	_action_mesh.position = _action_rest_position + action_offset
	_action_mesh.rotation = _action_rest_rotation + Vector3(0.0, 0.0, action_rotation)


func _physics_process(delta: float) -> void:
	if health <= 0.0:
		return

	_tick_pending_combat(delta)
	_tick_attack_animation(delta)
	if exposed_timer > 0.0:
		exposed_timer = maxf(0.0, exposed_timer - delta)
		if exposed_timer <= 0.0 and is_instance_valid(_status_marker):
			_status_marker.queue_free()
			_status_marker = null
	tick_hero_ability_effects(delta)
	_attack_timer = maxf(0.0, _attack_timer - delta * (1.0 + command_speed_bonus + rally_speed_bonus) * get_hero_ability_multiplier("attack_speed_multiplier"))
	_retreat_cooldown_timer = maxf(0.0, _retreat_cooldown_timer - delta)
	_charge_timer = maxf(0.0, _charge_timer - delta)
	rally_cooldown_timer = maxf(0.0, rally_cooldown_timer - delta)
	rally_timer = maxf(0.0, rally_timer - delta)
	command_aura_timer = maxf(0.0, command_aura_timer - delta)
	if command_aura_timer <= 0.0:
		command_damage_bonus = 0.0
		command_speed_bonus = 0.0
	if rally_timer <= 0.0:
		rally_damage_bonus = 0.0
		rally_speed_bonus = 0.0
	_moving_fast = false
	if role == UnitRole.COMMANDER:
		_refresh_commander_aura()
		if team == 1 and not HeroAbilityCatalogScript.is_feature_enabled():
			_try_auto_rally()

	# Ordinary enemy units can disengage once, then return to AUTO and rejoin the
	# fight after reaching the rear line. Commanders never retreat out of the
	# battle loop: they remain valid final objectives and can be defeated normally.
	if (
		team == 1
		and role != UnitRole.COMMANDER
		and _order_mode == OrderMode.AUTO
		and _retreat_cooldown_timer <= 0.0
		and not _has_used_auto_retreat
		and health <= max_health * 0.22
	):
		_has_used_auto_retreat = true
		order_retreat()

	if _order_mode == OrderMode.RETREAT:
		_move_to_destination()
		move_and_slide()
		return

	if not _has_valid_target():
		_target = null
		if _order_mode == OrderMode.ATTACK:
			_order_mode = OrderMode.AUTO

	var search_range: float = 0.0
	match _order_mode:
		OrderMode.AUTO:
			search_range = detection_range
			if team == 1:
				search_range = maxf(search_range, ENEMY_AUTO_ENGAGEMENT_RANGE)
			elif _has_only_enemy_commander_remaining():
				search_range = maxf(search_range, LAST_ENEMY_COMMANDER_CHASE_RANGE)
		OrderMode.ATTACK_MOVE:
			search_range = attack_range + 2.5
		OrderMode.HOLD:
			search_range = attack_range

	if search_range > 0.0 and not is_instance_valid(_target):
		_target = _find_nearest_enemy(search_range)

	if _order_mode == OrderMode.STOP:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	if _has_valid_target() and _order_mode != OrderMode.MOVE:
		_attack_or_chase()
		move_and_slide()
		return

	if _order_mode == OrderMode.MOVE or _order_mode == OrderMode.ATTACK_MOVE:
		_move_to_destination()
	else:
		velocity = Vector3.ZERO

	move_and_slide()


func _has_valid_target() -> bool:
	return (
		is_instance_valid(_target)
		and not _target.is_queued_for_deletion()
		and _target.health > 0.0
		and not _target._is_corpse
	)

func _attack_or_chase() -> void:
	if not _has_valid_target():
		velocity = Vector3.ZERO
		return
	var offset: Vector3 = _target.global_position - global_position
	offset.y = 0.0
	var distance: float = offset.length()
	_update_combat_facing(offset)
	if _attack_animation_elapsed >= 0.0:
		velocity = Vector3.ZERO
		return
	if role == UnitRole.RANGED:
		_ranged_combat(offset, distance)
		return
	var engagement_range := _get_melee_engagement_range()
	if distance <= engagement_range:
		velocity = Vector3.ZERO
		if _attack_timer <= 0.0:
			var attack_arc := BattleFlankingScript.classify_attack(self, _target)
			var strike_damage := get_strike_damage_against(_target, attack_arc) * (1.0 + command_damage_bonus + rally_damage_bonus) * get_hero_ability_multiplier("damage_multiplier")
			var terrain_effects := get_terrain_effects()
			var charge_attack := role == UnitRole.CAVALRY and _charge_armed and _charge_timer <= 0.0 and bool(terrain_effects.get("charge_allowed", true))
			var exposes_target := role != UnitRole.RANGED and BattleFlankingScript.exposes_target(attack_arc)
			_begin_melee_attack(_target, strike_damage, charge_attack, exposes_target)
			_attack_timer = attack_cooldown
	elif _order_mode == OrderMode.HOLD:
		_target = null
		velocity = Vector3.ZERO
	else:
		_steer(offset.normalized())

func get_strike_damage_against(target: BattleUnit, attack_arc: String = BattleFlankingScript.FRONT) -> float:
	var strike_damage := attack_damage
	if role == UnitRole.SPEAR and is_instance_valid(target) and target.role == UnitRole.CAVALRY:
		strike_damage *= anti_cavalry_multiplier
	if role == UnitRole.CAVALRY and _charge_armed and _charge_timer <= 0.0:
		var terrain_effects := get_terrain_effects()
		if bool(terrain_effects.get("charge_allowed", true)):
			strike_damage *= charge_multiplier
	if role != UnitRole.RANGED:
		strike_damage *= BattleFlankingScript.get_damage_multiplier(attack_arc)
	return strike_damage


func _ranged_combat(offset: Vector3, distance: float) -> void:
	_update_combat_facing(offset)
	if _attack_animation_elapsed >= 0.0:
		velocity = Vector3.ZERO
		return
	if distance > attack_range:
		if _order_mode == OrderMode.HOLD:
			_target = null
			velocity = Vector3.ZERO
		else:
			_steer(offset.normalized())
		return

	# A direct attack order takes priority over preferred-range spacing.
	# Otherwise an archer can retreat rather than shoot its selected target.
	if _order_mode != OrderMode.ATTACK and _order_mode != OrderMode.HOLD and distance < preferred_range - 1.0:
		_steer(-offset.normalized())
		return

	velocity = Vector3.ZERO
	if _attack_timer <= 0.0:
		_begin_ranged_attack(_target)
		_attack_timer = attack_cooldown

func _fire_projectile(enemy: BattleUnit) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return
	var projectile := CombatProjectile.new()
	projectile.target = enemy
	projectile.source = self
	var terrain_effects := get_terrain_effects()
	projectile.damage = attack_damage * (1.0 + command_damage_bonus + rally_damage_bonus) * get_hero_ability_multiplier("damage_multiplier") * float(terrain_effects.get("ranged_damage_dealt_multiplier", 1.0))
	projectile.speed = projectile_speed
	get_parent().add_child(projectile)
	var launch_position := global_position + Vector3(0.0, 1.05, 0.0)
	projectile.global_position = launch_position
	_play_battle_feedback("muzzle", "bow", launch_position, team, (enemy.global_position - launch_position).normalized())


func _steer(direction: Vector3) -> void:
	if direction.length_squared() <= 0.001:
		velocity = Vector3.ZERO
		return
	var desired_direction := direction.normalized()
	var separation := _get_separation_vector(1.15)
	if separation.length_squared() > 0.001:
		desired_direction = (desired_direction + separation * 0.42).normalized()
	var terrain_effects := get_terrain_effects()
	var terrain_speed_multiplier := float(terrain_effects.get("movement_multiplier", 1.0))
	velocity = desired_direction * move_speed * (1.0 + command_speed_bonus + rally_speed_bonus) * get_hero_ability_multiplier("move_speed_multiplier") * terrain_speed_multiplier
	var charge_allowed := bool(terrain_effects.get("charge_allowed", true))
	_moving_fast = role == UnitRole.CAVALRY and charge_allowed and velocity.length() >= move_speed * 0.75
	if not charge_allowed:
		_charge_armed = false
	elif _moving_fast and _charge_timer <= 0.0:
		_charge_armed = true


func _move_to_destination() -> void:
	var offset: Vector3 = _destination - global_position
	offset.y = 0.0
	if offset.length() <= 0.28:
		velocity = Vector3.ZERO
		if _order_mode == OrderMode.RETREAT:
			if _retreat_reengage_after_arrival:
				# Do not leave an AI unit permanently parked in HOLD after retreat.
				_order_mode = OrderMode.AUTO
				_retreat_cooldown_timer = ENEMY_RETREAT_REENGAGE_DELAY
			else:
				# A player-issued retreat remains a deliberate hold order.
				_order_mode = OrderMode.HOLD
			_retreat_reengage_after_arrival = false
		else:
			_order_mode = OrderMode.AUTO
		return
	_steer(offset.normalized())


func _has_only_enemy_commander_remaining() -> bool:
	var enemy_count := 0
	for node in get_tree().get_nodes_in_group("battle_units"):
		if not node is BattleUnit or node.is_queued_for_deletion():
			continue
		var candidate := node as BattleUnit
		if candidate.team == team or candidate.health <= 0.0 or candidate._is_corpse:
			continue
		enemy_count += 1
		if candidate.role != UnitRole.COMMANDER or enemy_count > 1:
			return false
	return enemy_count == 1


func _get_separation_vector(radius: float) -> Vector3:
	var separation := Vector3.ZERO
	for node in get_tree().get_nodes_in_group("battle_units"):
		if not node is BattleUnit:
			continue
		var other := node as BattleUnit
		if other == self or other.team != team or other.health <= 0.0 or other._is_corpse:
			continue
		var away: Vector3 = global_position - other.global_position
		away.y = 0.0
		var distance := away.length()
		if distance > 0.001 and distance < radius:
			separation += away.normalized() * ((radius - distance) / radius)
	return separation

func _find_nearest_enemy(max_distance: float) -> BattleUnit:
	var best_target: BattleUnit = null
	var best_score := -INF

	for node in get_tree().get_nodes_in_group("battle_units"):
		if not node is BattleUnit:
			continue
		var candidate := node as BattleUnit
		if candidate == self or candidate.team == team or candidate.health <= 0.0 or candidate.is_queued_for_deletion():
			continue
		var distance: float = global_position.distance_to(candidate.global_position)
		if distance > max_distance:
			continue
		var health_ratio := candidate.health / maxf(1.0, candidate.max_health)
		var score := BattleAITacticsScript.get_target_score(role, candidate.role, distance, health_ratio)
		if score > best_score:
			best_score = score
			best_target = candidate

	return best_target