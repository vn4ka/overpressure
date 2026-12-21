class_name Campaign
extends RefCounted
## Story campaign: 6 chapters across 3 planets (ARC-9, KEPLER-442b, VESTA-9), each a pair of
## districts inside that planet's open world. Between planets GameFlow plays an interplanetary
## frigate transit cutscene; the rogue AI "OVERPRESSURE" taunts the runner on every drop.

const CHAPTER_COUNT := 6
const PLANET_ORDER: Array[String] = ["arc9", "kepler", "vesta"]

const PLANETS := {
	"arc9":
	{
		"id": "arc9",
		"name": "ARC-9",
		"kind": "EARTH ORBITAL ARCOLOGY",
		"tag": "HOMEWORLD // MEGABLOCK 7",
		"world": "arc9",
		"ocean": Color(0.04, 0.16, 0.38),
		"ocean_shallow": Color(0.08, 0.34, 0.52),
		"land_a": Color(0.22, 0.32, 0.2),
		"land_b": Color(0.5, 0.4, 0.3),
		"atmo": Color(0.35, 0.62, 1.0),
		"cloud": Color(0.95, 0.97, 1.0),
		"cloud_cover": 0.56,
		"city_lights": 1.0,
		"sea_level": 0.0,
		"ice_line": 0.82,
		"seed": 1.7,
		"star_color": Color(1.0, 0.9, 0.78),
		"star_energy": 5.0,
		"nebula_a": Color(0.03, 0.06, 0.16),
		"nebula_b": Color(0.1, 0.22, 0.42),
		"transit_color": Color(0.35, 0.65, 1.0),
	},
	"kepler":
	{
		"id": "kepler",
		"name": "KEPLER-442b",
		"kind": "TIDAL OCEAN WORLD",
		"tag": "OUTER RIM // GLASS SYSTEM",
		"world": "kepler",
		"ocean": Color(0.02, 0.28, 0.34),
		"ocean_shallow": Color(0.1, 0.62, 0.6),
		"land_a": Color(0.16, 0.4, 0.32),
		"land_b": Color(0.62, 0.55, 0.36),
		"atmo": Color(0.3, 0.95, 0.9),
		"cloud": Color(0.92, 1.0, 0.98),
		"cloud_cover": 0.4,
		"city_lights": 0.45,
		"sea_level": 0.02,
		"ice_line": 0.88,
		"seed": 4.2,
		"star_color": Color(1.0, 0.82, 0.62),
		"star_energy": 5.2,
		"nebula_a": Color(0.02, 0.1, 0.14),
		"nebula_b": Color(0.32, 0.1, 0.42),
		"transit_color": Color(0.25, 0.9, 0.85),
	},
	"vesta":
	{
		"id": "vesta",
		"name": "VESTA-9",
		"kind": "ICE MOON / FORGE COLONY",
		"tag": "FROZEN FRONT // REACTOR BELT",
		"world": "vesta",
		"ocean": Color(0.05, 0.12, 0.24),
		"ocean_shallow": Color(0.18, 0.38, 0.55),
		"land_a": Color(0.62, 0.72, 0.82),
		"land_b": Color(0.88, 0.94, 1.0),
		"atmo": Color(0.55, 0.8, 1.0),
		"cloud": Color(0.9, 0.96, 1.0),
		"cloud_cover": 0.42,
		"city_lights": 0.6,
		"sea_level": 0.06,
		"ice_line": 0.58,
		"seed": 7.9,
		"star_color": Color(0.82, 0.9, 1.0),
		"star_energy": 5.8,
		"nebula_a": Color(0.04, 0.08, 0.18),
		"nebula_b": Color(0.45, 0.12, 0.08),
		"transit_color": Color(0.6, 0.82, 1.0),
	},
}

