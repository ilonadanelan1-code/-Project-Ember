extends Node

## Process-local session flags. This node is an autoload and is never serialized
## into the campaign save, so the state resets only when the application exits.

var start_menu_shown_this_process: bool = false

## Process-local routing flags for the isolated observer sandbox.
var live_world_mode: bool = false
var live_world_resume_requested: bool = false

## Temporary, non-persistent snapshot used to play an AI-vs-AI Live World battle
## through the production tactical scene. Cleared when the scene returns.
var live_world_battle_preview: Dictionary = {}


func consume_initial_start_menu() -> bool:
	if start_menu_shown_this_process:
		return false
	start_menu_shown_this_process = true
	return true
