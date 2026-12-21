extends RefCounted
## Campaign / worlds data integrity: 6 chapters across 3 planets, waves, transit, layouts.

const KNOWN_BOTS: Array[String] = [
	"trooper",
	"stinger",
	"sapper",
	"bulwark",
	"warden",
	"overpressure_core",
	"trooper_elite",
	"stinger_elite",
	"sapper_elite",
	"bulwark_elite",
	"warden_elite",
]


func test_six_chapters_three_planets() -> Array:
	if Campaign.CHAPTER_COUNT != 6 or Campaign.CHAPTERS.size() != 6:
		return [false, "expected 6 chapters"]
	if Campaign.PLANETS.size() != 3 or Campaign.PLANET_ORDER.size() != 3:
		return [false, "expected 3 planets"]
	for i in Campaign.CHAPTERS.size():
		var c: Dictionary = Campaign.CHAPTERS[i]
		if int(c.get("id", -1)) != i + 1:
			return [false, "chapter %d has wrong id" % i]
		if not Campaign.PLANETS.has(str(c.get("planet", ""))):
			return [false, "chapter %d has unknown planet" % (i + 1)]
		if int(c.get("zone", -1)) not in [0, 1]:
			return [false, "chapter %d has invalid zone" % (i + 1)]
	return [true, ""]


func test_two_chapters_per_planet_in_order() -> Array:
	var expected: Array[String] = ["arc9", "arc9", "kepler", "kepler", "vesta", "vesta"]
	for i in 6:
		if str(Campaign.CHAPTERS[i].planet) != expected[i]:
			return [false, "chapter %d planet mismatch" % (i + 1)]
	for i in 6:
		var t: Dictionary = Campaign.transit_between(i, i + 1)
		var want_inter: bool = expected[i] != ("" if i == 0 else expected[i - 1])
		if bool(t.interplanetary) != want_inter:
			return [false, "transit_between(%d,%d) interplanetary flag wrong" % [i, i + 1]]
		if str(t.to) != expected[i]:
			return [false, "transit destination wrong for chapter %d" % (i + 1)]
	return [true, ""]


func test_flat_wave_mapping_covers_every_wave() -> Array:
	var total := Campaign.total_waves()
	if total != 18:
		return [false, "expected 18 waves, got %d" % total]
	var seen := {}
	for flat in range(1, total + 1):
		var m: Dictionary = Campaign.flat_wave_to_chapter(flat)
		var key := "%d:%d" % [int(m.chapter), int(m.wave)]
		if seen.has(key):
			return [false, "duplicate mapping for flat wave %d" % flat]
		seen[key] = true
		var ci := int(m.chapter) - 1
		if int(m.wave) < 1 or int(m.wave) > (Campaign.CHAPTERS[ci].waves as Array).size():
			return [false, "flat wave %d mapped out of range" % flat]
	if seen.size() != 18:
		return [false, "not every wave is reachable"]
	var last: Dictionary = Campaign.flat_wave_to_chapter(total)
	if int(last.chapter) != 6 or int(last.wave) != 3:
		return [false, "last flat wave should be chapter 6 wave 3"]
	return [true, ""]


func test_waves_use_known_bots_and_include_warden() -> Array:
	var wardens_total := 0
	for ci in Campaign.CHAPTERS.size():
		var waves: Array = Campaign.CHAPTERS[ci].waves
		if waves.size() != 3:
			return [false, "chapter %d should have 3 waves" % (ci + 1)]
		for wi in waves.size():
			var evs: Array = waves[wi]
			if evs.is_empty():
				return [false, "empty wave %d/%d" % [ci + 1, wi + 1]]
			var last_t := -1.0
			for ev: Dictionary in evs:
				var t := float(ev.get("t", -1.0))
				if t < 0.0 or t < last_t:
					return [false, "wave events not time-ordered in %d/%d" % [ci + 1, wi + 1]]
				last_t = t
				for kind: String in ev:
					if kind == "t":
						continue
					if kind not in KNOWN_BOTS:
						return [false, "unknown bot kind '%s'" % kind]
					var n := int(ev[kind])
					var cap := 1 if kind == "overpressure_core" else 4
					if n < 1 or n > cap:
						return [false, "bad count %d for %s" % [n, kind]]
					if kind == "warden":
						wardens_total += n
	if wardens_total < 10:
		return [false, "expected wardens in the later chapters (found %d)" % wardens_total]
	# chapter 1 (tutorial) stays light: troopers only in the first wave
	var first: Dictionary = (Campaign.CHAPTERS[0].waves as Array)[0][0]
	if int(first.get("trooper", 0)) != 3 or first.size() != 2:
		return [false, "chapter 1 wave 1 should be 3 troopers"]
	# chapter 6 wave 3 must be the unique Overpressure Core boss wave
	var final_wave: Array = (Campaign.CHAPTERS[5].waves as Array)[2]
	if (
		final_wave.size() != 1
		or int((final_wave[0] as Dictionary).get("overpressure_core", 0)) != 1
	):
		return [false, "chapter 6 wave 3 must be the Overpressure Core boss"]
	# elites must actually appear from chapter 4 on (enemy evolution), not in chapters 1-2
	for ci in Campaign.CHAPTERS.size():
		var has_elite := false
		for evs: Array in Campaign.CHAPTERS[ci].waves as Array:
			for ev: Dictionary in evs:
				for kind: String in ev:
					if kind.ends_with("_elite"):
						has_elite = true
		if ci >= 3 and not has_elite:
			return [false, "chapter %d has no elite variants" % (ci + 1)]
		if ci < 2 and has_elite:
			return [false, "chapter %d should not have elites yet" % (ci + 1)]
	return [true, ""]


