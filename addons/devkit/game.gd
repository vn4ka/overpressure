extends Node
## Game autoload: default input map, persistent settings, JSON save helpers.
##
## Input actions are installed at runtime so project.godot stays readable.
## Add or rebind actions in ACTIONS below (physical key codes).

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_DIR := "user://saves"

const DEFAULT_SETTINGS := {
	"master_volume": 0.8,
	"music_volume": 0.7,
	"sfx_volume": 0.9,
	"ui_volume": 0.8,
	"voice_volume": 0.9,
	"fullscreen": false,
}

## action name -> Array of physical key codes (see KEY_* in @GlobalScope).
const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"dash": [KEY_SHIFT],
	"slide": [KEY_CTRL, KEY_C],
	"parry": [KEY_F, KEY_V],
	"reload": [KEY_R],
	"interact": [KEY_E],
	"weapon_1": [KEY_1],
	"weapon_2": [KEY_2],
	"weapon_3": [KEY_3],
	"weapon_next": [KEY_Q],
	"restart": [KEY_R],
	"pause": [KEY_ESCAPE],
	"debug_overlay": [KEY_F3],
	"screenshot": [KEY_F12],
}

## Mouse buttons added on top of ACTIONS: action name -> Array of MOUSE_BUTTON_*.
const MOUSE_ACTIONS := {
	"fire": [MOUSE_BUTTON_LEFT],
	"alt_fire": [MOUSE_BUTTON_RIGHT],
	"weapon_next": [MOUSE_BUTTON_WHEEL_DOWN],
	"weapon_prev": [MOUSE_BUTTON_WHEEL_UP],
}

var settings: Dictionary = DEFAULT_SETTINGS.duplicate()


func _ready() -> void:
	_install_default_inputs()
	load_settings()
	apply_settings()


func _install_default_inputs() -> void:
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: int in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
	for action: String in MOUSE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for button: int in MOUSE_ACTIONS[action]:
			var ev := InputEventMouseButton.new()
			ev.button_index = button as MouseButton
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for key: String in DEFAULT_SETTINGS:
		settings[key] = cfg.get_value("settings", key, DEFAULT_SETTINGS[key])


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in settings:
		cfg.set_value("settings", key, settings[key])
	cfg.save(SETTINGS_PATH)


## Pushes settings into the engine (audio buses, window mode).
func apply_settings() -> void:
	Audio.set_bus_volume("Master", float(settings.master_volume))
	Audio.set_bus_volume("Music", float(settings.music_volume))
	Audio.set_bus_volume("SFX", float(settings.sfx_volume))
	Audio.set_bus_volume("UI", float(settings.ui_volume))
	Audio.set_bus_volume("Voice", float(settings.voice_volume))
	if DisplayServer.get_name() != "headless":
		var want := (
			DisplayServer.WINDOW_MODE_FULLSCREEN
			if bool(settings.fullscreen)
			else DisplayServer.WINDOW_MODE_WINDOWED
		)
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	settings_changed.emit()


## Changes one setting, applies and persists it. Pass save=false to skip writing.
func set_setting(key: String, value: Variant, save: bool = true) -> void:
	if not DEFAULT_SETTINGS.has(key):
		push_warning("Game: unknown setting '%s'" % key)
		return
	settings[key] = value
	apply_settings()
	if save:
		save_settings()


## Writes a JSON save slot. Returns OK on success.
func save_game(data: Dictionary, slot: int = 0) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open("%s/slot_%d.json" % [SAVE_DIR, slot], FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	return OK


## Reads a JSON save slot. Returns {} when missing or unreadable.
func load_game(slot: int = 0) -> Dictionary:
	var path := "%s/slot_%d.json" % [SAVE_DIR, slot]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists("%s/slot_%d.json" % [SAVE_DIR, slot])
