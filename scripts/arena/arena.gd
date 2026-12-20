class_name Arena
extends Node3D
## Loads the Blender-built arena, creates trimesh colliders, moody lighting, gate alerts, barrels.

const MODEL_PATH := "res://assets/models/arena/arena.glb"
const SKIP_COLLIDE_PREFIXES := ["Mark", "GateGlow", "LampGlass", "WallGlow"]
const GATE_GLOW_BASE := 5.0
const GATE_ALERT_TIME := 1.2

var gate_lights: Array[OmniLight3D] = []
var _gate_glow_mats: Array[StandardMaterial3D] = []
var _gate_alert_t: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _t := 0.0
var _model: Node3D
var _env: Environment
var _moon: DirectionalLight3D
var _shadow_lamps: Array[OmniLight3D] = []


func _ready() -> void:
	add_to_group("arena")
	_build_environment()
	_model = (load(MODEL_PATH) as PackedScene).instantiate()
	_model.name = "Model"
	add_child(_model)
	_build_colliders(_model)
	_build_lights()
	_build_gate_glow()
	_build_barrels()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.035, 0.07)
	sky_mat.sky_horizon_color = Color(0.11, 0.15, 0.22)
	sky_mat.ground_bottom_color = Color(0.02, 0.022, 0.03)
	sky_mat.ground_horizon_color = Color(0.09, 0.11, 0.15)
	sky_mat.sky_curve = 0.12
	sky_mat.sun_angle_max = 0.0
	sky_mat.sky_energy_multiplier = 0.9
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.15
	env.ambient_light_color = Color(0.6, 0.7, 0.95)
	env.ambient_light_sky_contribution = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.tonemap_white = 4.2
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.05
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.21, 0.3)
	env.fog_light_energy = 0.7
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.65, 0.72, 0.85)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 90.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.06
	env.adjustment_brightness = 1.0
	_env = env
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	_moon = moon
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-56.0, 32.0, 0.0)
	moon.light_color = Color(0.58, 0.7, 1.0)
	moon.light_energy = 0.85
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.shadow_blur = 1.4
	add_child(moon)


func _build_colliders(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var skip := false
			for p: String in SKIP_COLLIDE_PREFIXES:
				if mi.name.begins_with(p):
					skip = true
					break
			if not skip and mi.mesh != null:
				var shape := mi.mesh.create_trimesh_shape()
				if shape != null:
					var body := StaticBody3D.new()
					body.name = "Col"
					body.collision_layer = 1
					body.collision_mask = 0
					var cs := CollisionShape3D.new()
					cs.shape = shape
					body.add_child(cs)
					mi.add_child(body)
		_build_colliders(child)


func _build_lights() -> void:
	for l: Dictionary in ArenaLayout.LAMPS:
		var lx := float(l.x)
		var lz := float(l.z)
		var dir := Vector3(-lx, 0.0, -lz).normalized()
		var light := OmniLight3D.new()
		light.position = Vector3(lx + dir.x, 6.6, lz + dir.z)
		light.light_color = l.color
		light.light_energy = float(l.energy) * 2.4
		light.omni_range = float(l.range) * 1.15
		light.omni_attenuation = 0.95
		light.shadow_enabled = bool(l.shadows)
		if bool(l.shadows):
			_shadow_lamps.append(light)
		light.shadow_bias = 0.06
		add_child(light)
	for wl: Dictionary in ArenaLayout.WALL_LIGHTS:
		var w := OmniLight3D.new()
		var wz := float(wl.z)
		w.position = Vector3(float(wl.x), float(wl.y), wz + (1.6 if wz < 0.0 else -1.6))
		w.light_color = wl.color
		w.light_energy = float(wl.energy)
		w.omni_range = float(wl.range)
		w.omni_attenuation = 1.2
		w.shadow_enabled = false
		add_child(w)


func _build_gate_glow() -> void:
	for i in ArenaLayout.GATES.size():
		var g: Dictionary = ArenaLayout.GATES[i]
		var mi := _model.find_child("GateGlow_%d" % int(g.id), true, false) as MeshInstance3D
		if mi != null:
			var base := mi.get_active_material(0)
			var mat: StandardMaterial3D = null
			if base != null:
				mat = base.duplicate() as StandardMaterial3D
				mi.set_surface_override_material(0, mat)
			_gate_glow_mats.append(mat)
		else:
			_gate_glow_mats.append(null)
		var light := OmniLight3D.new()
		var gx := float(g.x)
		var gz := float(g.z)
		var inward := Vector3(-gx, 0.0, -gz).normalized()
		light.position = Vector3(gx + inward.x * 2.2, 4.0, gz + inward.z * 2.2)
		light.light_color = Color(1.0, 0.45, 0.12)
		light.light_energy = 0.7
		light.omni_range = 10.0
		light.shadow_enabled = false
		add_child(light)
		gate_lights.append(light)


func _build_barrels() -> void:
	var idx := 0
	for p: Vector2 in ArenaLayout.BARRELS:
		var barrel := ExplosiveBarrel.new()
		barrel.name = "Barrel%d" % idx
		add_child(barrel)
		barrel.position = Vector3(p.x, 0.0, p.y)
		idx += 1


## Pushes graphics quality flags from Game.settings (SSAO, glow, fog, shadows).
func apply_graphics(s: Dictionary) -> void:
	if _env != null:
		_env.ssao_enabled = bool(s.get("ssao", true))
		_env.glow_enabled = bool(s.get("glow", true))
		_env.volumetric_fog_enabled = bool(s.get("volumetric_fog", true))
	var sh := bool(s.get("shadows", true))
	if _moon != null:
		_moon.shadow_enabled = sh
	for l in _shadow_lamps:
		l.shadow_enabled = sh


## Flashes the gate frame + light for a moment before bots spawn there.
func alert_gate(gate_id: int) -> void:
	if gate_id >= 0 and gate_id < _gate_alert_t.size():
		_gate_alert_t[gate_id] = GATE_ALERT_TIME


func gate_spawn_pos(gate_id: int) -> Vector3:
	var g: Dictionary = ArenaLayout.GATES[clampi(gate_id, 0, ArenaLayout.GATES.size() - 1)]
	return Vector3(float(g.x), 0.0, float(g.z))


func gates() -> Array:
	return ArenaLayout.GATES


func _process(delta: float) -> void:
	_t += delta
	for i in _gate_alert_t.size():
		var at := _gate_alert_t[i]
		var k := 0.0
		if at > 0.0:
			_gate_alert_t[i] = maxf(0.0, at - delta)
			k = clampf(at / GATE_ALERT_TIME, 0.0, 1.0)
		var pulse := 0.55 + 0.45 * sin(_t * 24.0 + float(i))
		var mat: StandardMaterial3D = _gate_glow_mats[i] if i < _gate_glow_mats.size() else null
		if mat != null:
			mat.emission = Color(1.0, 0.42, 0.1).lerp(Color(1.0, 0.1, 0.05), k)
			mat.emission_energy_multiplier = (
				GATE_GLOW_BASE + 26.0 * k * pulse + 0.8 * sin(_t * 2.0 + float(i))
			)
		if i < gate_lights.size():
			var gl := gate_lights[i]
			gl.light_energy = 0.7 + 0.15 * sin(_t * 2.3 + float(i)) + 6.5 * k * pulse
			gl.light_color = Color(1.0, 0.45, 0.12).lerp(Color(1.0, 0.2, 0.08), k)
