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
# ---- generated world (v3.0 kit + MultiMesh + nature) ----
var _gen_root: Node3D
var _kit_lib: Dictionary = {}
var _mm_buckets: Dictionary = {}
var _water_mesh: MeshInstance3D
var _nature_cfg: Dictionary = {}
var _nature_kind := ""
var _nature_t := 0.0
var _nature_active := false
var _nature_next_t := 0.0
var _nature_end_t := 0.0
var _nature_flood_cd := 0.0
var _nature_strike_cd := 0.0
var _nature_wind := 0.0
var _nature_surge_armed := true
var _wind_dir := Vector3(1.0, 0.0, 0.0)
var _wind_ang := 0.0
var _water_level := 0.0
var _whiteout_blend := 0.0
var _fog_base_density := 0.0
var _fog_base_color := Color(0.1, 0.14, 0.2)
var _nature_lightning: Array = []
var _nature_rng := RandomNumberGenerator.new()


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
	_gen_root = null
	_water_mesh = null
	_kit_lib.clear()
	_mm_buckets.clear()
	if ArenaLayout.generated:
		_build_generated_world()
	else:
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
	_build_pois()
	_build_holograms()
	_build_street_life()
	_clear_hazard()
	_clear_weather()
	_build_nature()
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
	if ArenaLayout.generated:
		_build_generated_colliders()
		return
	_build_world_bounds()
	_add_box(
		Vector3(0.0, -0.3, 0.0),
		Vector3(2.0 * ArenaLayout.half + 8.0, 0.6, 2.0 * ArenaLayout.half + 8.0)
	)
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


func _build_world_bounds() -> void:
	var half := ArenaLayout.half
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
	_add_box(Vector3(0.0, top + 1.0, 0.0), Vector3(2.0 * half + 4.0, 2.0, 2.0 * half + 4.0))


func _add_box_basis(body_pos: Vector3, size: Vector3, basis: Basis) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(basis, body_pos)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


