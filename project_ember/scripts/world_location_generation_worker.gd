extends RefCounted

const WorldLocationCatalogScript = preload("res://scripts/world_location_catalog.gd")


func warm_cache(world_seed: int, generation_version: int) -> void:
	# Only deterministic value data is generated here. No CampaignState, SceneTree,
	# TileMapLayer, AudioManager or other scene objects are accessed by this worker.
	WorldLocationCatalogScript.generate_locations(world_seed, generation_version)
