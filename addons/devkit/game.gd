extends Node
## Game autoload: default input map + rebindable controls, persistent settings (audio,
## graphics, key bindings), JSON save helpers.
##
## Input actions are installed at runtime from BINDINGS below; rebinds are saved to
## user://settings.cfg [bindings] and restored on startup.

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
	# graphics
	"quality_preset": "ultra",
	"render_scale": 1.0,
	"upscaler": 0,  # 0 bilinear, 1 FSR 1.0, 2 FSR 2.2
	"vsync": true,
	"fps_limit": 0,  # 0 = unlimited
	"msaa": 2,  # 0 off, 1 2x, 2 4x, 3 8x
	"fxaa": true,
	"ssao": true,
	"glow": true,
	"volumetric_fog": true,
	"shadows": true,
	"particle_density": 1.0,
	"parry_melee": true,
	# gameplay / feel (PC-shooter essentials)
	"mouse_sens": 1.0,  # 0.2 .. 3.0 multiplier on the base look sensitivity
	"fov": 92.0,  # 80 .. 120 vertical field of view
	"invert_y": false,
	"screen_shake": true,
	"fov_kick": true,
	"slowmo": true,
	"difficulty": "normal",  # easy / normal / hard
	# kinetic HUD (v3.0): full motion / subtle motion / fades only, and HUD scale 0.8 .. 1.3
	"hud_motion": "full",  # full / subtle / off
	"hud_scale": 1.0,
}
const DIFFICULTY_NAMES: Array[String] = ["easy", "normal", "hard"]
const HUD_MOTION_NAMES: Array[String] = ["full", "subtle", "off"]

## Built-in quality presets (tuned so "ultra" uses the RTX 5060 Ti Blackwall to the fullest).
const PRESETS := {
	"low":
	{
		"render_scale": 0.67,
		"upscaler": 2,
		"msaa": 0,
		"fxaa": true,
		"ssao": false,
		"glow": true,
		"volumetric_fog": false,
		"shadows": true,
		"particle_density": 0.5,
		"fps_limit": 0
	},
	"medium":
	{
		"render_scale": 0.8,
		"upscaler": 2,
		"msaa": 0,
		"fxaa": true,
		"ssao": true,
		"glow": true,
		"volumetric_fog": false,
		"shadows": true,
		"particle_density": 0.75,
		"fps_limit": 0
	},
	"high":
	{
		"render_scale": 1.0,
		"upscaler": 0,
		"msaa": 1,
		"fxaa": true,
		"ssao": true,
		"glow": true,
		"volumetric_fog": true,
		"shadows": true,
		"particle_density": 1.0,
		"fps_limit": 0
	},
	"ultra":
	{
		"render_scale": 1.0,
		"upscaler": 0,
		"msaa": 2,
		"fxaa": true,
		"ssao": true,
		"glow": true,
		"volumetric_fog": true,
		"shadows": true,
		"particle_density": 1.25,
		"fps_limit": 0
	},
}
const PRESET_NAMES: Array[String] = ["low", "medium", "high", "ultra"]
const UPSCALER_NAMES: Array[String] = ["OFF (native)", "FSR 1.0", "FSR 2.2"]
const FPS_LIMITS: Array[int] = [0, 60, 120, 144, 165, 240]
const ACTION_LABELS := {
	"move_forward": "MOVE FORWARD",
	"move_back": "MOVE BACK",
	"move_left": "MOVE LEFT",
	"move_right": "MOVE RIGHT",
	"jump": "JUMP / BHOP (HOLD)",
	"dash": "DASH",
	"slide": "SLIDE",
	"slam": "GROUND SLAM (IN AIR)",
	"parry": "PARRY",
	"vent_pressure": "VENT PRESSURE (OVERPRESSURE)",
	"tether": "MAG-LINE TETHER",
	"reload": "RELOAD",
	"fire": "FIRE",
	"alt_fire": "ALT-FIRE",
	"interact": "INTERACT",
	"weapon_1": "WEAPON 1 VULCAN",
	"weapon_2": "WEAPON 2 HAVOC",
	"weapon_3": "WEAPON 3 REAVER",
	"weapon_4": "WEAPON 4 THUMPER",
	"weapon_next": "NEXT WEAPON",
	"weapon_prev": "PREV WEAPON",
	"pause": "PAUSE",
}
const BIND_ORDER: Array[String] = [
	"move_forward",
	"move_back",
	"move_left",
	"move_right",
	"jump",
	"dash",
	"slide",
	"slam",
	"parry",
	"vent_pressure",
	"tether",
	"fire",
	"alt_fire",
	"reload",
	"weapon_1",
	"weapon_2",
	"weapon_3",
	"weapon_4",
	"weapon_prev",
	"weapon_next",
	"interact",
	"pause",
]