func _add_cyl_collider(
	cx: float, cz: float, radius: float, top_y: float, height: float
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(cx, top_y - height * 0.5, cz)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


func _add_ramp_collider(r: Dictionary) -> void:
	var run := maxf(float(r.len), 0.5)
	var rise := float(r.h)
	var low_y := float(r.get("low_y", 0.0))
	var slope := sqrt(run * run + rise * rise)
	var pitch := atan2(rise, run)
	var b := Basis(Vector3.UP, deg_to_rad(float(r.yaw))) * Basis(Vector3.RIGHT, pitch)
	_add_box_basis(
		Vector3(float(r.x), low_y + rise * 0.5 - 0.15, float(r.z)),
		Vector3(float(r.sx), 0.3, slope),
		b
	)


## Collision for procedural districts: walkable surface colliders (ground / island cylinders /
## plates / bridge decks / ramps / roofs), obstacles (OBB + cylinder set pieces), decks, bounds.
func _build_generated_colliders() -> void:
	_build_world_bounds()
	var half := ArenaLayout.half
	match ArenaLayout.ground_mode:
		"full":
			_add_box(Vector3(0.0, -0.3, 0.0), Vector3(2.0 * half + 8.0, 0.6, 2.0 * half + 8.0))
		"islands":
			for i: Dictionary in ArenaLayout.islands:
				_add_cyl_collider(float(i.x), float(i.z), float(i.r), 0.0, 7.0)
			for t: Dictionary in ArenaLayout.terraces:
				_add_cyl_collider(float(t.x), float(t.z), float(t.r), float(t.top), 6.0)
			for b: Dictionary in ArenaLayout.bridges:
				_add_box_basis(
					Vector3(float(b.x), float(b.top) - 0.2, float(b.z)),
					Vector3(float(b.sx), 0.4, float(b.sz)),
					Basis(Vector3.UP, deg_to_rad(float(b.get("yaw", 0.0))))
				)
			for r: Dictionary in ArenaLayout.ramps:
				_add_ramp_collider(r)
		"plates":
			for p: Dictionary in ArenaLayout.plates:
				var top_p := float(p.get("top", 0.0))
				_add_box(
					Vector3(float(p.x), top_p - 1.5, float(p.z)),
					Vector3(float(p.sx), 3.0, float(p.sz))
				)
			for rf: Dictionary in ArenaLayout.roofs:
				_add_box(
					Vector3(float(rf.x), float(rf.y) + 0.3, float(rf.z)),
					Vector3(float(rf.sx), 0.6, float(rf.sz))
				)
			for r: Dictionary in ArenaLayout.ramps:
				_add_ramp_collider(r)
	# obstacles
	for o: Dictionary in ArenaLayout.obstacles:
		var h := float(o.h)
		if h <= 0.01:
			continue
		if str(o.kind) == "setpiece" and o.has("r"):
			_add_cyl_collider(float(o.x), float(o.z), float(o.r), h, h)
		else:
			_add_box(
				Vector3(float(o.x), h * 0.5, float(o.z)),
				Vector3(float(o.sx), h, float(o.sz)),
				deg_to_rad(float(o.yaw))
			)
	for p2: Dictionary in ArenaLayout.platforms:
		_add_box(
			Vector3(float(p2.x), float(p2.top) - 0.11, float(p2.z)),
			Vector3(float(p2.sx), 0.22, float(p2.sz)),
			deg_to_rad(float(p2.get("yaw", 0.0)))
		)


# ------------------------------------------------------------------ procedural kit assembly
func _collect_kit(node: Node, lib: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			lib[str(mi.name)] = {"mesh": mi.mesh, "xform": mi.transform}
	for c in node.get_children():
		_collect_kit(c, lib)


func _kit_add(
	module: String,
	x: float,
	z: float,
	y: float,
	sx: float,
	sy: float,
	sz: float,
	yaw: float = 0.0,
	pitch: float = 0.0
) -> void:
	if not _kit_lib.has(module):
		return
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	if absf(pitch) > 0.0001:
		b = b * Basis(Vector3.RIGHT, pitch)
	b = b.scaled(Vector3(sx, sy, sz))
	var t := Transform3D(b, Vector3(x, y, z))
	# one MultiMesh per module (global): minimises draw calls in open views (4 regions x surfaces
	# was ~1000 draws on atoll panoramas); region slot kept for future spatial splits.
	var reg := 0
	if not _mm_buckets.has(module):
		_mm_buckets[module] = {}
	var by_reg: Dictionary = _mm_buckets[module]
	if not by_reg.has(reg):
		by_reg[reg] = []
	(by_reg[reg] as Array).append(t)


func _kit_add_ramp(r: Dictionary) -> void:
	var run := maxf(float(r.len), 0.5)
	var rise := float(r.h)
	var low_y := float(r.get("low_y", 0.0))
	var slope := sqrt(run * run + rise * rise)
	_kit_add(
		"Slab",
		float(r.x),
		float(r.z),
		low_y + rise * 0.5 - 0.15,
		float(r.sx),
		1.5,
		slope,
		float(r.yaw),
		atan2(rise, run)
	)


func _add_kit_single(
	module: String, pos: Vector3, scale: Vector3, yaw: float = 0.0
) -> MeshInstance3D:
	if not _kit_lib.has(module) or _gen_root == null:
		return null
	var info: Dictionary = _kit_lib[module]
	var mi := MeshInstance3D.new()
	mi.mesh = info.mesh
	mi.transform = (
		Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(scale), pos)
		* (info.xform as Transform3D)
	)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gen_root.add_child(mi)
	return mi


func _build_generated_world() -> void:
	_gen_root = Node3D.new()
	_gen_root.name = "Generated"
	add_child(_gen_root)
	_model = _gen_root
	var path := ArenaLayout.model_path
	if not ResourceLoader.exists(path):
		return
	var ps := load(path) as PackedScene
	if ps == null:
		return
	var tpl := ps.instantiate()
	_collect_kit(tpl, _kit_lib)
	tpl.free()
	_mm_buckets.clear()
	_populate_generated_kit()
	_flush_generated_kit()


func _populate_generated_kit() -> void:
	var lay := ArenaLayout.layout_data
	var mode := ArenaLayout.ground_mode
	if mode == "full":
		_kit_add("Ground", 0.0, 0.0, -0.4, 120.0, 0.4, 120.0)
		for c: Dictionary in lay.get("canals", []):
			_kit_add("Water", float(c.x), float(c.z), 0.0, float(c.sx), 1.0, float(c.sz))
		for cb: Dictionary in lay.get("canal_bridges", []):
			_kit_add(
				"Slab",
				float(cb.x),
				float(cb.z),
				float(cb.get("top", 0.05)) - 0.08,
				float(cb.sx),
				0.4,
				float(cb.sz),
				float(cb.get("yaw", 0.0))
			)
	elif mode == "islands":
		for i: Dictionary in lay.get("islands", []):
			_kit_add(
				"Island", float(i.x), float(i.z), -7.0, float(i.r) * 2.0, 7.0, float(i.r) * 2.0
			)
		for t: Dictionary in lay.get("terraces", []):
			_kit_add(
				"Terrace",
				float(t.x),
				float(t.z),
				float(t.top) - 5.0,
				float(t.r) * 2.0,
				5.0,
				float(t.r) * 2.0
			)
		for b: Dictionary in lay.get("bridges", []):
			_kit_add(
				"Slab",
				float(b.x),
				float(b.z),
				float(b.top) - 0.1,
				float(b.sx),
				1.0,
				float(b.sz),
				float(b.get("yaw", 0.0))
			)
		for r: Dictionary in lay.get("ramps", []):
			_kit_add_ramp(r)
		_water_mesh = _add_kit_single("Water", Vector3(0.0, 0.0, 0.0), Vector3(300.0, 1.0, 300.0))
		_add_kit_single("Abyss", Vector3(0.0, -9.0, 0.0), Vector3(320.0, 1.0, 320.0))
	elif mode == "plates":
		_add_kit_single("Abyss", Vector3(0.0, -9.0, 0.0), Vector3(320.0, 1.0, 320.0))
		for p: Dictionary in lay.get("plates", []):
			_kit_add(
				"Ground",
				float(p.x),
				float(p.z),
				float(p.get("top", 0.0)) - 3.0,
				float(p.sx),
				3.0,
				float(p.sz)
			)
		for rs: Dictionary in lay.get("rift_strips", []):
			_kit_add(
				"GlowStrip",
				float(rs.x),
				float(rs.z),
				-3.7,
				maxf(float(rs.sx) - 0.6, 0.4),
				1.0,
				maxf(float(rs.sz) - 0.6, 0.4)
			)
		for bc: Dictionary in lay.get("bridge_cells", []):
			var bx := -ArenaLayout.half + (float(int(bc.i)) + 0.5) * 10.0
			var bz := -ArenaLayout.half + (float(int(bc.j)) + 0.5) * 10.0
			_kit_add("Slab", bx, bz, -0.1, 9.5, 1.5, 9.5)
		for rf: Dictionary in lay.get("roofs", []):
			_kit_add(
				"Roof", float(rf.x), float(rf.z), float(rf.y) + 0.3, float(rf.sx), 2.0, float(rf.sz)
			)
	# obstacles (buildings, containers, barriers, crates, pillars, set pieces)
	for o: Dictionary in ArenaLayout.obstacles:
		var kind := str(o.kind)
		var ox := float(o.x)
		var oz := float(o.z)
		var sx := float(o.sx)
		var sz := float(o.sz)
		var h := float(o.h)
		var yaw := float(o.get("yaw", 0.0))
		match kind:
			"building":
				_kit_add("Bld%d" % (int(o.get("facade", 0)) % 4), ox, oz, 0.0, sx, h, sz, yaw)
			"container":
				var mod := "Container" if int(o.get("color", 0)) == 0 else "ContainerB"
				_kit_add(mod, ox, oz, 0.0, sx / 6.2, 1.0, sz / 2.5, yaw)
			"barrier":
				_kit_add("Barrier", ox, oz, 0.0, sx / 3.2, 1.0, sz / 0.55, yaw)
			"crate":
				_kit_add("Crate", ox, oz, 0.0, sx / 1.5, h / 1.35, sz / 1.5, yaw)
			"pillar":
				_kit_add("Pillar", ox, oz, 0.0, sx, h, sz, yaw)
			"setpiece":
				var th := str(o.get("theme", "dock"))
				var r := float(o.get("r", sx * 0.5))
				var sc := r / 2.35
				_kit_add("Set_" + th, ox, oz, 0.0, sc, h / 3.0, sc, yaw)
	# platforms (overpass decks, catwalks, catwalk stacks)
	for p2: Dictionary in ArenaLayout.platforms:
		_kit_add(
			"Slab",
			float(p2.x),
			float(p2.z),
			float(p2.top) - 0.1,
			float(p2.sx),
			1.0,
			float(p2.sz),
			float(p2.get("yaw", 0.0))
		)
	# gates, lamps, skyline
	for g: Dictionary in ArenaLayout.gates:
		_kit_add("Gate", float(g.x), float(g.z), 0.0, 1.0, 1.0, 1.0, float(g.get("yaw", 0.0)))
	for l: Dictionary in ArenaLayout.lamps:
		var lx := float(l.x)
		var lz := float(l.z)
		_kit_add("Lamp", lx, lz, 0.0, 1.0, 1.0, 1.0, rad_to_deg(atan2(-lx, -lz)))
	for s: Dictionary in ArenaLayout.skyline:
		var smod := "SkyTower%d" % (int(s.get("facade", 0)) % 2)
		var syaw := float(int(absf(float(s.x)) + absf(float(s.z))) % 4) * 90.0
		_kit_add(
			smod, float(s.x), float(s.z), -6.0, float(s.sx), float(s.h) + 6.0, float(s.sz), syaw
		)
	# landmarks (single meshes: orbital spire / crystal cluster + sky ring / reactor towers)
	for lm: Dictionary in ArenaLayout.landmark:
		var lsc := float(lm.get("scale", 1.0))
		_add_kit_single(
			str(lm.get("module", "Landmark")),
			Vector3(float(lm.x), float(lm.get("y", 0.0)), float(lm.z)),
			Vector3(lsc, lsc, lsc),
			float(lm.get("yaw", 0.0))
		)


func _flush_generated_kit() -> void:
	var no_shadow := {
		"Ground": true,
		"Water": true,
		"Abyss": true,
		"Slab": true,
		"Island": true,
		"Terrace": true,
		"Roof": true,
		"GlowStrip": true,
		"RailAccent": true,
		"SkyTower0": true,
		"SkyTower1": true,
	}
	for module: String in _mm_buckets:
		if not _kit_lib.has(module):
			continue
		var info: Dictionary = _kit_lib[module]
		var by_reg: Dictionary = _mm_buckets[module]
		var base: Transform3D = info.xform
		for reg: int in by_reg:
			var arr: Array = by_reg[reg]
			if arr.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = info.mesh
			mm.instance_count = arr.size()
			for i in arr.size():
				mm.set_instance_transform(i, (arr[i] as Transform3D) * base)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%d" % [module, reg]
			mmi.multimesh = mm
			mmi.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if no_shadow.has(module)
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			)
			_gen_root.add_child(mmi)


