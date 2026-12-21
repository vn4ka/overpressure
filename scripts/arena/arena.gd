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
var _sky_mat: ShaderMaterial
var _base_lamp_color := Color(1.0, 0.58, 0.26)
var _weather_nodes: Array[Node3D] = []
var _weather_kind := ""
var _hazard_kind := ""
var _hazard_root: Node3D
var _vents: Array[Dictionary] = []
var _laser_rows: Array[Dictionary] = []
var _laser_flash_cd := 0.0
static var floor_grip := 1.0
var _blackout := false
var _theme: Dictionary = {}
var _holograms: Array[Hologram] = []
var _drones: Array[Dictionary] = []
var _dyn_root: Node3D
var _we: WorldEnvironment
var _accent_mats: Array = []
var _extra_lights: Array[Node3D] = []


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
	# free every light created for the previous world (otherwise old lamp/wall/gate lights
	# would accumulate across chapter transitions: over-bright scenes + GPU light cost)
	for l in _extra_lights:
		if is_instance_valid(l):
			l.queue_free()
	_extra_lights.clear()
	gate_lights.clear()
	_gate_glow_mats.clear()
	_lamp_lights.clear()
	_wall_lights_arr.clear()
	_shadow_lamps.clear()
	_gate_alert_t.clear()
	_model = (load(ArenaLayout.model_path) as PackedScene).instantiate()
	_model.name = "Model"
	add_child(_model)
	for c in _model.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.name == "Chunk_Ground" or mi.name == "Chunk_Skyline":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_collect_accent_materials()
	_build_layout_colliders()
	_build_lights()
	_build_gate_glow()
	_build_barrels()
	_build_physics_props()
	_build_relays()
	_build_holograms()
	_build_street_life()
	_clear_hazard()
	_clear_weather()
	_hazard_root = Node3D.new()
	_hazard_root.name = "Hazards"
	_dyn_root.add_child(_hazard_root)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/city_sky.gdshader")
	_sky_mat = sky_mat
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 1.5
	env.ambient_light_color = Color(0.42, 0.5, 0.72)
	env.ambient_light_sky_contribution = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.14
	env.tonemap_white = 4.2
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_strength = 1.05
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.21, 0.3)
	env.fog_light_energy = 0.6
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.005
	env.volumetric_fog_albedo = Color(0.65, 0.72, 0.85)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 130.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.04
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