## action name -> Array of physical key codes (see KEY_* in @GlobalScope).
const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"dash": [KEY_SHIFT],
	"slide": [KEY_CTRL, KEY_C],
	"slam": [KEY_CTRL, KEY_G],
	"parry": [KEY_F, KEY_V],
	"vent_pressure": [KEY_X],
	"tether": [KEY_T],
	"reload": [KEY_R],
	"interact": [KEY_E],
	"weapon_1": [KEY_1],
	"weapon_2": [KEY_2],
	"weapon_3": [KEY_3],
	"weapon_4": [KEY_4],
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

const ALL_ACTIONS: Array[String] = [
	"move_forward",
	"move_back",
	"move_left",
	"move_right",
	"jump",
	"dash",
	"slide",
	"slam",
	"parry",
	"vent_pressure",
	"tether",
	"reload",
	"interact",
	"weapon_1",
	"weapon_2",
	"weapon_3",
	"weapon_4",
	"weapon_next",
	"weapon_prev",
	"restart",
	"pause",
	"debug_overlay",
	"screenshot",
	"fire",
	"alt_fire",
]

var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var bindings: Dictionary = {}


func _ready() -> void:
	load_settings()
	if bindings.is_empty():
		bindings = default_bindings()
	_apply_all_bindings()
	apply_settings()


# ------------------------------------------------------------------ bindings
func default_bindings() -> Dictionary:
	var out: Dictionary = {}
	for action: String in ALL_ACTIONS:
		var arr: Array = []
		for key: int in ACTIONS.get(action, []):
			arr.append({"t": "k", "c": key})
		for btn: int in MOUSE_ACTIONS.get(action, []):
			arr.append({"t": "m", "c": btn})
		out[action] = arr
	return out


static func serialize_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := int(k.physical_keycode) if k.physical_keycode != 0 else int(k.keycode)
		return {"t": "k", "c": code}
	if ev is InputEventMouseButton:
		return {"t": "m", "c": int((ev as InputEventMouseButton).button_index)}
	return {}


static func deserialize_event(d: Dictionary) -> InputEvent:
	var t := str(d.get("t", ""))
	var c := int(d.get("c", 0))
	if t == "k":
		var ev := InputEventKey.new()
		ev.physical_keycode = c as Key
		return ev
	if t == "m":
		var mb := InputEventMouseButton.new()
		mb.button_index = c as MouseButton
		return mb
	return null


static func binding_label(d: Dictionary) -> String:
	var t := str(d.get("t", ""))
	var c := int(d.get("c", 0))
	if t == "m":
		match c:
			MOUSE_BUTTON_LEFT:
				return "MOUSE 1"
			MOUSE_BUTTON_RIGHT:
				return "MOUSE 2"
			MOUSE_BUTTON_MIDDLE:
				return "MOUSE 3"
			MOUSE_BUTTON_WHEEL_UP:
				return "WHEEL UP"
			MOUSE_BUTTON_WHEEL_DOWN:
				return "WHEEL DOWN"
		return "MOUSE %d" % (c + 1)
	var s := OS.get_keycode_string(c as Key)
	return s.to_upper() if s != "" else "KEY %d" % c


## Default gamepad layout (xbox-style): RT fire, LT alt-fire, A jump/bhop, B slide/slam, X reload,
## Y parry, RB dash, LB next weapon, D-pad cycles weapons, Start pause, Back restart.
const JOYPAD_BUTTONS := {
	"jump": [JOY_BUTTON_A],
	"slide": [JOY_BUTTON_B],
	"slam": [JOY_BUTTON_B],
	"reload": [JOY_BUTTON_X],
	"interact": [JOY_BUTTON_X],
	"parry": [JOY_BUTTON_Y],
	"vent_pressure": [JOY_BUTTON_DPAD_DOWN],
	"tether": [JOY_BUTTON_LEFT_STICK],
	"dash": [JOY_BUTTON_RIGHT_SHOULDER],
	"weapon_next": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_RIGHT],
	"weapon_prev": [JOY_BUTTON_DPAD_LEFT],
	"pause": [JOY_BUTTON_START],
	"restart": [JOY_BUTTON_BACK],
}
const JOYPAD_AXES := {
	"fire": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"alt_fire": [[JOY_AXIS_TRIGGER_LEFT, 1.0]],
}
const PAD_DEADZONE := 0.25


func _apply_joypad() -> void:
	for action: String in JOYPAD_BUTTONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, PAD_DEADZONE)
		for btn: int in JOYPAD_BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = btn
			ev.pressed = true
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
	for action: String in JOYPAD_AXES:
		if not InputMap.has_action(action):
			InputMap.add_action(action, PAD_DEADZONE)
		for pair: Array in JOYPAD_AXES[action]:
			var ev := InputEventJoypadMotion.new()
			ev.axis = int(pair[0])
			ev.axis_value = float(pair[1])
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)