func _build_pois() -> void:
	for i in ArenaLayout.pois.size():
		var p: Dictionary = ArenaLayout.pois[i]
		if bool(p.get("taken", false)):
			continue
		var core := DataCore.new()
		core.name = "DataCore%d" % i
		core.poi_index = i
		_dyn_root.add_child(core)
		core.position = Vector3(float(p.x), float(p.get("y", 1.2)), float(p.z))


func _build_lights() -> void:
	for l: Dictionary in ArenaLayout.lamps:
		var lx := float(l.x)
		var lz := float(l.z)
		var dir := Vector3(-lx, 0.0, -lz).normalized()
		var light := OmniLight3D.new()
		light.position = Vector3(lx + dir.x, float(l.y) - 0.6, lz + dir.z)
		light.light_color = l.get("color", ArenaLayout.lamp_color)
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
		w.light_color = wl.get("color", ArenaLayout.accent_color)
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
	var spots: Array = ArenaLayout.holo_spots.duplicate()
	if spots.is_empty():
		spots = [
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
	if on:
		_nature_active = false
		_nature_wind = 0.0
		_whiteout_blend = 0.0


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


# ------------------------------------------------------------------ nature events (M3)
func _build_nature() -> void:
	_nature_cfg = ArenaLayout.nature.duplicate(true)
	_nature_kind = str(_nature_cfg.get("type", ""))
	_nature_t = 0.0
	_nature_active = false
	_nature_end_t = 0.0
	_nature_next_t = 0.0
	_nature_flood_cd = 0.0
	_nature_strike_cd = 0.0
	_nature_wind = 0.0
	_nature_surge_armed = true
	_whiteout_blend = 0.0
	_water_level = 0.0
	_wind_ang = float(ArenaLayout.layout_sig % 360) * 0.01745
	_wind_dir = Vector3(cos(_wind_ang), 0.0, sin(_wind_ang))
	_nature_rng.seed = (ArenaLayout.layout_sig ^ 0x5EED5) & 0x7FFFFFFF
	if _nature_kind == "squall":
		_nature_next_t = float(_nature_cfg.get("interval", 40.0)) * 0.5
	elif _nature_kind == "whiteout":
		_nature_next_t = float(_nature_cfg.get("interval", 45.0)) * 0.5
	elif _nature_kind == "tide":
		_water_level = float(_nature_cfg.get("water_low", -4.4))
		if _water_mesh != null:
			_water_mesh.position.y = _water_level
	if not _nature_lightning.is_empty():
		for l: Dictionary in _nature_lightning:
			var h := l.get("holder") as Node3D
			if h != null and is_instance_valid(h):
				h.queue_free()
		_nature_lightning.clear()


func _update_nature(delta: float) -> void:
	if _nature_kind == "" or _blackout:
		if _blackout:
			_nature_active = false
			_nature_wind = 0.0
		return
	_nature_t += delta
	match _nature_kind:
		"tide":
			_update_tide(delta)
		"squall":
			_update_squall(delta)
		"whiteout":
			_update_whiteout(delta)


func _tide_level_at(t: float) -> float:
	var low_t := maxf(float(_nature_cfg.get("low", 12.0)), 2.0)
	var high_t := maxf(float(_nature_cfg.get("high", 14.0)), 2.0)
	var wl := float(_nature_cfg.get("water_low", -4.4))
	var wh := float(_nature_cfg.get("water_high", -0.35))
	var cyc := low_t + high_t
	var tm := fposmod(t, cyc)
	var ramp := 2.4
	if tm < low_t - ramp:
		return wl
	if tm < low_t:
		var k := (tm - (low_t - ramp)) / ramp
		return lerpf(wl, wh, smoothstep(0.0, 1.0, k))
	if tm < cyc - ramp:
		return wh
	var k2 := (tm - (cyc - ramp)) / ramp
	return lerpf(wh, wl, smoothstep(0.0, 1.0, k2))


func _update_tide(delta: float) -> void:
	var level := _tide_level_at(_nature_t)
	_water_level = level
	if _water_mesh != null:
		_water_mesh.position.y = level
	var wl := float(_nature_cfg.get("water_low", -4.4))
	var wh := float(_nature_cfg.get("water_high", -0.35))
	var frac := clampf((level - wl) / maxf(wh - wl, 0.01), 0.0, 1.0)
	if frac < 0.25:
		_nature_surge_armed = true
	if _nature_surge_armed and frac >= 0.4:
		_nature_surge_armed = false
		var wave_r := float(_nature_cfg.get("radius", 60.0))
		var dmg := float(_nature_cfg.get("damage", 15.0))
		(
			Blast
			. detonate(
				get_tree(),
				Vector3(0.0, level + 0.5, 0.0),
				{
					"power": 17.0,
					"radius": wave_r,
					"damage": dmg,
					"speed": 36.0,
					"team": 1,
					"kind": "tide",
					"self_damage_mult": 0.25,
					"self_impulse_mult": 0.7,
					"reflect_factor": 0.2,
					"fx_scale": 0.65,
					"sound": "tide",
					"sound_db": 0.0,
					"player_credit": false,
					"can_be_wave_parried": true,
					"actors_only": true,
				}
			)
		)
		Dev.log_event("nature_event", {"type": "tide_surge", "level": level})
	_nature_wind = 0.0
	_nature_flood_cd = maxf(0.0, _nature_flood_cd - delta)
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null and player.alive and frac > 0.45:
		if player.global_position.y < level - 1.15 and _nature_flood_cd <= 0.0:
			_nature_flood_cd = 0.85
			player.take_damage(
				float(_nature_cfg.get("damage", 15.0)), {"kind": "tide", "source": self}
			)
			player.velocity.y = maxf(player.velocity.y, 3.2)
			player.add_trauma(0.25)


func _apply_wind(delta: float, strength: float) -> void:
	if strength <= 0.01:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.alive:
		return
	var wob := sin(_t * 0.31) * 0.35
	var dir := Vector3(cos(_wind_ang + wob), 0.0, sin(_wind_ang + wob))
	var gust := 0.78 + 0.22 * sin(_t * 2.3)
	player.velocity.x += dir.x * strength * 2.4 * gust * delta
	player.velocity.z += dir.z * strength * 2.4 * gust * delta


func _update_squall(delta: float) -> void:
	var interval := maxf(float(_nature_cfg.get("interval", 40.0)), 2.0)
	var duration := maxf(float(_nature_cfg.get("duration", 8.0)), 1.0)
	if not _nature_active:
		_nature_wind = move_toward(_nature_wind, 0.0, 6.0 * delta)
		if _nature_t >= _nature_next_t:
			_nature_active = true
			_nature_end_t = _nature_t + duration
			_nature_next_t = _nature_end_t + interval
			_nature_strike_cd = 0.45
			Audio.play_sfx("res://assets/audio/sfx/squall_thunder.wav", -3.0, 0.72)
			Dev.log_event("nature_event", {"type": "squall"})
	else:
		if _nature_t >= _nature_end_t:
			_nature_active = false
		_nature_wind = move_toward(_nature_wind, float(_nature_cfg.get("wind", 2.0)), 4.5 * delta)
		_nature_strike_cd -= delta
		if _nature_strike_cd <= 0.0:
			_nature_strike_cd = 1.3
			_spawn_lightning_telegraph()
	_apply_wind(delta, _nature_wind)
	_update_lightning(delta)


func _pick_lightning_point(px: float, pz: float) -> Vector3:
	var best := Vector3(px, 0.0, pz)
	for _try in 18:
		var ang := _nature_rng.randf() * TAU
		var dist := _nature_rng.randf_range(4.2, 10.5)
		var cx := clampf(px + cos(ang) * dist, -ArenaLayout.half + 2.5, ArenaLayout.half - 2.5)
		var cz := clampf(pz + sin(ang) * dist, -ArenaLayout.half + 2.5, ArenaLayout.half - 2.5)
		if not ArenaLayout.point_in_walk(cx, cz):
			continue
		if _point_in_obstacle(cx, cz, 0.9):
			continue
		best = Vector3(cx, 0.0, cz)
		break
	return best


func _point_in_obstacle(x: float, z: float, pad: float) -> bool:
	for o: Dictionary in ArenaLayout.obstacles:
		var yaw := deg_to_rad(float(o.get("yaw", 0.0)))
		var cs := cos(yaw)
		var sn := sin(yaw)
		var dx := x - float(o.x)
		var dz := z - float(o.z)
		if o.has("r"):
			var rr := float(o.r) + pad
			if dx * dx + dz * dz <= rr * rr:
				return true
			continue
		var lx := dx * cs - dz * sn
		var lz := dx * sn + dz * cs
		if absf(lx) <= float(o.sx) * 0.5 + pad and absf(lz) <= float(o.sz) * 0.5 + pad:
			return true
	return false


func _spawn_lightning_telegraph() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.alive:
		return
	var tgt := _pick_lightning_point(player.global_position.x, player.global_position.z)
	var radius := 3.2
	var holder := Node3D.new()
	holder.position = tgt + Vector3(0.0, 0.05, 0.0)
	_dyn_root.add_child(holder)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.16
	tm.outer_radius = radius
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.3, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.7, 0.3)
	mat.emission_energy_multiplier = 2.0
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 28
	disc.mesh = cm
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.55, 0.2, 0.14)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	disc.material_override = dmat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(disc)
	(
		_nature_lightning
		. append(
			{
				"pos": tgt,
				"t": 1.15,
				"t_max": 1.15,
				"ring": ring,
				"disc": disc,
				"holder": holder,
				"mat": mat,
				"dmat": dmat,
				"struck": false,
				"radius": radius,
				"flash": null,
			}
		)
	)


