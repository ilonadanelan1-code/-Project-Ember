extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("TEST FAILED: " + description)


func _run() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/campaign_state.gd")
	var ready_start := source.find("func _ready() -> void:")
	var ready_end := source.find("func _load_campaign_during_startup() -> bool:", ready_start)
	_check(ready_start >= 0 and ready_end > ready_start, "CampaignState startup coroutine is present")
	if ready_start >= 0 and ready_end > ready_start:
		var ready_body := source.substr(ready_start, ready_end - ready_start)
		var initial_await := ready_body.find("await get_tree().process_frame")
		var initial_guard := ready_body.find("if not is_inside_tree():", initial_await)
		var load_await := ready_body.find("var campaign_loaded := await _load_campaign_during_startup()")
		var load_guard := ready_body.find("if not is_inside_tree():", load_await)
		var success_await := ready_body.find("await get_tree().process_frame", load_await + 1)
		var success_guard := ready_body.find("if not is_inside_tree():", success_await)
		var prewarm_await := ready_body.find("await _warm_default_world_locations_async()")
		var prewarm_guard := ready_body.find("if not is_inside_tree():", prewarm_await)
		var final_await := ready_body.find("await get_tree().process_frame", prewarm_await + 1)
		var final_guard := ready_body.find("if not is_inside_tree():", final_await)
		_check(initial_await >= 0 and initial_guard > initial_await and initial_guard < load_await, "Startup exits before scheduling campaign read when detached")
		_check(load_await >= 0 and load_guard > load_await and load_guard < success_await, "Startup exits before scheduling world prewarm after interrupted campaign read")
		_check(success_await >= 0 and success_guard > success_await, "Successful-load UI continuation checks the node after await")
		_check(prewarm_await >= 0 and prewarm_guard > prewarm_await and prewarm_guard < final_await, "Startup exits before preparing new campaign after interrupted world prewarm")
		_check(final_await >= 0 and final_guard > final_await, "Startup exits before hiding UI after its final await")

	var join_start := source.find("func _join_startup_worker_tasks() -> void:")
	var join_end := source.find("\n\nfunc ", join_start + 1)
	var join_body := source.substr(join_start, join_end - join_start) if join_start >= 0 and join_end > join_start else ""
	var read_id_clear := join_body.find("_startup_campaign_read_task_id = -1")
	var read_wait := join_body.find("wait_for_task_completion(campaign_read_task_id)")
	var prewarm_id_clear := join_body.find("_startup_world_prewarm_task_id = -1")
	var prewarm_wait := join_body.find("wait_for_task_completion(world_prewarm_task_id)")
	_check(read_id_clear >= 0 and read_wait > read_id_clear and prewarm_id_clear > read_wait and prewarm_wait > prewarm_id_clear, "Shutdown claims and clears each shared startup task ID before waiting, preventing duplicate joins")

	var campaign_join_start := source.find("func _join_startup_worker_tasks_for_campaign_read() -> void:")
	var campaign_join_end := source.find("\n\nfunc ", campaign_join_start + 1)
	var campaign_join_body := source.substr(campaign_join_start, campaign_join_end - campaign_join_start) if campaign_join_start >= 0 and campaign_join_end > campaign_join_start else ""
	_check(campaign_join_body.find("_startup_campaign_read_task_id = -1") >= 0 and campaign_join_body.find("wait_for_task_completion(campaign_read_task_id)") > campaign_join_body.find("_startup_campaign_read_task_id = -1"), "Campaign-read continuation claims its task ID before joining")

	var prewarm_start := source.find("func _warm_default_world_locations_async() -> void:")
	var prewarm_end := source.find("\n\nfunc ", prewarm_start + 1)
	var prewarm_body := source.substr(prewarm_start, prewarm_end - prewarm_start) if prewarm_start >= 0 and prewarm_end > prewarm_start else ""
	_check(prewarm_body.find("_startup_world_prewarm_task_id = -1") >= 0 and prewarm_body.find("wait_for_task_completion(world_prewarm_task_id)") > prewarm_body.find("_startup_world_prewarm_task_id = -1"), "World-prewarm continuation claims its task ID before joining")

	var audio_manager := root.get_node_or_null("AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await process_frame
		await create_timer(0.15).timeout

	if _failures > 0:
		printerr("Campaign startup lifecycle smoke tests failed: %d" % _failures)
		quit(1)
	else:
		print("All CampaignState startup lifecycle smoke tests passed.")
		quit(0)