func _add_box(body_pos: Vector3, size: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = body_pos
	body.rotation.y = yaw
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


## World collision built from the layout data (OBB boxes per obstacle) instead of per-mesh
## trimeshes: ~100 cheap box shapes, near-instant load, exact match with NavGrid obstacles.
## Perimeter walls are raised to 48 m (invisible) plus a ceiling so shockwave chains / ground
## slams can never launch the player out of the district.
func _build_layout_colliders() -> void:
	var half := ArenaLayout.half
	_add_box(Vector3(0.0, -0.3, 0.0), Vector3(2.0 * half + 8.0, 0.6, 2.0 * half + 8.0))
	var top := 48.0
	var wall_h := top + 2.0
	_add_box(
		Vector3(0.0, wall_h * 0.5 - 0.5, -(half + 0.7)), Vector3(2.0 * half + 4.0, wall_h, 1.4)
	)
	_add_box(Vector3(0.0, wall_h * 0.5 - 0.5, half + 0.7), Vector3(2.0 * half + 4.0, wall_h, 1.4))
	_add_box(Vector3(half + 0.7, wall_h * 0.5 - 0.5, 0.0), Vector3(1.4, wall_h, 2.0 * half + 4.0))
	_add_box(
		Vector3(-(half + 0.7), wall_h * 0.5 - 0.5, 0.0), Vector3(1.4, wall_h, 2.0 * half + 4.0)
	)
	# invisible ceiling
	_add_box(Vector3(0.0, top + 1.0, 0.0), Vector3(2.0 * half + 4.0, 2.0, 2.0 * half + 4.0))
	# central round platform
	var cp := StaticBody3D.new()
	cp.collision_layer = 1
	cp.collision_mask = 0
	cp.position = Vector3(0.0, float(ArenaLayout.center_height) * 0.5, 0.0)
	var csh := CylinderShape3D.new()
	csh.radius = float(ArenaLayout.center_radius)
	csh.height = float(ArenaLayout.center_height)
	var ccs := CollisionShape3D.new()
	ccs.shape = csh
	cp.add_child(ccs)
	add_child(cp)
	# obstacles (containers, barriers, crates, pillars, columns, set pieces, buildings)
	for o: Dictionary in ArenaLayout.obstacles:
		var h := float(o.h)
		if h <= 0.01:
			continue
		_add_box(
			Vector3(float(o.x), h * 0.5, float(o.z)),
			Vector3(float(o.sx), h, float(o.sz)),
			deg_to_rad(float(o.yaw))
		)
	# platform decks (so players / debris can stand on the catwalks)
	for p: Dictionary in ArenaLayout.platforms:
		var top_y := float(p.top)
		_add_box(
			Vector3(float(p.x), top_y - 0.11, float(p.z)), Vector3(float(p.sx), 0.22, float(p.sz))
		)


func _build_lights() -> void:
	for l: Dictionary in ArenaLayout.lamps:
		var lx := float(l.x)
		var lz := float(l.z)
		var dir := Vector3(-lx, 0.0, -lz).normalized()
		var light := OmniLight3D.new()
		light.position = Vector3(lx + dir.x, float(l.y) - 0.6, lz + dir.z)
		light.light_color = l.color
		light.light_energy = float(l.energy) * 2.6
		light.omni_range = float(l.range) * 1.3
		light.omni_attenuation = 0.95
		var use_shadow: bool = bool(l.shadows) and _shadow_lamps.size() < 2
		light.shadow_enabled = use_shadow
		if use_shadow:
			_shadow_lamps.append(light)
		light.shadow_bias = 0.06
		add_child(light)
		_extra_lights.append(light)
		_lamp_lights.append(light)
	for wl: Dictionary in ArenaLayout.wall_lights:
		var w := OmniLight3D.new()
		w.position = Vector3(float(wl.x), float(wl.y), float(wl.z))
		w.light_color = wl.color
		w.light_energy = float(wl.energy) * 1.3
		w.omni_range = float(wl.range) * 1.2
		w.omni_attenuation = 1.2
		w.shadow_enabled = false
		add_child(w)
		_extra_lights.append(w)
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
		light.light_energy = 0.3
		light.omni_range = 8.0
		light.shadow_enabled = false
		add_child(light)
		_extra_lights.append(light)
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


func _build_relays() -> void:
	var i := 0
	for r: Dictionary in ArenaLayout.relays:
		var relay := Relay.new()
		relay.name = "Relay%d" % i
		_dyn_root.add_child(relay)
		relay.position = Vector3(float(r.x), 0.0, float(r.z))
		i += 1


func _build_holograms() -> void:
	_holograms.clear()
	var spots := [
		[Vector3(0.0, 6.4, 0.0), 0.0],
		[Vector3(-9.0, 5.0, 21.0), 0.32],
	]
	for sp: Array in spots:
		var h := Hologram.new()
		h.name = "Hologram%d" % _holograms.size()
		_dyn_root.add_child(h)
		h.position = sp[0]
		h.rotation.y = float(sp[1])
		_holograms.append(h)


func set_holograms_visible(on: bool) -> void:
	for h in _holograms:
		if h != null and is_instance_valid(h):
			h.visible = on


## Sets the OVERPRESSURE hologram headline (chapter taunt) on every district billboard.
func set_holo_text(text: String) -> void:
	if text == "":
		text = "OVERPRESSURE // NETWORK LIVE"
	for i in _holograms.size():
		var h := _holograms[i]
		if h != null and is_instance_valid(h):
			h.setup(
				text,
				"SIGNAL // LIVE FEED",
				Color(1.0, 0.42, 0.16) if i == 0 else Color(0.45, 0.85, 1.0)
			)


## Street life: small glowing patrol drones circling the district roads (pure decoration).
func _build_street_life() -> void:
	_drones.clear()
	var cols := [Color(0.4, 0.85, 1.0), Color(1.0, 0.55, 0.2), Color(1.0, 0.3, 0.25)]
	var routes := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-28.0, 12.0, 0.0),
		Vector3(28.0, 14.0, 0.0),
		Vector3(0.0, 26.0, 0.0),
		Vector3(-20.0, 34.0, 0.0),
		Vector3(22.0, 30.0, 0.0),
		Vector3(-36.0, 34.0, 0.0),
		Vector3(36.0, 34.0, 0.0),
		Vector3(10.0, 18.0, 0.0),
		Vector3(-12.0, 26.0, 0.0),
	]
	for i in routes.size():
		var mat := StandardMaterial3D.new()
		var c: Color = cols[i % cols.size()]
		mat.albedo_color = c
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 3.2
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.24
		sm.height = 0.34
		sm.radial_segments = 10
		sm.rings = 6
		mi.mesh = sm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dyn_root.add_child(mi)
		var cx := float(routes[i].x)
		var cz := float(routes[i].y)
		var rad := 9.0 + float((i * 7) % 9)
		mi.position = Vector3(cx + rad, 6.5 + float(i % 4) * 1.4, cz)
		(
			_drones
			. append(
				{
					"node": mi,
					"cx": cx,
					"cz": cz,
					"r": rad,
					"h": 6.0 + float(i % 5) * 1.6,
					"ph": float(i) * 1.37,
					"speed": (0.32 + 0.06 * float(i % 4)) * (1.0 if i % 2 == 0 else -1.0),
				}
			)
		)