func _update_lightning(delta: float) -> void:
	var i := 0
	while i < _nature_lightning.size():
		var l: Dictionary = _nature_lightning[i]
		var t_rem := float(l.t) - delta
		l["t"] = t_rem
		var mat := l.mat as StandardMaterial3D
		var ring := l.ring as MeshInstance3D
		var disc := l.disc as MeshInstance3D
		var flash := l.get("flash") as OmniLight3D
		if not bool(l.struck):
			var k := clampf(1.0 - t_rem / float(l.t_max), 0.0, 1.0)
			if mat != null:
				mat.emission_energy_multiplier = 1.4 + 3.2 * k + 0.95 * sin(_t * 32.0)
			if disc != null:
				(disc.material_override as StandardMaterial3D).albedo_color.a = 0.08 + 0.28 * k
			if ring != null:
				var s := 1.0 - 0.12 * k * (0.5 + 0.5 * sin(_t * 22.0))
				ring.scale = Vector3(s, 1.0, s)
			if t_rem <= 0.0:
				l["struck"] = true
				_strike_lightning(l)
				flash = l.get("flash") as OmniLight3D
		elif flash != null and is_instance_valid(flash):
			flash.light_energy = maxf(0.0, flash.light_energy - 70.0 * delta)
		if t_rem <= -0.35:
			var holder := l.holder as Node3D
			if holder != null and is_instance_valid(holder):
				holder.queue_free()
			_nature_lightning.remove_at(i)
		else:
			i += 1


