extends RefCounted
class_name EmberAudioCatalog

## Central audio manifest. SFX streams load at startup; music tracks load on demand.
## Orc voices are catalogued for future factions but are not bound to current gameplay.

## Music is streamed asynchronously by AudioManager. Empty states are intentional silence.
const MUSIC_TRACKS := {
	"battlefield": {"path": "res://assets/audio/music/the_battlefield.ogg", "gain_db": -11.0, "loop": true},
	"war_march": {"path": "res://assets/audio/music/march_of_manganda.ogg", "gain_db": -14.0, "loop": true},
	"peace_exploration": {"path": "res://assets/audio/music/peace_exploration.ogg", "gain_db": -13.0, "loop": false},
	"peace_harvest_season": {"path": "res://assets/audio/music/peace_harvest_season.ogg", "gain_db": -13.5, "loop": false},
	"peace_old_tower_inn": {"path": "res://assets/audio/music/peace_old_tower_inn.ogg", "gain_db": -12.0, "loop": false},
	"peace_minstrel_dance": {"path": "res://assets/audio/music/peace_minstrel_dance.ogg", "gain_db": -13.5, "loop": false},
	"menu_bards_tale": {"path": "res://assets/audio/music/menu_bards_tale.ogg", "gain_db": -12.5, "loop": false},
	"menu_kings_feast": {"path": "res://assets/audio/music/menu_kings_feast.ogg", "gain_db": -12.5, "loop": false},
	"victory_theme": {"path": "res://assets/audio/music/victory_theme.ogg", "gain_db": -9.0, "loop": false, "jingle": true},
	"defeat_theme": {"path": "res://assets/audio/music/defeat_theme.ogg", "gain_db": -10.0, "loop": false, "jingle": true},
}

## Мирная музыка добавляется сюда: порядок задаёт последовательность без повтора подряд.
## Для карты между треками выдерживается случайная пауза 20–45 секунд.
const MUSIC_PLAYLISTS := {
	"menu": {
		"tracks": ["menu_bards_tale", "menu_kings_feast"],
		"silence_min_seconds": 0.0,
		"silence_max_seconds": 0.0,
	},
	"map_world": {
		"tracks": ["peace_exploration", "peace_harvest_season", "peace_old_tower_inn", "peace_minstrel_dance"],
		"silence_min_seconds": 20.0,
		"silence_max_seconds": 45.0,
	},
}

const MUSIC_STATES := {
	"menu": "",
	"map_world": "",
	"war_nearby": "war_march",
	"siege": "battlefield",
	"battle": "battlefield",
}

