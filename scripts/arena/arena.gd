class_name Arena
extends Node3D
## Loads the active open-world district built in Blender (ArenaLayout.model_path), creates
## trimesh colliders, moody lighting + sky, gate alerts, barrels and dynamic physics props.
## Call load_world(id) to swap planets (clears and rebuilds everything).

const GATE_GLOW_BASE := 5.0
const GATE_ALERT_TIME := 1.2
const SKIP_COLLIDE_PREFIXES := [
	"Mark",
	"GateGlow",
	"LampGlass",
	"WallGlow",
	"Road",
	"Lane",
	"PlazaPave",
	"ZoneGlow",
	"Neon",
	"Skyline",
	"Roof",
	"Deco",
	"Sign",
	"Cross",
	"LampPole",
	"LampBase",
	"LampArm",
	"LampHead",
	"LaneEW",
	"LaneNS",
]
const PROP_COLORS := {
	"olive": Color(0.36, 0.38, 0.24),
	"orange": Color(0.62, 0.34, 0.1),
	"teal": Color(0.2, 0.34, 0.36),
	"steel": Color(0.4, 0.4, 0.42),
	"hazard": Color(0.6, 0.48, 0.1),
}

var world_id := ""
var gate_lights: Array[OmniLight3D] = []
var _gate_glow_mats: Array[StandardMaterial3D] = []
var _gate_alert_t: Array[float] = []
var _t := 0.0
var _model: Node3D
var _env: Environment
var _moon: DirectionalLight3D
var _shadow_lamps: Array[OmniLight3D] = []
var _lamp_lights: Array[OmniLight3D] = []
var _wall_lights_arr: Array[OmniLight3D] = []
var _sky_mat: ProceduralSkyMaterial
var _base_lamp_color := Color(1.0, 0.58, 0.26)
var _dyn_root: Node3D
var _we: WorldEnvironment
var _accent_mats: Array = []


func _ready() -> void:
	add_to_group("arena")
	_dyn_root = Node3D.new()
	_dyn_root.name = "Dynamic"
	add_child(_dyn_root)
	_build_environment()
	load_world(ArenaLayout.world)


## (Re)builds the district for world `id` (call ArenaLayout.use_world(id) first).
func load_world(id: String) -> void:
	world_id = id
	if _model != null:
		_model.queue_free()
		_model = null
	for c in _dyn_root.get_children():
		c.queue_free()
	gate_lights.clear()
	_gate_glow_mats.clear()
	_lamp_lights.clear()
	_wall_lights_arr.clear()
	_shadow_lamps.clear()
	_gate_alert_t.clear()
	_model = (load(ArenaLayout.model_path) as PackedScene).instantiate()
	_model.name = "Model"
	add_child(_model)
	_collect_accent_materials()
	_build_colliders(_model)
	_build_lights()
	_build_gate_glow()
	_build_barrels()
	_build_physics_props()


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
	_sky_mat = sky_mat
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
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
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.007
	env.volumetric_fog_albedo = Color(0.65, 0.72, 0.85)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 130.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.06
	env.adjustment_brightness = 1.0
	_env = env
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	_we = we

	var moon := DirectionalLight3D.new()
	_moon = moon
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-56.0, 32.0, 0.0)
	moon.light_color = Color(0.58, 0.7, 1.0)
	moon.light_energy = 0.85
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 110.0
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
	for l: Dictionary in ArenaLayout.lamps:
		var lx := float(l.x)
		var lz := float(l.z)
		var dir := Vector3(-lx, 0.0, -lz).normalized()
		var light := OmniLight3D.new()
		light.position = Vector3(lx + dir.x, float(l.y) - 0.6, lz + dir.z)
		light.light_color = l.color
		light.light_energy = float(l.energy) * 2.2
		light.omni_range = float(l.range) * 1.3
		light.omni_attenuation = 0.95
		light.shadow_enabled = bool(l.shadows)
		if bool(l.shadows):
			_shadow_lamps.append(light)
		light.shadow_bias = 0.06
		add_child(light)
		_lamp_lights.append(light)
	for wl: Dictionary in ArenaLayout.wall_lights:
		var w := OmniLight3D.new()
		w.position = Vector3(float(wl.x), float(wl.y), float(wl.z))
		w.light_color = wl.color
		w.light_energy = float(wl.energy) * 1.3
		w.omni_range = float(wl.range) * 1.25
		w.omni_attenuation = 1.2
		w.shadow_enabled = false
		add_child(w)
		_wall_lights_arr.append(w)


func _build_gate_glow() -> void:
	_gate_glow_mats.clear()
	_gate_alert_t.clear()
	for i in ArenaLayout.gates.size():
		var g: Dictionary = ArenaLayout.gates[i]
		var mi := _model.find_child("GateGlow_%d" % int(g.id), true, false) as MeshInstance3D
		var mat: StandardMaterial3D = null
		if mi != null:
			var base := mi.get_active_material(0)
			if base != null:
				mat = base.duplicate() as StandardMaterial3D
				mi.set_surface_override_material(0, mat)
		_gate_glow_mats.append(mat)
		_gate_alert_t.append(0.0)
		var light := OmniLight3D.new()
		var gx := float(g.x)
		var gz := float(g.z)
		var zc: Dictionary = ArenaLayout.zone(int(g.get("zone", 0)))
		var cx := float(zc.cx)
		var cz := float(zc.cz)
		var inward := Vector3(cx - gx, 0.0, cz - gz).normalized()
		light.position = Vector3(gx + inward.x * 1.2, 3.4, gz + inward.z * 1.2)
		light.light_color = Color(1.0, 0.45, 0.12)
		light.light_energy = 0.5
		light.omni_range = 9.0
		light.shadow_enabled = false
		add_child(light)
		gate_lights.append(light)


