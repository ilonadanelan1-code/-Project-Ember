extends Node

var _failures: int = 0
var _passes: int = 0


func _ready() -> void:
	await get_tree().process_frame
	var manager := get_node_or_null("/root/AudioManager")
	_expect(is_instance_valid(manager), "AudioManager autoload exists")
	if not is_instance_valid(manager):
		_finish()
		return

	var players: Array = manager.get("_players")
	_expect(players.size() == 10, "fixed SFX pool contains ten players")
	if players.size() < 8:
		_finish()
		return

	var looping_stream := _make_looping_test_stream()
	# book_flip contains short production clips. The dummy audio backend may
	# finish one before the next-frame assertion, so preserve three variants
	# while making each selected test stream long and deterministic.
	var loaded_streams: Dictionary = manager.get("_loaded_streams")
	loaded_streams["book_flip"] = [looping_stream, looping_stream, looping_stream]
	for index in range(8):
		var player := players[index] as AudioStreamPlayer
		if is_instance_valid(player):
			player.stop()
			player.stream = looping_stream
			player.play()
	await get_tree().process_frame
	_expect(_count_active(players) == 8, "eight synthetic one-shot voices occupy the configured concurrency cap")

	var last_variants: Dictionary = manager.get("_last_variant")
	var variant_before := int(last_variants.get("book_flip", -1))
	var rejected := not bool(manager.call("play", "book_flip"))
	_expect(rejected, "ninth simultaneous SFX request is rejected")
	_expect(int(last_variants.get("book_flip", -1)) == variant_before, "rejected request does not consume or change the event variant")
	_expect(_count_active(players) == 8, "rejected request does not exceed the simultaneous voice cap")

	var released_player := players[0] as AudioStreamPlayer
	var released_player_id := released_player.get_instance_id() if is_instance_valid(released_player) else 0
	if is_instance_valid(released_player):
		released_player.stop()
	await get_tree().process_frame
	var accepted_after_release := bool(manager.call("play", "book_flip"))
	_expect(accepted_after_release, "same event is accepted immediately after a voice becomes available")
	_expect(int(last_variants.get("book_flip", -1)) != variant_before, "accepted request advances the event variant")
	await get_tree().process_frame
	_expect(_count_active(players) == 8, "recycled pool voice starts playback without exceeding the concurrency cap")
	_expect(is_instance_valid(released_player) and released_player.get_instance_id() == released_player_id, "playback reuses the existing pool player instead of allocating another voice")

	for player_value in players:
		var player := player_value as AudioStreamPlayer
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	var audio_manager := get_node_or_null("/root/AudioManager")
	if is_instance_valid(audio_manager):
		audio_manager.call("_shutdown_audio")
		await get_tree().process_frame
		# Retire OGG playback created by the menu autoload before quitting.
		await get_tree().create_timer(0.15).timeout
	_finish()


func _make_looping_test_stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 8000
	stream.stereo = false
	var sample_count := 8000
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream


func _count_active(players: Array) -> int:
	var active := 0
	for player_value in players:
		var player := player_value as AudioStreamPlayer
		if is_instance_valid(player) and player.playing:
			active += 1
	return active


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)


func _finish() -> void:
	print("AUDIO_POOL_CONCURRENCY: %d PASS, %d FAIL" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
