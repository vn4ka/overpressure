class_name ArenaLayout
extends RefCounted
## Active world layout dispatcher. Two modes:
##  * static fallback worlds (LayoutData.WORLDS) via use_world(id) — used on the title screen,
##    by legacy tests and if generation is disabled;
##  * procedural districts (v3.0 WorldGen) via use_layout(layout) — the campaign / endless /
##    training runtime path (generated per seed, assembled from kit_<planet>.glb via MultiMesh).

static var generated := false
static var world := "arc9"
static var half := 60.0
static var wall_height := 8.2
static var player_spawn := Vector2(0.0, 15.0)
static var center_radius := 3.3
static var center_height := 0.35
static var model_path := "res://assets/models/worlds/world_arc9.glb"
static var obstacles: Array = []
static var buildings: Array = []
static var platforms: Array = []
static var gates: Array = []
static var zones: Array = []
static var barrels: Array = []
static var lamps: Array = []
static var wall_lights: Array = []
static var phys_props: Array = []
static var relays: Array = []
static var pois: Array = []
static var lamp_color := Color(1.0, 0.58, 0.26)
static var accent_color := Color(0.25, 0.8, 0.95)

# ---- procedural world fields (empty for static worlds) ----
static var layout_data: Dictionary = {}
static var ground_mode := "full"
static var islands: Array = []
static var terraces: Array = []
static var plates: Array = []
static var walk_areas: Array = []
static var bridges: Array = []
static var ramps: Array = []
static var roofs: Array = []
static var canals: Array = []
static var canal_bridges: Array = []
static var rift_strips: Array = []
static var bridge_cells: Array = []
static var indoor_rects: Array = []
static var landmark: Array = []
static var skyline: Array = []
static var nature: Dictionary = {}
static var holo_spots: Array = []
static var rescue_y := -3.0
static var safe_points: Array = []
static var world_seed := 0
static var layout_sig := 0
static var indoor_compl = ""
static var seed_chapter := 0


static func _static_init() -> void:
	use_world("arc9")


static func _reset_proc_fields() -> void:
	layout_data = {}
	ground_mode = "full"
	islands = []
	terraces = []
	plates = []
	walk_areas = []
	bridges = []
	ramps = []
	roofs = []
	canals = []
	canal_bridges = []
	rift_strips = []
	bridge_cells = []
	indoor_rects = []
	landmark = []
	skyline = []
	nature = {}
	holo_spots = []
	rescue_y = -3.0
	safe_points = []
	world_seed = 0
	layout_sig = 0
	seed_chapter = 0


static func use_world(id: String) -> void:
	if not LayoutData.WORLDS.has(id):
		id = "arc9"
	generated = false
	_reset_proc_fields()
	world = id
	var w: Dictionary = LayoutData.WORLDS[id]
	half = float(w.half)
	wall_height = float(w.wall_height)
	player_spawn = w.player_spawn
	center_radius = float(w.center_radius)
	center_height = float(w.center_height)
	model_path = str(w.model)
	obstacles = w.obstacles
	buildings = w.buildings
	platforms = w.platforms
	gates = w.gates
	zones = w.zones
	barrels = w.barrels
	lamps = w.lamps
	wall_lights = w.wall_lights
	phys_props = w.phys_props
	relays = w.relays
	pois = w.get("pois", [])
	lamp_color = w.lamp_color
	accent_color = w.accent_color


