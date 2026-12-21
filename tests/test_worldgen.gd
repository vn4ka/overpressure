extends RefCounted
## Unit tests for the v3.0 procedural world generator (WorldGen) and ArenaLayout adapter:
## determinism, seed uniqueness, validation sweeps, per-planet grammar contracts, generation speed.


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).current_scene


func test_worldgen_determinism_and_chapter_mix() -> Array:
	var a: Dictionary = WorldGen.generate("arc9", 4242, 1)
	var b: Dictionary = WorldGen.generate("arc9", 4242, 1)
	if int(a.signature) != int(b.signature):
		return [false, "same seed must yield the same signature"]
	if (a.relays as Array) != (b.relays as Array):
		return [false, "same seed must yield identical relays"]
	var c: Dictionary = WorldGen.generate("arc9", 4243, 1)
	if int(a.signature) == int(c.signature):
		return [false, "different seeds should change the signature"]
	# chapter mix: per-chapter layers differ for the same run seed, deterministically
	var c1 := WorldGen.chapter_seed("kepler", 1, 4242)
	var c1b := WorldGen.chapter_seed("kepler", 1, 4242)
	var c2 := WorldGen.chapter_seed("kepler", 2, 4242)
	if c1 != c1b or c1 == c2:
		return [false, "chapter_seed must be deterministic and chapter-dependent"]
	var k1: Dictionary = WorldGen.generate("kepler", 4242, 1)
	var k2: Dictionary = WorldGen.generate("kepler", 4242, 2)
	if int(k1.signature) == int(k2.signature):
		return [false, "chapter mix should vary the layout"]
	return [true, ""]


func test_worldgen_unique_signatures_100_seeds() -> Array:
	for pid: String in ["arc9", "kepler", "vesta"]:
		var sigs := {}
		for sd in range(1, 101):
			var lay: Dictionary = WorldGen.generate(pid, sd, 1)
			sigs[int(lay.signature)] = true
		if sigs.size() < 95:
			return [false, "%s: only %d unique signatures of 100 seeds" % [pid, sigs.size()]]
	return [true, ""]


func test_worldgen_validation_sweep() -> Array:
	for pid: String in ["arc9", "kepler", "vesta"]:
		for sd in range(1, 101):
			var lay: Dictionary = WorldGen.generate(pid, sd, 1 + (sd % 6))
			var probs: Array = WorldGen.validate(lay)
			if not probs.is_empty():
				return [false, "%s seed %d invalid: %s" % [pid, sd, str(probs)]]
	return [true, ""]


