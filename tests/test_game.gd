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