func _update_street_life(_delta: float) -> void:
	for d: Dictionary in _drones:
		var n := d.node as MeshInstance3D
		if n == null or not is_instance_valid(n):
			continue
		var ph := float(d.ph) + _t * float(d.speed)
		var cx := float(d.cx)
		var cz := float(d.cz)
		var rr := float(d.r)
		n.position = Vector3(
			cx + sin(ph) * rr, float(d.h) + sin(_t * 1.6 + float(d.ph)) * 0.5, cz + cos(ph) * rr
		)


func _clear_weather() -> void:
	for n in _weather_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_weather_nodes.clear()
	_weather_kind = ""


func _clear_hazard() -> void:
	_hazard_kind = ""
	_vents.clear()
	_laser_rows.clear()
	if _hazard_root != null and is_instance_valid(_hazard_root):
		for c in _hazard_root.get_children():
			c.queue_free()


func _fx_tex(name: String) -> Texture2D:
	return load("res://assets/textures/fx/%s.png" % name) as Texture2D


func _make_particles(cfg: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = int(cfg.get("amount", 200))
	p.lifetime = float(cfg.get("lifetime", 3.0))
	p.preprocess = p.lifetime
	p.local_coords = false
	p.randomness = 0.5
	p.visibility_aabb = AABB(Vector3(-45.0, -35.0, -45.0), Vector3(90.0, 90.0, 90.0))
	p.fixed_fps = 30
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = cfg.get("extents", Vector3(24, 8, 24))
	pm.direction = cfg.get("direction", Vector3.DOWN)
	pm.spread = float(cfg.get("spread", 10.0))
	pm.gravity = cfg.get("gravity", Vector3.ZERO)
	pm.initial_velocity_min = float(cfg.get("vmin", 1.0))
	pm.initial_velocity_max = float(cfg.get("vmax", 3.0))
	pm.angular_velocity_min = float(cfg.get("spin_min", 0.0))
	pm.angular_velocity_max = float(cfg.get("spin_max", 0.0))
	pm.scale_min = float(cfg.get("smin", 0.1))
	pm.scale_max = float(cfg.get("smax", 0.3))
	pm.color = Color(1, 1, 1, 1)
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = cfg.get("mesh_size", Vector2(0.08, 0.08))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _fx_tex(str(cfg.get("tex", "glow")))
	mat.albedo_color = cfg.get("color", Color(1, 1, 1, 0.7))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = (
		BaseMaterial3D.BLEND_MODE_ADD
		if bool(cfg.get("additive", false))
		else BaseMaterial3D.BLEND_MODE_MIX
	)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var aligned := bool(cfg.get("align_y", false))
	if not aligned:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	qm.material = mat
	p.draw_pass_1 = qm
	p.transform_align = (
		GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
		if aligned
		else GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = maxi(
		int(
			round(
				(
					float(p.amount)
					* clampf(float(Game.settings.get("particle_density", 1.0)), 0.25, 2.0)
				)
			)
		),
		16
	)
	return p


## Installs chapter weather particles (rain / snow / embers / spores / ash) following the camera.
func _set_weather(kind: String) -> void:
	if kind == _weather_kind:
		return
	_clear_weather()
	_weather_kind = kind
	if kind == "":
		return
	var root := Node3D.new()
	root.name = "Weather"
	add_child(root)
	_weather_nodes.append(root)
	if kind == "rain":
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 900,
						"lifetime": 0.85,
						"extents": Vector3(26.0, 1.0, 26.0),
						"direction": Vector3.DOWN,
						"spread": 3.0,
						"gravity": Vector3(2.0, -36.0, 1.5),
						"vmin": 20.0,
						"vmax": 28.0,
						"smin": 0.7,
						"smax": 1.2,
						"mesh_size": Vector2(0.022, 0.95),
						"tex": "glow",
						"color": Color(0.55, 0.74, 1.0, 0.55),
						"additive": true,
						"align_y": true,
					}
				)
			)
		)
	elif kind == "snow":
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 520,
						"lifetime": 5.5,
						"extents": Vector3(24.0, 9.0, 24.0),
						"direction": Vector3.DOWN,
						"spread": 40.0,
						"gravity": Vector3(0.9, -2.4, 0.5),
						"vmin": 0.5,
						"vmax": 2.2,
						"smin": 0.5,
						"smax": 1.5,
						"mesh_size": Vector2(0.11, 0.11),
						"tex": "glow",
						"color": Color(0.92, 0.96, 1.0, 0.85),
					}
				)
			)
		)
	elif kind == "embers":
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 260,
						"lifetime": 3.6,
						"extents": Vector3(24.0, 0.6, 24.0),
						"direction": Vector3.UP,
						"spread": 45.0,
						"gravity": Vector3(0.5, 1.8, 0.2),
						"vmin": 0.8,
						"vmax": 3.2,
						"smin": 0.5,
						"smax": 1.4,
						"mesh_size": Vector2(0.09, 0.09),
						"tex": "spark",
						"color": Color(1.0, 0.5, 0.16, 0.9),
						"additive": true,
					}
				)
			)
		)
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 160,
						"lifetime": 5.0,
						"extents": Vector3(24.0, 8.0, 24.0),
						"direction": Vector3.DOWN,
						"spread": 30.0,
						"gravity": Vector3(0.6, -1.1, 0.2),
						"vmin": 0.3,
						"vmax": 1.1,
						"smin": 0.7,
						"smax": 1.6,
						"mesh_size": Vector2(0.13, 0.13),
						"tex": "glow",
						"color": Color(0.75, 0.62, 0.52, 0.38),
					}
				)
			)
		)
	elif kind == "spores":
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 240,
						"lifetime": 6.5,
						"extents": Vector3(24.0, 6.0, 24.0),
						"direction": Vector3.UP,
						"spread": 180.0,
						"gravity": Vector3(0.4, 0.35, 0.0),
						"vmin": 0.2,
						"vmax": 1.1,
						"smin": 0.5,
						"smax": 1.5,
						"mesh_size": Vector2(0.09, 0.09),
						"tex": "glow",
						"color": Color(0.45, 0.95, 0.88, 0.7),
						"additive": true,
					}
				)
			)
		)
	elif kind == "motes":
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 260,
						"lifetime": 6.0,
						"extents": Vector3(24.0, 7.0, 24.0),
						"direction": Vector3.UP,
						"spread": 180.0,
						"gravity": Vector3(0.3, 0.25, 0.0),
						"vmin": 0.2,
						"vmax": 1.0,
						"smin": 0.5,
						"smax": 1.5,
						"mesh_size": Vector2(0.08, 0.08),
						"tex": "glow",
						"color": Color(0.82, 0.55, 1.0, 0.75),
						"additive": true,
					}
				)
			)
		)
	elif kind == "ash":
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 420,
						"lifetime": 5.5,
						"extents": Vector3(25.0, 3.0, 25.0),
						"direction": Vector3.DOWN,
						"spread": 35.0,
						"gravity": Vector3(1.2, -0.9, 0.4),
						"vmin": 0.3,
						"vmax": 1.4,
						"smin": 0.6,
						"smax": 1.6,
						"mesh_size": Vector2(0.1, 0.1),
						"tex": "glow",
						"color": Color(0.55, 0.5, 0.5, 0.55),
					}
				)
			)
		)
		(
			root
			. add_child(
				_make_particles(
					{
						"amount": 120,
						"lifetime": 3.0,
						"extents": Vector3(24.0, 0.5, 24.0),
						"direction": Vector3.UP,
						"spread": 35.0,
						"gravity": Vector3(0.0, 1.1, 0.0),
						"vmin": 0.5,
						"vmax": 2.0,
						"smin": 0.5,
						"smax": 1.2,
						"mesh_size": Vector2(0.07, 0.07),
						"tex": "spark",
						"color": Color(1.0, 0.35, 0.2, 0.75),
						"additive": true,
					}
				)
			)
		)


