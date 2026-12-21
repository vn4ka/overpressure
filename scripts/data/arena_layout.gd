class_name ArenaLayout
extends RefCounted
## Active open-world layout (dispatcher over LayoutData.WORLDS — three planets).
## Call ArenaLayout.use_world(id) before building Arena / NavGrid; every static field then
## reflects that planet's district (obstacles, buildings, zones, gates, lamps, props).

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
static var lamp_color := Color(1.0, 0.58, 0.26)
static var accent_color := Color(0.25, 0.8, 0.95)


static func _static_init() -> void:
	use_world("arc9")


static func use_world(id: String) -> void:
	if not LayoutData.WORLDS.has(id):
		id = "arc9"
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
	lamp_color = w.lamp_color
	accent_color = w.accent_color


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