func _build_barrels() -> void:
	var idx := 0
	for p: Vector2 in ArenaLayout.barrels:
		var barrel := ExplosiveBarrel.new()
		barrel.name = "Barrel%d" % idx
		_dyn_root.add_child(barrel)
		barrel.position = Vector3(p.x, 0.0, p.y)
		idx += 1


func _build_physics_props() -> void:
	var i := 0
	for d: Dictionary in ArenaLayout.phys_props:
		var prop := PhysicsProp.new()
		prop.name = "Prop%d" % i
		var s := float(d.s)
		prop.size = Vector3(s, s * 0.82, s)
		prop.mass_kg = 6.0 + s * 10.0
		var ck := str(d.get("c", "steel"))
		prop.color = PROP_COLORS.get(ck, Color(0.4, 0.4, 0.42))
		_dyn_root.add_child(prop)
		prop.position = Vector3(float(d.x), s * 0.42 + 0.06, float(d.z))
		prop.rotation.y = float(i) * 0.7
		i += 1


func _collect_accent_materials() -> void:
	_accent_mats.clear()
	var seen := {}
	_collect_accent_rec(_model, seen)


func _collect_accent_rec(node: Node, seen: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m := mi.get_active_material(si)
				if m is StandardMaterial3D:
					var rn := (m as StandardMaterial3D).resource_name
					if (rn == "AccentGlow" or rn == "AccentDim") and not seen.has(m):
						seen[m] = true
						_accent_mats.append(
							[m, (m as StandardMaterial3D).emission_energy_multiplier]
						)
	for c in node.get_children():
		_collect_accent_rec(c, seen)


## Hides the district and releases the WorldEnvironment (used by the transit cutscene so the
## space sky / planet are not blended with the city). Physics colliders stay intact.
func set_render_enabled(on: bool) -> void:
	visible = on
	if _we != null:
		_we.environment = _env if on else null


## Applies a chapter colour theme (sky, ambient, fog, moon, lamps, accent lights).
func apply_theme(theme: Dictionary) -> void:
	if theme.is_empty():
		return
	var hz: Color = theme.get("sky_horizon", Color(0.11, 0.15, 0.22))
	if _sky_mat != null:
		_sky_mat.sky_top_color = theme.get("sky_top", _sky_mat.sky_top_color)
		_sky_mat.sky_horizon_color = hz
		_sky_mat.ground_horizon_color = hz.darkened(0.45)
		_sky_mat.ground_bottom_color = hz.darkened(0.72)
	if _env != null:
		_env.ambient_light_color = theme.get("ambient", _env.ambient_light_color)
		var fc: Color = theme.get("fog_color", _env.fog_light_color)
		_env.fog_light_color = fc
		_env.fog_density = float(theme.get("fog_density", _env.fog_density))
		_env.volumetric_fog_albedo = fc.lightened(0.4)
	if _moon != null:
		_moon.light_color = theme.get("moon_color", _moon.light_color)
		_moon.light_energy = float(theme.get("moon_energy", _moon.light_energy))
	_base_lamp_color = theme.get("lamp_color", Color(1.0, 0.58, 0.26))
	for l in _lamp_lights:
		l.light_color = _base_lamp_color
	var wc: Color = theme.get("wall_color", Color(0.25, 0.8, 0.95))
	for w in _wall_lights_arr:
		w.light_color = wc
	# chapter-specific neon accent (recolours the Emissive accent materials of the district)
	if theme.has("accent_color"):
		var ac: Color = theme.accent_color
		for pair: Array in _accent_mats:
			var m := pair[0] as StandardMaterial3D
			if m != null:
				m.albedo_color = ac
				m.emission = ac
				m.emission_energy_multiplier = float(pair[1])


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


## Flashes the light at a gate for a moment before bots spawn there.
func alert_gate(gate_id: int) -> void:
	if gate_id >= 0 and gate_id < _gate_alert_t.size():
		_gate_alert_t[gate_id] = GATE_ALERT_TIME


func gate_spawn_pos(gate_id: int) -> Vector3:
	var g: Dictionary = ArenaLayout.gates[clampi(gate_id, 0, ArenaLayout.gates.size() - 1)]
	return Vector3(float(g.x), 0.0, float(g.z))


func gates() -> Array:
	return ArenaLayout.gates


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
			gl.light_energy = 0.5 + 0.12 * sin(_t * 2.3 + float(i)) + 6.5 * k * pulse
			gl.light_color = Color(1.0, 0.45, 0.12).lerp(Color(1.0, 0.2, 0.08), k)
