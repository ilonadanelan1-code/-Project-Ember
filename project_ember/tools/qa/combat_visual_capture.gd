extends Node

const CombatScene = preload("res://scenes/combat_test.tscn")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	CampaignState.new_campaign(false)
	GameSettings.show_fps_overlay = false
	var battle := CombatScene.instantiate()
	get_tree().root.add_child(battle)

	for _index in range(12):
		await get_tree().process_frame

	# Freeze the real battle in a deterministic first-contact state and capture
	# the same viewport the player sees. This catches sprites that merely exist
	# as nodes but are not actually rasterized by the active camera.
	battle.set("_paused", true)
	Engine.time_scale = 0.0
	for _index in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var units := get_tree().get_nodes_in_group("battle_units")
	var sprite_count := 0
	var missing_texture_count := 0
	var invisible_sprite_count := 0
	var sprite_report: Array[Dictionary] = []
	for value in units:
		if not value is BattleUnit:
			continue
		var unit := value as BattleUnit
		var sprite := unit.get_node_or_null("VisualRoot/CombatSprite") as AnimatedSprite3D
		if is_instance_valid(sprite):
			sprite_count += 1
			if not sprite.visible or not sprite.is_visible_in_tree():
				invisible_sprite_count += 1
			var frames := sprite.sprite_frames
			var texture: Texture2D = null
			if is_instance_valid(frames) and frames.has_animation(sprite.animation):
				texture = frames.get_frame_texture(sprite.animation, sprite.frame)
			if not is_instance_valid(texture):
				missing_texture_count += 1
			sprite_report.append({
				"team": unit.team,
				"role": unit.role,
				"visible": sprite.visible and sprite.is_visible_in_tree(),
				"animation": str(sprite.animation),
				"frame": sprite.frame,
				"texture_size": [texture.get_width(), texture.get_height()] if is_instance_valid(texture) else [0, 0],
				"pixel_size": sprite.pixel_size,
				"world_position": [unit.global_position.x, unit.global_position.y, unit.global_position.z],
			})

	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("COMBAT_VISUAL_CAPTURE_FAILED|empty_viewport")
		get_tree().quit(1)
		return

	var args := OS.get_cmdline_user_args()
	var output_path := "artifacts/combat_visual.png" if args.is_empty() else str(args[0])
	var output_dir := ProjectSettings.globalize_path(output_path.get_base_dir())
	var dir_error := DirAccess.make_dir_recursive_absolute(output_dir)
	if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
		push_error("COMBAT_VISUAL_CAPTURE_FAILED|cannot_create_output_dir|%s" % output_dir)
		get_tree().quit(1)
		return
	var absolute_output_path := ProjectSettings.globalize_path(output_path)
	var save_error := image.save_png(absolute_output_path)
	if save_error != OK:
		push_error("COMBAT_VISUAL_CAPTURE_FAILED|save_error=%d" % save_error)
		get_tree().quit(1)
		return

	var camera := battle.get_viewport().get_camera_3d()
	print("COMBAT_VISUAL_CAPTURE|size=%dx%d|units=%d|sprites=%d|invisible=%d|missing_textures=%d|camera_size=%.3f|path=%s" % [
		image.get_width(), image.get_height(), units.size(), sprite_count,
		invisible_sprite_count, missing_texture_count,
		camera.size if is_instance_valid(camera) else -1.0,
		absolute_output_path,
	])
	print("COMBAT_VISUAL_SPRITES " + JSON.stringify(sprite_report))
	if sprite_count < units.size() or invisible_sprite_count > 0 or missing_texture_count > 0:
		push_error("COMBAT_VISUAL_CAPTURE_FAILED|sprite_nodes_visibility_or_frame_textures_invalid")
		get_tree().quit(1)
		return
	print("COMBAT_VISUAL_CAPTURE_COMPLETE")
	get_tree().quit(0)