func test_themes_and_story_complete() -> Array:
	var need := [
		"sky_top",
		"sky_horizon",
		"ambient",
		"fog_color",
		"fog_density",
		"moon_color",
		"moon_energy",
		"lamp_color",
		"wall_color"
	]
	for ci in Campaign.CHAPTERS.size():
		var c: Dictionary = Campaign.CHAPTERS[ci]
		for k in ["title", "place", "outro", "voice_in", "voice_out"]:
			if str(c.get(k, "")) == "":
				return [false, "chapter %d missing %s" % [ci + 1, k]]
		var intro: Array = c.get("intro", [])
		if intro.is_empty():
			return [false, "chapter %d has no intro dialogue" % (ci + 1)]
		for line: Variant in intro:
			if not (line is Array) or (line as Array).size() < 2:
				return [false, "bad intro line in chapter %d" % (ci + 1)]
		var theme: Dictionary = c.get("theme", {})
		for k: String in need:
			if not theme.has(k):
				return [false, "chapter %d theme missing %s" % [ci + 1, k]]
		for vk in ["voice_in", "voice_out"]:
			var vp := "res://assets/audio/voice/announcer/%s.wav" % str(c[vk])
			if not ResourceLoader.exists(vp):
				return [false, "missing voice file %s" % vp]
	if Campaign.ENDING_LINES.size() < 2:
		return [false, "ending lines missing"]
	return [true, ""]


## Contract: every chapter declares a modifier + weather/theme extras, hazards point at the
## chapter's zone, and all four zone archetypes are used across the three worlds (with relays).
func test_chapter_modifiers_weather_and_zone_variety() -> Array:
	var kinds := {}
	for ci in Campaign.CHAPTERS.size():
		var c: Dictionary = Campaign.CHAPTERS[ci]
		if str(c.get("modifier", "")) == "":
			return [false, "chapter %d missing modifier" % (ci + 1)]
		var theme: Dictionary = c.get("theme", {})
		if not theme.has("weather"):
			return [false, "chapter %d theme has no weather" % (ci + 1)]
		if theme.has("hazard") and str(theme.hazard) != "":
			if int(theme.get("hazard_zone", -1)) != int(c.zone):
				return [false, "chapter %d hazard zone does not match chapter zone" % (ci + 1)]
		if ci == 1 and str(theme.get("hazard", "")) != "vents":
			return [false, "chapter 2 should have flame vents"]
		if ci == 3 and str(theme.get("hazard", "")) != "lasers":
			return [false, "chapter 4 should have the laser grid"]
		if ci == 4 and absf(float(theme.get("grip", 1.0)) - 0.42) > 0.001:
			return [false, "chapter 5 should have slippery ice (grip 0.42)"]
		if ci == 0 and str(theme.get("weather", "")) != "rain":
			return [false, "chapter 1 should have rain"]
		if ci == 4 and str(theme.get("weather", "")) != "snow":
			return [false, "chapter 5 should have snow"]
		# all special waves of ch5 (bulwark_elite etc) reference known types (checked above)
	for pid: String in Campaign.PLANET_ORDER:
		ArenaLayout.use_world(pid)
		for zi in 2:
			var z: Dictionary = ArenaLayout.zone(zi)
			var k := str(z.get("kind", ""))
			if k == "":
				ArenaLayout.use_world("arc9")
				return [false, "zone %d of %s has no archetype kind" % [zi, pid]]
			kinds[k] = true
			if not z.has("setpiece_x") or not z.has("setpiece_r"):
				ArenaLayout.use_world("arc9")
				return [false, "zone %d of %s missing setpiece transform" % [zi, pid]]
		if ArenaLayout.relays.size() != 3:
			ArenaLayout.use_world("arc9")
			return [false, "world %s should have 3 objective relays" % pid]
		for r: Dictionary in ArenaLayout.relays:
			if (
				absf(float(r.x)) > ArenaLayout.half - 3.0
				or absf(float(r.z)) > ArenaLayout.half - 3.0
			):
				ArenaLayout.use_world("arc9")
				return [false, "relay out of bounds in %s" % pid]
	if not (
		kinds.has("stack") and kinds.has("street") and kinds.has("arena") and kinds.has("vertical")
	):
		ArenaLayout.use_world("arc9")
		return [
			false,
			"expected stack/street/arena/vertical zone archetypes, got %s" % str(kinds.keys())
		]
	# vertical catwalk chain must reach >= 8 m; street corridor is offset from centre
	ArenaLayout.use_world("kepler")
	var vz: Dictionary = ArenaLayout.zone(1)
	if str(vz.kind) != "vertical":
		ArenaLayout.use_world("arc9")
		return [false, "kepler zone 1 should be the vertical archetype"]
	var high := 0.0
	for p: Dictionary in ArenaLayout.platforms:
		var px := float(p.x)
		var pz := float(p.z)
		if absf(px - float(vz.cx)) < 14.0 and absf(pz - float(vz.cz)) < 14.0:
			high = maxf(high, float(p.top))
	if high < 8.0:
		ArenaLayout.use_world("arc9")
		return [false, "vertical zone catwalk chain should reach 8+ m (got %.1f)" % high]
	ArenaLayout.use_world("arc9")
	return [true, ""]