func _strike_lightning(l: Dictionary) -> void:
	var pos: Vector3 = l.pos
	var radius := float(l.radius)
	var holder := l.holder as Node3D
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null and player.alive:
		var dx := player.global_position.x - pos.x
		var dz := player.global_position.z - pos.z
		var d := sqrt(dx * dx + dz * dz)
		if d <= radius and player.global_position.y < 3.4:
			player.take_damage(22.0, {"kind": "lightning", "source": self})
			player.velocity.y = maxf(player.velocity.y, 5.2)
			player.add_trauma(0.5)
		if d <= radius + 2.2:
			# the discharge flash opens a wave-jump / wave-dash window
			player._wave_window = maxf(player._wave_window, Player.WAVE_JUMP_WINDOW)
	if holder != null and is_instance_valid(holder):
		var fl := OmniLight3D.new()
		fl.light_color = Color(0.72, 0.86, 1.0)
		fl.light_energy = 14.0
		fl.omni_range = 18.0
		fl.position = Vector3(0.0, 2.4, 0.0)
		fl.shadow_enabled = false
		holder.add_child(fl)
		l["flash"] = fl
		(l.dmat as StandardMaterial3D).albedo_color = Color(1.0, 0.92, 0.78, 0.7)
		(l.mat as StandardMaterial3D).albedo_color = Color(1.0, 0.96, 0.88, 1.0)
	(
		Fx
		. burst(
			get_tree(),
			pos + Vector3(0.0, 0.4, 0.0),
			{
				"amount": 30,
				"lifetime": 0.55,
				"explosiveness": 0.96,
				"direction": Vector3.UP,
				"spread": 55.0,
				"vel_min": 4.0,
				"vel_max": 13.0,
				"gravity": Vector3(0.0, -12.0, 0.0),
				"scale_min": 0.6,
				"scale_max": 1.7,
				"tex": "flash.png",
				"color": Color(0.75, 0.88, 1.0, 0.95),
				"additive": true,
			}
		)
	)
	Audio.play_sfx_3d("res://assets/audio/sfx/squall_thunder.wav", pos, 0.0, 1.12, 95.0)
	Dev.log_event("lightning_strike", {"pos": [pos.x, pos.z], "radius": radius})