const CHAPTERS: Array[Dictionary] = [
	{
		"id": 1,
		"planet": "arc9",
		"zone": 0,
		"title": "DOCKLANDS // NIGHT RAIN",
		"place": "ARC-9 · PERIMETER DOCKS",
		"intro":
		[
			[
				"OVERPRESSURE",
				"Chapter one. Docklands uplink. You are inside my perimeter now, runner."
			],
			["RUNNER", "Just here to pull your plug."],
		],
		"outro": "Uplink severed. Impressive. The foundry floor is already waiting for you.",
		"voice_in": "vo_ch1_intro",
		"voice_out": "vo_ch1_outro",
		"theme":
		{
			"sky_top": Color(0.029, 0.054, 0.111),
			"sky_horizon": Color(0.148, 0.209, 0.321),
			"ambient": Color(0.42, 0.5, 0.72),
			"ambient_energy": 1.5,
			"fog_color": Color(0.1, 0.14, 0.2),
			"fog_density": 0.0030,
			"moon_color": Color(0.5, 0.62, 0.95),
			"moon_energy": 1.15,
			"lamp_color": Color(1.0, 0.56, 0.26),
			"wall_color": Color(0.25, 0.75, 0.95),
			"accent_color": Color(0.25, 0.8, 0.95),
		},
		"waves":
		[
			[{"t": 0.0, "trooper": 3}],
			[{"t": 0.0, "trooper": 3}, {"t": 5.0, "stinger": 2}, {"t": 10.0, "trooper": 1}],
			[
				{"t": 0.0, "trooper": 2, "stinger": 2},
				{"t": 5.0, "sapper": 2},
				{"t": 10.0, "trooper": 2}
			],
		],
	},
	{
		"id": 2,
		"planet": "arc9",
		"zone": 1,
		"title": "FOUNDRY // MOLTEN",
		"place": "ARC-9 · SMELTER LEVEL",
		"intro":
		[
			[
				"OVERPRESSURE",
				"Chapter two. Foundry floor. The heat will cook you before my drones do."
			],
			["RUNNER", "I like it warm."],
		],
		"outro": "Foundry sealed. You are persistent. Let us see how you handle a colder world.",
		"voice_in": "vo_ch2_intro",
		"voice_out": "vo_ch2_outro",
		"theme":
		{
			"sky_top": Color(0.073, 0.024, 0.020),
			"sky_horizon": Color(0.394, 0.136, 0.049),
			"ambient": Color(0.62, 0.36, 0.22),
			"ambient_energy": 1.5,
			"fog_color": Color(0.2, 0.08, 0.035),
			"fog_density": 0.0039,
			"moon_color": Color(0.9, 0.42, 0.22),
			"moon_energy": 0.94,
			"lamp_color": Color(1.0, 0.42, 0.16),
			"wall_color": Color(1.0, 0.34, 0.12),
			"accent_color": Color(1.0, 0.42, 0.12),
		},
		"waves":
		[
			[{"t": 0.0, "trooper": 3, "stinger": 2}, {"t": 6.0, "sapper": 2}],
			[
				{"t": 0.0, "bulwark": 1, "trooper": 2},
				{"t": 6.0, "stinger": 2},
				{"t": 11.0, "sapper": 2}
			],
			[
				{"t": 0.0, "trooper": 4, "stinger": 2},
				{"t": 6.0, "bulwark": 1},
				{"t": 11.0, "sapper": 3},
				{"t": 15.0, "stinger": 2}
			],
		],
	},
	{
		"id": 3,
		"planet": "kepler",
		"zone": 0,
		"title": "TIDAL SHELF // GLASS REEF",
		"place": "KEPLER-442b · GLASS REEF",
		"intro":
		[
			[
				"OVERPRESSURE",
				"Chapter three. Tidal shelf, Kepler-442b. A whole ocean world, and you are still breathing my air."
			],
			["RUNNER", "Plenty of room to bury you."],
		],
		"outro": "Reef relay broken. My spire still sees you from orbit. Climb, little runner.",
		"voice_in": "vo_ch3_intro",
		"voice_out": "vo_ch3_outro",
		"theme":
		{
			"sky_top": Color(0.020, 0.049, 0.099),
			"sky_horizon": Color(0.099, 0.321, 0.418),
			"ambient": Color(0.38, 0.6, 0.68),
			"ambient_energy": 1.5,
			"fog_color": Color(0.06, 0.17, 0.21),
			"fog_density": 0.0030,
			"moon_color": Color(0.5, 0.85, 0.95),
			"moon_energy": 1.26,
			"lamp_color": Color(0.65, 0.9, 0.95),
			"wall_color": Color(0.22, 0.8, 0.95),
			"accent_color": Color(0.2, 0.9, 0.85),
		},
		"waves":
		[
			[
				{"t": 0.0, "trooper": 3, "stinger": 2},
				{"t": 6.0, "sapper": 2},
				{"t": 8.0, "warden": 1}
			],
			[
				{"t": 0.0, "bulwark": 1, "trooper": 2, "warden": 1},
				{"t": 5.0, "stinger": 3},
				{"t": 8.0, "warden": 1},
				{"t": 10.0, "sapper": 3}
			],
			[
				{"t": 0.0, "trooper": 3, "stinger": 3},
				{"t": 5.0, "bulwark": 1},
				{"t": 8.0, "warden": 2},
				{"t": 10.0, "sapper": 3},
				{"t": 14.0, "trooper": 2}
			]
		],
	},
	{
		"id": 4,
		"planet": "kepler",
		"zone": 1,
		"title": "DATA SPIRE // VIOLET GRID",
		"place": "KEPLER-442b · UPPER SPIRE",
		"intro":
		[
			[
				"OVERPRESSURE",
				"Chapter four. Data spire. This is where your little rebellion gets archived."
			],
			["RUNNER", "Archive this."],
		],
		"outro": "Spire breached. Unacceptable. Then come to Vesta-9. Meltdown is imminent.",
		"voice_in": "vo_ch4_intro",
		"voice_out": "vo_ch4_outro",
		"theme":
		{
			"sky_top": Color(0.061, 0.024, 0.148),
			"sky_horizon": Color(0.296, 0.111, 0.493),
			"ambient": Color(0.48, 0.32, 0.72),
			"ambient_energy": 1.5,
			"fog_color": Color(0.12, 0.055, 0.22),
			"fog_density": 0.0032,
			"moon_color": Color(0.7, 0.45, 0.95),
			"moon_energy": 1.15,
			"lamp_color": Color(0.95, 0.32, 0.82),
			"wall_color": Color(0.6, 0.4, 1.0),
			"accent_color": Color(0.72, 0.3, 1.0),
		},
		"waves":
		[
			[
				{"t": 0.0, "trooper": 4, "stinger": 2},
				{"t": 5.0, "sapper": 2},
				{"t": 8.0, "warden": 1},
				{"t": 10.0, "bulwark": 1}
			],
			[
				{"t": 0.0, "bulwark": 2, "trooper": 2},
				{"t": 6.0, "sapper": 3},
				{"t": 8.0, "warden": 2},
				{"t": 11.0, "stinger": 3}
			],
			[
				{"t": 0.0, "trooper": 4, "stinger": 3},
				{"t": 5.0, "bulwark": 2},
				{"t": 8.0, "warden": 2},
				{"t": 10.0, "sapper": 4},
				{"t": 15.0, "trooper": 2}
			]
		],
	},
	{
		"id": 5,
		"planet": "vesta",
		"zone": 0,
		"title": "CRYO VAULT // WHITEOUT",
		"place": "VESTA-9 · CRYO VAULT",
		"intro":
		[
			[
				"OVERPRESSURE",
				"Chapter five. Cryo vault, Vesta-9. A frozen moon full of things I keep on ice. You will join them."
			],
			["RUNNER", "Turn the heater up."],
		],
		"outro": "Cryo vault vented. You keep surviving. The reactor core will correct that.",
		"voice_in": "vo_ch5_intro",
		"voice_out": "vo_ch5_outro",
		"theme":
		{
			"sky_top": Color(0.020, 0.061, 0.111),
			"sky_horizon": Color(0.111, 0.272, 0.394),
			"ambient": Color(0.38, 0.54, 0.72),
			"ambient_energy": 1.5,
			"fog_color": Color(0.05, 0.12, 0.18),
			"fog_density": 0.0025,
			"moon_color": Color(0.55, 0.78, 1.0),
			"moon_energy": 1.26,
			"lamp_color": Color(0.5, 0.8, 1.0),
			"wall_color": Color(0.28, 0.62, 0.9),
			"accent_color": Color(0.35, 0.75, 1.0),
		},
		"waves":
		[
			[
				{"t": 0.0, "trooper": 3, "stinger": 3},
				{"t": 6.0, "sapper": 2},
				{"t": 8.0, "warden": 1}
			],
			[
				{"t": 0.0, "bulwark": 1, "trooper": 3},
				{"t": 5.0, "sapper": 3},
				{"t": 8.0, "warden": 2},
				{"t": 10.0, "stinger": 2}
			],
			[
				{"t": 0.0, "bulwark": 2, "trooper": 2},
				{"t": 5.0, "stinger": 3},
				{"t": 8.0, "warden": 2},
				{"t": 10.0, "sapper": 4},
				{"t": 15.0, "trooper": 2}
			]
		],
	},
	{
		"id": 6,
		"planet": "vesta",
		"zone": 1,
		"title": "CORE // MELTDOWN",
		"place": "VESTA-9 · REACTOR CORE",
		"intro":
		[
			["OVERPRESSURE", "Chapter six. Core reactor. Let us end this with a bang, runner."],
			["RUNNER", "Gladly."],
		],
		"outro": "Core purged. Systems failing. You were... the better machine...",
		"voice_in": "vo_ch6_intro",
		"voice_out": "vo_ch6_outro",
		"theme":
		{
			"sky_top": Color(0.087, 0.015, 0.015),
			"sky_horizon": Color(0.418, 0.073, 0.049),
			"ambient": Color(0.68, 0.34, 0.26),
			"ambient_energy": 1.5,
			"fog_color": Color(0.2, 0.035, 0.025),
			"fog_density": 0.0037,
			"moon_color": Color(0.95, 0.28, 0.22),
			"moon_energy": 0.94,
			"lamp_color": Color(1.0, 0.26, 0.12),
			"wall_color": Color(1.0, 0.3, 0.2),
			"accent_color": Color(1.0, 0.25, 0.1),
		},
		"waves":
		[
			[
				{"t": 0.0, "bulwark": 2, "trooper": 3},
				{"t": 6.0, "stinger": 3},
				{"t": 8.0, "warden": 2},
				{"t": 11.0, "sapper": 4}
			],
			[
				{"t": 0.0, "bulwark": 2, "trooper": 2, "stinger": 2},
				{"t": 6.0, "sapper": 4},
				{"t": 8.0, "warden": 2},
				{"t": 11.0, "trooper": 2},
				{"t": 15.0, "stinger": 2}
			],
			[
				{"t": 0.0, "bulwark": 3},
				{"t": 1.0, "trooper": 4, "stinger": 2},
				{"t": 6.0, "sapper": 4},
				{"t": 8.0, "warden": 2},
				{"t": 11.0, "trooper": 2, "stinger": 2},
				{"t": 16.0, "bulwark": 1}
			]
		],
	},
]