static func use_layout(layout: Dictionary) -> void:
	_reset_proc_fields()
	generated = true
	layout_data = layout
	world = str(layout.get("planet", "arc9"))
	half = float(layout.get("half", 60.0))
	wall_height = float(layout.get("wall_height", 8.2))
	player_spawn = layout.get("player_spawn", Vector2(0.0, 15.0))
	center_radius = float(layout.get("center_radius", 0.0))
	center_height = float(layout.get("center_height", 0.0))
	model_path = str(layout.get("model", "res://assets/models/worlds/kit_arc9.glb"))
	obstacles = layout.get("obstacles", [])
	buildings = layout.get("buildings", [])
	platforms = layout.get("platforms", [])
	gates = layout.get("gates", [])
	zones = layout.get("zones", [])
	barrels = layout.get("barrels", [])
	lamps = layout.get("lamps", [])
	wall_lights = layout.get("wall_lights", [])
	phys_props = layout.get("phys_props", [])
	relays = layout.get("relays", [])
	pois = layout.get("pois", [])
	lamp_color = layout.get("lamp_color", Color(1.0, 0.58, 0.26))
	accent_color = layout.get("accent_color", Color(0.25, 0.8, 0.95))
	ground_mode = str(layout.get("ground_mode", "full"))
	islands = layout.get("islands", [])
	terraces = layout.get("terraces", [])
	plates = layout.get("plates", [])
	walk_areas = layout.get("walk_areas", [])
	bridges = layout.get("bridges", [])
	ramps = layout.get("ramps", [])
	roofs = layout.get("roofs", [])
	canals = layout.get("canals", [])
	canal_bridges = layout.get("canal_bridges", [])
	rift_strips = layout.get("rift_strips", [])
	bridge_cells = layout.get("bridge_cells", [])
	indoor_rects = layout.get("indoor_rects", [])
	landmark = layout.get("landmark", [])
	skyline = layout.get("skyline", [])
	nature = layout.get("nature", {})
	holo_spots = layout.get("holo_spots", [])
	rescue_y = float(layout.get("rescue_y", -3.0))
	safe_points = layout.get("safe_points", [])
	world_seed = int(layout.get("seed", 0))
	layout_sig = int(layout.get("signature", 0))
	seed_chapter = int(layout.get("chapter", 0))


## Zone dictionary for a zone index (0 = SW, 1 = NE).
static func zone(index: int) -> Dictionary:
	if zones.is_empty():
		return {
			"spawn_x": 0.0,
			"spawn_z": 15.0,
			"spawn_yaw": 0.0,
			"gate_start": 0,
			"gate_count": gates.size()
		}
	return zones[clampi(index, 0, zones.size() - 1)]


## Gate dictionaries belonging to a zone.
static func zone_gates(index: int) -> Array:
	var z := zone(index)
	var out: Array = []
	var start := int(z.get("gate_start", 0))
	var count := int(z.get("gate_count", gates.size()))
	for k in count:
		if start + k >= 0 and start + k < gates.size():
			out.append(gates[start + k])
	if out.is_empty():
		out = gates
	return out


## True when the active world needs the island/plate walk whitelist (not full-floor districts).
static func needs_walk_whitelist() -> bool:
	return generated and ground_mode != "full" and not walk_areas.is_empty()


## True when (x,z) lies on the walkable surface. Full-floor worlds (arc9 / static fallback)
## are walkable everywhere; islands/plates use the generated whitelist.
static func point_in_walk(x: float, z: float) -> bool:
	if not needs_walk_whitelist():
		return true
	for wa: Dictionary in walk_areas:
		var shape := str(wa.get("shape", "rect"))
		var dx := x - float(wa.x)
		var dz := z - float(wa.z)
		if shape == "circle":
			var rr := float(wa.r) + 0.35
			if dx * dx + dz * dz <= rr * rr:
				return true
		else:
			var yaw := deg_to_rad(float(wa.get("yaw", 0.0)))
			var cs := cos(yaw)
			var sn := sin(yaw)
			var lx := dx * cs - dz * sn
			var lz := dx * sn + dz * cs
			if absf(lx) <= float(wa.sx) * 0.5 + 0.3 and absf(lz) <= float(wa.sz) * 0.5 + 0.3:
				return true
	return false


static func is_indoor(x: float, z: float) -> bool:
	for r: Dictionary in indoor_rects:
		if x >= float(r.x0) and x <= float(r.x1) and z >= float(r.z0) and z <= float(r.z1):
			return true
	return false


## Closest guaranteed-safe respawn point (used when falling off atoll islands / through rifts).
static func nearest_safe_point(x: float, z: float) -> Vector2:
	var best := Vector2(float(player_spawn.x), float(player_spawn.y))
	var best_d := 1.0e18
	for sp: Variant in safe_points:
		var px := 0.0
		var pz := 0.0
		if sp is Array and (sp as Array).size() >= 2:
			px = float(sp[0])
			pz = float(sp[1])
		elif sp is Vector2:
			px = (sp as Vector2).x
			pz = (sp as Vector2).y
		else:
			continue
		var d := (px - x) * (px - x) + (pz - z) * (pz - z)
		if d < best_d:
			best_d = d
			best = Vector2(px, pz)
	return best