func test_worldgen_layout_contracts() -> Array:
	# ---- ARC-9: Drowned Megablock (grid city + canals + overpasses + squall)
	var a: Dictionary = WorldGen.generate("arc9", 7, 1)
	if a.zones.size() != 2 or a.gates.size() != 16 or a.relays.size() != 3:
		return [false, "arc9 zones/gates/relays counts wrong"]
	if a.pois.size() < 2 or a.signature == 0:
		return [false, "arc9 must have >=2 POIs and a signature"]
	if str(a.ground_mode) != "full" or a.buildings.size() < 6:
		return [false, "arc9 needs full ground and buildings"]
	if a.canals.is_empty() or a.canal_bridges.is_empty() or a.platforms.size() < 2:
		return [false, "arc9 needs canals, canal bridges and overpass platforms"]
	if str(a.nature.get("type", "")) != "squall":
		return [false, "arc9 nature must be squall"]
	if str(a.model) != WorldGen.kit_path("arc9"):
		return [false, "arc9 layout model must point at the radius kit"]
	# ---- KEPLER: Tidal Atolls (islands, MST bridges, terraces+ramps, tide)
	var k: Dictionary = WorldGen.generate("kepler", 7, 3)
	if str(k.ground_mode) != "islands" or k.islands.size() < 6:
		return [false, "kepler needs island ground mode with >=6 islands"]
	if k.bridges.size() < k.islands.size() - 1:
		return [false, "kepler bridges must connect every island"]
	if k.terraces.is_empty() or k.ramps.is_empty():
		return [false, "kepler needs terraces with ramps"]
	if str(k.nature.get("type", "")) != "tide" or not k.nature.has("water_high"):
		return [false, "kepler nature must be tide"]
	if k.zones.size() != 2 or k.gates.size() != 16 or k.relays.size() != 3 or k.pois.size() < 2:
		return [false, "kepler zones/gates/relays/POIs counts wrong"]
	# ---- VESTA: Glacial Rifts (plates, rifts, auto-bridges, covered street + whiteout)
	var v: Dictionary = WorldGen.generate("vesta", 7, 5)
	if str(v.ground_mode) != "plates" or v.plates.size() < 20:
		return [false, "vesta needs plate ground mode with >=20 plates"]
	if v.rift_strips.size() < 4 or v.bridge_cells.is_empty():
		return [false, "vesta needs rift strips and auto-bridge cells"]
	if v.roofs.is_empty() or v.indoor_rects.is_empty():
		return [false, "vesta needs a covered street hall"]
	if str(v.nature.get("type", "")) != "whiteout":
		return [false, "vesta nature must be whiteout"]
	# boss arena rule: the `core` zone stays a clear flat ring of 9.8 m
	var core_zone: Dictionary = {}
	for z: Dictionary in v.zones:
		if str(z.theme) == "core":
			core_zone = z
	if core_zone.is_empty():
		return [false, "vesta must have a core zone"]
	var cx := float(core_zone.cx)
	var cz := float(core_zone.cz)
	for o: Dictionary in v.obstacles:
		var d := Vector2(float(o.x) - cx, float(o.z) - cz).length()
		if str(o.kind) == "setpiece":
			if d < 9.0 or float(o.h) > 3.2:
				return [false, "boss set piece intrudes into the clear ring (d=%.1f)" % d]
		elif d < 9.8 and float(o.h) > 0.5:
			return [false, "boss ring has obstacle %s at %.1f m" % [str(o.kind), d]]
	for p: Dictionary in v.platforms:
		if Vector2(float(p.x) - cx, float(p.z) - cz).length() < 9.8:
			return [false, "boss ring has a platform inside 9.8 m"]
	# ---- ArenaLayout adapter
	ArenaLayout.use_layout(k)
	var ok: bool = (
		ArenaLayout.generated
		and ArenaLayout.world == "kepler"
		and ArenaLayout.islands.size() == k.islands.size()
		and ArenaLayout.point_in_walk(0.0, 0.0)
		and not ArenaLayout.point_in_walk(55.0, 55.0)
	)
	ArenaLayout.use_layout(v)
	ok = ok and ArenaLayout.world == "vesta" and ArenaLayout.indoor_rects.size() >= 1
	var street: Dictionary = {}
	for vz: Dictionary in v.zones:
		if str(vz.kind) == "street":
			street = vz
	if street.is_empty() or not ArenaLayout.is_indoor(float(street.cx), float(street.cz)):
		ok = false
	ArenaLayout.use_world("arc9")
	if not ok or ArenaLayout.generated:
		return [false, "ArenaLayout.use_layout/use_world adapter failed"]
	return [true, ""]


func test_worldgen_generation_speed() -> Array:
	for pid: String in ["arc9", "kepler", "vesta"]:
		var worst := 0
		for sd in range(11, 16):
			var t0 := Time.get_ticks_msec()
			var lay: Dictionary = WorldGen.generate(pid, sd, 1)
			var ms := Time.get_ticks_msec() - t0
			worst = maxi(worst, ms)
			if lay.is_empty():
				return [false, "%s generate returned empty" % pid]
		if worst > 800:
			return [false, "%s generation took %d ms (> 800 ms budget)" % [pid, worst]]
	# unknown planet falls back to arc9
	var fallback: Dictionary = WorldGen.generate("pluto", 5, 1)
	if str(fallback.planet) != "arc9":
		return [false, "unknown planet must fall back to arc9"]
	return [true, ""]