## Installs the chapter hazard inside its combat zone: foundry flame vents or spire laser rows.
func _set_hazard(kind: String, zone_idx: int) -> void:
	_hazard_kind = kind
	_vents.clear()
	_laser_rows.clear()
	if _hazard_root == null:
		return
	for c in _hazard_root.get_children():
		c.queue_free()
	if kind == "" or ArenaLayout.zones.is_empty():
		return
	var z: Dictionary = ArenaLayout.zone(clampi(zone_idx, 0, ArenaLayout.zones.size() - 1))
	var cx := float(z.cx)
	var cz := float(z.cz)
	if kind == "vents":
		var offsets := [
			Vector2(-7.2, -3.4),
			Vector2(5.8, -5.8),
			Vector2(-3.2, 5.6),
			Vector2(8.0, 4.2),
			Vector2(-9.2, 3.2),
			Vector2(1.2, -8.6),
		]
		for i in offsets.size():
			var pos := Vector3(cx + offsets[i].x, 0.05, cz + offsets[i].y)
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.75
			cm.bottom_radius = 1.9
			cm.height = 0.05
			cm.radial_segments = 24
			mi.mesh = cm
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(1.0, 0.36, 0.08, 0.4)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.38, 0.08)
			mat.emission_energy_multiplier = 0.6
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hazard_root.add_child(mi)
			mi.global_position = pos
			(
				_vents
				. append(
					{
						"pos": pos,
						"mesh": mi,
						"mat": mat,
						"offset": float(i) * 1.1,
						"done": false,
					}
				)
			)
	elif kind == "lasers":
		var length := clampf(float(z.x1) - float(z.x0) - 4.0, 12.0, 24.0)
		for i in 3:
			var zz := cz + (float(i) - 1.0) * 5.2
			var mi2 := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(length, 0.12, 0.16)
			mi2.mesh = bm
			var mat2 := StandardMaterial3D.new()
			mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat2.albedo_color = Color(1.0, 0.3, 0.45, 0.5)
			mat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat2.emission_enabled = true
			mat2.emission = Color(1.0, 0.28, 0.42)
			mat2.emission_energy_multiplier = 0.8
			mi2.material_override = mat2
			mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hazard_root.add_child(mi2)
			mi2.global_position = Vector3(cx, 0.95, zz)
			var strip := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(length, 0.03, 0.7)
			strip.mesh = sm
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.albedo_color = Color(1.0, 0.25, 0.4, 0.22)
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			strip.material_override = smat
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hazard_root.add_child(strip)
			strip.global_position = Vector3(cx, 0.04, zz)
			(
				_laser_rows
				. append(
					{
						"z": zz,
						"x": cx,
						"len": length,
						"mesh": mi2,
						"mat": mat2,
						"strip": strip,
						"offset": float(i) * 1.8,
					}
				)
			)