func _update_whiteout(delta: float) -> void:
	var interval := maxf(float(_nature_cfg.get("interval", 45.0)), 2.0)
	var duration := maxf(float(_nature_cfg.get("duration", 6.0)), 1.0)
	if not _nature_active:
		if _nature_t >= _nature_next_t:
			_nature_active = true
			_nature_end_t = _nature_t + duration
			_nature_next_t = _nature_end_t + interval
			Audio.play_sfx("res://assets/audio/sfx/whiteout.wav", -2.0, 0.82)
			Dev.log_event("nature_event", {"type": "whiteout"})
	else:
		if _nature_t >= _nature_end_t:
			_nature_active = false
	var target := 1.0 if _nature_active else 0.0
	_whiteout_blend = move_toward(_whiteout_blend, target, delta / 1.1)
	var wind_max := float(_nature_cfg.get("wind", 3.0)) * _whiteout_blend
	_nature_wind = move_toward(_nature_wind, wind_max, 6.0 * delta)
	if _env != null:
		var base_d := (
			_fog_base_density
			if _fog_base_density > 0.0
			else float(_theme.get("fog_density", 0.003))
		)
		var base_c := _fog_base_color
		var mult := float(_nature_cfg.get("fog_mult", 2.5))
		_env.fog_density = base_d * lerpf(1.0, mult, _whiteout_blend)
		_env.volumetric_fog_density = (base_d * 1.7) * lerpf(1.0, mult, _whiteout_blend)
		_env.fog_light_color = base_c.lerp(Color(0.78, 0.86, 0.95), _whiteout_blend * 0.72)
		if _sky_mat != null and _theme.has("sky_horizon"):
			var hz: Color = _theme.sky_horizon
			_sky_mat.set_shader_parameter(
				"horizon_color", hz.lerp(Color(0.75, 0.84, 0.94), _whiteout_blend * 0.6)
			)
	_apply_wind(delta, _nature_wind)


