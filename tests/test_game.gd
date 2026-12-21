extends RefCounted
## Unit tests for the Game autoload (input map, settings, saves).


func test_default_input_actions_installed() -> Array:
	var expected := [
		"move_forward",
		"move_back",
		"move_left",
		"move_right",
		"jump",
		"dash",
		"slide",
		"parry",
		"reload",
		"interact",
		"weapon_1",
		"weapon_2",
		"weapon_3",
		"weapon_next",
		"restart",
		"pause",
		"debug_overlay",
		"screenshot",
		"fire",
		"alt_fire",
	]
	var missing: Array[String] = []
	for action: String in expected:
		if not InputMap.has_action(action) or InputMap.action_get_events(action).is_empty():
			missing.append(action)
	return [missing.is_empty(), "actions without events: %s" % str(missing)]


func test_audio_buses_exist() -> Array:
	var missing: Array[String] = []
	for bus_name: String in ["Master", "Music", "SFX", "UI", "Voice"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			missing.append(bus_name)
	return [missing.is_empty(), "missing buses: %s" % str(missing)]


func test_setting_applies_to_audio_bus() -> Array:
	var original: float = float(Game.settings.sfx_volume)
	Game.set_setting("sfx_volume", 0.5, false)
	var actual := Audio.get_bus_volume("SFX")
	Game.set_setting("sfx_volume", original, false)
	return [absf(actual - 0.5) < 0.01, "expected SFX bus volume 0.5, got %f" % actual]


func test_mute_at_zero_volume() -> Array:
	var original: float = float(Game.settings.ui_volume)
	Game.set_setting("ui_volume", 0.0, false)
	var idx := AudioServer.get_bus_index("UI")
	var muted := AudioServer.is_bus_mute(idx)
	Game.set_setting("ui_volume", original, false)
	return [
		muted and not AudioServer.is_bus_mute(idx), "zero volume should mute and restore the UI bus"
	]


func test_save_roundtrip() -> Array:
	var slot := 99
	var data := {
		"level": 3, "hp": 12.5, "inventory": ["key", "torch"], "flags": {"met_blacksmith": true}
	}
	var err := Game.save_game(data, slot)
	if err != OK:
		return [false, "save_game returned error %d" % err]
	var loaded := Game.load_game(slot)
	DirAccess.remove_absolute("user://saves/slot_%d.json" % slot)
	var same: bool = (
		int(loaded.get("level", -1)) == 3
		and absf(float(loaded.get("hp", 0.0)) - 12.5) < 0.001
		and str(loaded.get("inventory", [])) == str(data.inventory)
	)
	return [same, "roundtrip mismatch: %s" % JSON.stringify(loaded)]


func test_load_missing_slot_returns_empty() -> Array:
	var loaded := Game.load_game(123456)
	return [loaded.is_empty(), "missing slot should load as {}"]


func _has_key_event(action: String, key: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == key:
			return true
	return false


func test_rebind_action_changes_input_map_and_restores() -> Array:
	var orig := Game.get_action_bindings("jump")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_J
	Game.rebind_action("jump", 0, ev)
	var now_ok: bool = _has_key_event("jump", KEY_J)
	Game.bindings["jump"] = orig
	Game._apply_all_bindings()
	Game.save_settings()
	if not now_ok:
		return [false, "rebind did not update InputMap: %s" % str(Game.get_action_bindings("jump"))]
	return [_has_key_event("jump", KEY_SPACE), "restore failed"]


## Gamepad support: action map must include joypad buttons / triggers for every core action.
func test_joypad_bindings_installed() -> Array:
	var missing: Array[String] = []
	for action: String in [
		"jump", "dash", "slide", "slam", "parry", "reload", "fire", "alt_fire", "pause"
	]:
		var has_pad := false
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_pad = true
		if not has_pad:
			missing.append(action)
	return [missing.is_empty(), "actions without joypad bindings: %s" % str(missing)]


## PC-shooter settings: defaults, clamping and difficulty scaling helpers.
func test_shooter_settings_and_difficulty() -> Array:
	for k: String in [
		"mouse_sens", "fov", "invert_y", "screen_shake", "fov_kick", "slowmo", "difficulty"
	]:
		if not Game.DEFAULT_SETTINGS.has(k):
			return [false, "DEFAULT_SETTINGS missing %s" % k]
	var saved := Game.settings.duplicate()
	for pair: Array in [["mouse_sens", 0.2], ["mouse_sens", 3.0]]:
		Game.settings[pair[0]] = pair[1]
		var base := Game.look_sensitivity()
		if absf(base - 0.0022 * float(pair[1])) > 0.00001:
			Game.settings = saved
			return [false, "look_sensitivity wrong for multiplier %s" % str(pair[1])]
	Game.settings["mouse_sens"] = 1.0
	Game.settings["fov"] = 118.0
	var fov_ok := absf(Game.view_fov() - 118.0) < 0.01
	Game.settings["difficulty"] = "easy"
	var easy_hp := Game.diff_enemy_hp()
	var easy_dmg := Game.diff_player_damage()
	Game.settings["difficulty"] = "hard"
	var hard_hp := Game.diff_enemy_hp()
	var hard_dmg := Game.diff_player_damage()
	Game.settings["difficulty"] = "normal"
	var norm_ok: bool = (
		is_equal_approx(Game.diff_enemy_hp(), 1.0)
		and is_equal_approx(Game.diff_player_damage(), 1.0)
		and is_equal_approx(Game.diff_aggression(), 1.0)
	)
	Game.settings = saved
	var ok: bool = (
		fov_ok and easy_hp < 1.0 and hard_hp > 1.0 and easy_dmg < 1.0 and hard_dmg > 1.0 and norm_ok
	)
	return [ok, "shooter settings/difficulty helpers wrong"]


func test_binding_labels() -> Array:
	var ok: bool = (
		Game.binding_label({"t": "k", "c": KEY_SPACE}) == "SPACE"
		and Game.binding_label({"t": "m", "c": MOUSE_BUTTON_LEFT}) == "MOUSE 1"
		and Game.binding_label({"t": "m", "c": MOUSE_BUTTON_RIGHT}) == "MOUSE 2"
		and Game.binding_label({"t": "k", "c": KEY_W}) == "W"
	)
	return [
		ok,
		(
			"binding labels wrong: %s %s"
			% [
				Game.binding_label({"t": "k", "c": KEY_SPACE}),
				Game.binding_label({"t": "m", "c": MOUSE_BUTTON_LEFT})
			]
		)
	]


func test_graphics_presets_apply() -> Array:
	var prev: Dictionary = Game.settings.duplicate(true)
	Game.apply_preset("low")
	var low_ok: bool = (
		int(Game.settings.msaa) == 0
		and float(Game.settings.render_scale) < 0.7
		and int(Game.settings.upscaler) == 2
		and not bool(Game.settings.volumetric_fog)
	)
	Game.apply_preset("ultra")
	var ultra_ok: bool = (
		int(Game.settings.msaa) == 2
		and is_equal_approx(float(Game.settings.render_scale), 1.0)
		and bool(Game.settings.volumetric_fog)
		and float(Game.settings.particle_density) > 1.0
	)
	for k: String in prev:
		Game.settings[k] = prev[k]
	Game.apply_settings()
	Game.save_settings()
	return [
		low_ok and ultra_ok,
		"preset values not applied (low_ok=%s ultra_ok=%s)" % [str(low_ok), str(ultra_ok)]
	]


func test_settings_persist_to_disk() -> Array:
	var prev_scale: float = float(Game.settings.render_scale)
	Game.set_setting("render_scale", 0.75)
	Game.settings["render_scale"] = 1.0
	Game.load_settings()
	var loaded := float(Game.settings.render_scale)
	var ok := is_equal_approx(loaded, 0.75)
	Game.set_setting("render_scale", prev_scale)
	return [ok, "render_scale did not persist (loaded %f)" % loaded]


func test_weapon_table_and_constants() -> Array:
	var ok: bool = (
		Weapons.WEAPON_DEFS.size() == 4
		and Weapons.BLADE_DAMAGE.size() == 3
		and Weapons.THUMPER_MAX_CHARGES == 3
		and str(Weapons.WEAPON_DEFS[0].id) == "vulcan"
		and str(Weapons.WEAPON_DEFS[1].id) == "havoc"
		and str(Weapons.WEAPON_DEFS[2].id) == "reaver"
		and str(Weapons.WEAPON_DEFS[3].id) == "thumper"
		and int(Weapons.WEAPON_DEFS[0].mag) >= 30
		and int(Weapons.WEAPON_DEFS[1].mag) >= 4
	)
	if not ok:
		return [false, "weapon table broken"]
	for def: Dictionary in Weapons.WEAPON_DEFS:
		if not ResourceLoader.exists(str(def.model)):
			return [false, "missing viewmodel: %s" % str(def.model)]
		if not InputMap.has_action("weapon_%d" % (int(Weapons.WEAPON_DEFS.find(def)) + 1)):
			return [false, "missing weapon action for %s" % str(def.id)]
	if InputMap.has_action("weapon_5"):
		return [false, "removed weapon_5 action still present"]
	return [true, ""]


## Meta progression: per-chapter bests (higher score wins), endless bests (wave then score),
## NG+ unlock flag, all independent from the campaign save slot.
func test_bests_and_ng_plus_meta() -> Array:
	var path := ProjectSettings.globalize_path(Game.BESTS_PATH)
	var backup := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var r1 := Game.record_best(2, 5000, "A", 95.4, "normal")
	var low := Game.record_best(2, 4000, "B", 120.0, "easy")
	var high := Game.record_best(2, 6500, "S", 80.2, "hard")
	var best := Game.get_best(2, "campaign")
	var e1 := Game.record_best(0, 3000, "C", 61.0, "normal", "endless", 4)
	var e2 := Game.record_best(0, 2500, "C", 50.0, "normal", "endless", 6)
	var e3 := Game.record_best(0, 9000, "S", 140.0, "hard", "endless", 6)
	var ebest := Game.get_best(0, "endless")
	var ng_before := Game.has_ng_plus()
	Game.unlock_ng_plus()
	var ng_after := Game.has_ng_plus()
	# restore prior state
	if backup != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(backup)
		f = null
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var ok: bool = (
		bool(r1.get("new", false))
		and not bool(low.get("new", true))
		and bool(high.get("new", false))
		and int(best.get("score", 0)) == 6500
		and str(best.get("rank", "")) == "S"
		and absf(float(best.get("time", 0.0)) - 80.2) < 0.05
		and bool(e1.get("new", false))
		and bool(e2.get("new", false))
		and bool(e3.get("new", false))
		and int(ebest.get("waves", 0)) == 6
		and int(ebest.get("score", 0)) == 9000
		and not ng_before
		and ng_after
	)
	return [ok, "bests/NG+ meta mismatch"]
