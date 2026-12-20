extends Node
## Audio autoload: named buses, pooled SFX, crossfading music.
##
## Buses: Master -> Music, SFX, UI, Voice (created at runtime, so no
## default_bus_layout.tres to keep in sync).
##
## Usage:
##   Audio.play_sfx("res://assets/audio/sfx/coin.wav")
##   Audio.play_sfx_varied("res://assets/audio/sfx/footstep.wav", -6.0)
##   Audio.play_ui("res://assets/audio/sfx/ui_click.wav")
##   Audio.play_music("res://assets/audio/music/theme.ogg", 1.5)
##   Audio.stop_music(0.8)

const BUSES: Array[String] = ["Music", "SFX", "UI", "Voice"]
const SFX_POOL_SIZE := 16
const SFX3D_POOL_SIZE := 24
const MUTE_DB := -60.0

var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool_index := 0
var _pool3d_index := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer
var _cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_buses()
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in SFX3D_POOL_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Sfx3D%d" % i
		p3.bus = "SFX"
		p3.max_distance = 80.0
		p3.unit_size = 9.0
		add_child(p3)
		_pool3d.append(p3)
	_music_a = _make_music_player("MusicA")
	_music_b = _make_music_player("MusicB")
	_music_active = _music_a


func _make_music_player(player_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = player_name
	p.bus = "Music"
	add_child(p)
	return p


func _ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


## Loads (and caches) a stream. Returns null and warns if the path is missing.
func _stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		push_warning("Audio: missing stream '%s'" % path)
		return null
	var s: AudioStream = load(path)
	_cache[path] = s
	return s


## Sets a bus volume from a linear 0..1 value (0 mutes the bus).
func set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var v := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.0001)
	AudioServer.set_bus_volume_db(idx, MUTE_DB if v <= 0.0001 else linear_to_db(v))


## Returns a bus volume as a linear 0..1 value.
func get_bus_volume(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1 or AudioServer.is_bus_mute(idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))


## Plays a one-shot sound on the pooled player (default bus: "SFX").
func play_sfx(
	path: String, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX"
) -> AudioStreamPlayer:
	var s := _stream(path)
	if s == null:
		return null
	var p := _pool[_pool_index]
	_pool_index = (_pool_index + 1) % SFX_POOL_SIZE
	p.stream = s
	p.bus = bus
	p.volume_db = volume_db
	p.pitch_scale = maxf(pitch, 0.01)
	p.play()
	return p


## Plays a one-shot with +-pitch_spread random pitch variation (avoids repetition fatigue).
func play_sfx_varied(
	path: String, volume_db: float = 0.0, pitch_spread: float = 0.08, bus: String = "SFX"
) -> AudioStreamPlayer:
	var pitch := _rng.randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	return play_sfx(path, volume_db, pitch, bus)


## Plays a random stream from a list of paths (sound variations).
func play_random(
	paths: Array, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX"
) -> AudioStreamPlayer:
	if paths.is_empty():
		return null
	return play_sfx(str(paths[_rng.randi_range(0, paths.size() - 1)]), volume_db, pitch, bus)


## Plays a positional one-shot at a world position (3D pool).
func play_sfx_3d(
	path: String,
	pos: Vector3,
	volume_db: float = 0.0,
	pitch: float = 1.0,
	max_distance: float = 80.0
) -> AudioStreamPlayer3D:
	var s := _stream(path)
	if s == null:
		return null
	var p := _pool3d[_pool3d_index]
	_pool3d_index = (_pool3d_index + 1) % SFX3D_POOL_SIZE
	p.stream = s
	p.global_position = pos
	p.volume_db = volume_db
	p.pitch_scale = maxf(pitch, 0.01)
	p.max_distance = max_distance
	p.play()
	return p


## Positional one-shot with random variation from a list of paths.
func play_random_3d(
	paths: Array,
	pos: Vector3,
	volume_db: float = 0.0,
	pitch: float = 1.0,
	max_distance: float = 80.0
) -> AudioStreamPlayer3D:
	if paths.is_empty():
		return null
	return play_sfx_3d(
		str(paths[_rng.randi_range(0, paths.size() - 1)]), pos, volume_db, pitch, max_distance
	)


## Plays a UI sound on the UI bus.
func play_ui(path: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	return play_sfx(path, volume_db, 1.0, "UI")


## Crossfades to a looping music track. Re-calling with the same path is a no-op.
func play_music(path: String, fade: float = 1.0) -> void:
	if (
		_music_active.playing
		and _music_active.stream != null
		and _music_active.stream.resource_path == path
	):
		return
	var s := _stream(path)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	var prev := _music_active
	var next := _music_b if _music_active == _music_a else _music_a
	next.stream = s
	next.volume_db = MUTE_DB if fade > 0.0 else 0.0
	next.play()
	_music_active = next
	if fade <= 0.0:
		prev.stop()
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(next, "volume_db", 0.0, fade)
	if prev.playing:
		tw.tween_property(prev, "volume_db", MUTE_DB, fade)
		tw.chain().tween_callback(prev.stop)


## Fades out and stops the current music track.
func stop_music(fade: float = 1.0) -> void:
	var cur := _music_active
	if not cur.playing:
		return
	if fade <= 0.0:
		cur.stop()
		return
	var tw := create_tween()
	tw.tween_property(cur, "volume_db", MUTE_DB, fade)
	tw.tween_callback(cur.stop)


## Current music track path ("" if none).
func current_music() -> String:
	if _music_active.stream == null:
		return ""
	return _music_active.stream.resource_path
