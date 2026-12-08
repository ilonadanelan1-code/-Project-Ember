extends Node

const LiveWorldScene = preload("res://scenes/live_world.tscn")

func _ready() -> void:
	call_deferred("_capture")

func _capture() -> void:
	GameSettings.show_fps_overlay = false
	var live_world := LiveWorldScene.instantiate()
	live_world.name = "LiveWorldPreview"
	get_tree().root.add_child(live_world)
	for _i in range(10):
		await get_tree().process_frame
	live_world.set("_simulation_running", false)
	var map_node: Node = live_world.get_node("StrategyMap")
	map_node.call("set_live_world_zoom", 0.42)
	for _i in range(12):
		await get_tree().process_frame
	var queued_battles: Array[Dictionary] = [{
		"turn_number": 12,
		"battle_type": "field",
		"attacker_name": "Северное королевство",
		"defender_name": "Туманные земли",
		"attacker_won": true,
		"attacker_before": 80,
		"attacker_after": 52,
		"attacker_losses": 28,
		"defender_before": 58,
		"defender_after": 0,
		"defender_losses": 58
	}]
	live_world.set("_battle_queue", queued_battles)
	live_world.set("_resume_after_battle", false)
	live_world.call("_show_next_battle")
	live_world.call("_refresh_ui")
	for _i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var output_path := ProjectSettings.globalize_path("res://artifacts/qa/live_world_battle_preview.png")
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var error := image.save_png(output_path)
	print("LIVE_WORLD_VISUAL_CAPTURE|%s|%sx%s" % [output_path, image.get_width(), image.get_height()])
	if error != OK:
		push_error("Unable to write Live World screenshot")
		get_tree().quit(1)
	else:
		get_tree().quit(0)
