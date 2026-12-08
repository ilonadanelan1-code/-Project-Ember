extends Node

const AudioCatalog = preload("res://scripts/audio_catalog.gd")

var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	await get_tree().process_frame
	var map_tracks: Array = AudioCatalog.MUSIC_PLAYLISTS.get("map_world", {}).get("tracks", [])
	var menu_tracks: Array = AudioCatalog.MUSIC_PLAYLISTS.get("menu", {}).get("tracks", [])
	_expect(map_tracks == ["peace_exploration", "peace_harvest_season", "peace_old_tower_inn", "peace_minstrel_dance"], "мирная карта содержит четыре заданных трека по порядку")
	_expect(menu_tracks == ["menu_bards_tale", "menu_kings_feast"], "меню содержит Bard's Tale и King's Feast")
	_expect(float(AudioCatalog.MUSIC_PLAYLISTS.get("map_world", {}).get("silence_min_seconds", 0.0)) == 20.0 and float(AudioCatalog.MUSIC_PLAYLISTS.get("map_world", {}).get("silence_max_seconds", 0.0)) == 45.0, "между музыкальными треками карты задана пауза 20–45 секунд")
	for track_id in map_tracks + menu_tracks + ["victory_theme", "defeat_theme"]:
		var track_data: Dictionary = AudioCatalog.MUSIC_TRACKS.get(str(track_id), {})
		_expect(not track_data.is_empty() and ResourceLoader.exists(str(track_data.get("path", ""))), "музыкальный ресурс существует: %s" % str(track_id))
		_expect(not bool(track_data.get("loop", true)), "мирный/jingle-трек не зацикливается: %s" % str(track_id))
	_expect(bool(AudioCatalog.MUSIC_TRACKS.get("victory_theme", {}).get("jingle", false)), "Victory Theme помечен как одноразовая вставка")
	_expect(bool(AudioCatalog.MUSIC_TRACKS.get("defeat_theme", {}).get("jingle", false)), "Defeat Theme помечен как одноразовая вставка")
	await get_tree().create_timer(0.4).timeout
	var startup_debug: Dictionary = AudioManager.get_music_debug_state()
	var startup_music_in_flight := int(startup_debug.get("loaded_tracks", 0)) + int(startup_debug.get("loading_tracks", 0))
	_expect(startup_music_in_flight <= 1, "при запуске запрашивается только выбранный трек меню")
	_expect(AudioManager.get_music_looping_track_count() == 0, "боевые треки не загружаются до запроса боевого состояния")
	AudioManager.set_music_state("map_world")
	await get_tree().create_timer(2.2).timeout
	var map_debug: Dictionary = AudioManager.get_music_debug_state()
	_expect(bool(map_debug.get("playlist_active", false)) and str(map_debug.get("playlist_state", "")) == "map_world", "активирован плейлист карты")
	_expect(str(map_debug.get("playlist_track", "")) in map_tracks, "выбран один из мирных треков")
	AudioManager.set_music_state("menu")
	await get_tree().create_timer(2.2).timeout
	var menu_debug: Dictionary = AudioManager.get_music_debug_state()
	_expect(bool(menu_debug.get("playlist_active", false)) and str(menu_debug.get("playlist_state", "")) == "menu", "активирован плейлист меню")
	_expect(str(menu_debug.get("playlist_track", "")) in menu_tracks, "выбран один из треков меню")
	_expect(AudioManager.call("play_music_jingle", "victory_theme"), "Victory Theme принимается менеджером")
	await get_tree().create_timer(0.45).timeout
	var victory_debug: Dictionary = AudioManager.get_music_debug_state()
	_expect(bool(victory_debug.get("jingle_playing", false)) and str(victory_debug.get("jingle_active", "")) == "victory_theme", "Victory Theme играет отдельным одноразовым проигрывателем")
	_expect(float(victory_debug.get("jingle_duck", 1.0)) < 0.8, "основная музыка приглушена во время джингла")
	_expect(AudioManager.call("play_music_jingle", "defeat_theme"), "Defeat Theme принимается менеджером")
	await get_tree().create_timer(0.45).timeout
	_expect(str(AudioManager.get_music_debug_state().get("jingle_active", "")) == "defeat_theme", "Defeat Theme может заменить активный джингл")
	print("PEACEFUL MUSIC PLAYLIST: %d PASS, %d FAIL" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _expect(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
