class_name WorldGen
extends RefCounted
## Procedural open-world generator for the three OVERPRESSURE planets (v3.0).
## Each planet has its own planning grammar:
##   arc9   — "Drowned Megablock" port grid: blocks + roads + edge canals + overpasses + data cores
##   kepler — "Tidal Atolls": Poisson islands on a ring, MST bridges + loops, terraces + ramps
##   vesta  — "Glacial Rifts": meander chasms cut into ice plates, auto-bridged to stay connected
## Output is a Dictionary compatible with ArenaLayout (obstacles, platforms, zones, gates, relays,
## barrels, lamps, wall_lights, phys_props, pois, walk_areas, nature, ...). Deterministic per seed.

const HALF := 60.0
const ZONE_OFF := 32.0
const ZONE_HALF := 14.0
const GATE_COUNT := 8
const PLANET_KINDS := {
	"arc9": ["stack", "street"],
	"kepler": ["arena", "vertical"],
	"vesta": ["street", "arena"],
}
const PLANET_THEMES := {
	"arc9": ["dock", "foundry"],
	"kepler": ["reef", "spire"],
	"vesta": ["cryo", "core"],
}
const ZONE_INFO := {
	"dock": ["DOCKLANDS", "PERIMETER DOCKS"],
	"foundry": ["FOUNDRY", "SMELTER LEVEL"],
	"reef": ["TIDAL SHELF", "GLASS REEF"],
	"spire": ["DATA SPIRE", "UPPER SPIRE"],
	"cryo": ["CRYO VAULT", "REACTOR BELT"],
	"core": ["CORE", "REACTOR CORE"],
}
const LAMP_DEFAULTS := {
	"arc9": [Color(1.0, 0.56, 0.26), Color(0.25, 0.8, 0.95)],
	"kepler": [Color(0.65, 0.9, 0.95), Color(0.2, 0.9, 0.85)],
	"vesta": [Color(0.5, 0.8, 1.0), Color(0.35, 0.75, 1.0)],
}
const FACADE_NAMES := {
	"arc9": ["arc9_dark", "arc9_teal", "arc9_glass", "arc9_steel"],
	"kepler": ["kepler_pearl", "kepler_coral", "arc9_teal", "kepler_pearl"],
	"vesta": ["vesta_ice", "vesta_frost", "arc9_dark", "vesta_ice"],
}
const PROP_COLORS := ["steel", "orange", "teal", "olive", "hazard", "rust"]


static func kit_path(planet_id: String) -> String:
	return "res://assets/models/worlds/kit_%s.glb" % planet_id


static func mix_seed(planet_id: String, seed_value: int, chapter: int = 1) -> int:
	# deterministic run-independent mix (avoid engine String.hash differences)
	var h := 2166136261
	for i in planet_id.length():
		h = int((h ^ int(planet_id.unicode_at(i))) * 16777619) & 0x7FFFFFFF
	h = int((h ^ (seed_value * 2654435761)) * 16777619) & 0x7FFFFFFF
	h = int((h ^ (chapter * 40503 + 97)) * 16777619) & 0x7FFFFFFF
	return absi(h)


static func chapter_seed(planet_id: String, chapter: int, run_seed: int) -> int:
	return mix_seed(planet_id, run_seed, chapter)


# ------------------------------------------------------------------ low-level helpers
static func _signature(layout: Dictionary) -> int:
	var parts: Array[String] = []
	parts.append(str(layout.get("planet", "")))
	parts.append(str(layout.get("chapter", 0)))
	for o: Dictionary in layout.get("obstacles", []):
		parts.append(
			(
				"%s:%d:%d:%d:%d"
				% [
					str(o.kind),
					int(round(float(o.x) * 10.0)),
					int(round(float(o.z) * 10.0)),
					int(round(float(o.sx) * 10.0)),
					int(round(float(o.h) * 10.0))
				]
			)
		)
	for r: Dictionary in layout.get("relays", []):
		parts.append("r:%d:%d" % [int(round(float(r.x) * 10.0)), int(round(float(r.z) * 10.0))])
	for z: Dictionary in layout.get("zones", []):
		parts.append(
			"z:%d:%d" % [int(round(float(z.spawn_x) * 10.0)), int(round(float(z.spawn_z) * 10.0))]
		)
	var h := 2166136261
	for p: String in parts:
		for i in p.length():
			h = int((h ^ int(p.unicode_at(i))) * 16777619) & 0x7FFFFFFF
	return absi(h)


static func _obb_contains(o: Dictionary, x: float, z: float, pad: float) -> bool:
	var yaw := deg_to_rad(float(o.get("yaw", 0.0)))
	var cs := cos(yaw)
	var sn := sin(yaw)
	var dx := x - float(o.x)
	var dz := z - float(o.z)
	var lx := dx * cs - dz * sn
	var lz := dx * sn + dz * cs
	var hx := float(o.get("sx", 0.0)) * 0.5 + pad
	var hz := float(o.get("sz", 0.0)) * 0.5 + pad
	if o.get("r") != null:
		var rr := float(o.r) + pad
		return dx * dx + dz * dz <= rr * rr
	return absf(lx) <= hx and absf(lz) <= hz


static func _blocked(obstacles: Array, x: float, z: float, pad: float) -> bool:
	for o: Dictionary in obstacles:
		if _obb_contains(o, x, z, pad):
			return true
	return false


static func _obs(
	layout: Dictionary,
	kind: String,
	x: float,
	z: float,
	sx: float,
	sz: float,
	h: float,
	yaw: float = 0.0,
	extra: Dictionary = {}
) -> void:
	var o := {
		"id": "%s_%d" % [kind, layout.obstacles.size()],
		"kind": kind,
		"x": snappedf(x, 0.01),
		"z": snappedf(z, 0.01),
		"sx": snappedf(sx, 0.01),
		"sz": snappedf(sz, 0.01),
		"h": snappedf(h, 0.01),
		"yaw": snappedf(yaw, 0.1),
	}
	for k: String in extra:
		o[k] = extra[k]
	layout.obstacles.append(o)


static func _platform(
	layout: Dictionary, x: float, z: float, sx: float, sz: float, top: float, yaw: float = 0.0
) -> void:
	layout.platforms.append(
		{
			"x": snappedf(x, 0.01),
			"z": snappedf(z, 0.01),
			"sx": snappedf(sx, 0.01),
			"sz": snappedf(sz, 0.01),
			"top": snappedf(top, 0.01),
			"yaw": snappedf(yaw, 0.1)
		}
	)


static func _walk_circle(layout: Dictionary, x: float, z: float, r: float) -> void:
	layout.walk_areas.append(
		{"shape": "circle", "x": snappedf(x, 0.01), "z": snappedf(z, 0.01), "r": snappedf(r, 0.01)}
	)


static func _walk_rect(
	layout: Dictionary, x: float, z: float, sx: float, sz: float, yaw: float = 0.0
) -> void:
	layout.walk_areas.append(
		{
			"shape": "rect",
			"x": snappedf(x, 0.01),
			"z": snappedf(z, 0.01),
			"sx": snappedf(sx, 0.01),
			"sz": snappedf(sz, 0.01),
			"yaw": snappedf(yaw, 0.1)
		}
	)


static func _island(
	layout: Dictionary, x: float, z: float, r: float, kind: String = "island"
) -> void:
	if kind == "terrace":
		layout.terraces.append(
			{"x": snappedf(x, 0.01), "z": snappedf(z, 0.01), "r": snappedf(r, 0.01), "top": -3.5}
		)
		_walk_circle(layout, x, z, r)
	else:
		layout.islands.append(
			{"x": snappedf(x, 0.01), "z": snappedf(z, 0.01), "r": snappedf(r, 0.01)}
		)
		_walk_circle(layout, x, z, r)


## Adds a straight walkable bridge / ramp segment between two points (world coords).
static func _bridge_segment(
	layout: Dictionary,
	x1: float,
	z1: float,
	x2: float,
	z2: float,
	w: float,
	top: float = 0.05,
	record_walk: bool = true
) -> void:
	var dx := x2 - x1
	var dz := z2 - z1
	var length := sqrt(dx * dx + dz * dz)
	if length < 0.5:
		return
	var cx := (x1 + x2) * 0.5
	var cz := (z1 + z2) * 0.5
	var yaw := rad_to_deg(atan2(-dx, -dz))
	layout.bridges.append(
		{
			"x": snappedf(cx, 0.01),
			"z": snappedf(cz, 0.01),
			"sx": snappedf(w, 0.01),
			"sz": snappedf(length, 0.01),
			"top": top,
			"yaw": snappedf(yaw, 0.1),
			"x1": snappedf(x1, 0.01),
			"z1": snappedf(z1, 0.01),
			"x2": snappedf(x2, 0.01),
			"z2": snappedf(z2, 0.01)
		}
	)
	if record_walk:
		_walk_rect(layout, cx, cz, w, length, yaw)


static func _ramp(
	layout: Dictionary,
	high_x: float,
	high_z: float,
	low_x: float,
	low_z: float,
	width: float,
	rise: float,
	low_y: float = 0.0
) -> void:
	var dx := high_x - low_x
	var dz := high_z - low_z
	var length := sqrt(dx * dx + dz * dz)
	if length < 1.0:
		return
	var cx := (high_x + low_x) * 0.5
	var cz := (high_z + low_z) * 0.5
	var yaw := rad_to_deg(atan2(-dx, -dz))
	layout.ramps.append(
		{
			"x": snappedf(cx, 0.01),
			"z": snappedf(cz, 0.01),
			"sx": snappedf(width, 0.01),
			"len": snappedf(length, 0.01),
			"h": snappedf(rise, 0.01),
			"low_y": snappedf(low_y, 0.01),
			"yaw": snappedf(yaw, 0.1)
		}
	)
	_walk_rect(layout, cx, cz, width, length, yaw)


