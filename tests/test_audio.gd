extends RefCounted
## Unit tests for the Audio autoload and the generated SFX kit.


func test_play_sfx_from_generated_kit() -> Array:
	var path := "res://assets/audio/sfx/ui_click.wav"
	if not ResourceLoader.exists(path):
		return [false, "missing %s (run tools/sfxgen/sfxgen.py)" % path]
	var player := Audio.play_sfx(path)
	if player == null:
		return [false, "play_sfx returned null"]
	var ok := player.stream != null and player.stream.resource_path == path
	return [ok, "player did not receive the stream"]


func test_play_sfx_varied_sets_pitch_within_spread() -> Array:
	var path := "res://assets/audio/sfx/coin.wav"
	if not ResourceLoader.exists(path):
		return [false, "missing %s" % path]
	for i in 10:
		var p := Audio.play_sfx_varied(path, 0.0, 0.1)
		if p == null:
			return [false, "play_sfx_varied returned null"]
		if p.pitch_scale < 0.899 or p.pitch_scale > 1.101:
			return [false, "pitch %f outside +-0.1" % p.pitch_scale]
	return [true, ""]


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


func test_every_generated_sfx_loads() -> Array:
	var dir := DirAccess.open("res://assets/audio/sfx")
	if dir == null:
		return [false, "missing res://assets/audio/sfx"]
	var count := 0
	for f in dir.get_files():
		if f.get_extension() not in ["wav", "ogg", "mp3"]:
			continue
		var s := load("res://assets/audio/sfx/" + f) as AudioStream
		if s == null:
			return [false, "failed to load " + f]
		count += 1
	return [count > 0, "no audio files found in assets/audio/sfx"]
