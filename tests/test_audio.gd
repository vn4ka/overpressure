extends RefCounted
## Audio kit sanity: every critical sound / music / announcer file exists and loads,
## positional playback works, bus volume roundtrip.

const REQUIRED_SFX := [
	"shotgun_fire_1",
	"shotgun_fire_2",
	"shotgun_fire_3",
	"shotgun_pump",
	"shotgun_reload",
	"core_fire",
	"core_bounce",
	"railgun_charge",
	"railgun_full",
	"railgun_fire",
	"rocket_fire",
	"rocket_fly",
	"explosion_small",
	"explosion_rocket",
	"explosion_big",
	"shockwave_pass",
	"wave_jump",
	"dash",
	"slide",
	"jump",
	"land_1",
	"land_2",
	"step_1",
	"step_2",
	"step_3",
	"step_4",
	"hurt_1",
	"hurt_2",
	"hurt_3",
	"death",
	"heal",
	"parry",
	"parry_fail",
	"hit",
	"hitmarker",
	"kill_confirm",
	"weak_hit",
	"weapon_switch",
	"dry_fire",
	"bolt_fire_1",
	"bolt_fire_2",
	"bolt_hit",
	"projectile_parried",
	"trooper_death",
	"stinger_screech",
	"stinger_lunge",
	"stinger_death",
	"sapper_beep",
	"sapper_explode",
	"bulwark_step",
	"bulwark_fire",
	"bulwark_stomp",
	"bulwark_shield_hit",
	"bulwark_death",
	"wave_horn",
	"wave_clear",
	"rank_up",
	"ui_start",
	"victory_sting",
	"defeat_sting",
]
const REQUIRED_NEW_SFX := [
	"explosion_large",
	"pressure_ready",
	"pressure_vent",
	"wave_parry",
	"disarm",
	"tether",
	"relay_overload",
	"tide",
	"squall_thunder",
	"whiteout",
	"bulwark_shield_break",
	"spawn_warn",
]
const REQUIRED_MUSIC := [
	"combat_loop", "amb_loop", "combat_arc9", "combat_kepler", "combat_vesta", "boss_loop"
]
const REQUIRED_VOICE := [
	"vo_clear",
	"vo_defeat",
	"vo_ch1_intro",
	"vo_ch1_outro",
	"vo_ch2_intro",
	"vo_ch2_outro",
	"vo_ch3_intro",
	"vo_ch3_outro",
	"vo_ch4_intro",
	"vo_ch4_outro",
	"vo_ch5_intro",
	"vo_ch5_outro",
	"vo_ch6_intro",
	"vo_ch6_outro",
	"vo_q_parry",
	"vo_q_waverider",
	"vo_q_lowhp",
	"vo_q_bulwark",
	"vo_q_relay",
	"vo_q_slam",
	"vo_q_boss_intro",
	"vo_q_boss_phase",
	"vo_q_boss_dead",
]


func test_all_sfx_files_exist() -> Array:
	var missing: Array[String] = []
	for n: String in REQUIRED_SFX:
		if not ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % n):
			missing.append(n)
	return [missing.is_empty(), "missing sfx: %s" % str(missing)]


func test_music_and_voice_exist() -> Array:
	var missing: Array[String] = []
	for n: String in REQUIRED_MUSIC:
		if not ResourceLoader.exists("res://assets/audio/music/%s.ogg" % n):
			missing.append(n)
	for n: String in REQUIRED_VOICE:
		if not ResourceLoader.exists("res://assets/audio/voice/announcer/%s.wav" % n):
			missing.append(n)
	return [missing.is_empty(), "missing music/voice: %s" % str(missing)]


