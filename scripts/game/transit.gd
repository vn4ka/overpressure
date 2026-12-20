class_name TransitScene
extends Node3D
## Interplanetary transit cutscene: the player's frigate warps through deep space toward the
## destination planet (procedural planet shader, warp star streaks, engine glow). Used between
## planets ("INTERPLANETARY TRANSIT") and for short sub-orbital drops on the same planet.

const SHIP_PATH := "res://assets/models/ships/frigate.glb"
const SKY_SHADER := "res://shaders/space_sky.gdshader"
const PLANET_SHADER := "res://shaders/planet.gdshader"
const STREAK_COUNT := 64

var active := false
var finished := false
var elapsed := 0.0
var duration := 7.0
var interplanetary := true
var target_planet := "arc9"

var _cam: Camera3D
var _ship: Node3D
var _planet: MeshInstance3D
var _planet_mat: ShaderMaterial
var _ring: MeshInstance3D
var _sky_mat: ShaderMaterial
var _env: Environment
var _engine_light: OmniLight3D
var _sun_light: OmniLight3D
var _streak_root: Node3D
var _streak_mat: StandardMaterial3D
var _streaks: Array[MeshInstance3D] = []
var _st_pos: Array[Vector3] = []
var _st_spd: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _ring_ids: Array = ["kepler"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_rng.seed = 77123
	_build()


func _build() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load(SKY_SHADER)
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.55)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_strength = 1.15
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 52.0
	_cam.near = 0.3
	_cam.far = 5000.0
	add_child(_cam)

	_ship = (load(SHIP_PATH) as PackedScene).instantiate()
	_ship.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(_ship)

	_engine_light = OmniLight3D.new()
	_engine_light.light_color = Color(0.3, 0.8, 1.0)
	_engine_light.light_energy = 16.0
	_engine_light.omni_range = 110.0
	_engine_light.position = Vector3(0.0, 1.5, -27.0)
	_ship.add_child(_engine_light)
	_sun_light = OmniLight3D.new()
	_sun_light.light_color = Color(1.0, 0.9, 0.8)
	_sun_light.light_energy = 4.5
	_sun_light.omni_range = 180.0
	_sun_light.position = Vector3(38.0, 34.0, -30.0)
	add_child(_sun_light)

	# destination planet
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 128
	sphere.rings = 64
	_planet_mat = ShaderMaterial.new()
	_planet_mat.shader = load(PLANET_SHADER)
	_planet = MeshInstance3D.new()
	_planet.mesh = sphere
	_planet.material_override = _planet_mat
	_planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_planet)
	# planetary ring (Kepler-442b)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.55
	ring_mesh.outer_radius = 2.65
	ring_mesh.rings = 96
	ring_mesh.ring_segments = 4
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.72, 0.86, 0.92, 0.3)
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring = MeshInstance3D.new()
	_ring.mesh = ring_mesh
	_ring.material_override = ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_planet.add_child(_ring)
	_ring.scale = Vector3(1.0, 0.018, 1.0)
	_ring.rotation_degrees = Vector3(18.0, 0.0, 24.0)

	# warp star streaks around the camera
	_streak_root = Node3D.new()
	_cam.add_child(_streak_root)
	_streak_mat = StandardMaterial3D.new()
	_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_streak_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_streak_mat.albedo_color = Color(0.6, 0.82, 1.0, 0.0)
	_streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.07, 0.07, 1.0)
	for i in STREAK_COUNT:
		var mi := MeshInstance3D.new()
		mi.mesh = streak_mesh
		mi.material_override = _streak_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_streak_root.add_child(mi)
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(5.0, 52.0)
		_st_pos.append(
			Vector3(cos(ang) * rad, sin(ang) * rad * 0.65, _rng.randf_range(-150.0, 24.0))
		)
		_st_spd.append(_rng.randf_range(0.65, 1.6))
		_streaks.append(mi)