func nature_hud() -> Dictionary:
	if _nature_kind == "":
		return {}
	match _nature_kind:
		"tide":
			var wl := float(_nature_cfg.get("water_low", -4.4))
			var wh := float(_nature_cfg.get("water_high", -0.35))
			var frac := clampf((_water_level - wl) / maxf(wh - wl, 0.01), 0.0, 1.0)
			var high := frac > 0.35
			return {
				"label": "TIDE",
				"value": "HIGH TIDE · FLOOD" if high else "LOW TIDE",
				"frac": frac,
				"active": high,
			}
		"squall":
			var dur := maxf(float(_nature_cfg.get("duration", 8.0)), 0.1)
			if _nature_active:
				return {
					"label": "SQUALL",
					"value": "LIGHTNING · WIND %.0fs" % maxf(0.0, _nature_end_t - _nature_t),
					"frac": clampf((_nature_end_t - _nature_t) / dur, 0.0, 1.0),
					"active": true,
				}
			var wait := maxf(0.0, _nature_next_t - _nature_t)
			return {
				"label": "SQUALL",
				"value": "CALM · NEXT %ds" % int(ceil(wait)),
				"frac":
				clampf(1.0 - wait / maxf(float(_nature_cfg.get("interval", 40.0)), 0.1), 0.0, 1.0),
				"active": false,
			}
		"whiteout":
			var dur2 := maxf(float(_nature_cfg.get("duration", 6.0)), 0.1)
			if _nature_active:
				return {
					"label": "WHITEOUT",
					"value":
					(
						"FOG x%.1f · WIND %.0fs"
						% [
							float(_nature_cfg.get("fog_mult", 2.5)),
							maxf(0.0, _nature_end_t - _nature_t)
						]
					),
					"frac": clampf((_nature_end_t - _nature_t) / dur2, 0.0, 1.0),
					"active": true,
				}
			var wait2 := maxf(0.0, _nature_next_t - _nature_t)
			return {
				"label": "WHITEOUT",
				"value": "CLEAR · NEXT %ds" % int(ceil(wait2)),
				"frac":
				clampf(1.0 - wait2 / maxf(float(_nature_cfg.get("interval", 45.0)), 0.1), 0.0, 1.0),
				"active": false,
			}
	return {}