# ------------------------------------------------------------------ zone creation
static func _zone_cover_populate(
	kind: String, theme: String, _fit: float, _rng: RandomNumberGenerator, obs: Array, plats: Array
) -> Vector3:
	# returns setpiece offset (dx, dz, r) relative to zone centre
	var c_a := 0 if theme in ["dock", "foundry"] else (1 if theme in ["reef", "spire"] else 2)
	var c_b := 1 - c_a if c_a < 1 else 2
	var cont_theme_a: String = ["", "reef", "ice"][c_a] if c_a != 2 else "rust"
	var cont_theme_b: String = ["", "teal", "rust"][c_a] if c_a != 2 else "ice"
	if c_b == 0:
		cont_theme_b = "teal"
	if kind == "street":
		for sx: float in [-1.0, 1.0]:
			obs.append(
				{
					"kind": "container",
					"dx": -7.6,
					"dz": sx * 5.6,
					"yaw": 0.0,
					"color": 0 if sx > 0 else 1,
					"theme": cont_theme_a if sx > 0 else cont_theme_b
				}
			)
			obs.append(
				{
					"kind": "container",
					"dx": 4.8,
					"dz": sx * 5.6,
					"yaw": 0.0,
					"color": 1 if sx > 0 else 0,
					"theme": cont_theme_b if sx > 0 else cont_theme_a
				}
			)
		obs.append({"kind": "barrier", "dx": -5.4, "dz": -1.9, "yaw": 12.0})
		obs.append({"kind": "barrier", "dx": -0.4, "dz": 1.9, "yaw": -9.0})
		obs.append({"kind": "barrier", "dx": 4.6, "dz": -1.8, "yaw": 16.0})
		obs.append({"kind": "barrier", "dx": -8.6, "dz": 2.4, "yaw": -30.0})
		obs.append({"kind": "crate", "dx": -3.0, "dz": 3.2, "yaw": 8.0, "sc": 1.0})
		obs.append({"kind": "crate", "dx": -3.0, "dz": 4.5, "yaw": -6.0, "sc": 0.85})
		obs.append({"kind": "crate", "dx": 1.5, "dz": -3.1, "yaw": -10.0, "sc": 1.0})
		obs.append({"kind": "crate", "dx": 3.2, "dz": -3.3, "yaw": 12.0, "sc": 1.0})
		obs.append({"kind": "crate", "dx": 7.0, "dz": 2.2, "yaw": 20.0, "sc": 1.0})
		obs.append({"kind": "crate", "dx": -5.8, "dz": 2.6, "yaw": -12.0, "sc": 0.9})
		plats.append({"dx": -2.4, "dz": 9.6, "sx": 3.6, "sz": 2.2, "top": 2.9})
		plats.append({"dx": 3.4, "dz": -9.6, "sx": 3.6, "sz": 2.2, "top": 2.9})
		for b: Array in [[-2.0, -3.3], [3.6, 3.2], [8.8, -2.6], [-3.2, -1.2]]:
			obs.append({"kind": "barrel", "dx": b[0], "dz": b[1]})
		return Vector3(-9.6, 0.0, 1.5)
	if kind == "arena":
		obs.append(
			{
				"kind": "container",
				"dx": 0.0,
				"dz": -9.8,
				"yaw": 0.0,
				"color": 0,
				"theme": cont_theme_a
			}
		)
		obs.append(
			{
				"kind": "container",
				"dx": -9.8,
				"dz": 0.0,
				"yaw": 90.0,
				"color": 1,
				"theme": cont_theme_b
			}
		)
		obs.append(
			{
				"kind": "container",
				"dx": 9.8,
				"dz": 0.0,
				"yaw": 90.0,
				"color": 1,
				"theme": cont_theme_b
			}
		)
		for b: Array in [
			[-4.2, -4.2, 45.0], [4.2, -4.2, -45.0], [-4.2, 4.2, -45.0], [4.2, 4.2, 45.0]
		]:
			obs.append({"kind": "barrier", "dx": b[0], "dz": b[1], "yaw": b[2]})
		for c: Array in [
			[-10.8, 5.8, 1.0], [10.8, -5.8, 1.0], [-10.8, -5.8, 1.0], [10.8, 5.8, 1.0]
		]:
			obs.append({"kind": "crate", "dx": c[0], "dz": c[1], "yaw": 8.0, "sc": c[2]})
		plats.append({"dx": -9.8, "dz": 10.6, "sx": 4.0, "sz": 2.4, "top": 2.9})
		plats.append({"dx": 9.8, "dz": -10.6, "sx": 4.0, "sz": 2.4, "top": 2.9})
		for b: Array in [[3.8, 0.0], [-3.8, 0.0], [0.0, -6.6], [0.0, 6.6]]:
			obs.append({"kind": "barrel", "dx": b[0], "dz": b[1]})
		return Vector3(0.0, 0.0, 2.35)
	if kind == "vertical":
		for c: Array in [
			[-8.6, -8.4, 20.0, 0], [8.6, -8.4, -20.0, 1], [-8.6, 8.4, -18.0, 1], [8.6, 8.4, 18.0, 0]
		]:
			obs.append(
				{
					"kind": "container",
					"dx": c[0],
					"dz": c[1],
					"yaw": c[2],
					"color": c[3],
					"theme": cont_theme_a if int(c[3]) == 0 else cont_theme_b
				}
			)
		obs.append({"kind": "barrier", "dx": -3.6, "dz": 3.6, "yaw": 45.0})
		obs.append({"kind": "barrier", "dx": 3.6, "dz": -3.6, "yaw": 45.0})
		obs.append({"kind": "crate", "dx": 0.9, "dz": 9.6, "yaw": 8.0, "sc": 1.0})
		obs.append({"kind": "crate", "dx": -0.9, "dz": -9.6, "yaw": -8.0, "sc": 1.0})
		plats.append({"dx": -2.8, "dz": -11.6, "sx": 4.4, "sz": 2.6, "top": 2.9})
		plats.append({"dx": 2.8, "dz": -11.6, "sx": 4.4, "sz": 2.6, "top": 5.6})
		plats.append({"dx": 10.4, "dz": -1.0, "sx": 2.8, "sz": 4.4, "top": 8.2})
		plats.append({"dx": 2.8, "dz": 11.6, "sx": 4.4, "sz": 2.6, "top": 5.6})
		plats.append({"dx": -2.8, "dz": 11.6, "sx": 4.4, "sz": 2.6, "top": 2.9})
		obs.append({"kind": "barrel", "dx": -3.2, "dz": 0.0})
		obs.append({"kind": "barrel", "dx": 3.2, "dz": 0.0})
		return Vector3(0.0, 0.0, 1.65)
	# stack (classic cover cluster)
	for c: Array in [
		[-8.6, -8.4, 20.0, 0], [8.6, -8.4, -20.0, 1], [-8.6, 8.4, -18.0, 1], [8.6, 8.4, 18.0, 0]
	]:
		obs.append(
			{
				"kind": "container",
				"dx": c[0],
				"dz": c[1],
				"yaw": c[2],
				"color": c[3],
				"theme": cont_theme_a if int(c[3]) == 0 else cont_theme_b
			}
		)
	for b: Array in [[-4.0, -4.0, 45.0], [4.0, -4.0, -45.0], [-4.0, 4.0, -45.0], [4.0, 4.0, 45.0]]:
		obs.append({"kind": "barrier", "dx": b[0], "dz": b[1], "yaw": b[2]})
	for c: Array in [
		[-0.78, -9.3, 8.0, 1.0],
		[0.78, -9.3, -6.0, 1.0],
		[-4.5, 8.7, -8.0, 1.0],
		[4.5, -8.7, 7.0, 1.0],
		[-4.5, -8.7, 14.0, 1.0],
		[4.5, 8.7, -12.0, 1.0]
	]:
		obs.append({"kind": "crate", "dx": c[0], "dz": c[1], "yaw": c[2], "sc": c[3]})
	plats.append({"dx": -10.4, "dz": 0.0, "sx": 3.6, "sz": 2.2, "top": 2.9})
	plats.append({"dx": 10.4, "dz": 0.0, "sx": 3.6, "sz": 2.2, "top": 2.9})
	for b: Array in [[0.0, -6.5], [0.0, 6.5], [-6.8, 0.0], [6.8, 0.0]]:
		obs.append({"kind": "barrel", "dx": b[0], "dz": b[1]})
	return Vector3(0.0, 0.0, 2.35)