func _apply_all_bindings() -> void:
	for action: String in ALL_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, PAD_DEADZONE)
		InputMap.action_erase_events(action)
		var list: Array = bindings.get(action, [])
		for d: Variant in list:
			if d is Dictionary:
				var ev := deserialize_event(d)
				if ev != null and not InputMap.action_has_event(action, ev):
					InputMap.action_add_event(action, ev)
	_apply_joypad()


## Gameplay tuning helpers driven by Game.settings.difficulty.
func difficulty() -> String:
	var d := str(settings.get("difficulty", "normal"))
	return d if d in DIFFICULTY_NAMES else "normal"


func diff_enemy_hp() -> float:
	match difficulty():
		"easy":
			return 0.82
		"hard":
			return 1.22
	return 1.0


func diff_player_damage() -> float:
	match difficulty():
		"easy":
			return 0.6
		"hard":
			return 1.35
	return 1.0


func diff_aggression() -> float:
	# scales enemy fire-rate / cooldown pressure (higher = more aggressive)
	match difficulty():
		"easy":
			return 0.8
		"hard":
			return 1.15
	return 1.0


## Mouse look sensitivity in radians per pixel (already includes the user multiplier).
func look_sensitivity() -> float:
	return 0.0022 * clampf(float(settings.get("mouse_sens", 1.0)), 0.2, 3.0)


func view_fov() -> float:
	return clampf(float(settings.get("fov", 92.0)), 80.0, 120.0)


## Serialized binding list for an action (for the controls UI).
func get_action_bindings(action: String) -> Array:
	var out: Array = []
	for d: Variant in bindings.get(action, []):
		if d is Dictionary:
			out.append((d as Dictionary).duplicate())
	return out


## Replaces one binding slot of an action with `ev` (removes duplicates from that action).
func rebind_action(action: String, slot: int, ev: InputEvent) -> bool:
	if not bindings.has(action) or action in ["restart", "pause", "debug_overlay", "screenshot"]:
		return false
	var d := serialize_event(ev)
	if d.is_empty():
		return false
	var list: Array = bindings[action]
	# avoid duplicate key inside the same action (unless it is the other slot of a shared default)
	if slot >= 0 and slot < list.size():
		list[slot] = d
	else:
		list.append(d)
	_apply_all_bindings()
	save_settings()
	settings_changed.emit()
	return true


func reset_bindings() -> void:
	bindings = default_bindings()
	_apply_all_bindings()
	save_settings()
	settings_changed.emit()


# ------------------------------------------------------------------ settings
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for key: String in DEFAULT_SETTINGS:
			settings[key] = cfg.get_value("settings", key, DEFAULT_SETTINGS[key])
		for action: String in ALL_ACTIONS:
			if cfg.has_section_key("bindings", action):
				var val: Variant = cfg.get_value("bindings", action)
				if val is Array:
					bindings[action] = val
	# sanitise numeric settings
	settings.render_scale = clampf(float(settings.render_scale), 0.5, 1.0)
	settings.upscaler = clampi(int(settings.upscaler), 0, 2)
	settings.msaa = clampi(int(settings.msaa), 0, 3)
	settings.particle_density = clampf(float(settings.particle_density), 0.25, 2.0)
	settings.fps_limit = int(settings.fps_limit)
	settings.mouse_sens = clampf(float(settings.mouse_sens), 0.2, 3.0)
	settings.fov = clampf(float(settings.fov), 80.0, 120.0)
	if not (str(settings.difficulty) in DIFFICULTY_NAMES):
		settings.difficulty = "normal"
	if not (str(settings.get("hud_motion", "full")) in HUD_MOTION_NAMES):
		settings["hud_motion"] = "full"
	settings["hud_scale"] = clampf(float(settings.get("hud_scale", 1.0)), 0.8, 1.3)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in settings:
		cfg.set_value("settings", key, settings[key])
	for action: String in ALL_ACTIONS:
		if bindings.has(action):
			cfg.set_value("bindings", action, bindings[action])
	cfg.save(SETTINGS_PATH)


## Pushes settings into the engine (audio buses, window mode, graphics).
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
	apply_graphics()
	settings_changed.emit()