## Regression: chapter waves must map to 18 distinct vo_wave_01..18 lines (the old code
## clamped flat_wave to 10 so chapters 4-6 all played "Final wave..."), and every chapter /
## quip voice referenced by Campaign must exist on disk.
## Audit: every `"name.wav"` literal and every `sound/death_sound` literal in scripts/ must exist.
func test_script_sfx_audit() -> Array:
	var missing: Array[String] = []
	var seen := {}
	var dirs: Array[String] = ["res://scripts"]
	var rx_wav := RegEx.new()
	rx_wav.compile("[\"\']([a-z0-9_]+\\.wav)[\"\']")
	var rx_snd := RegEx.new()
	rx_snd.compile('(?:\\"sound\\"|death_sound)[ \\t]*[:=][ \\t]*\\"([a-z0-9_]+)\\"')
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		var da := DirAccess.open(d)
		if da == null:
			continue
		for sub in da.get_directories():
			dirs.append(d.path_join(sub))
		for f in da.get_files():
			if not f.ends_with(".gd"):
				continue
			var txt := FileAccess.get_file_as_string(d.path_join(f))
			for m in rx_wav.search_all(txt):
				seen[m.get_string(1)] = true
			for m2 in rx_snd.search_all(txt):
				seen[m2.get_string(1) + ".wav"] = true
	for n: String in seen:
		if not ResourceLoader.exists("res://assets/audio/sfx/" + n):
			missing.append(n)
	for n2: String in REQUIRED_NEW_SFX:
		if not ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % n2):
			missing.append(n2 + " (required)")
	return [missing.is_empty(), "missing script/required sfx: %s" % str(missing)]


func test_wave_and_quip_voice_mapping() -> Array:
	var seen := {}
	for ci in Campaign.CHAPTERS.size():
		var waves: Array = Campaign.CHAPTERS[ci].waves as Array
		for wi in waves.size():
			var name := Campaign.wave_voice(ci, wi + 1)
			var flat := ci * 3 + wi + 1
			if name != "vo_wave_%02d" % flat:
				return [
					false,
					(
						"chapter %d wave %d mapped to %s (expected vo_wave_%02d)"
						% [ci + 1, wi + 1, name, flat]
					)
				]
			if seen.has(name):
				return [false, "duplicate wave voice %s" % name]
			seen[name] = true
			if not ResourceLoader.exists("res://assets/audio/voice/announcer/%s.wav" % name):
				return [false, "missing wave voice %s" % name]
	if seen.size() != Campaign.total_waves() or seen.size() != 18:
		return [false, "expected 18 distinct wave voices, got %d" % seen.size()]
	# the last chapter's voice lines must never replay "final wave" from chapter 4
	if Campaign.wave_voice(3, 1) == Campaign.wave_voice(5, 3):
		return [false, "chapter 4 wave 1 reuses the final wave line"]
	for key: String in Campaign.QUIPS:
		var qn := Campaign.quip_voice(key)
		if not ResourceLoader.exists("res://assets/audio/voice/announcer/%s.wav" % qn):
			return [false, "missing quip voice %s" % qn]
	return [true, ""]


func test_play_sfx_and_3d_pool() -> Array:
	if not ResourceLoader.exists("res://assets/audio/sfx/shotgun_fire_1.wav"):
		return [false, "shotgun_fire_1.wav missing"]
	var p := Audio.play_sfx("res://assets/audio/sfx/parry.wav", -3.0)
	if p == null or p.stream == null:
		return [false, "play_sfx returned no stream"]
	var p3 := Audio.play_sfx_3d(
		"res://assets/audio/sfx/explosion_rocket.wav", Vector3(1, 0, 2), -2.0
	)
	if p3 == null or p3.stream == null:
		return [false, "play_sfx_3d returned no stream"]
	return [p3.global_position.is_equal_approx(Vector3(1, 0, 2)), "3D player position mismatch"]


func test_missing_stream_returns_null_without_crash() -> Array:
	var player := Audio.play_sfx("res://assets/audio/sfx/__does_not_exist__.wav")
	return [player == null, "missing files must return null"]


func test_bus_volume_roundtrip() -> Array:
	for v: float in [0.0, 0.25, 0.5, 1.0]:
		Audio.set_bus_volume("Voice", v)
		var got := Audio.get_bus_volume("Voice")
		if absf(got - v) > 0.01:
			return [false, "set %f, got %f" % [v, got]]
	return [true, ""]