const EVENTS := {
	"ui_click": {"paths": ["res://assets/audio/sfx/ui/click_01.ogg", "res://assets/audio/sfx/ui/click_02.ogg", "res://assets/audio/sfx/ui/click_03.ogg", "res://assets/audio/sfx/ui/click_04.ogg"], "bus": "UI", "gain_db": -3.0, "cooldown": 0.055, "group": "ui"},
	"ui_open": {"paths": ["res://assets/audio/sfx/ui/open.ogg"], "bus": "UI", "gain_db": -2.0, "cooldown": 0.08, "group": "ui"},
	"ui_close": {"paths": ["res://assets/audio/sfx/ui/close.ogg"], "bus": "UI", "gain_db": -2.0, "cooldown": 0.08, "group": "ui"},
	"ui_back": {"paths": ["res://assets/audio/sfx/ui/back.ogg"], "bus": "UI", "gain_db": -2.0, "cooldown": 0.08, "group": "ui"},
	"ui_toggle": {"paths": ["res://assets/audio/sfx/ui/toggle.ogg"], "bus": "UI", "gain_db": -2.0, "cooldown": 0.08, "group": "ui"},
	"ui_scroll": {"paths": ["res://assets/audio/sfx/ui/scroll.ogg"], "bus": "UI", "gain_db": -13.0, "cooldown": 0.14, "group": "ui"},
	"ui_minimize": {"paths": ["res://assets/audio/sfx/ui/minimize.ogg"], "bus": "UI", "gain_db": -4.0, "cooldown": 0.12, "group": "ui"},
	"ui_maximize": {"paths": ["res://assets/audio/sfx/ui/maximize.ogg"], "bus": "UI", "gain_db": -4.0, "cooldown": 0.12, "group": "ui"},
	"ui_error": {"paths": ["res://assets/audio/sfx/ui/error.ogg"], "bus": "UI", "gain_db": -1.0, "cooldown": 0.12, "group": "ui"},
	"ui_confirmation": {"paths": ["res://assets/audio/sfx/ui/confirmation.ogg"], "bus": "UI", "gain_db": -2.0, "cooldown": 0.12, "group": "ui"},
	"ui_pluck": {"paths": ["res://assets/audio/sfx/ui/pluck.ogg"], "bus": "UI", "gain_db": -5.0, "cooldown": 0.10, "group": "ui"},
	"ui_question": {"paths": ["res://assets/audio/sfx/ui/question.ogg"], "bus": "UI", "gain_db": -4.0, "cooldown": 0.12, "group": "ui"},
	"ui_bong": {"paths": ["res://assets/audio/sfx/ui/bong.ogg"], "bus": "UI", "gain_db": -3.0, "cooldown": 0.12, "group": "ui"},
	"ui_drop": {"paths": ["res://assets/audio/sfx/ui/drop.ogg"], "bus": "UI", "gain_db": -5.0, "cooldown": 0.10, "group": "ui"},
	"ui_scratch": {"paths": ["res://assets/audio/sfx/ui/scratch.ogg"], "bus": "UI", "gain_db": -5.0, "cooldown": 0.12, "group": "ui"},
	"map_select": {"paths": ["res://assets/audio/sfx/ui/select.ogg"], "bus": "UI", "gain_db": -5.0, "cooldown": 0.10, "group": "ui"},
	"map_bookmark_flight": {"paths": ["res://assets/audio/sfx/map/cloth.ogg"], "bus": "SFX", "gain_db": -17.0, "cooldown": 0.20, "group": "world"},
	"map_bookmark_add": {"paths": ["res://assets/audio/sfx/ui/drop.ogg"], "bus": "UI", "gain_db": -6.0, "cooldown": 0.10, "group": "ui"},
	"map_bookmark_delete": {"paths": ["res://assets/audio/sfx/ui/scratch.ogg"], "bus": "UI", "gain_db": -6.0, "cooldown": 0.10, "group": "ui"},
	"notification_normal": {"paths": ["res://assets/audio/sfx/ui/pluck.ogg"], "bus": "SFX", "gain_db": -5.0, "cooldown": 0.14, "group": "event"},
	"notification_important": {"paths": ["res://assets/audio/sfx/ui/question.ogg"], "bus": "SFX", "gain_db": -3.0, "cooldown": 0.18, "group": "event"},
	"notification_critical": {"paths": ["res://assets/audio/sfx/ui/bong.ogg"], "bus": "SFX", "gain_db": -1.0, "cooldown": 0.25, "group": "event"},
	"city_growth": {"paths": ["res://assets/audio/sfx/ui/confirmation.ogg"], "bus": "SFX", "gain_db": -4.0, "cooldown": 0.20, "group": "event"},
	"book_flip": {"paths": ["res://assets/audio/sfx/events/book_flip_01.ogg", "res://assets/audio/sfx/events/book_flip_02.ogg", "res://assets/audio/sfx/events/book_flip_03.ogg"], "bus": "SFX", "gain_db": -8.0, "cooldown": 0.20, "group": "event"},
	"new_building": {"paths": ["res://assets/audio/sfx/events/metal_pot.ogg"], "bus": "SFX", "gain_db": -17.0, "cooldown": 0.20, "group": "event"},
	"hero_level": {"paths": ["res://assets/audio/sfx/ui/confirmation.ogg"], "bus": "SFX", "gain_db": -4.0, "cooldown": 0.20, "group": "event"},
	"economy_coin": {"paths": ["res://assets/audio/sfx/events/coin.ogg"], "bus": "SFX", "gain_db": -7.0, "cooldown": 0.16, "group": "event"},
	"trade_coins": {"paths": ["res://assets/audio/sfx/events/handle_coins.ogg", "res://assets/audio/sfx/events/handle_coins_02.ogg"], "bus": "SFX", "gain_db": -10.0, "cooldown": 0.20, "group": "event"},
	"world_good": {"paths": ["res://assets/audio/sfx/events/handle_small_leather.ogg", "res://assets/audio/sfx/events/handle_small_leather_02.ogg"], "bus": "SFX", "gain_db": -12.0, "cooldown": 0.20, "group": "event"},
	"world_bad": {"paths": ["res://assets/audio/sfx/events/creak_01.ogg", "res://assets/audio/sfx/events/creak_02.ogg"], "bus": "SFX", "gain_db": -9.0, "cooldown": 0.20, "group": "event"},
	"epidemic": {"paths": ["res://assets/audio/sfx/events/glitch.ogg"], "bus": "SFX", "gain_db": -19.0, "cooldown": 0.35, "group": "event"},
	"war_horn": {"paths": ["res://assets/audio/sfx/events/war_horn_01.ogg", "res://assets/audio/sfx/events/war_horn_02.ogg", "res://assets/audio/sfx/events/war_horn_03.ogg", "res://assets/audio/sfx/events/war_horn_04.ogg", "res://assets/audio/sfx/events/war_horn_05.ogg"], "bus": "SFX", "gain_db": -8.0, "cooldown": 0.8, "group": "battle"},
	"war_unsheathe": {"paths": ["res://assets/audio/sfx/battle/sword_unsheathe.ogg"], "bus": "SFX", "gain_db": -8.0, "cooldown": 0.4, "group": "battle"},
	"siege_door": {"paths": ["res://assets/audio/sfx/world/door_close.ogg"], "bus": "SFX", "gain_db": -9.0, "cooldown": 0.35, "group": "battle"},
	"siege_creak": {"paths": ["res://assets/audio/sfx/events/creak_01.ogg"], "bus": "SFX", "gain_db": -15.0, "cooldown": 0.35, "group": "battle"},
	"siege_clang": {"paths": ["res://assets/audio/sfx/battle/weapon_clang_12_mace_dagger.ogg", "res://assets/audio/sfx/battle/weapon_clang_13_mace_norse_sword.ogg", "res://assets/audio/sfx/battle/weapon_clang_14_mace_spear.ogg"], "bus": "SFX", "gain_db": -7.0, "cooldown": 0.65, "group": "battle"},
	"siege_wood_impact": {"paths": ["res://assets/audio/sfx/world/wood/wood_impact_01.ogg", "res://assets/audio/sfx/world/wood/wood_impact_02.ogg", "res://assets/audio/sfx/world/wood/wood_impact_03.ogg", "res://assets/audio/sfx/world/wood/wood_impact_04.ogg", "res://assets/audio/sfx/world/wood/wood_impact_05.ogg", "res://assets/audio/sfx/world/wood/wood_impact_06.ogg", "res://assets/audio/sfx/world/wood/wood_impact_07.ogg", "res://assets/audio/sfx/world/wood/wood_impact_08.ogg", "res://assets/audio/sfx/world/wood/wood_impact_09.ogg", "res://assets/audio/sfx/world/wood/wood_impact_10.ogg", "res://assets/audio/sfx/world/wood/wood_impact_11.ogg", "res://assets/audio/sfx/world/wood/wood_impact_12.ogg"], "bus": "SFX", "gain_db": -9.0, "cooldown": 1.20, "group": "battle"},
	"weapon_clang": {"paths": ["res://assets/audio/sfx/battle/weapon_clang_01_axe_norse_sword.ogg", "res://assets/audio/sfx/battle/weapon_clang_02_axe_sabre_hilt.ogg", "res://assets/audio/sfx/battle/weapon_clang_03_axe_sabre_haft.ogg", "res://assets/audio/sfx/battle/weapon_clang_04_axe_hilt.ogg", "res://assets/audio/sfx/battle/weapon_clang_05_axe_spear_blades.ogg", "res://assets/audio/sfx/battle/weapon_clang_06_axe_spear_hafts.ogg", "res://assets/audio/sfx/battle/weapon_clang_07_dagger_axe.ogg", "res://assets/audio/sfx/battle/weapon_clang_08_dagger_katana.ogg", "res://assets/audio/sfx/battle/weapon_clang_09_dagger_norse_sword.ogg", "res://assets/audio/sfx/battle/weapon_clang_10_dagger_spear.ogg", "res://assets/audio/sfx/battle/weapon_clang_11_dagger_spear_haft.ogg", "res://assets/audio/sfx/battle/weapon_clang_12_mace_dagger.ogg", "res://assets/audio/sfx/battle/weapon_clang_13_mace_norse_sword.ogg", "res://assets/audio/sfx/battle/weapon_clang_14_mace_spear.ogg"], "bus": "SFX", "gain_db": -8.0, "cooldown": 0.40, "group": "battle"},
	"siege_crowd": {"paths": ["res://assets/audio/sfx/voices/crowd_shouting_01.ogg", "res://assets/audio/sfx/voices/crowd_shouting_02.ogg", "res://assets/audio/sfx/voices/crowd_shouting_03.ogg", "res://assets/audio/sfx/voices/crowd_shouting_04.ogg"], "bus": "Voices", "gain_db": -21.0, "cooldown": 8.0, "group": "battle"},
	"battle_strike": {"paths": ["res://assets/audio/sfx/battle/metal_clang.ogg", "res://assets/audio/sfx/battle/sword_01.ogg", "res://assets/audio/sfx/battle/sword_02.ogg", "res://assets/audio/sfx/battle/sword_03.ogg", "res://assets/audio/sfx/battle/sword_04.ogg", "res://assets/audio/sfx/battle/sword_05.ogg", "res://assets/audio/sfx/battle/sword_06.ogg", "res://assets/audio/sfx/battle/sword_07.ogg", "res://assets/audio/sfx/battle/sword_08.ogg", "res://assets/audio/sfx/battle/sword_09.ogg", "res://assets/audio/sfx/battle/sword_10.ogg", "res://assets/audio/sfx/battle/swing.ogg", "res://assets/audio/sfx/battle/chop.ogg"], "bus": "SFX", "gain_db": -6.0, "cooldown": 0.40, "group": "battle"},
	"battle_crowd": {"paths": ["res://assets/audio/sfx/voices/crowd_shouting_01.ogg", "res://assets/audio/sfx/voices/crowd_shouting_02.ogg", "res://assets/audio/sfx/voices/crowd_shouting_03.ogg", "res://assets/audio/sfx/voices/crowd_shouting_04.ogg"], "bus": "Voices", "gain_db": -17.0, "cooldown": 8.0, "group": "battle"},
	"city_capture_door": {"paths": ["res://assets/audio/sfx/world/door.ogg"], "bus": "SFX", "gain_db": -7.0, "cooldown": 0.40, "group": "battle"},
	"city_capture_impact": {"paths": ["res://assets/audio/sfx/battle/weapon_clang_12_mace_dagger.ogg", "res://assets/audio/sfx/battle/weapon_clang_13_mace_norse_sword.ogg", "res://assets/audio/sfx/battle/weapon_clang_14_mace_spear.ogg"], "bus": "SFX", "gain_db": -3.0, "cooldown": 0.40, "group": "battle"},
	"city_capture_crowd": {"paths": ["res://assets/audio/sfx/voices/crowd_shouting_01.ogg", "res://assets/audio/sfx/voices/crowd_shouting_02.ogg", "res://assets/audio/sfx/voices/crowd_shouting_03.ogg", "res://assets/audio/sfx/voices/crowd_shouting_04.ogg"], "bus": "Voices", "gain_db": -10.0, "cooldown": 8.0, "group": "battle"},
	"peace": {"paths": ["res://assets/audio/sfx/events/book_close.ogg"], "bus": "SFX", "gain_db": -7.0, "cooldown": 0.25, "group": "event"},
	"hero_death_bong": {"paths": ["res://assets/audio/sfx/ui/bong.ogg"], "bus": "SFX", "gain_db": -3.0, "cooldown": 0.40, "group": "event"},
	"hero_death_drop": {"paths": ["res://assets/audio/sfx/world/drop_leather.ogg"], "bus": "SFX", "gain_db": -8.0, "cooldown": 0.40, "group": "event"},
	"army_footstep": {"paths": ["res://assets/audio/sfx/world/footstep_01.ogg", "res://assets/audio/sfx/world/footstep_02.ogg", "res://assets/audio/sfx/world/footstep_03.ogg", "res://assets/audio/sfx/world/footstep_04.ogg"], "bus": "SFX", "gain_db": -27.0, "cooldown": 1.50, "group": "footstep"},
	"orc_grunt": {"paths": ["res://assets/audio/sfx/voices/orc_grunt_1.ogg", "res://assets/audio/sfx/voices/orc_grunt_2.ogg", "res://assets/audio/sfx/voices/orc_grunt_3.ogg", "res://assets/audio/sfx/voices/orc_grunt_4.ogg", "res://assets/audio/sfx/voices/orc_grunt_5.ogg"], "bus": "Voices", "gain_db": -10.0, "cooldown": 0.25, "group": "voice"},
	"orc_growl": {"paths": ["res://assets/audio/sfx/voices/orc_growl.ogg", "res://assets/audio/sfx/voices/orc_growl_2.ogg"], "bus": "Voices", "gain_db": -10.0, "cooldown": 0.35, "group": "voice"},
	"orc_fight": {"paths": ["res://assets/audio/sfx/voices/orc_fight.ogg", "res://assets/audio/sfx/voices/orc_fight_2.ogg", "res://assets/audio/sfx/voices/orc_fight_3.ogg"], "bus": "Voices", "gain_db": -10.0, "cooldown": 0.5, "group": "voice"},
	"orc_dies": {"paths": ["res://assets/audio/sfx/voices/orc_dies.ogg"], "bus": "Voices", "gain_db": -8.0, "cooldown": 1.0, "group": "voice"},
	"orc_laugh": {"paths": ["res://assets/audio/sfx/voices/orc_laugh.ogg"], "bus": "Voices", "gain_db": -10.0, "cooldown": 1.0, "group": "voice"}
}

static func get_event(event_id: String) -> Dictionary:
	var value: Variant = EVENTS.get(event_id, {})
	return value.duplicate(true) if value is Dictionary else {}