func begin(from_id: String, to_id: String, interplanetary_flight: bool) -> void:
	target_planet = to_id
	interplanetary = interplanetary_flight
	var p: Dictionary = Campaign.planets().get(to_id, Campaign.planets()["arc9"])
	var from_planet: Dictionary = Campaign.planets().get(from_id, {})
	duration = 7.2 if interplanetary else 4.0
	elapsed = 0.0
	finished = false
	active = true
	visible = true
	# planet look
	_planet_mat.set_shader_parameter("ocean_color", p.get("ocean", Color(0.05, 0.2, 0.45)))
	_planet_mat.set_shader_parameter("ocean_shallow", p.get("ocean_shallow", Color(0.1, 0.4, 0.55)))
	_planet_mat.set_shader_parameter("land_color", p.get("land_a", Color(0.28, 0.4, 0.22)))
	_planet_mat.set_shader_parameter("land_color_b", p.get("land_b", Color(0.55, 0.42, 0.3)))
	_planet_mat.set_shader_parameter("atmo_color", p.get("atmo", Color(0.4, 0.7, 1.0)))
	_planet_mat.set_shader_parameter("cloud_color", p.get("cloud", Color(0.95, 0.97, 1.0)))
	_planet_mat.set_shader_parameter("cloud_cover", float(p.get("cloud_cover", 0.52)))
	_planet_mat.set_shader_parameter("city_lights", float(p.get("city_lights", 0.7)))
	_planet_mat.set_shader_parameter("sea_level", float(p.get("sea_level", 0.0)))
	_planet_mat.set_shader_parameter("ice_line", float(p.get("ice_line", 0.80)))
	_planet_mat.set_shader_parameter("seed", float(p.get("seed", 1.0)))
	_planet_mat.set_shader_parameter("sun_dir", Vector3(0.55, 0.38, 0.74).normalized())
	_ring.visible = to_id in _ring_ids
	# sky look
	_sky_mat.set_shader_parameter("nebula_a", p.get("nebula_a", Color(0.03, 0.06, 0.16)))
	_sky_mat.set_shader_parameter(
		"nebula_b",
		(
			from_planet.get("nebula_b")
			if not from_planet.is_empty()
			else p.get("nebula_b", Color(0.24, 0.08, 0.3))
		)
	)
	_sky_mat.set_shader_parameter("star_density", 1.0)
	_sun_light.light_color = p.get("star_color", Color(1.0, 0.9, 0.8))
	_sun_light.light_energy = float(p.get("star_energy", 4.5))
	_cam.current = true
	_update_scene(0.0)


func end() -> void:
	active = false
	finished = false
	visible = false


func progress() -> float:
	return clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)


func can_skip() -> bool:
	return elapsed >= 0.8


func skip() -> void:
	if active:
		elapsed = duration


func _process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	_update_scene(delta)
	if elapsed >= duration:
		finished = true


func _update_scene(delta: float) -> void:
	var p := progress()
	var e := ease(p, 0.45)
	var warp_k := 0.0
	var approach := 0.0
	if interplanetary:
		warp_k = smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.36, 0.52, p))
		approach = smoothstep(0.44, 1.0, p)
	else:
		warp_k = (1.0 - smoothstep(0.0, 0.35, p)) * 0.8
		approach = 0.6 + 0.4 * p
	_sky_mat.set_shader_parameter("warp", warp_k)
	_sky_mat.set_shader_parameter("drift", elapsed * 0.02)
	if delta > 0.0:
		_planet.rotation.y += delta * 0.035
	# destination planet grows as we approach
	var pz := lerpf(-620.0, -185.0, e) if interplanetary else lerpf(-190.0, -120.0, e)
	var ps := lerpf(46.0, 96.0, e) if interplanetary else lerpf(104.0, 128.0, e)
	_planet.position = Vector3(lerpf(16.0, 24.0, e), lerpf(4.0, -4.0, e), pz)
	_planet.scale = Vector3.ONE * ps
	# ship gentle flight motion
	_ship.position = Vector3(lerpf(0.0, -3.0, e), sin(elapsed * 0.8) * 0.5, 0.0)
	_ship.rotation_degrees = Vector3(
		sin(elapsed * 0.55) * 1.6 + (4.0 if not interplanetary else 0.0),
		180.0 + sin(elapsed * 0.35) * 2.5,
		sin(elapsed * 0.7) * 5.5 + warp_k * 4.0
	)
	_engine_light.light_energy = 14.0 + 26.0 * warp_k + sin(elapsed * 31.0) * 3.0
	# camera: distant rear three-quarter chase, swinging around the frigate to reveal the planet
	var ang := lerpf(-0.38, 0.55, e)
	if not interplanetary:
		ang = lerpf(0.1, 0.8, e)
	var radius := lerpf(108.0, 78.0, e) if interplanetary else lerpf(86.0, 66.0, e)
	_cam.position = Vector3(
		sin(ang) * radius, lerpf(30.0, 16.0, e) + sin(elapsed * 0.45) * 0.8, cos(ang) * radius
	)
	var look := Vector3(
		lerpf(0.0, 14.0, approach), lerpf(0.0, 4.0, approach), lerpf(-18.0, -120.0, approach)
	)
	_cam.look_at(look, Vector3.UP)
	# warp streaks
	_streak_mat.albedo_color = Color(0.6, 0.82, 1.0, clampf(warp_k * 0.95, 0.0, 1.0))
	for i in _streaks.size():
		var pos := _st_pos[i]
		if delta > 0.0:
			pos.z += (36.0 + 300.0 * warp_k) * _st_spd[i] * delta
			if pos.z > 30.0:
				pos.z = -165.0 - _rng.randf() * 30.0
				var a2 := _rng.randf() * TAU
				var r2 := _rng.randf_range(5.0, 52.0)
				pos.x = cos(a2) * r2
				pos.y = sin(a2) * r2 * 0.65
			_st_pos[i] = pos
		_streaks[i].position = pos
		_streaks[i].scale = Vector3(
			1.0 + warp_k * 0.6, 1.0 + warp_k * 0.6, 1.5 + warp_k * _st_spd[i] * 22.0
		)
		_streaks[i].visible = warp_k > 0.03