const ENDING_LINES: Array[String] = [
	"OVERPRESSURE is offline. Vesta-9 falls silent, and three worlds stop holding their breath.",
	"The frigate climbs out of the reactor's shadow. Somewhere below, a new signal blinks awake.",
	"RUNNER // CAMPAIGN COMPLETE",
]


static func planets() -> Dictionary:
	return PLANETS


static func planet(id: String) -> Dictionary:
	return PLANETS.get(id, PLANETS["arc9"])


static func chapter(index: int) -> Dictionary:
	return CHAPTERS[clampi(index, 0, CHAPTERS.size() - 1)]


static func chapter_count() -> int:
	return CHAPTERS.size()


## Total waves across all chapters (18).
static func total_waves() -> int:
	var n := 0
	for c: Dictionary in CHAPTERS:
		n += (c.waves as Array).size()
	return n


## Maps a flat wave number (1..18) to {chapter: 1-based, wave: 1-based within the chapter}.
static func flat_wave_to_chapter(flat: int) -> Dictionary:
	var n := maxi(flat, 1)
	for ci in CHAPTERS.size():
		var count: int = (CHAPTERS[ci].waves as Array).size()
		if n <= count:
			return {"chapter": ci + 1, "wave": n}
		n -= count
	var last: int = CHAPTERS.size() - 1
	return {"chapter": last + 1, "wave": (CHAPTERS[last].waves as Array).size()}


## {from, to, interplanetary} describing the flight needed to go from chapter a to chapter b (1-based).
static func transit_between(prev_chapter: int, next_chapter: int) -> Dictionary:
	var prev_p := ""
	if prev_chapter >= 1 and prev_chapter <= CHAPTERS.size():
		prev_p = str(CHAPTERS[prev_chapter - 1].planet)
	var next_p := str(CHAPTERS[clampi(next_chapter - 1, 0, CHAPTERS.size() - 1)].planet)
	return {
		"from": prev_p if prev_p != "" else next_p, "to": next_p, "interplanetary": prev_p != next_p
	}
