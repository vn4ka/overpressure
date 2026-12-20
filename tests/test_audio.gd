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
const REQUIRED_MUSIC := ["combat_loop", "amb_loop"]
const REQUIRED_VOICE := [
	"vo_online", "vo_wave_1", "vo_wave_10", "vo_clear", "vo_victory", "vo_defeat"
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