static func _add_zone(
	layout: Dictionary,
	zi: int,
	kind: String,
	theme: String,
	planet_id: String,
	rng: RandomNumberGenerator,
	boss: bool
) -> void:
	var cx := -ZONE_OFF if zi == 0 else ZONE_OFF
	var cz := ZONE_OFF if zi == 0 else -ZONE_OFF
	var fit := 0.86 if planet_id == "kepler" else 1.0
	var tmp_obs: Array = []
	var tmp_plats: Array = []
	var sp := _zone_cover_populate(kind, theme, fit, rng, tmp_obs, tmp_plats)
	# commit cover (scale by fit, filter for boss arena clear radius)
	for d: Dictionary in tmp_obs:
		if d.kind == "barrel":
			continue
		var ox := cx + float(d.dx) * fit
		var oz := cz + float(d.dz) * fit
		var dist_c := Vector2(ox - cx, oz - cz).length()
		if boss and dist_c < 13.6:
			continue
		match str(d.kind):
			"container":
				_obs(
					layout,
					"container",
					ox,
					oz,
					6.2 * fit,
					2.5 * fit,
					2.6,
					float(d.yaw),
					{"color": int(d.get("color", 0)), "theme": str(d.get("theme", ""))}
				)
			"barrier":
				_obs(layout, "barrier", ox, oz, 3.2 * fit, 0.55, 1.1, float(d.yaw))
			"crate":
				var sc := float(d.get("sc", 1.0)) * fit
				_obs(layout, "crate", ox, oz, 1.5 * sc, 1.5 * sc, 1.35 * sc, float(d.yaw))
	for p: Dictionary in tmp_plats:
		var px := cx + float(p.dx) * fit
		var pz := cz + float(p.dz) * fit
		if boss and Vector2(px - cx, pz - cz).length() < 9.8:
			continue
		_platform(layout, px, pz, float(p.sx) * fit, float(p.sz) * fit, float(p.top))
	# setpiece
	var spx := cx + sp.x
	var spz := cz + sp.y
	var spr := float(sp.z) * fit
	var sph := 3.0
	if boss:
		spx = cx - 10.0
		spz = cz
		spr = 1.75
		sph = 2.8
	_obs(
		layout,
		"setpiece",
		spx,
		spz,
		spr * 2.0,
		spr * 2.0,
		sph,
		0.0,
		{"r": spr, "theme": theme, "nav_block": true}
	)
	# zone bounds
	var x0 := cx - ZONE_HALF
	var x1 := cx + ZONE_HALF
	var z0 := cz - ZONE_HALF
	var z1 := cz + ZONE_HALF
	var info: Array = ZONE_INFO[theme]
	var z := {
		"id": zi,
		"name": str(info[0]),
		"sub": str(info[1]),
		"theme": theme,
		"setpiece": theme,
		"kind": kind,
		"cx": snappedf(cx, 0.01),
		"cz": snappedf(cz, 0.01),
		"setpiece_x": snappedf(spx, 0.01),
		"setpiece_z": snappedf(spz, 0.01),
		"setpiece_r": snappedf(spr, 0.01),
		"x0": x0,
		"z0": z0,
		"x1": x1,
		"z1": z1,
	}
	# spawn: first free candidate in the zone (inside island radius for atoll zones)
	var offs: Array = [
		Vector2(0, 11.0),
		Vector2(0, -11.0),
		Vector2(11.0, 0),
		Vector2(-11.0, 0),
		Vector2(7.0, 8.5),
		Vector2(-7.0, -8.5),
		Vector2(7.0, -8.5),
		Vector2(-7.0, 8.5)
	]
	var spawn_ok := false
	var sxp := cx
	var szp := cz + 11.0
	for off: Vector2 in offs:
		var tx := cx + off.x * fit
		var tz := cz + off.y * fit
		if tx < x0 + 0.8 or tx > x1 - 0.8 or tz < z0 + 0.8 or tz > z1 - 0.8:
			continue
		if not zone_free(layout, x0, z0, x1, z1, tx, tz, 1.0):
			continue
		if planet_id == "kepler" and Vector2(tx - cx, tz - cz).length() > 13.2:
			continue
		sxp = tx
		szp = tz
		spawn_ok = true
		break
	if not spawn_ok:
		# relax island radius slightly
		sxp = cx
		szp = cz + 10.0 * fit
	var syaw := rad_to_deg(atan2(-(cx - sxp), -(cz - szp)))
	z["spawn_x"] = snappedf(sxp, 0.01)
	z["spawn_z"] = snappedf(szp, 0.01)
	z["spawn_yaw"] = snappedf(syaw, 0.1)
	# gates: 8 entry points inside the zone edge (circle for atoll islands)
	z["gate_start"] = layout.gates.size()
	var n_placed := 0
	for gi in GATE_COUNT:
		var gx := cx
		var gz := cz
		var placed := false
		for attempt in 6:
			if planet_id == "kepler":
				var ang := TAU * float(gi) / float(GATE_COUNT) + 0.28 + rng.randf() * 0.12 - 0.06
				var rr := 13.2 - float(attempt) * 1.1
				gx = cx + cos(ang) * rr
				gz = cz + sin(ang) * rr
			else:
				var inset := 1.8 + float(attempt) * 1.1
				match gi:
					0:
						gx = cx - 5.0
						gz = z0 + inset
					1:
						gx = cx + 5.0
						gz = z0 + inset
					2:
						gx = cx - 5.0
						gz = z1 - inset
					3:
						gx = cx + 5.0
						gz = z1 - inset
					4:
						gx = x0 + inset
						gz = cz - 5.0
					5:
						gx = x0 + inset
						gz = cz + 5.0
					6:
						gx = x1 - inset
						gz = cz - 5.0
					_:
						gx = x1 - inset
						gz = cz + 5.0
			if gx < x0 + 0.7 or gx > x1 - 0.7 or gz < z0 + 0.7 or gz > z1 - 0.7:
				continue
			if zone_free(layout, x0, z0, x1, z1, gx, gz, 0.85):
				placed = true
				break
		if placed:
			var gyaw := rad_to_deg(atan2(-(cx - gx), -(cz - gz)))
			layout.gates.append(
				{
					"id": layout.gates.size(),
					"x": snappedf(gx, 0.01),
					"z": snappedf(gz, 0.01),
					"yaw": snappedf(gyaw, 0.1),
					"zone": zi
				}
			)
			n_placed += 1
	z["gate_count"] = n_placed
	layout.zones.append(z)
	# zone barrels
	for d: Dictionary in tmp_obs:
		if str(d.kind) == "barrel":
			var bx := cx + float(d.dx) * fit
			var bz := cz + float(d.dz) * fit
			if Vector2(bx - cx, bz - cz).length() > 12.6:
				continue
			if boss and Vector2(bx - cx, bz - cz).length() < 9.8:
				continue
			if (
				not _blocked(layout.obstacles, bx, bz, 0.8)
				and bx > x0 + 0.6
				and bx < x1 - 0.6
				and bz > z0 + 0.6
				and bz < z1 - 0.6
			):
				layout.barrels.append(Vector2(snappedf(bx, 0.1), snappedf(bz, 0.1)))


static func zone_free(
	layout: Dictionary, x0: float, z0: float, x1: float, z1: float, x: float, z: float, pad: float
) -> bool:
	if x < -HALF + 1.5 or x > HALF - 1.5 or z < -HALF + 1.5 or z > HALF - 1.5:
		return false
	if x < x0 + pad or x > x1 - pad or z < z0 + pad or z > z1 - pad:
		return false
	if _blocked(layout.obstacles, x, z, pad):
		return false
	for r: Dictionary in layout.relays:
		if Vector2(x - float(r.x), z - float(r.z)).length() < pad + 1.0:
			return false
	return true


# ------------------------------------------------------------------ ARC-9 (Drowned Megablock)
static func _gen_arc9(layout: Dictionary, rng: RandomNumberGenerator) -> void:
	layout.ground_mode = "full"
	layout.player_theme_water = Color(0.04, 0.1, 0.15)
	var facades := 4
	# edge canal(s): one vertical along x = side*53, optional horizontal along z = -side*53
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var canals: Array = []
	canals.append({"x": side * 53.0, "z": 0.0, "sx": 10.0, "sz": 104.0})
	if rng.randf() < 0.75:
		canals.append({"x": 0.0, "z": -side * 53.0, "sx": 104.0, "sz": 10.0})
	layout.canals = canals
	for c: Dictionary in canals:
		if float(c.sx) > float(c.sz):
			for bx: float in [-32.0, -10.0, 12.0, 34.0]:
				if absf(bx - float(c.x)) > 8.0:
					layout.canal_bridges.append(
						{
							"x": bx + rng.randf_range(-2.0, 2.0),
							"z": float(c.z),
							"sx": 4.0,
							"sz": 11.0,
							"top": 0.05,
							"yaw": 0.0
						}
					)
		else:
			for bz: float in [-32.0, -10.0, 12.0, 34.0]:
				if absf(bz - float(c.z)) > 8.0:
					layout.canal_bridges.append(
						{
							"x": float(c.x),
							"z": bz + rng.randf_range(-2.0, 2.0),
							"sx": 11.0,
							"sz": 4.0,
							"top": 0.05,
							"yaw": 0.0
						}
					)
	# grid blocks centres [-38, -13, 13, 38]
	var centres: Array = [-38.0, -13.0, 13.0, 38.0]
	layout.gaps = [-25.5, 0.0, 25.5]
	var blocks: Array = []
	for gx: float in centres:
		for gz: float in centres:
			blocks.append(Vector2(gx, gz))
	layout.blocks = blocks
	for b: Vector2 in blocks:
		# skip plaza, zones, canal strips
		var bx := b.x + rng.randf_range(-1.0, 1.0)
		var bz := b.y + rng.randf_range(-1.0, 1.0)
		if Vector2(bx, bz).length() < 19.0:
			continue
		var skip := false
		for z: Dictionary in layout.zones:
			if (
				bx > float(z.x0) - 0.5
				and bx < float(z.x1) + 0.5
				and bz > float(z.z0) - 0.5
				and bz < float(z.z1) + 0.5
			):
				skip = true
		for c2: Dictionary in canals:
			if (
				absf(bx - float(c2.x)) < float(c2.sx) * 0.5 + 7.5
				and absf(bz - float(c2.z)) < float(c2.sz) * 0.5 + 7.5
			):
				skip = true
		if skip:
			continue
		if rng.randf() < 0.08:
			continue
		# main building
		var sx := rng.randf_range(10.5, 14.5)
		var sz := rng.randf_range(9.5, 13.5)
		var h := rng.randf_range(11.0, 24.0)
		if rng.randf() < 0.25:
			h = rng.randf_range(20.0, 30.0)
		var facade := rng.randi_range(0, facades - 1)
		if _blocked(layout.obstacles, bx, bz, 0.6):
			continue
		if not _add_building(layout, bx, bz, sx, sz, h, facade):
			continue
		# annex
		if rng.randf() < 0.65:
			var side_a := 1.0 if rng.randf() < 0.5 else -1.0
			var ax := bx + side_a * (sx * 0.5 + 2.3)
			var az := bz + rng.randf_range(-2.5, 2.5)
			if (
				absf(ax - b.x) < 8.2
				and absf(az - b.y) < 8.2
				and Vector2(ax, az).length() > 19.0
				and not _in_any_zone(layout, ax, az, 1.5)
				and not _in_canal(layout, ax, az, 2.0)
			):
				if not _blocked(layout.obstacles, ax, az, 1.0):
					_add_building(
						layout,
						ax,
						az,
						4.2,
						4.6,
						rng.randf_range(5.5, 9.5),
						rng.randi_range(0, facades - 1)
					)
	# overpasses: 2 elevated decks across road gaps with ramps and data cores
	var overpass_a := Vector2(-25.5, -38.0)
	var overpass_b := Vector2(25.5, 38.0)
	for oi in 2:
		var op: Vector2 = overpass_a if oi == 0 else overpass_b
		var deck_top := 4.2
		_platform(layout, op.x, op.y, 11.0, 3.2, deck_top)
		# ramp along the road toward the deck (low end farther from centre)
		var zdir := -1.0 if oi == 0 else 1.0
		var ramp_low_z := op.y + zdir * 6.2
		var ramp_high_z := op.y + zdir * 1.6
		_ramp(layout, op.x, ramp_high_z, op.x, ramp_low_z, 3.2, deck_top)
		# pillars at road edges
		for sx_p: float in [-5.2, 5.2]:
			_obs(layout, "pillar", op.x + sx_p, op.y, 0.45, 0.45, deck_top - 0.2)
		layout.pois.append(
			{
				"kind": "core",
				"x": snappedf(op.x, 0.01),
				"z": snappedf(op.y, 0.01),
				"y": deck_top + 1.0,
				"taken": false
			}
		)
	# orbital elevator base pillar registered before relays so placement never picks it
	_obs(layout, "pillar", 53.0, 53.0, 8.0, 8.0, 10.0, 0.0, {"nav_block": true})
	# relays on road lines
	var relay_cands: Array = [
		Vector2(-25.5, 9.0),
		Vector2(25.5, -9.0),
		Vector2(0.0, 27.0),
		Vector2(0.0, -27.0),
		Vector2(-12.0, 25.5),
		Vector2(12.0, -25.5)
	]
	_place_relays(layout, relay_cands, rng, 3)
	# lamps along road lines
	var lamp_cands: Array = []
	for gx: float in [-25.5, 0.0, 25.5]:
		for gz: float in [-25.5, 0.0, 25.5]:
			if absf(gx) + absf(gz) > 30.0:
				lamp_cands.append(
					Vector2(gx + rng.randf_range(-1.5, 1.5), gz + rng.randf_range(-1.5, 1.5))
				)
			elif Vector2(gx, gz).length() > 22.0:
				lamp_cands.append(Vector2(gx, gz))
	_place_lamps(layout, lamp_cands, 12, rng)
	_place_wall_lights(layout)
	_scatter_barrels_props(layout, rng, 12, 26)
	# skyline towers outside the wall (3×3 around the district, skipping the canal edges)
	for i in 16:
		var ang := TAU * float(i) / 16.0 + rng.randf_range(-0.12, 0.12)
		var rad := rng.randf_range(76.0, 94.0)
		layout.skyline.append(
			{
				"x": cos(ang) * rad,
				"z": sin(ang) * rad,
				"sx": rng.randf_range(10.0, 17.0),
				"sz": rng.randf_range(10.0, 17.0),
				"h": rng.randf_range(34.0, 86.0),
				"facade": rng.randi_range(0, facades - 1)
			}
		)
	# landmarks: tall orbital elevator spire + crane silhouettes
	layout.landmark.append(
		{"module": "Landmark", "x": 53.0, "z": 53.0, "y": 0.0, "scale": 1.0, "yaw": 0.0}
	)
	layout.holo_spots = [[Vector3(0.0, 6.4, 0.0), 0.0], [Vector3(-10.0, 5.2, 18.0), 0.32]]
	layout.nature = {"type": "squall", "interval": 40.0, "duration": 8.0, "wind": 2.0}
	layout.rescue_y = -3.0