## Applies graphics settings (viewport scaling/AA/vsync/FPS limit) and pushes quality flags
## (SSAO, glow, fog, shadows, particle density) to the arena and FX systems.
func apply_graphics() -> void:
	var vp := get_viewport()
	if vp != null:
		var up := clampi(int(settings.upscaler), 0, 2)
		match up:
			0:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			1:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			2:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		vp.scaling_3d_scale = clampf(float(settings.render_scale), 0.5, 1.0) if up != 0 else 1.0
		vp.msaa_3d = int(settings.msaa) as Viewport.MSAA
		vp.screen_space_aa = (
			Viewport.SCREEN_SPACE_AA_FXAA
			if bool(settings.fxaa)
			else Viewport.SCREEN_SPACE_AA_DISABLED
		)
		vp.use_debanding = true
	Engine.max_fps = int(settings.fps_limit)
	if DisplayServer.get_name() != "headless":
		var vs := (
			DisplayServer.VSYNC_ENABLED if bool(settings.vsync) else DisplayServer.VSYNC_DISABLED
		)
		if DisplayServer.window_get_vsync_mode() != vs:
			DisplayServer.window_set_vsync_mode(vs)
	if is_inside_tree():
		var arena := get_tree().get_first_node_in_group("arena")
		if arena != null and arena.has_method("apply_graphics"):
			arena.call("apply_graphics", settings)


## Changes one setting and applies + persists it by default.
func set_setting(key: String, value: Variant, save: bool = true) -> void:
	if not DEFAULT_SETTINGS.has(key):
		push_warning("Game: unknown setting '%s'" % key)
		return
	settings[key] = value
	if key == "quality_preset":
		var p: Variant = PRESETS.get(str(value))
		if p is Dictionary:
			for k: String in p:
				settings[k] = p[k]
	apply_settings()
	if save:
		save_settings()


func apply_preset(preset_name: String) -> void:
	if PRESETS.has(preset_name):
		set_setting("quality_preset", preset_name)


## GPU description for the settings screen / HUD.
func gpu_label() -> String:
	var name := RenderingServer.get_video_adapter_name()
	var api := RenderingServer.get_video_adapter_api_version()
	return "%s · %s" % [name, api]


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


# ------------------------------------------------------------------ bests / progression meta
const BESTS_PATH := "user://saves/bests.json"


func _load_bests() -> Dictionary:
	if not FileAccess.file_exists(BESTS_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BESTS_PATH))
	return parsed if parsed is Dictionary else {}


func _save_bests(d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute("user://saves")
	var f := FileAccess.open(BESTS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))


## Stored best for a chapter (1..6) in campaign mode, or chapter=0 for endless.
## Returns {} when no record exists. Keys: score, rank, time, difficulty, waves (endless).
func get_best(chapter: int, mode: String = "campaign") -> Dictionary:
	var all := _load_bests()
	var key := "%s_%d" % [mode, chapter]
	return (all.get(key, {}) as Dictionary) if all.get(key) is Dictionary else {}


## Records a run; keeps the higher score (endless: higher wave, then score).
## Returns the stored best plus "new": true when this run improved it.
func record_best(
	chapter: int,
	score: int,
	rank: String,
	time_s: float,
	difficulty: String,
	mode: String = "campaign",
	waves: int = 0
) -> Dictionary:
	var all := _load_bests()
	var key := "%s_%d" % [mode, chapter]
	var prev: Dictionary = all.get(key, {}) if all.get(key) is Dictionary else {}
	var improved := false
	if prev.is_empty():
		improved = true
	elif mode == "endless":
		improved = (
			waves > int(prev.get("waves", 0))
			or (waves == int(prev.get("waves", 0)) and score > int(prev.get("score", 0)))
		)
	else:
		improved = score > int(prev.get("score", 0))
	if improved:
		prev = {
			"score": score,
			"rank": rank,
			"time": snappedf(time_s, 0.1),
			"difficulty": difficulty,
			"waves": waves,
			"date": Time.get_datetime_string_from_system().substr(0, 10),
		}
		all[key] = prev
		_save_bests(all)
	var out := prev.duplicate()
	out["new"] = improved
	return out


## Clears saved bests / NG+ unlock (used by playtest --fresh-save for deterministic runs).
func clear_bests() -> void:
	var path := ProjectSettings.globalize_path(BESTS_PATH)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func unlock_ng_plus(seed_value: int = 0) -> void:
	var all := _load_bests()
	all["ng_plus"] = true
	if seed_value > 0:
		all["ng_seed"] = seed_value
	_save_bests(all)


func get_ng_seed() -> int:
	return int(_load_bests().get("ng_seed", 0))


func has_ng_plus() -> bool:
	return bool(_load_bests().get("ng_plus", false))


## Deletes a save slot (used when the campaign is finished).
func clear_save(slot: int = 0) -> void:
	var path := "%s/slot_%d.json" % [SAVE_DIR, slot]
	if FileAccess.file_exists(path):
		var d := DirAccess.open(SAVE_DIR)
		if d != null:
			d.remove("slot_%d.json" % slot)