## Finale world change: after the OVERPRESSURE CORE is destroyed the reactor goes dark.
func set_meltdown_off(on: bool) -> void:
	_blackout = on
	if _env != null:
		_env.ambient_light_energy = 0.35 if on else float(_theme.get("ambient_energy", 1.5))
		_env.fog_density = 0.0022 if on else float(_theme.get("fog_density", 0.003))
	if _moon != null:
		_moon.light_energy = 0.12 if on else float(_theme.get("moon_energy", 1.0))
	for l in _lamp_lights:
		l.light_energy = 0.0 if on else float(_theme.get("lamp_scale", 2.6)) * 2.6
	for w in _wall_lights_arr:
		w.visible = not on
	for gl in gate_lights:
		gl.visible = not on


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


func debug_draw_calls() -> int:
	return int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	)


func debug_weather() -> String:
	return _weather_kind


func debug_hazard() -> String:
	return _hazard_kind


func debug_grip() -> float:
	return floor_grip


func debug_relay_count() -> int:
	return get_tree().get_nodes_in_group("relays").size()


func debug_light_info() -> String:
	var lamp_c := _lamp_lights[0].light_color if not _lamp_lights.is_empty() else Color.BLACK
	var wall_c := (
		_wall_lights_arr[0].light_color if not _wall_lights_arr.is_empty() else Color.BLACK
	)
	return (
		"world=%s amb=%s/%.2f moon=%s/%.2f lamp=%s/%.1f wall=%s/%.1f exp=%.2f glow=%.2f"
		% [
			world_id,
			str(_env.ambient_light_color),
			_env.ambient_light_energy,
			str(_moon.light_color),
			_moon.light_energy,
			str(lamp_c),
			_lamp_lights[0].light_energy if not _lamp_lights.is_empty() else 0.0,
			str(wall_c),
			_wall_lights_arr[0].light_energy if not _wall_lights_arr.is_empty() else 0.0,
			_env.tonemap_exposure,
			_env.glow_intensity
		]
	)