func debug_nature() -> Dictionary:
	return {
		"type": _nature_kind,
		"t": _nature_t,
		"active": _nature_active,
		"next": _nature_next_t,
		"end": _nature_end_t,
		"wind": _nature_wind,
		"water_y": _water_level,
		"lightning": _nature_lightning.size(),
		"blend": _whiteout_blend,
		"fog": _env.fog_density if _env != null else 0.0,
	}


## Forces the next nature event to start immediately (playtest / debug hook).
func debug_nature_force() -> void:
	if _nature_kind == "":
		return
	if _nature_kind == "tide":
		var low_t := maxf(float(_nature_cfg.get("low", 12.0)), 2.0)
		var cyc := low_t + maxf(float(_nature_cfg.get("high", 14.0)), 2.0)
		_nature_t = floorf(_nature_t / cyc) * cyc + low_t - 2.35
		_nature_surge_armed = true
	else:
		_nature_next_t = _nature_t


func debug_generated_chunks() -> int:
	var n := 0
	if _gen_root != null:
		for c in _gen_root.get_children():
			if c is MultiMeshInstance3D:
				n += 1
	return n


## Floor grip at a world position: 1.0 inside covered halls (Vesta street roof), else theme grip.
static func grip_for(pos: Vector3) -> float:
	if not ArenaLayout.indoor_rects.is_empty() and ArenaLayout.is_indoor(pos.x, pos.z):
		return 1.0
	return floor_grip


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
		_fog_base_density = float(theme.get("fog_density", 0.003))
		_fog_base_color = fc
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
	_update_nature(delta)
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


func debug_draw_stats() -> Dictionary:
	var kit_draws := 0
	var mm_count := 0
	var single := 0
	if _gen_root != null:
		for c in _gen_root.get_children():
			if c is MultiMeshInstance3D:
				mm_count += 1
				var mmi := c as MultiMeshInstance3D
				var mres: Mesh = mmi.multimesh.mesh if mmi.multimesh != null else null
				if mres != null:
					kit_draws += mres.get_surface_count()
			elif c is MeshInstance3D:
				single += 1
				var mi := c as MeshInstance3D
				if mi.mesh != null:
					kit_draws += mi.mesh.get_surface_count()
	var counts := {"mesh": 0, "mmesh": 0, "gpu_p": 0, "cpu_p": 0, "label3d": 0, "decal": 0}
	_count_vis(_dyn_root, counts)
	var tree := get_tree()
	return {
		"kit_mm": mm_count,
		"kit_single": single,
		"kit_draws": kit_draws,
		"dyn": counts,
		"shockwaves": tree.get_nodes_in_group("shockwaves").size(),
		"debris": tree.get_nodes_in_group("physics_debris").size(),
		"props": tree.get_nodes_in_group("physics_props").size(),
		"barrels": tree.get_nodes_in_group("barrels").size(),
		"bots": tree.get_nodes_in_group("bots").size(),
	}


func _count_vis(n: Node, counts: Dictionary) -> void:
	if n is GPUParticles3D:
		counts.gpu_p += 1
	elif n is CPUParticles3D:
		counts.cpu_p += 1
	elif n is MultiMeshInstance3D:
		counts.mmesh += 1
	elif n is MeshInstance3D:
		counts.mesh += 1
	elif n is Label3D:
		counts.label3d += 1
	elif n is Decal:
		counts.decal += 1
	for c in n.get_children():
		_count_vis(c, counts)