static func _add_building(
	layout: Dictionary, x: float, z: float, sx: float, sz: float, h: float, facade: int
) -> bool:
	# keep zone gates / spawn points clear so entries stay open
	for g: Dictionary in layout.gates:
		if absf(float(g.x) - x) < sx * 0.5 + 2.2 and absf(float(g.z) - z) < sz * 0.5 + 2.2:
			return false
	for zz: Dictionary in layout.zones:
		if (
			absf(float(zz.spawn_x) - x) < sx * 0.5 + 2.0
			and absf(float(zz.spawn_z) - z) < sz * 0.5 + 2.0
		):
			return false
	_obs(layout, "building", x, z, sx, sz, h, 0.0, {"facade": facade, "nav_block": true})
	return true


static func _in_any_zone(layout: Dictionary, x: float, z: float, pad: float = 0.0) -> bool:
	for zz: Dictionary in layout.zones:
		if (
			x > float(zz.x0) - pad
			and x < float(zz.x1) + pad
			and z > float(zz.z0) - pad
			and z < float(zz.z1) + pad
		):
			return true
	return false


static func _in_canal(layout: Dictionary, x: float, z: float, pad: float = 0.0) -> bool:
	for c: Dictionary in layout.get("canals", []):
		if (
			absf(x - float(c.x)) < float(c.sx) * 0.5 + pad
			and absf(z - float(c.z)) < float(c.sz) * 0.5 + pad
		):
			return true
	return false


# ------------------------------------------------------------------ KEPLER-442b (Tidal Atolls)
static func _gen_kepler(layout: Dictionary, rng: RandomNumberGenerator) -> void:
	layout.ground_mode = "islands"
	var isl: Array = []
	var z0c := Vector2(-ZONE_OFF, ZONE_OFF)
	var z1c := Vector2(ZONE_OFF, -ZONE_OFF)
	isl.append({"x": 0.0, "z": 0.0, "r": 11.5, "kind": "hub"})
	isl.append({"x": z0c.x, "z": z0c.y, "r": 17.0, "kind": "zone0"})
	isl.append({"x": z1c.x, "z": z1c.y, "r": 17.0, "kind": "zone1"})
	# small islands: deterministic ring slots kept clear of the two zone islands
	var base_angles: Array = [0.0, 60.0, 90.0, 180.0, 270.0, 30.0, 120.0, 210.0, 300.0]
	for bi in base_angles.size():
		if isl.size() >= 8:
			break
		var ang := deg_to_rad(float(base_angles[bi]) + rng.randf_range(-9.0, 9.0))
		var rad := rng.randf_range(37.0, 43.0)
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		if absf(x) > HALF - 8.0 or absf(z) > HALF - 8.0:
			continue
		var r := rng.randf_range(6.4, 8.8)
		var ok := true
		for o: Dictionary in isl:
			var d := Vector2(x - float(o.x), z - float(o.z)).length()
			if d < r + float(o.r) + 4.5:
				ok = false
				break
		if ok:
			isl.append({"x": x, "z": z, "r": r, "kind": "small"})
	for bi2 in 4:
		if isl.size() >= 8:
			break
		var ang2 := deg_to_rad(90.0 * float(bi2))
		var x2 := cos(ang2) * 40.0
		var z2 := sin(ang2) * 40.0
		var ok2 := true
		for o2: Dictionary in isl:
			if Vector2(x2 - float(o2.x), z2 - float(o2.z)).length() < 6.0 + float(o2.r) + 4.0:
				ok2 = false
				break
		if ok2:
			isl.append({"x": x2, "z": z2, "r": 6.0, "kind": "small"})
	# terraces: shoals beside each zone island (flooded at high tide), connected by ramps
	var terraces_added := 0
	for zi in 2:
		var big: Dictionary = isl[1 + zi]
		var out0 := Vector2(float(big.x), float(big.z)).normalized()
		for t_side: float in [0.0, -0.4, 0.4, -0.72, 0.72]:
			if terraces_added >= 2:
				break
			if zi == 1 and terraces_added >= 2:
				break
			# outward away from centre (radial first so the shoal always fits inside the district)
			var outward := out0.rotated(t_side)
			var tr := 6.4
			var tc := Vector2(float(big.x), float(big.z)) + outward * (float(big.r) + tr - 1.4)
			if absf(tc.x) > HALF - tr - 1.5 or absf(tc.y) > HALF - tr - 1.5:
				continue
			var ok2 := true
			for o2: Dictionary in isl:
				if o2 == big:
					continue
				if tc.distance_to(Vector2(float(o2.x), float(o2.z))) < tr + float(o2.r) + 2.0:
					ok2 = false
					break
			if not ok2:
				continue
			for tp: Dictionary in layout.terraces:
				if tc.distance_to(Vector2(float(tp.x), float(tp.z))) < tr * 2.0 + 1.5:
					ok2 = false
					break
			if not ok2:
				continue
			layout.terraces.append(
				{"x": snappedf(tc.x, 0.01), "z": snappedf(tc.y, 0.01), "r": tr, "top": -3.5}
			)
			_walk_circle(layout, tc.x, tc.y, tr)
			# ramp: high end on the island, low end on the terrace (low_y = terrace top -3.5)
			var high := Vector2(float(big.x), float(big.z)) + outward * (float(big.r) - 2.6)
			var low := tc + outward * (-2.0)
			_ramp(layout, high.x, high.y, low.x, low.y, 3.0, 3.5, -3.5)
			terraces_added += 1
	# optional third terrace on zone 0 (side shoal) when it fits
	if terraces_added >= 2:
		var big0: Dictionary = isl[1]
		var out00 := Vector2(float(big0.x), float(big0.z)).normalized()
		for t_side2: float in [-0.62, 0.62]:
			if terraces_added >= 3:
				break
			var outward2 := out00.rotated(t_side2)
			var tr2 := 6.4
			var tc2 := (
				Vector2(float(big0.x), float(big0.z)) + outward2 * (float(big0.r) + tr2 - 1.4)
			)
			if absf(tc2.x) > HALF - tr2 - 1.5 or absf(tc2.y) > HALF - tr2 - 1.5:
				continue
			var ok3 := true
			for o3: Dictionary in isl:
				if o3 == big0:
					continue
				if tc2.distance_to(Vector2(float(o3.x), float(o3.z))) < tr2 + float(o3.r) + 2.0:
					ok3 = false
					break
			if not ok3:
				continue
			for tp2: Dictionary in layout.terraces:
				if tc2.distance_to(Vector2(float(tp2.x), float(tp2.z))) < tr2 * 2.0 + 1.5:
					ok3 = false
					break
			if not ok3:
				continue
			layout.terraces.append(
				{"x": snappedf(tc2.x, 0.01), "z": snappedf(tc2.y, 0.01), "r": tr2, "top": -3.5}
			)
			_walk_circle(layout, tc2.x, tc2.y, tr2)
			var high2 := Vector2(float(big0.x), float(big0.z)) + outward2 * (float(big0.r) - 2.6)
			var low2 := tc2 + outward2 * (-2.0)
			_ramp(layout, high2.x, high2.y, low2.x, low2.y, 3.0, 3.5, -3.5)
			terraces_added += 1
	# bridges: MST over all islands + 1–2 extra loops
	var edges: Array = []
	for i in isl.size():
		for j in range(i + 1, isl.size()):
			edges.append(
				[
					Vector2(float(isl[i].x), float(isl[i].z)).distance_to(
						Vector2(float(isl[j].x), float(isl[j].z))
					),
					i,
					j
				]
			)
	edges.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var parent: Array[int] = []
	for i in isl.size():
		parent.append(i)
	var mst: Array = []
	var extra: Array = []
	for e: Array in edges:
		var a := _uf_find(parent, int(e[1]))
		var b := _uf_find(parent, int(e[2]))
		if a != b:
			parent[a] = b
			mst.append(e)
		elif extra.size() < 2 and float(e[0]) < 36.0 and rng.randf() < 0.35:
			extra.append(e)
	for e2: Array in mst + extra:
		var ia: Dictionary = isl[int(e2[1])]
		var ib: Dictionary = isl[int(e2[2])]
		var pa := Vector2(float(ia.x), float(ia.z))
		var pb := Vector2(float(ib.x), float(ib.z))
		var dir := (pb - pa).normalized()
		var s := pa + dir * (float(ia.r) - 0.8)
		var e := pb - dir * (float(ib.r) - 0.8)
		if s.distance_to(e) > 1.2:
			_bridge_segment(layout, s.x, s.y, e.x, e.y, 3.6, 0.05, true)
		else:
			_bridge_segment(layout, pa.x, pa.y, pb.x, pb.y, 3.6, 0.05, true)
	# register islands for visuals/collision/walk
	for o3: Dictionary in isl:
		layout.islands.append(
			{
				"x": snappedf(float(o3.x), 0.01),
				"z": snappedf(float(o3.z), 0.01),
				"r": snappedf(float(o3.r), 0.01)
			}
		)
		_walk_circle(layout, float(o3.x), float(o3.z), float(o3.r))
	# landmark crystal spire on the hub (visual + pillar collider)
	layout.landmark.append(
		{"module": "Landmark", "x": 0.0, "z": 0.0, "y": 0.0, "scale": 1.0, "yaw": 0.0}
	)
	layout.landmark.append(
		{"module": "SkyRing", "x": 0.0, "z": 0.0, "y": 72.0, "scale": 1.0, "yaw": 0.15}
	)
	_obs(layout, "pillar", 0.0, 0.0, 4.0, 4.0, 10.0, 0.0, {"nav_block": true})
	# relays and data cores on 5 distinct small islands
	var smalls: Array = []
	for i2 in range(3, isl.size()):
		smalls.append(isl[i2])
	shuffle_det(smalls, rng)
	for i3 in mini(3, smalls.size()):
		var si: Dictionary = smalls[i3]
		layout.relays.append({"x": snappedf(float(si.x), 0.01), "z": snappedf(float(si.z), 0.01)})
	for i4 in range(3, mini(5, smalls.size())):
		var si2: Dictionary = smalls[i4]
		layout.pois.append(
			{
				"kind": "core",
				"x": snappedf(float(si2.x), 0.01),
				"z": snappedf(float(si2.z), 0.01),
				"y": 1.2,
				"taken": false
			}
		)
	# fill missing POIs on remaining islands (offset search so zone set pieces never block them)
	var pi := 0
	var guard_p := 0
	while layout.pois.size() < 2 and guard_p < 90:
		guard_p += 1
		var ci: Dictionary = isl[pi % isl.size()]
		pi += 7
		var isl_r := float(ci.r)
		for k_off in 14:
			var ang_off := rng.randf() * TAU
			var rr := 0.0 if k_off == 0 else rng.randf_range(5.0, maxf(isl_r - 3.4, 5.2))
			var px := float(ci.x) + cos(ang_off) * rr
			var pz := float(ci.z) + sin(ang_off) * rr
			if absf(px) > HALF - 2.5 or absf(pz) > HALF - 2.5:
				continue
			if _blocked(layout.obstacles, px, pz, 1.4) or _near_relay(layout, px, pz, 3.2):
				continue
			var near_poi := false
			for ep: Dictionary in layout.pois:
				if Vector2(px - float(ep.x), pz - float(ep.z)).length() < 5.0:
					near_poi = true
					break
			if near_poi:
				continue
			layout.pois.append(
				{
					"kind": "core",
					"x": snappedf(px, 0.01),
					"z": snappedf(pz, 0.01),
					"y": 1.2,
					"taken": false
				}
			)
			break
	if layout.pois.size() < 2:
		# absolute fallback: fixed ring positions on the hub island (always free of set pieces)
		for fb: Vector2 in [Vector2(7.5, 3.0), Vector2(-7.5, -3.0), Vector2(3.0, -7.5)]:
			if layout.pois.size() >= 2:
				break
			if _blocked(layout.obstacles, fb.x, fb.y, 1.2) or _near_relay(layout, fb.x, fb.y, 3.0):
				continue
			layout.pois.append(
				{
					"kind": "core",
					"x": snappedf(fb.x, 0.01),
					"z": snappedf(fb.y, 0.01),
					"y": 1.2,
					"taken": false
				}
			)
	# lamps & lights on islands
	var lamp_cands2: Array = [Vector2(0, 7.0), Vector2(7, 0), Vector2(-7, 0), Vector2(0, -7)]
	for i5 in range(1, isl.size()):
		var o4: Dictionary = isl[i5]
		lamp_cands2.append(Vector2(float(o4.x) + 4.0, float(o4.z) + 3.0))
		lamp_cands2.append(Vector2(float(o4.x) - 4.0, float(o4.z) - 3.0))
	_place_lamps(layout, lamp_cands2, 12, rng)
	_place_wall_lights(layout)
	_scatter_barrels_props(layout, rng, 14, 24)
	for i6 in 8:
		var ang2 := TAU * float(i6) / 8.0 + rng.randf_range(-0.2, 0.2)
		var rad2 := rng.randf_range(80.0, 96.0)
		layout.skyline.append(
			{
				"x": cos(ang2) * rad2,
				"z": sin(ang2) * rad2,
				"sx": rng.randf_range(8.0, 15.0),
				"sz": rng.randf_range(8.0, 15.0),
				"h": rng.randf_range(22.0, 52.0),
				"facade": rng.randi_range(0, 3)
			}
		)
	layout.holo_spots = [[Vector3(0.0, 5.0, 25.5), 0.0], [Vector3(28.0, 5.2, 0.0), 0.4]]
	layout.nature = {
		"type": "tide",
		"low": 12.0,
		"high": 14.0,
		"water_low": -4.4,
		"water_high": -0.35,
		"damage": 15.0,
		"radius": 60.0
	}
	layout.rescue_y = -6.2
	layout.safe_points = _collect_safe_points(layout)