## Hides the district and releases the WorldEnvironment (used by the transit cutscene so the
## space sky / planet are not blended with the city). Physics colliders stay intact.
func set_render_enabled(on: bool) -> void:
	visible = on
	if _we != null:
		_we.environment = _env if on else null


## Applies a chapter colour theme (sky, ambient, fog, moon, lamps, accent lights),
## plus weather, hazard and floor grip modifiers.
func apply_theme(theme: Dictionary) -> void:
	if theme.is_empty():
		return
	_theme = theme
	set_meltdown_off(false)
	var hz: Color = theme.get("sky_horizon", Color(0.11, 0.15, 0.22))
	var top: Color = theme.get("sky_top", Color(0.03, 0.048, 0.085))
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("top_color", top)
		_sky_mat.set_shader_parameter("horizon_color", hz)
		_sky_mat.set_shader_parameter("ground_color", hz.darkened(0.62))
		_sky_mat.set_shader_parameter("star_intensity", float(theme.get("sky_stars", 0.85)))
		_sky_mat.set_shader_parameter("cloud_amount", float(theme.get("sky_clouds", 0.45)))
		_sky_mat.set_shader_parameter("cloud_color", theme.get("cloud_color", hz.lightened(0.35)))
		_sky_mat.set_shader_parameter("moon_color", theme.get("moon_color", Color(0.85, 0.9, 1.0)))
		_sky_mat.set_shader_parameter("moon_energy", float(theme.get("moon_energy", 1.0)))
	if _env != null:
		_env.ambient_light_color = theme.get("ambient", _env.ambient_light_color)
		var fc: Color = theme.get("fog_color", _env.fog_light_color)
		_env.fog_light_color = fc
		_env.fog_density = float(theme.get("fog_density", _env.fog_density))
		_env.volumetric_fog_albedo = fc.darkened(0.2)
		_env.ambient_light_energy = float(theme.get("ambient_energy", 1.5))
		_env.adjustment_saturation = float(theme.get("saturation", 1.04))
		_env.adjustment_contrast = float(theme.get("contrast", 1.1))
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
	floor_grip = float(theme.get("grip", 1.0))
	_set_weather(str(theme.get("weather", "")))
	_set_hazard(str(theme.get("hazard", "")), int(theme.get("hazard_zone", 0)))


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
	_update_weather()
	_update_hazards(delta)
	_update_street_life(delta)