func test_planet_visual_palettes_defined() -> Array:
	for pid: String in Campaign.PLANET_ORDER:
		var p: Dictionary = Campaign.planet(pid)
		for k in [
			"name",
			"kind",
			"tag",
			"ocean",
			"ocean_shallow",
			"land_a",
			"land_b",
			"atmo",
			"cloud",
			"nebula_a",
			"nebula_b",
			"transit_color"
		]:
			if not p.has(k):
				return [false, "planet %s missing %s" % [pid, k]]
		if str(p.get("world", "")) == "":
			return [false, "planet %s has no world" % pid]
	return [true, ""]


func test_world_layouts_have_zones_gates_and_model() -> Array:
	for pid: String in Campaign.PLANET_ORDER:
		var p: Dictionary = Campaign.planet(pid)
		ArenaLayout.use_world(str(p.world))
		if ArenaLayout.world != pid:
			ArenaLayout.use_world("arc9")
			return [false, "world id mismatch for %s" % pid]
		if not ResourceLoader.exists(ArenaLayout.model_path):
			ArenaLayout.use_world("arc9")
			return [false, "missing world model %s" % ArenaLayout.model_path]
		if ArenaLayout.zones.size() != 2:
			ArenaLayout.use_world("arc9")
			return [false, "world %s should have 2 campaign zones" % pid]
		if ArenaLayout.obstacles.size() < 60:
			ArenaLayout.use_world("arc9")
			return [false, "world %s has too few obstacles" % pid]
		for zi in 2:
			var z: Dictionary = ArenaLayout.zone(zi)
			if (
				absf(float(z.spawn_x)) > ArenaLayout.half - 2.0
				or absf(float(z.spawn_z)) > ArenaLayout.half - 2.0
			):
				ArenaLayout.use_world("arc9")
				return [false, "zone %d spawn out of bounds in %s" % [zi, pid]]
			var gates: Array = ArenaLayout.zone_gates(zi)
			if gates.size() < 6:
				ArenaLayout.use_world("arc9")
				return [false, "zone %d has too few gates in %s" % [zi, pid]]
			for g: Dictionary in gates:
				if int(g.zone) != zi:
					ArenaLayout.use_world("arc9")
					return [false, "gate zone mismatch in %s" % pid]
		if ArenaLayout.buildings.size() < 10:
			ArenaLayout.use_world("arc9")
			return [false, "world %s has too few buildings" % pid]
		if (
			ArenaLayout.lamps.size() < 12
			or ArenaLayout.barrels.size() < 12
			or ArenaLayout.phys_props.size() < 20
		):
			ArenaLayout.use_world("arc9")
			return [false, "world %s is missing props/lamps/barrels" % pid]
	ArenaLayout.use_world("arc9")
	return [true, ""]


func test_bot_factory_creates_five_archetypes() -> Array:
	var kinds := ["trooper", "stinger", "sapper", "bulwark", "warden"]
	for k: String in kinds:
		var b := BotFactory.create(k)
		if b == null or b.kind != k:
			return [false, "factory failed for %s" % k]
		if not ResourceLoader.exists(b.model_path):
			return [false, "missing model for %s: %s" % [k, b.model_path]]
		if b.max_hp <= 0.0 or b.move_speed <= 0.0:
			return [false, "bad stats for %s" % k]
	var w := BotFactory.create("warden") as Warden
	if w == null or Warden.HOVER_HEIGHT < 2.0:
		return [false, "warden hover height invalid"]
	return [true, ""]


func test_parry_melee_setting_exists_and_defaults_on() -> Array:
	if not Game.DEFAULT_SETTINGS.has("parry_melee"):
		return [false, "parry_melee missing from DEFAULT_SETTINGS"]
	if not bool(Game.DEFAULT_SETTINGS["parry_melee"]):
		return [false, "parry_melee should default to true"]
	if not Game.settings.has("parry_melee"):
		return [false, "parry_melee missing from live settings"]
	var orig := bool(Game.settings["parry_melee"])
	Game.settings["parry_melee"] = false
	var toggled := not bool(Game.settings["parry_melee"])
	Game.settings["parry_melee"] = orig
	return [toggled, "parry_melee could not be toggled"]