static func _uf_find(parent: Array[int], a: int) -> int:
	var x := a
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


static func shuffle_det(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _near_relay(layout: Dictionary, x: float, z: float, dist: float) -> bool:
	for r: Dictionary in layout.relays:
		if Vector2(x - float(r.x), z - float(r.z)).length() < dist:
			return true
	return false


static func _collect_safe_points(layout: Dictionary) -> Array:
	var out: Array = []
	var obs: Array = layout.get("obstacles", [])
	for z: Dictionary in layout.zones:
		var x := float(z.spawn_x)
		var zz := float(z.spawn_z)
		if not _blocked(obs, x, zz, 1.0):
			out.append([x, zz])
	for i: Dictionary in layout.islands:
		var ix := float(i.x)
		var iz := float(i.z)
		if _blocked(obs, ix, iz, 1.2):
			ix += float(i.r) * 0.55
		if not _blocked(obs, ix, iz, 1.0):
			out.append([ix, iz])
	for p: Dictionary in layout.plates:
		for k in 5:
			var ang := TAU * float(k) / 5.0
			var px := float(p.x) + cos(ang) * float(p.sx) * 0.3
			var pz := float(p.z) + sin(ang) * float(p.sz) * 0.3
			if not _blocked(obs, px, pz, 1.0) and _walkable_point(layout, px, pz):
				out.append([px, pz])
				break
	if out.is_empty():
		out.append([float(layout.player_spawn.x), float(layout.player_spawn.y)])
	return out


# ------------------------------------------------------------------ VESTA-9 (Glacial Rifts)
static func _rift_blocked(ax: Array, x: float, z: float) -> bool:
	if ax.size() < 22:
		return false
	var xa := (
		float(ax[0])
		+ float(ax[1]) * sin(float(ax[2]) * z + float(ax[3]))
		+ float(ax[4]) * sin(float(ax[5]) * z + float(ax[6]))
	)
	if absf(x - xa) < float(ax[7]):
		return true
	var zb := (
		float(ax[8])
		+ float(ax[9]) * sin(float(ax[10]) * x + float(ax[11]))
		+ float(ax[12]) * sin(float(ax[13]) * x + float(ax[14]))
	)
	if absf(z - zb) < float(ax[15]):
		return true
	var cx0 := float(ax[16])
	var cz0 := float(ax[17])
	var ux := float(ax[18])
	var uz := float(ax[19])
	var clen := float(ax[20])
	var t := clampf((x - cx0) * ux + (z - cz0) * uz, 0.0, clen)
	var dd := Vector2(x - (cx0 + ux * t), z - (cz0 + uz * t)).length()
	return dd < float(ax[21]) and t > 0.5 and t < clen - 0.5


static func _gen_vesta(layout: Dictionary, rng: RandomNumberGenerator) -> void:
	layout.ground_mode = "plates"
	# rift curves (two meanders + one branch), avoiding the two zone rectangles by protection
	var xa0 := rng.randf_range(-6.0, 6.0)
	var a1 := rng.randf_range(4.5, 7.5)
	var a2 := rng.randf_range(0.045, 0.07)
	var a3 := rng.randf_range(0.0, TAU)
	var a4 := rng.randf_range(0.8, 2.2)
	var a5 := rng.randf_range(0.13, 0.2)
	var a6 := rng.randf_range(0.0, TAU)
	var wa := rng.randf_range(4.2, 5.2)
	var zb0 := rng.randf_range(-6.0, 6.0)
	var b1 := rng.randf_range(4.5, 7.5)
	var b2 := rng.randf_range(0.045, 0.07)
	var b3 := rng.randf_range(0.0, TAU)
	var b4 := rng.randf_range(0.8, 2.2)
	var b5 := rng.randf_range(0.13, 0.2)
	var b6 := rng.randf_range(0.0, TAU)
	var wb := rng.randf_range(4.2, 5.2)
	var ca := rng.randf_range(0.0, TAU)
	var cux := cos(ca)
	var cuz := sin(ca)
	var clen := rng.randf_range(18.0, 28.0)
	var cw := rng.randf_range(3.6, 4.6)
	# branch starts on the vertical rift around z=0
	var cbx := a1 * sin(a3) + a4 * sin(a6) + xa0
	var cbez := a1 * sin(a3 * 0.0) + a4 * sin(0.0)
	var cstart := Vector2(cbx, cbez)
	var ax: Array = [
		xa0,
		a1,
		a2,
		a3,
		a4,
		a5,
		a6,
		wa,
		zb0,
		b1,
		b2,
		b3,
		b4,
		b5,
		b6,
		wb,
		cstart.x,
		cstart.y,
		cux,
		cuz,
		clen,
		cw
	]
	var cells_n := 12
	var cell := 10.0
	var zone_rects: Array = []
	for z: Dictionary in layout.zones:
		zone_rects.append(Rect2(float(z.x0) - 1.5, float(z.z0) - 1.5, 32.0, 32.0))
	var solid: Array = []
	for j in cells_n:
		var row: Array = []
		for i in cells_n:
			var wx := -HALF + (float(i) + 0.5) * cell
			var wz := -HALF + (float(j) + 0.5) * cell
			var protected := false
			for r: Rect2 in zone_rects:
				if r.has_point(Vector2(wx, wz)):
					protected = true
					break
			row.append(protected or not _rift_blocked(ax, wx, wz))
		solid.append(row)
	# connect all solid components with 1-cell wide ice bridges (auto-bridging guarantee)
	for _pass in 24:
		var comp := _flood_components(solid, cells_n)
		var comps := {}
		for j in cells_n:
			for i in cells_n:
				if bool(solid[j][i]):
					comps[int(comp[j][i])] = true
		if comps.size() <= 1:
			break
		# find closest solid cell pair in different components
		var best_a := Vector2i(-1, -1)
		var best_b := Vector2i(-1, -1)
		var best_d := 1.0e9
		for j1 in cells_n:
			for i1 in cells_n:
				if not bool(solid[j1][i1]):
					continue
				for j2 in cells_n:
					for i2 in cells_n:
						if not bool(solid[j2][i2]) or int(comp[j1][i1]) == int(comp[j2][i2]):
							continue
						var dd := absi(i1 - i2) + absi(j1 - j2)
						if dd < best_d:
							best_d = float(dd)
							best_a = Vector2i(i1, j1)
							best_b = Vector2i(i2, j2)
		if best_a.x < 0 or best_b.x < 0:
			break
		# carve a 1-cell corridor between them (horizontal first then vertical)
		var cur := best_a
		layout.bridge_cells.append({"i": cur.x, "j": cur.y})
		while cur.x != best_b.x:
			cur.x += signi(best_b.x - cur.x)
			solid[cur.y][cur.x] = true
			layout.bridge_cells.append({"i": cur.x, "j": cur.y})
		while cur.y != best_b.y:
			cur.y += signi(best_b.y - cur.y)
			solid[cur.y][cur.x] = true
			layout.bridge_cells.append({"i": cur.x, "j": cur.y})
	layout.rift_cfg = ax
	# plates from solid cell row runs
	for j in cells_n:
		var run := -1
		for i in cells_n + 1:
			var on := i < cells_n and bool(solid[j][i])
			if on and run < 0:
				run = i
			elif not on and run >= 0:
				var x := -HALF + (float(run) + float(i)) * 0.5 * cell
				var sx := float(i - run) * cell
				var z := -HALF + (float(j) + 0.5) * cell
				layout.plates.append(
					{
						"x": snappedf(x, 0.01),
						"z": snappedf(z, 0.01),
						"sx": sx,
						"sz": cell,
						"top": 0.0
					}
				)
				_walk_rect(layout, x, z, sx, cell)
				run = -1
	for j in cells_n:
		var run2 := -1
		for i in cells_n + 1:
			var on2 := i < cells_n and not bool(solid[j][i])
			if on2 and run2 < 0:
				run2 = i
			elif not on2 and run2 >= 0:
				var x2 := -HALF + (float(run2) + float(i)) * 0.5 * cell
				var sx2 := float(i - run2) * cell
				var z2 := -HALF + (float(j) + 0.5) * cell
				layout.rift_strips.append({"x": x2, "z": z2, "sx": sx2, "sz": cell})
				run2 = -1
	# POIs in rift dead-ends (solid cells adjacent to a rift cell, not in any zone)
	var dead_ends: Array = []
	for j in cells_n:
		for i in cells_n:
			if not bool(solid[j][i]):
				continue
			var wx := -HALF + (float(i) + 0.5) * cell
			var wz := -HALF + (float(j) + 0.5) * cell
			if _in_any_zone(layout, wx, wz, 2.5):
				continue
			var near_rift := false
			for dj: int in [-1, 0, 1]:
				for di: int in [-1, 0, 1]:
					var ni := i + di
					var nj := j + dj
					if (
						ni >= 0
						and ni < cells_n
						and nj >= 0
						and nj < cells_n
						and not bool(solid[nj][ni])
					):
						near_rift = true
			if near_rift and not _blocked(layout.obstacles, wx, wz, 2.0):
				dead_ends.append(
					Vector2(wx + rng.randf_range(-1.5, 1.5), wz + rng.randf_range(-1.5, 1.5))
				)
	shuffle_det(dead_ends, rng)
	for i_p in mini(2, dead_ends.size()):
		var dp: Vector2 = dead_ends[i_p]
		layout.pois.append(
			{
				"kind": "core",
				"x": snappedf(dp.x, 0.01),
				"z": snappedf(dp.y, 0.01),
				"y": 1.2,
				"taken": false
			}
		)
	# fallback: scan plate cells for free walkable spots (keep off obstacles / relays / other POIs)
	var scan_j := 0
	while layout.pois.size() < 2 and scan_j < 14:
		for scan_i in 14:
			if layout.pois.size() >= 2:
				break
			var sx0 := -HALF + 5.0 + float(scan_i) * 3.8
			var sz0 := -HALF + 5.0 + float(scan_j) * 3.8
			if not _walkable_point(layout, sx0, sz0):
				continue
			if _blocked(layout.obstacles, sx0, sz0, 1.5) or _near_relay(layout, sx0, sz0, 3.5):
				continue
			var near_p := false
			for ep2: Dictionary in layout.pois:
				if Vector2(sx0 - float(ep2.x), sz0 - float(ep2.z)).length() < 5.0:
					near_p = true
					break
			if near_p:
				continue
			layout.pois.append(
				{
					"kind": "core",
					"x": snappedf(sx0, 0.01),
					"z": snappedf(sz0, 0.01),
					"y": 1.2,
					"taken": false
				}
			)
		scan_j += 1
	# landmark reactor pillar collider registered before relays so placement never picks it
	_obs(layout, "pillar", -53.0, -53.0, 7.0, 7.0, 10.0, 0.0, {"nav_block": true})
	# relays on free solid cells away from zones
	var relay_cands: Array = [
		Vector2(0, 25),
		Vector2(25, 0),
		Vector2(0, -25),
		Vector2(-25, 0),
		Vector2(22, 22),
		Vector2(-22, -22),
		Vector2(-22, 22),
		Vector2(22, -22)
	]
	_place_relays(layout, relay_cands, rng, 3)
	# raised catwalk decks on solid plates for vertical play (never inside zone combat rings)
	var decks_done := 0
	for bi3 in range(layout.plates.size() - 1, -1, -1):
		if decks_done >= 2:
			break
		var bc2: Dictionary = layout.plates[bi3]
		if float(bc2.sx) < 9.0:
			continue
		var px2 := float(bc2.x) + 2.0
		var pz2 := float(bc2.z)
		if _in_any_zone(layout, px2, pz2, 4.5):
			continue
		if _blocked(layout.obstacles, px2, pz2, 2.5):
			continue
		_platform(layout, px2, pz2, 4.0, 2.6, 2.9)
		_platform(layout, px2 - 4.0, pz2 + 1.0, 4.0, 2.6, 5.6)
		decks_done += 1
	# covered hall over the street zone (chapter 5 Cryo): roof + warm interior grip
	for zz: Dictionary in layout.zones:
		if str(zz.kind) == "street":
			layout.roofs.append(
				{"x": float(zz.cx), "z": float(zz.cz), "sx": 31.0, "sz": 31.0, "y": 5.8}
			)
			layout.indoor_rects.append(
				{"x0": float(zz.x0), "z0": float(zz.z0), "x1": float(zz.x1), "z1": float(zz.z1)}
			)
	var lamp_cands3: Array = [
		Vector2(0, 27),
		Vector2(27, 0),
		Vector2(-27, 0),
		Vector2(0, -27),
		Vector2(15, 15),
		Vector2(-15, -15),
		Vector2(15, -15),
		Vector2(-15, 15)
	]
	_place_lamps(layout, lamp_cands3, 12, rng)
	_place_wall_lights(layout)
	_scatter_barrels_props(layout, rng, 14, 24)
	layout.landmark.append(
		{"module": "Landmark", "x": -53.0, "z": -53.0, "y": 0.0, "scale": 1.0, "yaw": 0.0}
	)
	for i6 in 8:
		var ang2 := TAU * float(i6) / 8.0 + rng.randf_range(-0.2, 0.2)
		var rad2 := rng.randf_range(80.0, 94.0)
		layout.skyline.append(
			{
				"x": cos(ang2) * rad2,
				"z": sin(ang2) * rad2,
				"sx": rng.randf_range(9.0, 16.0),
				"sz": rng.randf_range(9.0, 16.0),
				"h": rng.randf_range(26.0, 60.0),
				"facade": rng.randi_range(0, 3)
			}
		)
	layout.holo_spots = [[Vector3(0.0, 6.4, 0.0), 0.0], [Vector3(10.0, 5.2, 14.0), 0.32]]
	layout.nature = {
		"type": "whiteout", "interval": 45.0, "duration": 6.0, "fog_mult": 2.5, "wind": 3.0
	}
	layout.rescue_y = -4.8
	layout.safe_points = _collect_safe_points(layout)


static func _flood_components(solid: Array, n: int) -> Array:
	var comp: Array = []
	for j in n:
		var row: Array = []
		for i in n:
			row.append(-1)
		comp.append(row)
	var cid := 0
	for j in n:
		for i in n:
			if not bool(solid[j][i]) or int(comp[j][i]) >= 0:
				continue
			var stack: Array[Vector2i] = [Vector2i(i, j)]
			comp[j][i] = cid
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				for d: Vector2i in [
					Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
				]:
					var q := p + d
					if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n:
						continue
					if bool(solid[q.y][q.x]) and int(comp[q.y][q.x]) < 0:
						comp[q.y][q.x] = cid
						stack.append(q)
			cid += 1
	return comp


# ------------------------------------------------------------------ shared placement helpers
static func _place_relays(
	layout: Dictionary, cands: Array, rng: RandomNumberGenerator, count: int
) -> void:
	var norm: Array = []
	for c: Variant in cands:
		if c is Vector2:
			norm.append(c)
	shuffle_det(norm, rng)
	for c2: Vector2 in norm:
		if layout.relays.size() >= count:
			break
		var px := clampf(c2.x + rng.randf_range(-2.5, 2.5), -HALF + 5.0, HALF - 5.0)
		var pz := clampf(c2.y + rng.randf_range(-2.5, 2.5), -HALF + 5.0, HALF - 5.0)
		var ok := (
			_walkable_point(layout, px, pz)
			and not _blocked(layout.obstacles, px, pz, 1.6)
			and not _in_any_zone(layout, px, pz, -3.5)
		)
		if not ok:
			continue
		var dup := false
		for r: Dictionary in layout.relays:
			if Vector2(px - float(r.x), pz - float(r.z)).length() < 8.0:
				dup = true
				break
		if dup:
			continue
		for p: Dictionary in layout.pois:
			if Vector2(px - float(p.x), pz - float(p.z)).length() < 5.0:
				dup = true
				break
		if dup:
			continue
		layout.relays.append({"x": snappedf(px, 0.01), "z": snappedf(pz, 0.01)})
	# relax: scan grid if not enough relays (guaranteed by validation constraints)
	if layout.relays.size() < count:
		for j in range(0, 24):
			for i in range(0, 24):
				if layout.relays.size() >= count:
					break
				var x := -HALF + 5.0 + float(i) * 4.5
				var z := -HALF + 5.0 + float(j) * 4.5
				if (
					not _walkable_point(layout, x, z)
					or _blocked(layout.obstacles, x, z, 1.6)
					or _in_any_zone(layout, x, z, -4.0)
				):
					continue
				var dup2 := false
				for r2: Dictionary in layout.relays:
					if Vector2(x - float(r2.x), z - float(r2.z)).length() < 8.0:
						dup2 = true
				if not dup2:
					layout.relays.append({"x": snappedf(x, 0.01), "z": snappedf(z, 0.01)})


static func _place_lamps(
	layout: Dictionary, cands: Array, count: int, rng: RandomNumberGenerator
) -> void:
	var norm: Array = []
	for c: Variant in cands:
		if c is Vector2:
			norm.append(c)
	shuffle_det(norm, rng)
	for c2: Vector2 in norm:
		if layout.lamps.size() >= count:
			break
		var x := clampf(c2.x, -HALF + 3.0, HALF - 3.0)
		var z := clampf(c2.y, -HALF + 3.0, HALF - 3.0)
		if not _walkable_point(layout, x, z) or _blocked(layout.obstacles, x, z, 1.2):
			continue
		var dup := false
		for l: Dictionary in layout.lamps:
			if Vector2(x - float(l.x), z - float(l.z)).length() < 6.0:
				dup = true
				break
		if dup:
			continue
		if _near_relay(layout, x, z, 2.5):
			continue
		layout.lamps.append(
			{
				"x": snappedf(x, 0.01),
				"z": snappedf(z, 0.01),
				"y": 6.2,
				"energy": 2.2,
				"range": 20.0,
				"shadows": layout.lamps.size() < 2
			}
		)
	# fallback fill around walkable ring
	if layout.lamps.size() < count:
		for k in 24:
			if layout.lamps.size() >= count:
				break
			var ang := TAU * float(k) / 24.0 + rng.randf_range(-0.1, 0.1)
			var x2 := cos(ang) * 34.0
			var z2 := sin(ang) * 34.0
			if not _walkable_point(layout, x2, z2) or _blocked(layout.obstacles, x2, z2, 1.2):
				continue
			var dup2 := false
			for l2: Dictionary in layout.lamps:
				if Vector2(x2 - float(l2.x), z2 - float(l2.z)).length() < 6.0:
					dup2 = true
					break
			if not dup2:
				layout.lamps.append(
					{
						"x": snappedf(x2, 0.01),
						"z": snappedf(z2, 0.01),
						"y": 6.2,
						"energy": 2.2,
						"range": 20.0,
						"shadows": layout.lamps.size() < 2
					}
				)


static func _place_wall_lights(layout: Dictionary) -> void:
	for z: Dictionary in layout.zones:
		var cx := float(z.cx)
		var cz := float(z.cz)
		for off: Array in [[-8.0, -8.0], [8.0, -8.0], [-8.0, 8.0], [8.0, 8.0]]:
			layout.wall_lights.append(
				{"x": cx + off[0], "y": 4.2, "z": cz + off[1], "energy": 1.2, "range": 13.0}
			)


static func _scatter_barrels_props(
	layout: Dictionary, rng: RandomNumberGenerator, n_barrels: int, n_props: int
) -> void:
	var tries := 0
	while layout.barrels.size() < n_barrels and tries < 600:
		tries += 1
		var x := rng.randf_range(-HALF + 6.0, HALF - 6.0)
		var z := rng.randf_range(-HALF + 6.0, HALF - 6.0)
		if (
			not _walkable_point(layout, x, z)
			or _blocked(layout.obstacles, x, z, 1.0)
			or _near_relay(layout, x, z, 2.2)
		):
			continue
		if _blocked_platform(layout, x, z, 0.8):
			continue
		var ok := true
		for b: Vector2 in layout.barrels:
			if b.distance_to(Vector2(x, z)) < 2.4:
				ok = false
				break
		if not ok:
			continue
		layout.barrels.append(Vector2(snappedf(x, 0.1), snappedf(z, 0.1)))
	tries = 0
	while layout.phys_props.size() < n_props and tries < 800:
		tries += 1
		var x2 := rng.randf_range(-HALF + 5.0, HALF - 5.0)
		var z2 := rng.randf_range(-HALF + 5.0, HALF - 5.0)
		if not _walkable_point(layout, x2, z2) or _blocked(layout.obstacles, x2, z2, 1.0):
			continue
		if _in_any_zone(layout, x2, z2, -2.0):
			continue
		var ok2 := true
		for pr: Dictionary in layout.phys_props:
			if Vector2(x2 - float(pr.x), z2 - float(pr.z)).length() < 1.8:
				ok2 = false
				break
		if not ok2:
			continue
		layout.phys_props.append(
			{
				"x": snappedf(x2, 0.1),
				"z": snappedf(z2, 0.1),
				"s": snappedf(rng.randf_range(0.38, 0.58), 0.01),
				"c": PROP_COLORS[rng.randi_range(0, PROP_COLORS.size() - 1)]
			}
		)


static func _blocked_platform(layout: Dictionary, x: float, z: float, pad: float) -> bool:
	for p: Dictionary in layout.platforms:
		if (
			x > float(p.x) - float(p.sx) * 0.5 - pad
			and x < float(p.x) + float(p.sx) * 0.5 + pad
			and z > float(p.z) - float(p.sz) * 0.5 - pad
			and z < float(p.z) + float(p.sz) * 0.5 + pad
		):
			return true
	return false


## 2D walkability test on the layout's generated surfaces (islands/bridges/plates or full floor).
static func _walkable_point(layout: Dictionary, x: float, z: float) -> bool:
	if x < -HALF + 1.5 or x > HALF - 1.5 or z < -HALF + 1.5 or z > HALF - 1.5:
		return false
	var mode := str(layout.get("ground_mode", "full"))
	if mode == "full":
		return true
	if mode == "islands":
		for i: Dictionary in layout.islands:
			var dx := x - float(i.x)
			var dz := z - float(i.z)
			var rr := float(i.r) + 0.4
			if dx * dx + dz * dz <= rr * rr:
				return true
		for t: Dictionary in layout.terraces:
			var dx2 := x - float(t.x)
			var dz2 := z - float(t.z)
			var rr2 := float(t.r) + 0.4
			if dx2 * dx2 + dz2 * dz2 <= rr2 * rr2:
				return true
		for b: Dictionary in layout.bridges:
			if _rect_contains(
				float(b.x),
				float(b.z),
				float(b.sx),
				float(b.sz),
				float(b.get("yaw", 0.0)),
				x,
				z,
				0.3
			):
				return true
		for r: Dictionary in layout.ramps:
			if _rect_contains(
				float(r.x),
				float(r.z),
				float(r.sx),
				float(r.len),
				float(r.get("yaw", 0.0)),
				x,
				z,
				0.3
			):
				return true
		return false
	if mode == "plates":
		for p: Dictionary in layout.plates:
			if (
				absf(x - float(p.x)) <= float(p.sx) * 0.5 + 0.25
				and absf(z - float(p.z)) <= float(p.sz) * 0.5 + 0.25
			):
				return true
		return false
	return true


static func _rect_contains(
	cx: float, cz: float, sx: float, sz: float, yaw_deg: float, x: float, z: float, pad: float = 0.0
) -> bool:
	var yaw := deg_to_rad(yaw_deg)
	var cs := cos(yaw)
	var sn := sin(yaw)
	var dx := x - cx
	var dz := z - cz
	var lx := dx * cs - dz * sn
	var lz := dx * sn + dz * cs
	return absf(lx) <= sx * 0.5 + pad and absf(lz) <= sz * 0.5 + pad


# ------------------------------------------------------------------ player spawn chapter selection
static func _prime_spawn(layout: Dictionary, planet_id: String, chapter: int) -> void:
	var zi := 0
	if chapter >= 1 and chapter <= 6:
		var pidx := (chapter - 1) / 2
		if Campaign.PLANET_ORDER[pidx] == planet_id:
			zi = int(Campaign.CHAPTERS[chapter - 1].zone)
	var zsel: Dictionary = layout.zones[clampi(zi, 0, layout.zones.size() - 1)]
	layout["player_spawn"] = Vector2(float(zsel.spawn_x), float(zsel.spawn_z))
	layout["chapter_zone"] = zi


# ------------------------------------------------------------------ public API
static func generate(planet_id: String, seed_value: int, chapter: int = 1) -> Dictionary:
	if not PLANET_KINDS.has(planet_id):
		planet_id = "arc9"
	var mixed := mix_seed(planet_id, seed_value, chapter)
	var rng := RandomNumberGenerator.new()
	rng.seed = mixed
	var lanes: Array = LAMP_DEFAULTS[planet_id]
	var layout := {
		"planet": planet_id,
		"seed": seed_value,
		"chapter": chapter,
		"half": HALF,
		"wall_height": 8.2,
		"model": kit_path(planet_id),
		"world": planet_id,
		"ground_mode": "full",
		"center_radius": 0.0,
		"center_height": 0.0,
		"lamp_color": lanes[0],
		"accent_color": lanes[1],
		"obstacles": [],
		"buildings": [],
		"platforms": [],
		"zones": [],
		"gates": [],
		"relays": [],
		"pois": [],
		"barrels": [],
		"lamps": [],
		"wall_lights": [],
		"phys_props": [],
		"islands": [],
		"terraces": [],
		"plates": [],
		"walk_areas": [],
		"bridges": [],
		"ramps": [],
		"roofs": [],
		"canals": [],
		"canal_bridges": [],
		"rift_strips": [],
		"rift_bridges": [],
		"bridge_cells": [],
		"indoor_rects": [],
		"landmark": [],
		"skyline": [],
		"nature": {},
		"holo_spots": [[Vector3(0.0, 6.4, 0.0), 0.0]],
		"rescue_y": -3.0,
		"safe_points": [],
		"player_spawn": Vector2(0.0, 15.0),
		"chapter_zone": 0,
	}
	# zones first (reserved areas drive the planet grammar)
	var kinds: Array = PLANET_KINDS[planet_id]
	var themes: Array = PLANET_THEMES[planet_id]
	for zi in 2:
		var boss := planet_id == "vesta" and zi == 1
		_add_zone(layout, zi, str(kinds[zi]), str(themes[zi]), planet_id, rng, boss)
	match planet_id:
		"arc9":
			_gen_arc9(layout, rng)
		"kepler":
			_gen_kepler(layout, rng)
		"vesta":
			_gen_vesta(layout, rng)
	# landmarks & bridges have no collision in layout.obstacles; buildings list derived for legacy fields
	for o: Dictionary in layout.obstacles:
		if str(o.kind) == "building":
			layout.buildings.append(
				{
					"x": float(o.x),
					"z": float(o.z),
					"sx": float(o.sx),
					"sz": float(o.sz),
					"h": float(o.h),
					"facade": int(o.get("facade", 0))
				}
			)
	_prime_spawn(layout, planet_id, chapter)
	if layout.safe_points.is_empty():
		layout.safe_points = _collect_safe_points(layout)
	layout["signature"] = _signature(layout)
	return layout


# ------------------------------------------------------------------ validation
static func validate(layout: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var half := float(layout.get("half", HALF))
	var obstacles: Array = layout.get("obstacles", [])
	var zones: Array = layout.get("zones", [])
	if zones.size() != 2:
		problems.append("expected 2 zones")
	for z: Dictionary in zones:
		var w := float(z.x1) - float(z.x0)
		var hh := float(z.z1) - float(z.z0)
		if w < 26.0 or hh < 26.0:
			problems.append("zone %d too small (%.1f x %.1f)" % [int(z.id), w, hh])
		if _blocked(obstacles, float(z.spawn_x), float(z.spawn_z), 0.55):
			problems.append("zone %d spawn blocked" % int(z.id))
		if (
			float(z.spawn_x) < -half + 1.5
			or float(z.spawn_x) > half - 1.5
			or float(z.spawn_z) < -half + 1.5
			or float(z.spawn_z) > half - 1.5
		):
			problems.append("zone %d spawn out of bounds" % int(z.id))
		if not _walkable_point(layout, float(z.spawn_x), float(z.spawn_z)):
			problems.append("zone %d spawn off walkable surface" % int(z.id))
		# gates
		var gs := int(z.gate_start)
		var gc := int(z.gate_count)
		if gc < 8:
			problems.append("zone %d has only %d gates" % [int(z.id), gc])
		for k in gc:
			var g: Dictionary = layout.gates[gs + k]
			if int(g.zone) != int(z.id):
				problems.append("gate zone mismatch")
			if _blocked(obstacles, float(g.x), float(g.z), 0.6):
				problems.append("gate %d blocked" % int(g.id))
			if not _walkable_point(layout, float(g.x), float(g.z)):
				problems.append("gate %d off walkable surface" % int(g.id))
	# relays / pois bounds & blocking
	if layout.get("relays", []).size() != 3:
		problems.append("expected 3 relays, got %d" % layout.get("relays", []).size())
	for r: Dictionary in layout.get("relays", []):
		if _blocked(obstacles, float(r.x), float(r.z), 0.9):
			problems.append("relay blocked at (%s,%s)" % [str(r.x), str(r.z)])
		if not _walkable_point(layout, float(r.x), float(r.z)):
			problems.append("relay off walkable surface")
		if absf(float(r.x)) > half - 2.0 or absf(float(r.z)) > half - 2.0:
			problems.append("relay out of bounds")
	if layout.get("pois", []).size() < 2:
		problems.append("expected 2 data cores")
	for p: Dictionary in layout.get("pois", []):
		if absf(float(p.x)) > half - 2.0 or absf(float(p.z)) > half - 2.0:
			problems.append("poi out of bounds")
		if not _walkable_point(layout, float(p.x), float(p.z)):
			problems.append("poi off walkable surface")
		if _blocked(obstacles, float(p.x), float(p.z), 0.7):
			problems.append("poi blocked")
	# boss arena rule (chapter 6 / core zone): flat clear ring 9.8 m, setpiece <=3 m and shifted
	for z: Dictionary in zones:
		if str(z.get("theme", "")) == "core":
			var cx := float(z.cx)
			var cz := float(z.cz)
			for o: Dictionary in obstacles:
				var d := Vector2(float(o.x) - cx, float(o.z) - cz).length()
				if str(o.kind) == "setpiece":
					if d < 9.0 or float(o.h) > 3.2:
						problems.append(
							"boss setpiece too close/tall (d=%.1f h=%.1f)" % [d, float(o.h)]
						)
				elif d < 9.8 and float(o.h) > 0.5:
					problems.append("boss arena has cover '%s' at %.1f m" % [str(o.kind), d])
			for p2: Dictionary in layout.get("platforms", []):
				if Vector2(float(p2.x) - cx, float(p2.z) - cz).length() < 9.8:
					problems.append("boss arena has a platform inside 9.8 m")
	# bridge connectivity via BFS on 2 m cells from player spawn to all gates, relays, pois, zone spawns
	var start := Vector2(layout.player_spawn.x, layout.player_spawn.y)
	var targets: Array = []
	for z2: Dictionary in zones:
		targets.append(Vector2(float(z2.spawn_x), float(z2.spawn_z)))
	for g2: Dictionary in layout.gates:
		targets.append(Vector2(float(g2.x), float(g2.z)))
	for r2: Dictionary in layout.relays:
		targets.append(Vector2(float(r2.x), float(r2.z)))
	for p3: Dictionary in layout.pois:
		targets.append(Vector2(float(p3.x), float(p3.z)))
	var unreachable := _unreachable_cells(layout, start, targets)
	if not unreachable.is_empty():
		problems.append("unreachable targets: %s" % str(unreachable.slice(0, 4)))
	return problems


## Coarse 2 m grid flood fill respecting walk areas + obstacles; returns unreachable target indices.
static func _unreachable_cells(layout: Dictionary, start: Vector2, targets: Array) -> Array:
	var step := 1.5
	var n := int(HALF * 2.0 / step)  # 80 cells per side
	var sx := clampi(int((start.x + HALF) / step), 0, n - 1)
	var sz := clampi(int((start.y + HALF) / step), 0, n - 1)
	var obstacles: Array = layout.get("obstacles", [])
	var visited := PackedByteArray()
	visited.resize(n * n)
	visited.fill(0)
	var queue: PackedInt32Array = PackedInt32Array()
	# BFS from the cell nearest start (start itself should be free; clamp to nearest free cell if needed)
	var start_idx := -1
	for radius in 3:
		for dj in range(-radius, radius + 1):
			for di in range(-radius, radius + 1):
				if start_idx >= 0:
					break
				var cx := sx + di
				var cz := sz + dj
				if cx < 0 or cz < 0 or cx >= n or cz >= n:
					continue
				var wx := -HALF + (float(cx) + 0.5) * step
				var wz := -HALF + (float(cz) + 0.5) * step
				if _walkable_point(layout, wx, wz) and not _blocked(obstacles, wx, wz, 0.45):
					start_idx = cz * n + cx
					break
	if start_idx < 0:
		start_idx = sz * n + sx
	visited[start_idx] = 1
	queue.append(start_idx)
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		var ix := idx % n
		var iz := idx / n
		for d: Vector2i in [
			Vector2i(1, 0),
			Vector2i(-1, 0),
			Vector2i(0, 1),
			Vector2i(0, -1),
			Vector2i(1, 1),
			Vector2i(1, -1),
			Vector2i(-1, 1),
			Vector2i(-1, -1)
		]:
			var nx := ix + d.x
			var nz := iz + d.y
			if nx < 0 or nz < 0 or nx >= n or nz >= n:
				continue
			var nidx := nz * n + nx
			if visited[nidx] == 1:
				continue
			var wx2 := -HALF + (float(nx) + 0.5) * step
			var wz2 := -HALF + (float(nz) + 0.5) * step
			if not _walkable_point(layout, wx2, wz2) or _blocked(obstacles, wx2, wz2, 0.45):
				continue
			visited[nidx] = 1
			queue.append(nidx)
	var bad: Array = []
	for ti in targets.size():
		var t: Vector2 = targets[ti]
		var tx := clampi(int((t.x + HALF) / step), 0, n - 1)
		var tz := clampi(int((t.y + HALF) / step), 0, n - 1)
		var ok := false
		for rad2 in 2:
			for dj2 in range(-rad2, rad2 + 1):
				for di2 in range(-rad2, rad2 + 1):
					var cx2 := tx + di2
					var cz2 := tz + dj2
					if (
						cx2 >= 0
						and cz2 >= 0
						and cx2 < n
						and cz2 < n
						and visited[cz2 * n + cx2] == 1
					):
						ok = true
		if not ok:
			bad.append(ti)
	return bad