func _update_weather() -> void:
	if _weather_nodes.is_empty():
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var c := cam.global_position
	var root := _weather_nodes[0]
	if _weather_kind == "rain":
		root.global_position = Vector3(c.x, c.y + 11.0, c.z)
	elif _weather_kind == "snow":
		root.global_position = Vector3(c.x, c.y + 2.0, c.z)
	elif _weather_kind == "embers":
		root.global_position = Vector3(c.x, maxf(c.y - 1.5, 0.4), c.z)
	elif _weather_kind == "spores" or _weather_kind == "motes":
		root.global_position = Vector3(c.x, c.y - 1.0, c.z)
	elif _weather_kind == "ash":
		root.global_position = Vector3(c.x, c.y + 1.5, c.z)


func _update_hazards(delta: float) -> void:
	_laser_flash_cd = maxf(0.0, _laser_flash_cd - delta)
	if _blackout:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if _hazard_kind == "vents" and not _vents.is_empty():
		const CYCLE := 6.4
		const WARN := 1.9
		const BURN := 0.85
		for v: Dictionary in _vents:
			var tm := fmod(_t + float(v.offset), CYCLE)
			var mat := v.mat as StandardMaterial3D
			var mesh := v.mesh as MeshInstance3D
			var burning := tm < BURN
			var warning := tm > CYCLE - WARN
			if burning:
				mat.emission_energy_multiplier = 4.5
				mat.albedo_color = Color(1.0, 0.55, 0.15, 0.75)
				mesh.scale = Vector3(1.0, 1.0, 1.0)
				if not bool(v.done):
					v.done = true
					var p: Vector3 = v.pos
					(
						Fx
						. burst(
							get_tree(),
							p + Vector3(0.0, 0.4, 0.0),
							{
								"amount": 26,
								"lifetime": 0.75,
								"explosiveness": 0.95,
								"direction": Vector3.UP,
								"spread": 16.0,
								"vel_min": 4.0,
								"vel_max": 11.0,
								"gravity": Vector3(0, -4, 0),
								"scale_min": 0.5,
								"scale_max": 1.4,
								"tex": "flash.png",
								"color": Color(1.0, 0.55, 0.2, 0.8),
								"additive": true,
							}
						)
					)
					Audio.play_sfx_3d(
						"res://assets/audio/sfx/explosion_small.wav", p, -4.0, 1.15, 45.0
					)
					if player != null and player.alive:
						var d := (
							Vector2(player.global_position.x - p.x, player.global_position.z - p.z)
							. length()
						)
						if d < 2.1 and player.global_position.y < 1.6:
							player.take_damage(20.0, {"kind": "vent", "source": self})
							player.velocity.y = maxf(player.velocity.y, 7.5)
					for b in get_tree().get_nodes_in_group("bots"):
						if b is BotBase and is_instance_valid(b) and (b as BotBase).alive:
							var bb := b as BotBase
							var bd := (
								Vector2(bb.global_position.x - p.x, bb.global_position.z - p.z)
								. length()
							)
							if bd < 2.1 and bb.global_position.y < 1.8:
								bb.take_damage(
									30.0, {"weapon_kind": "vent", "player_credit": false}
								)
								bb.velocity.y += 5.0
			else:
				v.done = false
				if warning:
					var wk := clampf((tm - (CYCLE - WARN)) / WARN, 0.0, 1.0)
					mat.emission_energy_multiplier = 1.2 + 2.6 * wk * (0.6 + 0.4 * sin(_t * 24.0))
					mat.albedo_color = Color(1.0, 0.45, 0.1, 0.28 + 0.35 * wk)
					mesh.scale = Vector3(1.0 - 0.25 * (1.0 - wk), 1.0, 1.0 - 0.25 * (1.0 - wk))
				else:
					mat.emission_energy_multiplier = 0.45
					mat.albedo_color = Color(1.0, 0.36, 0.08, 0.2)
					mesh.scale = Vector3(0.75, 1.0, 0.75)
	elif _hazard_kind == "lasers" and not _laser_rows.is_empty():
		const CYCLE := 5.6
		const WARN := 0.9
		const BEAM := 0.28
		for row: Dictionary in _laser_rows:
			var tm := fmod(_t + float(row.offset), CYCLE)
			var mat := row.mat as StandardMaterial3D
			var mesh := row.mesh as MeshInstance3D
			var strip := row.strip as MeshInstance3D
			var firing := tm < BEAM
			var warning := tm > CYCLE - WARN
			if firing:
				mat.emission_energy_multiplier = 6.5
				mat.albedo_color = Color(1.0, 0.9, 0.92, 0.95)
				mesh.scale = Vector3(1.0, 2.6, 1.0)
				strip.scale = Vector3(1.0, 1.0, 1.5)
				if player != null and player.alive and _laser_flash_cd <= 0.0:
					var dz := absf(player.global_position.z - float(row.z))
					var dx := absf(player.global_position.x - float(row.x))
					if dz < 0.6 and dx < float(row.len) * 0.5 and player.global_position.y < 1.15:
						_laser_flash_cd = 0.5
						player.take_damage(22.0, {"kind": "laser", "source": self})
						player.add_trauma(0.25)
			elif warning:
				var wk := clampf((tm - (CYCLE - WARN)) / WARN, 0.0, 1.0)
				mat.emission_energy_multiplier = 0.8 + 2.2 * wk * (0.65 + 0.35 * sin(_t * 30.0))
				mat.albedo_color = Color(1.0, 0.28, 0.42, 0.3 + 0.35 * wk)
				mesh.scale = Vector3(1.0, 0.25, 0.5)
				strip.scale = Vector3(1.0, 1.0, 1.0 + 0.35 * wk)
			else:
				mat.emission_energy_multiplier = 0.35
				mat.albedo_color = Color(1.0, 0.28, 0.42, 0.18)
				mesh.scale = Vector3(1.0, 0.2, 0.35)
				strip.scale = Vector3(1.0, 1.0, 0.7)
