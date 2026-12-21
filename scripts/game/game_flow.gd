class_name GameFlow
extends Node3D
## Main game orchestrator: builds the world and runs the 3-planet story campaign
## (title -> interplanetary transit -> chapter districts -> ending), style/score, slow-motion,
## announcer, HUD updates, settings integration and debug hooks for playtests.

enum St { TITLE, PLAYING, VICTORY, DEFEATED, TRANSIT }

const MAX_ALIVE := 8
const SPAWN_WARN_TIME := 0.85
const INTERMISSION_TIME := 4.5
## Flavour lines shown under each kinetic feed headline.
const STYLE_SUBS := {
	"kill": "target down",
	"kill_elite": "elite neutralized",
	"kill_heavy": "heavy neutralized",
	"boss_kill": "reactor core purged",
	"parry": "reflect · heal +12",
	"parry_kill": "deflect kill",
	"wave_parry": "deflect shockwave · counterblast",
	"wave_rider": "shockwave launch",
	"wave_dash": "wave window dash",
	"airburst": "rocket airburst",
	"core_snipe": "core shot",
	"weakpoint": "critical hit",
	"double_kill": "2 fast kills",
	"triple_kill": "3 fast kills",
	"multi_kill": "multi-kill chain",
	"close_call": "close call",
	"wave_clear": "wave cleared",
	"barrel_kill": "barrel chain",
	"slam": "ground slam",
	"slam_aerial": "aerial slam",
	"blade_kill": "cleaver finisher",
	"thump_kill": "thumper kill",
	"relay": "pylon down · EMP",
	"relay_overload": "overload zone 10s",
	"pressure_vent": "overpressure vent",
	"disarm": "part removed",
	"line_rider": "mag-line wave rider",
	"data_core": "poi archive · +15 pressure",
}
const ANN := "res://assets/audio/voice/announcer/"
const SFX := "res://assets/audio/sfx/"
const MUS := "res://assets/audio/music/"

var state: int = St.TITLE
var paused := false
var _mode := "campaign"  # campaign / endless / training
var ng_plus := false
var _training_t := 0.0
var _training_next := 0
var arena: Arena
var player: Player
var squad: SquadDirector
var hud: Hud
var transit: TransitScene
var entities: Node3D
var title_cam: Camera3D
var gpu_swarm: GpuSwarm

# campaign / wave state
var chapter_idx := 0
## 1-based current chapter number (read-only property for HUD/playtest checks).
var chapter: int:
	get:
		return chapter_idx + 1
var chapter_complete := false
var campaign_finished := false
var wave := 0
var wave_time := 0.0
var wave_events: Array = []
var wave_event_idx := 0
var wave_active := false
var intermission_t := 0.0
var pending_spawns: Array = []

# transit state
var _transit_target_chapter := 1

# story subtitles
var _subtitle_queue: Array = []
var _story_delay := 0.0

# style / score
var style_points := 0.0
var style_score := 0
var rank_idx := 0
var _style_idle := 0.0

# stats
var kills := 0
var parries := 0
var wave_jumps := 0
var airbursts := 0
var slams := 0
var waves_cleared := 0
var peak_rank_idx := 0
var run_time := 0.0
var _last_kill_t := -10.0
var _combo := 0
var _rng := RandomNumberGenerator.new()
var _slowmo_token := 0
var _t := 0.0
var _quip_cd: Dictionary = {}
var _quip_global_t := -100.0
var _tip_cd: Dictionary = {}
var relays_destroyed := 0
var disarms := 0
var wave_parries := 0
var overloads := 0
var data_cores := 0

# procedural world / seeds (M3)
var run_seed := 0
var _prepared_chapter := -1
var _prepared_seed := 0
var _prepared_planet := ""
var _prepared_layout: Dictionary = {}
var _endless_planet := "arc9"
var _endless_transit := false
var _endless_next_wave := 1
var _prop_marker: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_flow")
	Engine.time_scale = 1.0
	get_tree().paused = false
	_rng.randomize()
	ArenaLayout.use_world("arc9")
	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)
	entities = Node3D.new()
	entities.name = "Entities"
	entities.add_to_group("entities")
	entities.add_to_group("fx_root")
	add_child(entities)
	gpu_swarm = GpuSwarm.new()
	gpu_swarm.name = "GpuSwarm"
	add_child(gpu_swarm)
	squad = SquadDirector.new()
	squad.name = "Squad"
	add_child(squad)
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.died.connect(_on_player_died)
	player.damaged.connect(_on_player_damaged)
	player.parry_succeeded.connect(_on_player_parry_succeeded)
	player.wave_jumped.connect(_on_player_wave_jumped)
	player.slammed.connect(_on_player_slammed)
	player.pressure_vented.connect(_on_player_vented)
	player.wave_dashed.connect(_on_player_wave_dashed)
	player.line_rode.connect(_on_player_line_roded)
	player.rescued.connect(_on_player_rescued)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.menu_action.connect(_on_menu_action)
	transit = TransitScene.new()
	transit.name = "Transit"
	add_child(transit)
	title_cam = Camera3D.new()
	title_cam.fov = 58.0
	title_cam.near = 0.05
	title_cam.far = 460.0
	add_child(title_cam)
	go_title()


# ------------------------------------------------------------------ campaign helpers
func _chapter() -> Dictionary:
	return Campaign.chapter(chapter_idx)


func _chapter_waves() -> Array:
	return _chapter().waves


func _unlocked_chapter() -> int:
	var d := Game.load_game(0)
	return clampi(int(d.get("chapter", 1)), 1, Campaign.CHAPTER_COUNT)


func _voice(name: String, vol: float = 0.0) -> void:
	if name == "":
		return
	var path := ANN + name + ".wav"
	if ResourceLoader.exists(path):
		Audio.play_sfx(path, vol, 1.0, "Voice")


## Throttled OVERPRESSURE combat quip: plays the vo_q_<key> line + a subtitle line.
func _quip(key: String, min_interval: float = 14.0) -> void:
	if not Campaign.QUIPS.has(key):
		return
	if _t < float(_quip_cd.get(key, -100.0)) or _t - _quip_global_t < 3.5:
		return
	_quip_cd[key] = _t + min_interval
	_quip_global_t = _t
	var line: Array = Campaign.QUIPS[key]
	_voice(Campaign.quip_voice(key), -3.0)
	if hud != null:
		hud.show_subtitle(str(line[0]), str(line[1]), 3.0)


## Story-critical quip that always plays (boss intro / phase / death).
func _quip_force(key: String) -> void:
	if not Campaign.QUIPS.has(key):
		return
	_quip_global_t = _t
	_quip_cd[key] = _t + 60.0
	var line: Array = Campaign.QUIPS[key]
	_voice(Campaign.quip_voice(key), -1.5)
	if hud != null:
		hud.show_subtitle(str(line[0]), str(line[1]), 3.4)


func _has_voice(name: String) -> bool:
	return ResourceLoader.exists(ANN + name + ".wav")


## One-shot contextual tutorial tip (HUD tip strip).
func _tip(key: String, duration: float = 4.5) -> void:
	if _tip_cd.has(key) or not Campaign.TIPS.has(key):
		return
	_tip_cd[key] = true
	if hud != null:
		hud.tip(str(Campaign.TIPS[key]), duration)


func _start_story(lines: Array, voice_name: String, first_delay: float) -> void:
	_subtitle_queue.clear()
	if hud != null:
		hud.clear_subtitle()
	for l: Variant in lines:
		if l is Array and (l as Array).size() >= 2:
			_subtitle_queue.append({"speaker": str(l[0]), "text": str(l[1])})
	_story_delay = first_delay
	_voice(voice_name, -1.0)


# ------------------------------------------------------------------ seeds / procedural worlds (M3)
func _random_seed() -> int:
	return _rng.randi_range(100000, 999999)


func _title_seed() -> int:
	var sv := Game.load_game(0)
	if sv.has("seed") and int(sv.get("seed", 0)) > 0:
		return int(sv.seed)
	return _random_seed()


func _planet_template_chapter(planet_id: String) -> int:
	match planet_id:
		"kepler":
			return 3
		"vesta":
			return 5
	return 1


## Generates + validates the procedural district for campaign chapter `n` with the current run seed.
func _prepare_world(n: int) -> Dictionary:
	var ch := Campaign.chapter(n - 1)
	var planet_id := str(ch.planet)
	var t0 := Time.get_ticks_msec()
	var layout: Dictionary = WorldGen.generate(planet_id, run_seed, n)
	var probs := WorldGen.validate(layout)
	var ms := Time.get_ticks_msec() - t0
	_prepared_chapter = n
	_prepared_seed = run_seed
	_prepared_planet = planet_id
	_prepared_layout = layout
	(
		Dev
		. log_event(
			"world_generated",
			{
				"planet": planet_id,
				"seed": run_seed,
				"chapter": n,
				"ms": ms,
				"sig": int(layout.get("signature", 0)),
				"valid": probs.is_empty(),
				"problems": probs.slice(0, 3),
			}
		)
	)
	return layout


func _ensure_prepared_world(n: int, planet_id: String) -> Dictionary:
	if (
		not _prepared_layout.is_empty()
		and _prepared_chapter == n
		and _prepared_seed == run_seed
		and _prepared_planet == planet_id
	):
		return _prepared_layout
	return _prepare_world(n)


# ------------------------------------------------------------------ state transitions
func go_title() -> void:
	state = St.TITLE
	paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	if transit != null and transit.active:
		transit.end()
	arena.set_render_enabled(true)
	if gpu_swarm != null:
		gpu_swarm.visible = true
	if ArenaLayout.generated or ArenaLayout.world != "arc9":
		ArenaLayout.use_world("arc9")
		arena.load_world("arc9")
		squad.nav = NavGrid.new()
	_clear_world()
	_endless_transit = false
	_prepared_layout = {}
	_prepared_chapter = -1
	run_seed = _title_seed()
	if hud != null:
		hud.set_seed(run_seed)
	chapter_complete = false
	campaign_finished = false
	_mode = "campaign"
	ng_plus = false
	chapter_idx = 0
	wave = 0
	wave_active = false
	intermission_t = 0.0
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	_subtitle_queue.clear()
	_reset_stats()
	squad.combat_active = false
	player.hp = 100.0
	player.alive = true
	player.training_mode = false
	player.teleport(Vector3(ArenaLayout.player_spawn.x, 0.06, ArenaLayout.player_spawn.y), 0.0)
	player.set_active(false)
	player.camera.current = false
	title_cam.current = true
	arena.apply_theme(Campaign.CHAPTERS[0].theme)
	arena.set_holo_text(str(Campaign.CHAPTERS[0].get("holo", "")))
	arena.set_holograms_visible(false)  # avoid in-world text clashing with the title wordmark
	arena.apply_graphics(Game.settings)
	hud.show_title()
	Audio.play_music(MUS + "amb_loop.ogg", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Starts the campaign at chapter `chapter` (1..6); < 0 = continue from save (or chapter 1).
## Plays the interplanetary transit cutscene before the drop (unless Dev.skip_transit).
func start_game(chapter: int = -1, plus_mode: bool = false, seed_override: int = -1) -> void:
	_mode = "campaign"
	ng_plus = plus_mode
	if seed_override > 0:
		run_seed = seed_override
	elif plus_mode:
		var ns := Game.get_ng_seed()
		run_seed = ns if ns > 0 else _random_seed()
	if chapter < 0:
		var sv := Game.load_game(0)
		chapter = clampi(int(sv.get("chapter", 1)), 1, Campaign.CHAPTER_COUNT)
		if sv.has("seed") and int(sv.get("seed", 0)) > 0:
			run_seed = int(sv.seed)
	if run_seed <= 0:
		run_seed = _random_seed()
	chapter = clampi(chapter, 1, Campaign.CHAPTER_COUNT)
	if hud != null:
		hud.set_seed(run_seed)
	if Dev.skip_transit:
		_start_chapter_run(chapter)
	else:
		_begin_transit_to(chapter)


## New Game+: replays the whole campaign with tougher enemies and higher aggression (new seed).
func start_ng_plus() -> void:
	run_seed = Game.get_ng_seed()
	if run_seed <= 0:
		run_seed = _random_seed()
	Game.save_game({"chapter": 1, "planet": "arc9", "seed": run_seed}, 0)
	start_game(1, true, run_seed)


## Endless mode: random planet + seed, escalating waves; every 5 waves the sector shifts (transit).
func start_endless() -> void:
	_mode = "endless"
	ng_plus = false
	_endless_transit = false
	_endless_planet = Campaign.PLANET_ORDER[_rng.randi_range(0, Campaign.PLANET_ORDER.size() - 1)]
	run_seed = _random_seed()
	_start_chapter_run(_planet_template_chapter(_endless_planet))
	wave_active = false
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	intermission_t = 0.0
	_subtitle_queue.clear()
	if hud != null:
		hud.clear_subtitle()
	hud.banner(
		"ENDLESS MODE",
		(
			"SHIFTING SECTORS — BEST WAVE %d · SEED %d"
			% [int(Game.get_best(0, "endless").get("waves", 0)), run_seed]
		),
		2.6,
		Hud.COL_ACCENT
	)
	_begin_intermission(1.8, 1)


## Training range: free roam in a quiet district (fixed seed 1337) with respawning dummies.
func start_training() -> void:
	_mode = "training"
	ng_plus = false
	_endless_transit = false
	run_seed = 1337
	_start_chapter_run(1)
	wave = 0
	wave_active = false
	intermission_t = 0.0
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	_subtitle_queue.clear()
	if hud != null:
		hud.clear_subtitle()
		hud.hide_boss()
		hud.banner(
			"TRAINING RANGE",
			"FREE ROAM · SEED 1337 · SHOOT · PARRY · PRACTICE MOVEMENT · Q = TITLE",
			3.4,
			Hud.COL_CYAN
		)
	_training_t = 0.0
	_training_next = 0
	_start_story([], "", 0.0)
	_subtitle_queue.clear()
	_spawn_training_dummies()


const TRAINING_KINDS: Array[String] = [
	"trooper", "trooper", "stinger", "sapper", "warden", "bulwark"
]


func _spawn_training_dummies() -> void:
	var z: Dictionary = ArenaLayout.zone(0)
	var cx := float(z.cx)
	var cz := float(z.cz)
	var ring := [
		Vector2(0.0, -7.5),
		Vector2(6.5, -5.5),
		Vector2(-6.5, -5.0),
		Vector2(5.5, 4.2),
		Vector2(-5.5, 4.6),
		Vector2(0.0, 8.8),
	]
	for i in TRAINING_KINDS.size():
		var pos := Vector3(cx + ring[i].x, 0.05, cz + ring[i].y)
		if squad.nav != null:
			pos = squad.nav.clamp_free_point(pos)
		_spawn_spawned(TRAINING_KINDS[i], pos)


func _update_training(delta: float) -> void:
	_training_t -= delta
	if _training_t <= 0.0 and squad.alive_count() < 4:
		_training_t = 2.4
		var kind: String = TRAINING_KINDS[_training_next % TRAINING_KINDS.size()]
		_training_next += 1
		var z: Dictionary = ArenaLayout.zone(0)
		var a := float(_training_next) * 1.7
		var pos := Vector3(float(z.cx) + sin(a) * 9.0, 0.05, float(z.cz) + cos(a) * 9.0)
		if squad.nav != null:
			pos = squad.nav.clamp_free_point(pos)
		_spawn_spawned(kind, pos)


func _endless_wave_events(w: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + w * 37
	var pool: Array[String] = ["trooper", "stinger", "sapper", "trooper", "stinger"]
	if w >= 2:
		pool.append("bulwark")
	if w >= 3:
		pool.append("warden")
	if w >= 4:
		pool.append_array(["trooper_elite", "stinger_elite", "sapper_elite"])
	if w >= 6:
		pool.append_array(["warden_elite", "bulwark_elite"])
	var groups := 2 + mini(1 + w / 3, 2)
	var events: Array = []
	for gi in groups:
		var ev: Dictionary = {"t": float(gi) * 5.2}
		var want := 4 + mini(w / 2, 4) + (1 if gi == 0 else 0)
		var added := 0
		var guard := 0
		while added < want and guard < 60:
			guard += 1
			var kind: String = pool[rng.randi_range(0, pool.size() - 1)]
			if int(ev.get(kind, 0)) >= 4:
				continue
			ev[kind] = int(ev.get(kind, 0)) + 1
			added += 1
		events.append(ev)
	return events


## Launches the interplanetary / sub-orbital flight cutscene toward chapter `n`.
func _begin_transit_to(n: int) -> void:
	n = clampi(n, 1, Campaign.CHAPTER_COUNT)
	chapter_idx = n - 1
	state = St.TRANSIT
	paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	_clear_world()
	squad.combat_active = false
	_subtitle_queue.clear()
	arena.set_render_enabled(false)
	if gpu_swarm != null:
		gpu_swarm.visible = false
	wave = 0
	wave_active = false
	intermission_t = 0.0
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	_reset_stats()
	player.set_active(false)
	player.camera.current = false
	title_cam.current = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_transit_target_chapter = n
	var ch := Campaign.chapter(n - 1)
	var t: Dictionary = Campaign.transit_between(n - 1, n)
	var from_id := str(t.from)
	var to_id := str(t.to)
	var inter := bool(t.interplanetary)
	var to_p: Dictionary = Campaign.planet(to_id)
	var from_p: Dictionary = (
		Campaign.planet(from_id)
		if n > 1
		else {"name": "ORBIT", "kind": "HIGH ANCHORAGE", "tag": "INSERTION VECTOR"}
	)
	_prepare_world(n)
	transit.begin(from_id, to_id, inter)
	(
		hud
		. show_transit(
			{
				"kind": "INTERPLANETARY TRANSIT" if inter else "SUB-ORBITAL DROPSHIP TRANSIT",
				"from": from_p,
				"to": to_p,
				"chapter": n,
				"title": str(ch.title),
				"place": str(ch.place),
			}
		)
	)
	Audio.stop_music(0.6)
	Audio.play_sfx(SFX + "ui_start.wav", -4.0, 0.7)
	Dev.log_event(
		"transit_started", {"chapter": n, "from": from_id, "to": to_id, "interplanetary": inter}
	)


func _finish_transit() -> void:
	if _endless_transit:
		_endless_transit = false
		if transit != null:
			transit.end()
		if hud != null:
			hud.hide_transit()
		var etarget := _planet_template_chapter(_endless_planet)
		_start_chapter_run(etarget, true)
		Dev.log_event(
			"endless_arrived",
			{"planet": _endless_planet, "wave": _endless_next_wave, "seed": run_seed}
		)
		return
	var target := _transit_target_chapter
	if transit != null:
		transit.end()
	if hud != null:
		hud.hide_transit()
	Dev.log_event("transit_arrived", {"chapter": target})
	_start_chapter_run(target)


func _start_chapter_run(n: int, resume_endless: bool = false) -> void:
	n = clampi(n, 1, Campaign.CHAPTER_COUNT)
	var ch := Campaign.chapter(n - 1)
	var planet_id := str(ch.planet)
	chapter_idx = n - 1
	state = St.PLAYING
	paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	chapter_complete = false
	campaign_finished = false
	if transit != null:
		transit.end()
	if hud != null:
		hud.hide_transit()
	_clear_world()
	if not resume_endless:
		_reset_stats()
	wave = 0
	wave_active = false
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	_subtitle_queue.clear()
	# procedural district for (planet, run seed, chapter); prepared during transit when possible
	var layout := _ensure_prepared_world(n, planet_id)
	ArenaLayout.use_layout(layout)
	arena.set_render_enabled(true)
	arena.load_world(planet_id)
	if gpu_swarm != null:
		gpu_swarm.visible = true
	squad.nav = NavGrid.new()
	squad.combat_active = true
	squad.difficulty = 0.9
	squad.wave = 1
	arena.apply_theme(ch.get("theme", {}))
	arena.set_holo_text(str(ch.get("holo", "")))
	arena.set_holograms_visible(true)
	arena.apply_graphics(Game.settings)
	if resume_endless:
		player.hp = clampf(player.hp + 30.0, 0.0, player.max_hp)
		relays_destroyed = 0
	else:
		player.hp = 100.0
	player.alive = true
	player.training_mode = _mode == "training"
	player.velocity = Vector3.ZERO
	player.bhop_count = 0
	player.slam_active = false
	var z: Dictionary = ArenaLayout.zone(int(ch.zone))
	player.teleport(Vector3(float(z.spawn_x), 0.06, float(z.spawn_z)), float(z.spawn_yaw))
	player.aim_at(Vector3(float(z.cx), 1.3, float(z.cz)))
	if not resume_endless:
		player.weapons.reset_loadout()
	player.set_active(true)
	title_cam.current = false
	player.camera.current = true
	hud.set_seed(run_seed)
	hud.show_play()
	Audio.play_sfx(SFX + "ui_start.wav", -2.0)
	var track := MUS + "combat_%s.ogg" % planet_id
	Audio.play_music(track if ResourceLoader.exists(track) else MUS + "combat_loop.ogg", 1.4)
	var planet_name := str(Campaign.planet(planet_id).name)
	hud.update_relays(0, ArenaLayout.relays.size())
	if resume_endless:
		hud.banner(
			"ENDLESS  ·  WAVE %02d" % _endless_next_wave,
			"SECTOR %s  ·  SEED %d" % [planet_name, run_seed],
			2.4,
			Hud.COL_CYAN
		)
		_begin_intermission(2.0, _endless_next_wave, true)
		Dev.log_event(
			"endless_sector",
			{
				"planet": planet_id,
				"seed": run_seed,
				"wave": _endless_next_wave,
				"sig": ArenaLayout.layout_sig
			}
		)
		return
	var mod_name := str(ch.get("modifier", ""))
	var seed_note := ("  ·  SEED %d" % run_seed) if _mode == "campaign" else ""
	hud.banner(
		"CHAPTER %02d  ·  %s" % [n, planet_name],
		str(ch.title) + (("  ·  " + mod_name) if mod_name != "" else "") + seed_note,
		3.2,
		Hud.COL_ACCENT
	)
	_start_story(ch.get("intro", []), str(ch.get("voice_in", "")), 2.8)
	_begin_intermission(2.6, 1, true)
	(
		Dev
		. log_event(
			"chapter_started",
			{
				"chapter": n,
				"planet": planet_id,
				"zone": int(ch.zone),
				"spawn": [float(z.spawn_x), float(z.spawn_z)],
				"seed": run_seed,
				"sig": ArenaLayout.layout_sig,
				"mode": _mode,
			}
		)
	)


func _reset_stats() -> void:
	style_points = 0.0
	style_score = 0
	rank_idx = 0
	peak_rank_idx = 0
	_style_idle = 0.0
	kills = 0
	parries = 0
	wave_jumps = 0
	airbursts = 0
	slams = 0
	waves_cleared = 0
	run_time = 0.0
	_last_kill_t = -10.0
	_combo = 0
	_slowmo_token += 1
	_story_delay = 0.0
	_quip_cd.clear()
	_tip_cd.clear()
	_quip_global_t = -100.0
	relays_destroyed = 0
	disarms = 0
	wave_parries = 0
	overloads = 0
	data_cores = 0
	if hud != null:
		hud.update_relays(0, ArenaLayout.relays.size())
		hud.hide_boss()
	arena.set_meltdown_off(false)
	if player != null and player.weapons != null:
		player.set_style_boost(false)


func _spawn_pos() -> Vector3:
	if state == St.TITLE or chapter_idx < 0:
		return Vector3(ArenaLayout.player_spawn.x, 0.06, ArenaLayout.player_spawn.y)
	var z: Dictionary = ArenaLayout.zone(int(_chapter().zone))
	return Vector3(float(z.spawn_x), 0.06, float(z.spawn_z))


func _clear_world() -> void:
	if squad != null:
		squad.clear()
	if entities != null:
		for c in entities.get_children():
			c.queue_free()
	pending_spawns.clear()


func _stats() -> Dictionary:
	return {
		"chapter": chapter_idx + 1,
		"planet": str(_chapter().planet),
		"waves_cleared": waves_cleared,
		"kills": kills,
		"score": style_score,
		"peak_rank": Style.RANKS[clampi(peak_rank_idx, 0, Style.RANKS.size() - 1)],
		"parries": parries,
		"wave_jumps": wave_jumps,
		"airbursts": airbursts,
		"slams": slams,
		"disarms": disarms,
		"wave_parries": wave_parries,
		"overloads": overloads,
		"data_cores": data_cores,
		"relays": relays_destroyed,
		"time": "%d:%02d" % [int(run_time) / 60, int(run_time) % 60],
		"seed": run_seed,
	}


# ------------------------------------------------------------------ waves & chapters
func _begin_intermission(seconds: float, next_wave: int, silent: bool = false) -> void:
	intermission_t = seconds
	wave = next_wave
	wave_active = false
	wave_events = []
	wave_event_idx = 0
	if not silent:
		hud.banner("WAVE %02d" % wave, "INCOMING", 1.4, Hud.COL_CYAN)


func start_wave(n: int) -> void:
	if _mode == "endless":
		_start_endless_wave(n)
		return
	var waves := _chapter_waves()
	wave = clampi(n, 1, waves.size())
	wave_events = waves[wave - 1]
	wave_event_idx = 0
	wave_time = 0.0
	wave_active = true
	intermission_t = 0.0
	var flat_wave := chapter_idx * 3 + wave
	squad.wave = flat_wave
	squad.difficulty = (
		(0.86 + 0.035 * float(flat_wave)) * Game.diff_aggression() * (1.12 if ng_plus else 1.0)
	)
	Audio.play_sfx(SFX + "wave_horn.wav", -4.0)
	var boss_wave := false
	for ev: Dictionary in wave_events:
		if int(ev.get("overpressure_core", 0)) > 0:
			boss_wave = true
	if boss_wave:
		_voice(Campaign.wave_voice(chapter_idx, wave), -2.0)
		hud.banner("OVERPRESSURE CORE", "FINAL WAVE — DESTROY THE CORE", 2.2, Hud.COL_RED)
		Audio.play_music(MUS + "boss_loop.ogg", 0.8)
	else:
		_voice(Campaign.wave_voice(chapter_idx, wave), -2.0)
		hud.banner("WAVE %02d" % wave, "ENGAGE", 1.2, Hud.COL_TEXT)
	Dev.log_event("wave_started", {"chapter": chapter_idx + 1, "wave": wave, "flat": flat_wave})


func _start_endless_wave(n: int) -> void:
	wave = clampi(n, 1, 999)
	wave_events = _endless_wave_events(wave)
	wave_event_idx = 0
	wave_time = 0.0
	wave_active = true
	intermission_t = 0.0
	var flat_wave := 3 + wave
	squad.wave = flat_wave
	squad.difficulty = (0.92 + 0.045 * float(wave)) * Game.diff_aggression()
	Audio.play_sfx(SFX + "wave_horn.wav", -4.0)
	hud.banner("ENDLESS  ·  WAVE %02d" % wave, "OPEN CITY SURVIVAL", 1.3, Hud.COL_CYAN)
	Dev.log_event("wave_started", {"mode": "endless", "wave": wave})


func _update_wave(delta: float) -> void:
	if intermission_t > 0.0:
		intermission_t -= delta
		if intermission_t <= 0.0:
			intermission_t = 0.0
			start_wave(wave)
		return
	if not wave_active:
		return
	wave_time += delta
	while (
		wave_event_idx < wave_events.size()
		and wave_time >= float(wave_events[wave_event_idx].get("t", 0.0))
	):
		var ev: Dictionary = wave_events[wave_event_idx]
		wave_event_idx += 1
		var order := 0
		for kind: String in ev:
			if kind == "t":
				continue
			for _i in int(ev[kind]):
				var gate := _pick_gate(order)
				_queue_spawn(kind, gate, SPAWN_WARN_TIME + 0.25 * float(order))
				order += 1
	var i := 0
	while i < pending_spawns.size():
		var p: Dictionary = pending_spawns[i]
		p["t"] = float(p["t"]) - delta
		if float(p["t"]) <= 0.0:
			if squad.alive_count() < MAX_ALIVE:
				_spawn_bot(str(p["kind"]), int(p["gate"]), 1.0 + 0.03 * float(squad.wave - 1))
				pending_spawns.remove_at(i)
				continue
			elif float(p["t"]) < -0.4:
				arena.alert_gate(int(p["gate"]))
				p["t"] = SPAWN_WARN_TIME
		i += 1
	if (
		wave_event_idx >= wave_events.size()
		and pending_spawns.is_empty()
		and squad.alive_count() == 0
	):
		_on_wave_cleared()


func _pick_gate(order: int = 0) -> int:
	var gates: Array = (
		ArenaLayout.gates if _mode != "campaign" else ArenaLayout.zone_gates(int(_chapter().zone))
	)
	if gates.is_empty():
		return 0
	var pz := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var scored: Array = []
	for g: Dictionary in gates:
		(
			scored
			. append(
				{
					"id": int(g.id),
					"d": pz.distance_to(Vector3(float(g.x), 0.0, float(g.z))),
				}
			)
		)
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.d) > float(b.d))
	var pick := 0
	if scored.size() > 2 and _rng.randf() < 0.35:
		pick = 1
	var idx := pick if (order % 2 == 0) else (pick + 2) % scored.size()
	return int(scored[idx].id)


func _queue_spawn(kind: String, gate: int, delay: float) -> void:
	pending_spawns.append({"kind": kind, "gate": gate, "t": delay})
	arena.alert_gate(gate)


func _spawn_bot(kind: String, gate: int, hp_mult: float = 1.0) -> BotBase:
	var g: Dictionary = ArenaLayout.gates[clampi(gate, 0, ArenaLayout.gates.size() - 1)]
	var bot := BotFactory.create(kind)
	bot.max_hp *= hp_mult * Game.diff_enemy_hp() * (1.25 if ng_plus else 1.0)
	bot.nav = squad.nav
	bot.player = player
	entities.add_child(bot)
	bot.global_position = Vector3(float(g.x), 0.05, float(g.z))
	var yaw := deg_to_rad(float(g.get("yaw", 0.0)))
	bot._yaw = yaw
	bot.rotation.y = yaw
	bot.forward = Vector3(-sin(yaw), 0.0, -cos(yaw))
	Fx.spawn_flash(get_tree(), bot.global_position, Color(1.0, 0.45, 0.12))
	var base_kind := kind.trim_suffix("_elite")
	if base_kind == "overpressure_core":
		_quip_force("boss_intro")
		Dev.log_event("boss_spawned", {"hp": bot.max_hp})
	elif not kind.ends_with("_elite"):
		_tip(base_kind)
	return bot


func _on_wave_cleared() -> void:
	wave_active = false
	waves_cleared += 1
	add_style("wave_clear", "WAVE CLEARED")
	player.heal(20.0 if _mode != "endless" else 15.0)
	Audio.play_sfx(SFX + "wave_clear.wav", -2.0)
	Dev.log_event(
		"wave_cleared",
		{"chapter": chapter_idx + 1, "wave": wave, "planet": _chapter().planet, "mode": _mode}
	)
	if _mode == "endless":
		_voice("vo_clear", -2.0)
		if wave > 0 and wave % 5 == 0:
			_begin_endless_transit()
		else:
			_begin_intermission(3.0, wave + 1)
		return
	if wave >= _chapter_waves().size():
		_on_chapter_cleared()
	else:
		_voice("vo_clear", -2.0)
		_begin_intermission(INTERMISSION_TIME, wave + 1)


## Endless sector shift: new planet + seed, short transit, next wave continues with score intact.
func _begin_endless_transit(planet_override: String = "", seed_override: int = -1) -> void:
	var from_planet := _endless_planet
	var next_planet := planet_override
	if not Campaign.PLANET_ORDER.has(next_planet):
		next_planet = from_planet
		for _try in 8:
			next_planet = Campaign.PLANET_ORDER[_rng.randi_range(
				0, Campaign.PLANET_ORDER.size() - 1
			)]
			if next_planet != from_planet:
				break
	_endless_planet = next_planet
	_endless_next_wave = wave + 1
	_endless_transit = true
	run_seed = seed_override if seed_override > 0 else _random_seed()
	wave_active = false
	pending_spawns.clear()
	_clear_world()
	state = St.TRANSIT
	paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	squad.combat_active = false
	_subtitle_queue.clear()
	player.set_active(false)
	player.camera.current = false
	title_cam.current = false
	arena.set_render_enabled(false)
	if gpu_swarm != null:
		gpu_swarm.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var to_ch := _planet_template_chapter(next_planet)
	_prepare_world(to_ch)
	var to_p: Dictionary = Campaign.planet(next_planet)
	var from_p: Dictionary = Campaign.planet(from_planet)
	transit.begin(from_planet, next_planet, false)
	(
		hud
		. show_transit(
			{
				"kind": "ENDLESS  ·  SECTOR SHIFT",
				"from": from_p,
				"to": to_p,
				"chapter": to_ch,
				"title": "ENDLESS  ·  WAVE %02d" % _endless_next_wave,
				"place": "RANDOMIZED SECTOR  ·  SEED %d" % run_seed,
			}
		)
	)
	Audio.stop_music(0.6)
	Audio.play_sfx(SFX + "ui_start.wav", -4.0, 0.7)
	hud.set_seed(run_seed)
	(
		Dev
		. log_event(
			"endless_transit",
			{
				"from": from_planet,
				"to": next_planet,
				"seed": run_seed,
				"wave": _endless_next_wave,
			}
		)
	)


func _on_chapter_cleared() -> void:
	state = St.VICTORY
	paused = false
	wave_active = false
	squad.combat_active = false
	pending_spawns.clear()
	_subtitle_queue.clear()
	if hud != null:
		hud.clear_subtitle()
		hud.hide_boss()
	Engine.time_scale = 1.0
	Audio.stop_music(0.8)
	Audio.play_sfx(SFX + "victory_sting.wav", -2.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_active(false)
	var ch := _chapter()
	var planet_id := str(ch.planet)
	Dev.log_event("chapter_cleared", {"chapter": chapter_idx + 1, "planet": planet_id})
	var rank_name := Style.RANKS[clampi(peak_rank_idx, 0, Style.RANKS.size() - 1)]
	var best := Game.record_best(
		chapter_idx + 1, style_score, rank_name, run_time, Game.difficulty(), "campaign"
	)
	var best_line := (
		"BEST  //  SCORE %d  ·  RANK %s  ·  TIME %d:%02d%s"
		% [
			int(best.get("score", 0)),
			str(best.get("rank", "D")),
			int(float(best.get("time", 0.0))) / 60,
			int(float(best.get("time", 0.0))) % 60,
			"   ★ NEW BEST" if bool(best.get("new", false)) else ""
		]
	)
	var res_stats := _stats()
	res_stats["best"] = best_line
	if chapter_idx >= Campaign.CHAPTER_COUNT - 1:
		# campaign ending
		campaign_finished = true
		chapter_complete = false
		_voice("vo_ch%d_outro" % (chapter_idx + 1), 0.0)
		Game.clear_save(0)
		Game.unlock_ng_plus(run_seed + 1)
		hud.show_results(
			true,
			res_stats,
			"CORE PURGED",
			"THREE WORLDS SAVED",
			"\n".join(Campaign.ENDING_LINES),
			"ENTER / R — NEW GAME+          Q — TITLE"
		)
		Dev.log_event("campaign_finished", _stats())
	else:
		chapter_complete = true
		var next_ch := Campaign.chapter(chapter_idx + 1)
		Game.save_game(
			{"chapter": chapter_idx + 2, "planet": str(next_ch.planet), "seed": run_seed}, 0
		)
		_voice("vo_ch%d_outro" % (chapter_idx + 1), 0.0)
		var next_planet: Dictionary = Campaign.planet(str(next_ch.planet))
		var travel := (
			"INTERPLANETARY TRANSIT" if str(next_ch.planet) != planet_id else "SUB-ORBITAL DROPSHIP"
		)
		hud.show_results(
			true,
			res_stats,
			"CHAPTER CLEARED",
			"CH.%02d // %s" % [chapter_idx + 1, str(ch.title)],
			(
				str(ch.get("outro", ""))
				+ (
					"\n\nNEXT  //  CH.%02d  %s  —  %s  (%s)"
					% [chapter_idx + 2, str(next_ch.title), str(next_planet.name), travel]
				)
			),
			"CLICK / ENTER — NEXT CHAPTER          Q — TITLE"
		)


func _on_player_rescued() -> void:
	if hud != null:
		hud.push_feed("SIGNAL RESYNCED", "fell out of bounds · rescued", Hud.COL_CYAN, 0, "rescue")
	Dev.log_event("player_rescued", {"x": player.global_position.x, "z": player.global_position.z})


## Data core collected (procedural POI): style + pressure + nav target done.
func on_data_core_collected(pos: Vector3, poi_index: int) -> void:
	data_cores += 1
	player.add_pressure(15.0, "data_core")
	add_style("data_core", "DATA CORE")
	Dev.log_event("data_core", {"pos": [pos.x, pos.z], "poi": poi_index, "total": data_cores})


func _on_player_died() -> void:
	if state != St.PLAYING:
		return
	if _mode == "training":
		call_deferred("_restart")
		return
	if _mode == "endless":
		state = St.DEFEATED
		paused = false
		wave_active = false
		squad.combat_active = false
		pending_spawns.clear()
		_subtitle_queue.clear()
		if hud != null:
			hud.clear_subtitle()
			hud.hide_boss()
		player.set_active(false)
		slowmo(0.3, 0.9)
		Audio.stop_music(0.9)
		Audio.play_sfx(SFX + "defeat_sting.wav", -2.0)
		_voice("vo_defeat", -1.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var ebest := Game.record_best(
			0,
			style_score,
			Style.RANKS[clampi(peak_rank_idx, 0, Style.RANKS.size() - 1)],
			run_time,
			Game.difficulty(),
			"endless",
			wave
		)
		var est := _stats()
		est["best"] = (
			"BEST  //  WAVE %d  ·  SCORE %d%s"
			% [
				int(ebest.get("waves", 0)),
				int(ebest.get("score", 0)),
				"   ★ NEW BEST" if bool(ebest.get("new", false)) else ""
			]
		)
		hud.show_results(
			false,
			est,
			"SIGNAL LOST",
			"ENDLESS  ·  WAVE %02d" % wave,
			"THE CITY CLAIMS ANOTHER RUNNER.",
			"R — RETRY ENDLESS          Q — TITLE"
		)
		Dev.log_event("endless_over", {"wave": wave, "score": style_score})
		return
	state = St.DEFEATED
	paused = false
	wave_active = false
	squad.combat_active = false
	pending_spawns.clear()
	_subtitle_queue.clear()
	if hud != null:
		hud.clear_subtitle()
	player.set_active(false)
	slowmo(0.3, 0.9)
	Audio.stop_music(0.9)
	Audio.play_sfx(SFX + "defeat_sting.wav", -2.0)
	_voice("vo_defeat", -1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ch := _chapter()
	var prev_best := Game.get_best(chapter_idx + 1, "campaign")
	var dst := _stats()
	if not prev_best.is_empty():
		dst["best"] = (
			"BEST  //  SCORE %d  ·  RANK %s  ·  TIME %d:%02d"
			% [
				int(prev_best.get("score", 0)),
				str(prev_best.get("rank", "D")),
				int(float(prev_best.get("time", 0.0))) / 60,
				int(float(prev_best.get("time", 0.0))) % 60
			]
		)
	hud.show_results(
		false,
		dst,
		"SIGNAL LOST",
		"CH.%02d // %s" % [chapter_idx + 1, str(ch.title)],
		"",
		"R — RETRY CHAPTER          Q — TITLE"
	)
	Dev.log_event("defeat", _stats())


func _advance_chapter() -> void:
	if _mode != "campaign":
		return
	if chapter_idx + 1 < Campaign.CHAPTER_COUNT:
		start_game(chapter_idx + 2, ng_plus, run_seed)


# ------------------------------------------------------------------ style / score
func _update_rank() -> void:
	rank_idx = Style.rank_index_for(style_points)
	if rank_idx > peak_rank_idx:
		peak_rank_idx = rank_idx
	var boost := rank_idx >= 4
	if player != null and boost != player._style_boost:
		player.set_style_boost(boost)


func add_style(key: String, text: String = "") -> void:
	var pts := float(Style.POINTS.get(key, 0.0))
	if pts <= 0.0:
		return
	var before := rank_idx
	style_points += pts
	style_score += int(pts)
	_style_idle = 0.0
	_update_rank()
	if rank_idx > before:
		Audio.play_sfx(SFX + "rank_up.wav", -4.0, 1.0 + 0.06 * float(rank_idx))
		hud.push_feed(
			"RANK UP  %s" % Style.RANKS[rank_idx],
			"style tier promoted",
			Style.COLORS[clampi(rank_idx, 0, Style.COLORS.size() - 1)],
			0,
			"rank_up_%d" % rank_idx
		)
	var label_text := text if text != "" else key.to_upper().replace("_", " ")
	hud.push_feed(
		label_text,
		str(STYLE_SUBS.get(key, "")),
		Style.COLORS[clampi(rank_idx, 0, Style.COLORS.size() - 1)],
		int(round(pts)),
		key
	)


func on_player_hit_confirm(_hit: bool, _kill: bool, weakpoint: bool, blocked: bool) -> void:
	hud.hitmarker(_kill, weakpoint, blocked)


func on_player_parry(_attack_pos: Vector3, _source: Node = null) -> void:
	hitstop(0.055)
	slowmo(0.35, 0.3)


func _on_player_parry_succeeded() -> void:
	parries += 1
	player.add_pressure(15.0, "parry")
	add_style("parry", "PARRY")
	_quip("parry")
	Dev.log_event("parry", {"total": parries})


func _on_player_vented() -> void:
	add_style("pressure_vent", "OVERPRESSURE")
	Dev.log_event("pressure_vent", {"pos": [player.global_position.x, player.global_position.z]})


func _on_player_wave_dashed() -> void:
	player.add_pressure(8.0, "wave_dash")
	add_style("wave_dash", "WAVE DASH")
	Dev.log_event("wave_dash", {"dash": player._dash_charges})


func _on_player_line_roded() -> void:
	player.add_pressure(15.0, "line_rider")
	add_style("line_rider", "LINE RIDER")
	Dev.log_event("line_rider", {"pos": [player.global_position.x, player.global_position.z]})


## Called by Shockwave when the player parries an incoming enemy shockwave (M2).
func on_wave_parried(pos: Vector3, _wave: Node = null) -> void:
	wave_parries += 1
	player.add_pressure(25.0, "wave_parry")
	add_style("wave_parry", "WAVE PARRY")
	hitstop(0.055)
	slowmo(0.35, 0.3)
	Dev.log_event("wave_parry", {"pos": [pos.x, pos.z], "total": wave_parries})


## Called by BotBase when a disarmable part breaks (M2).
func on_bot_disarmed(bot: Node, part: String) -> void:
	disarms += 1
	player.add_pressure(15.0, "disarm")
	add_style("disarm", "DISARMED")
	Dev.log_event(
		"disarm",
		{
			"kind": str(bot.get("kind")),
			"part": part,
			"total": disarms,
			"pos": (bot as Node3D).global_position if bot is Node3D else Vector3.ZERO
		}
	)


## Called by RelayOverload when the 10 s overload zone activates (M2).
func on_relay_overloaded(pos: Vector3, credit: bool) -> void:
	overloads += 1
	if credit:
		player.add_pressure(20.0, "relay_overload")
		add_style("relay_overload", "RELAY OVERLOAD")
	Dev.log_event("relay_overload", {"pos": [pos.x, pos.z], "credit": credit, "total": overloads})


func _on_player_slammed(_power: float, height: float) -> void:
	slams += 1
	if height >= 3.0:
		add_style("slam_aerial", "AERIAL SLAM")
	else:
		add_style("slam", "GROUND SLAM")
	_quip("slam")
	Dev.log_event("slam", {"height": height})


func _on_player_wave_jumped() -> void:
	wave_jumps += 1
	player.add_pressure(12.0, "wave_jump")
	add_style("wave_rider", "WAVE RIDER")
	_quip("waverider")
	Dev.log_event("wave_jump", {"total": wave_jumps})


func _on_player_damaged(amount: float, _info: Dictionary) -> void:
	hud.damage_flash(amount)
	if not player.training_mode:
		player.add_pressure(8.0, "damage")
	if player.hp > 0.0 and player.hp <= 30.0:
		_quip("lowhp", 20.0)


## Called by Relay when a district broadcast pylon is destroyed.
func on_relay_destroyed(relay: Node, credit: bool) -> void:
	relays_destroyed += 1
	Dev.log_event(
		"relay_destroyed",
		{
			"count": relays_destroyed,
			"credit": credit,
			"pos": relay.global_position if relay is Node3D else Vector3.ZERO
		}
	)
	if not credit:
		return
	add_style("relay", "RELAY DOWN")
	player.heal(25.0)
	_quip("relay")
	# stagger nearby bots (EMP burst)
	for b in squad.alive_bots():
		if b.global_position.distance_to(relay.global_position) < 14.0:
			b.stagger_timer = maxf(b.stagger_timer, 1.6)
	hud.update_relays(relays_destroyed, ArenaLayout.relays.size())


func _on_menu_action(action: String) -> void:
	match action:
		"deploy":
			if state == St.TITLE:
				if _unlocked_chapter() <= 1 and Game.has_ng_plus():
					start_ng_plus()
				else:
					start_game()
		"new_run":
			if state == St.TITLE:
				run_seed = _random_seed()
				Game.save_game({"chapter": 1, "planet": "arc9", "seed": run_seed}, 0)
				start_game(1, false, run_seed)
		"endless":
			if state == St.TITLE:
				start_endless()
		"training":
			if state == St.TITLE or state == St.PLAYING:
				paused = false
				get_tree().paused = false
				start_training()
		"resume":
			_set_pause(false)
		"restart":
			_restart()
		"title":
			go_title()
		"quit":
			get_tree().quit()


func on_boss_shield_broken() -> void:
	if hud != null:
		hud.banner("SHIELD DOWN", "CORE EXPOSED — BURN IT", 1.3, Hud.COL_CYAN)
	Dev.log_event("boss_shield_broken", {})


func on_boss_phase(p: int) -> void:
	_quip_force("boss_phase" if p < 3 else "boss_intro")
	if hud != null:
		hud.banner(
			"PHASE %d" % p,
			"LASER SWEEP" if p == 2 else "MELTDOWN — RIDE THE WAVES",
			1.5,
			Hud.COL_RED if p == 3 else Hud.COL_ACCENT
		)
	Dev.log_event("boss_phase", {"phase": p})


## Finale world change: the reactor collapses, remaining adds are purged, the district goes dark.
func on_boss_defeated() -> void:
	arena.set_meltdown_off(true)
	slowmo(0.25, 1.1)
	_quip_force("boss_dead")
	hud.banner("CORE PURGED", "OVERPRESSURE OFFLINE", 3.2, Hud.COL_ACCENT)
	for b in squad.alive_bots():
		if b.kind != "overpressure_core":
			(
				b
				. take_damage(
					99999.0,
					{
						"weapon_kind": "core_purge",
						"kind": "weapon",
						"source": player,
						"player_credit": true,
						"point": b.blast_center(),
					}
				)
			)
	Dev.log_event("boss_defeated", {"time": run_time, "kills": kills})


func on_bot_killed(bot: Node, info: Dictionary) -> void:
	var kind := str(bot.get("kind"))
	kills += 1
	var src: Variant = info.get("source")
	var src_valid: bool = src != null and is_instance_valid(src) and src is Player
	var credit := bool(info.get("player_credit", false)) or src_valid
	var now := run_time
	if now - _last_kill_t < 0.8:
		_combo += 1
	else:
		_combo = 1
	_last_kill_t = now
	Dev.log_event(
		"bot_killed",
		{"kind": kind, "credit": credit, "weapon": str(info.get("weapon_kind", "")), "kills": kills}
	)
	if not credit:
		return
	match kind:
		"trooper":
			add_style("kill", "TROOPER DOWN")
		"stinger":
			add_style("kill", "STINGER DOWN")
		"sapper":
			add_style("kill", "SAPPER DOWN")
		"bulwark":
			add_style("kill_heavy", "BULWARK DESTROYED")
			_quip("bulwark", 18.0)
		"warden":
			add_style("kill", "WARDEN DOWN")
		"overpressure_core":
			add_style("boss_kill", "OVERPRESSURE PURGED")
			_quip("boss_dead", 99.0)
		_:
			add_style("kill", "KILL")
	if bool(bot.get("elite")):
		add_style("kill_elite", "ELITE DESTROYED")
	var wk := str(info.get("weapon_kind", ""))
	if wk == "parry_bolt" or wk == "parry" or wk == "parry_blade":
		add_style("parry_kill", "PARRY KILL")
	elif wk == "barrel":
		add_style("barrel_kill", "BARREL KILL")
	elif wk == "melee_blade" or wk == "parry_blade":
		add_style("blade_kill", "REAVER KILL")
	elif wk == "slam":
		add_style("thump_kill", "SLAM KILL")
		player.add_pressure(12.0, "slam_kill")
	elif wk == "slam_aerial":
		add_style("thump_kill", "SLAM KILL")
		player.add_pressure(15.0, "slam_kill")
	elif wk == "thump" or wk == "launch":
		add_style("thump_kill", "THUMP KILL")
	if bool(info.get("weakpoint", false)):
		add_style("weakpoint", "WEAK POINT")
	if _combo == 2:
		add_style("double_kill", "DOUBLE KILL")
	elif _combo == 3:
		add_style("triple_kill", "TRIPLE KILL")
	elif _combo >= 4:
		add_style("multi_kill", "MULTI KILL")


func on_rocket_detonated(_at: Vector3, airburst: bool, owner: Node) -> void:
	if airburst and owner == player:
		airbursts += 1
		player.add_pressure(10.0, "airburst")
		add_style("airburst", "AIRBURST")


func on_core_detonated(_at: Vector3, airburst: bool, owner: Node) -> void:
	if airburst and owner == player:
		airbursts += 1
		add_style("airburst", "CORE AIRBURST")


# ------------------------------------------------------------------ time effects
func slowmo(scale: float, real_dur: float) -> void:
	if not bool(Game.settings.get("slowmo", true)):
		return
	_slowmo_token += 1
	var tok := _slowmo_token
	Engine.time_scale = scale
	await get_tree().create_timer(real_dur, true, false, true).timeout
	if tok == _slowmo_token and state == St.PLAYING and not paused:
		Engine.time_scale = 1.0


func hitstop(real_dur: float) -> void:
	if not bool(Game.settings.get("slowmo", true)):
		return
	_slowmo_token += 1
	var tok := _slowmo_token
	Engine.time_scale = 0.04
	await get_tree().create_timer(real_dur, true, false, true).timeout
	if tok == _slowmo_token and state == St.PLAYING and not paused:
		Engine.time_scale = 1.0


# ------------------------------------------------------------------ input & loop
func _left_click(event: InputEvent) -> bool:
	return (
		event is InputEventMouseButton
		and (event as InputEventMouseButton).pressed
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	)


func _unhandled_input(event: InputEvent) -> void:
	# Click on empty title space deploys (clicks on title buttons are consumed by the GUI).
	if state == St.TITLE and hud != null and not hud.is_settings_open():
		if _left_click(event):
			start_game()
			return
	# Click on empty results space advances to the next chapter (or starts NG+ after the ending).
	if state == St.VICTORY and hud != null and hud._results_lock_t <= 0.0:
		if campaign_finished and _left_click(event):
			start_ng_plus()
			return
		if chapter_complete and _left_click(event):
			_advance_chapter()
			return
	if (
		paused
		and event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
	):
		if (event as InputEventKey).physical_keycode == KEY_Q:
			go_title()


func _set_pause(on: bool) -> void:
	if state != St.PLAYING:
		return
	paused = on
	get_tree().paused = on
	hud.show_pause(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _restart() -> void:
	if _mode == "training":
		start_training()
	elif state == St.DEFEATED:
		if _mode == "endless":
			start_endless()
		else:
			_start_chapter_run(chapter_idx + 1)
	elif state == St.VICTORY:
		if campaign_finished:
			start_ng_plus()
		elif chapter_complete:
			start_game(1)
	else:
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_t += delta
	if state == St.TITLE:
		var a := _t * 0.085
		title_cam.global_position = Vector3(
			cos(a) * 31.0, 14.5 + sin(_t * 0.25) * 1.0, sin(a) * 31.0
		)
		title_cam.look_at(Vector3(0.0, 5.2, 0.0), Vector3.UP)
		if gpu_swarm != null:
			gpu_swarm.set_emitter(Vector3(0.0, 1.6, 0.0), 3.6)
		if hud.is_settings_open():
			if Input.is_action_just_pressed("pause"):
				hud.close_settings()
			return
		# NOTE: do NOT poll the "fire" action here — LMB also triggers it while clicking the
		# title buttons (SETTINGS / QUIT) and would start the game on mouse-press.
		if Input.is_action_just_pressed("ui_accept"):
			start_game()
		return
	if state == St.TRANSIT:
		if transit == null or not transit.active:
			return
		hud.set_transit_progress(transit.progress(), transit.can_skip())
		if (
			transit.can_skip()
			and (
				Input.is_action_just_pressed("jump")
				or Input.is_action_just_pressed("fire")
				or Input.is_action_just_pressed("ui_accept")
			)
		):
			transit.skip()
		if transit.finished:
			_finish_transit()
		return
	if state == St.PLAYING:
		if gpu_swarm != null:
			gpu_swarm.set_emitter(player.global_position + Vector3(0.0, 0.5, 0.0))
		if paused:
			if Input.is_action_just_pressed("pause"):
				if hud.is_settings_open():
					hud.close_settings()
				else:
					_set_pause(false)
			elif Input.is_action_just_pressed("restart") and not hud.is_settings_open():
				_restart()
			return
		if Input.is_action_just_pressed("pause"):
			_set_pause(true)
			return
		run_time += delta
		# story dialogue subtitles
		if not _subtitle_queue.is_empty():
			_story_delay -= delta
			if _story_delay <= 0.0:
				var line: Dictionary = _subtitle_queue.pop_front()
				hud.show_subtitle(str(line.speaker), str(line.text), 3.4)
				_story_delay = 3.8
		if run_time > 9.0:
			_tip("relay")
			var ch_tip := str(_chapter().get("tip", ""))
			if ch_tip != "":
				_tip(ch_tip)
		_style_idle += delta
		if _style_idle > 2.6 and style_points > 0.0:
			style_points = maxf(0.0, style_points - 34.0 * delta)
			_update_rank()
		if _mode == "training":
			_update_training(delta)
		else:
			_update_wave(delta)
		_hud_update()
		return
	# VICTORY / DEFEATED screens
	if state == St.VICTORY and chapter_complete:
		if (
			hud._results_lock_t <= 0.0
			and (Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("fire"))
		):
			_advance_chapter()
			return
	elif state == St.VICTORY and campaign_finished:
		if Input.is_action_just_pressed("restart") or Input.is_action_just_pressed("ui_accept"):
			start_ng_plus()
			return
	elif state == St.DEFEATED:
		if Input.is_action_just_pressed("restart"):
			_restart()
			return
	if Input.is_action_just_pressed("weapon_next"):
		go_title()


func _hud_update() -> void:
	var ws: Dictionary = player.weapons.get_hud_state()
	var boss: OverpressureCore = null
	for b in squad.alive_bots():
		if b is OverpressureCore:
			boss = b as OverpressureCore
			break
	if boss != null:
		var bf := boss.hp / maxf(boss.max_hp, 1.0)
		var ptext := "PHASE %d / 3" % boss.phase
		if boss.shield_hp > 0.0:
			ptext += "  ·  SHIELD %d%%" % int(round(100.0 * boss.shield_hp / boss.shield_max))
		elif boss.stagger_timer > 0.0:
			ptext += "  ·  SHIELD BROKEN"
		else:
			ptext += "  ·  SHIELD REBOOTING"
		hud.update_boss(str(boss.display_name), bf, ptext)
	else:
		hud.hide_boss()
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var spread := 7.0 + clampf(speed * 0.8, 0.0, 16.0)
	if player._sliding:
		spread += 5.0
	if int(ws.index) == 0:
		spread = 5.5 + clampf(speed * 0.35, 0.0, 5.0) + (4.0 if not player.is_on_floor() else 0.0)
	elif int(ws.index) == 1:
		spread = 8.0
	(
		hud
		. update_play(
			{
				"hp": player.hp,
				"max_hp": player.max_hp,
				"dash": player.dash_charges_frac(),
				"parry_ready": player.parry_ready(),
				"weapon": ws,
				"rank_idx": rank_idx,
				"tier_frac": Style.tier_progress(style_points),
				"style_points": style_points,
				"score": style_score,
				"wave": wave,
				"total_waves": _chapter_waves().size(),
				"chapter": chapter_idx + 1,
				"chapter_count": Campaign.CHAPTER_COUNT,
				"planet_name": str(Campaign.planet(str(_chapter().planet)).name),
				"alive": squad.alive_count(),
				"intermission_text": "",
				"crosshair_spread": spread,
				"mode": _mode,
				"ng_plus": ng_plus,
				"pressure": player.pressure,
				"vent_ready": player.vent_ready(),
				"dash_flash": player._dash_flash_t > 0.0,
				"decaying": _style_idle > 2.6 and style_points > 0.0,
				"endless_best":
				int(Game.get_best(0, "endless").get("waves", 0)) if _mode == "endless" else 0,
				"nature": arena.nature_hud(),
				"seed": run_seed,
			}
		)
	)
	hud.update_nav(
		_nav_targets(),
		player._yaw,
		player.global_position.x,
		player.global_position.z,
		boss != null
	)


func _nav_targets() -> Array:
	var out: Array = []
	for r: Node in get_tree().get_nodes_in_group("relays"):
		if r is Node3D and bool(r.get("alive")):
			(
				out
				. append(
					{
						"kind": "relay",
						"x": (r as Node3D).global_position.x,
						"z": (r as Node3D).global_position.z,
						"done": false,
					}
				)
			)
	if ArenaLayout.zones.size() > 0:
		for zi in ArenaLayout.zones.size():
			var z: Dictionary = ArenaLayout.zone(zi)
			out.append({"kind": "zone", "x": float(z.cx), "z": float(z.cz), "done": false})
	for p: Variant in ArenaLayout.pois:
		if p is Dictionary:
			(
				out
				. append(
					{
						"kind": str(p.get("kind", "core")),
						"x": float(p.x),
						"z": float(p.z),
						"done": bool(p.get("taken", false)),
					}
				)
			)
	return out


# ------------------------------------------------------------------ debug / playtest hooks
func get_state() -> Dictionary:
	var enemies: Array = []
	for b in squad.alive_bots():
		enemies.append(b.kind)
	var ch := _chapter()
	return {
		"state": St.keys()[state],
		"chapter": chapter_idx + 1,
		"chapter_title": str(ch.title),
		"planet": str(ch.planet),
		"zone": int(ch.zone),
		"world": ArenaLayout.world,
		"chapter_complete": chapter_complete,
		"campaign_finished": campaign_finished,
		"wave": wave,
		"total_waves": _chapter_waves().size(),
		"wave_active": wave_active,
		"intermission": intermission_t,
		"alive": squad.alive_count(),
		"enemies": enemies,
		"kills": kills,
		"score": style_score,
		"style_points": style_points,
		"rank": Style.RANKS[clampi(rank_idx, 0, Style.RANKS.size() - 1)],
		"hp": player.hp,
		"parries": parries,
		"wave_jumps": wave_jumps,
		"airbursts": airbursts,
		"slams": slams,
		"waves_cleared": waves_cleared,
		"paused": paused,
		"weapon": player.weapons.current,
		"ammo": player.weapons.ammo.duplicate(),
		"player": player.get_state(),
		"barrels": get_tree().get_nodes_in_group("barrels").size(),
		"props": get_tree().get_nodes_in_group("physics_props").size(),
		"debris": get_tree().get_nodes_in_group("physics_debris").size(),
		"transit_active": transit != null and transit.active,
		"transit_progress": transit.progress() if transit != null else 0.0,
		"relays_destroyed": relays_destroyed,
		"relays_total": ArenaLayout.relays.size(),
		"disarms": disarms,
		"wave_parries": wave_parries,
		"overloads": overloads,
		"data_cores": data_cores,
		"pressure": player.pressure,
		"vent_ready": player.vent_ready(),
		"tether": player.tether_active,
		"difficulty": Game.difficulty(),
		"mode": _mode,
		"ng_plus": ng_plus,
		"best_chapter": Game.get_best(chapter_idx + 1, "campaign"),
		"best_endless": Game.get_best(0, "endless"),
		"seed": run_seed,
		"signature": ArenaLayout.layout_sig,
		"generated": ArenaLayout.generated,
		"endless_planet": _endless_planet,
		"nature": arena.debug_nature(),
	}


func debug_spawn(kind: String, x: float = 0.0, z: float = -6.0) -> BotBase:
	return _spawn_spawned(kind, Vector3(x, 0.05, z))


func _spawn_spawned(kind: String, pos: Vector3) -> BotBase:
	var bot := BotFactory.create(kind)
	bot.nav = squad.nav
	bot.player = player
	entities.add_child(bot)
	bot.global_position = pos
	var to_player := player.global_position - pos
	to_player.y = 0.0
	if to_player.length() > 0.1:
		bot._yaw = atan2(-to_player.x, -to_player.z)
		bot.rotation.y = bot._yaw
		bot.forward = Vector3(-sin(bot._yaw), 0.0, -cos(bot._yaw))
	Fx.spawn_flash(get_tree(), pos, Color(1.0, 0.45, 0.12))
	return bot


## Jumps to an absolute wave number across the whole campaign (1..18) — skips transit.
func debug_start_wave(n: int) -> void:
	var m: Dictionary = Campaign.flat_wave_to_chapter(n)
	_start_chapter_run(int(m.chapter))
	wave = int(m.wave) - 1
	start_wave(int(m.wave))


func debug_start_chapter(n: int) -> void:
	_mode = "campaign"
	ng_plus = false
	_start_chapter_run(clampi(n, 1, Campaign.CHAPTER_COUNT))


func debug_start_endless() -> void:
	start_endless()


func debug_start_training() -> void:
	start_training()


func debug_relays() -> int:
	return get_tree().get_nodes_in_group("relays").size()


func debug_boss_hp() -> float:
	for b in squad.alive_bots():
		if b is OverpressureCore:
			return (b as OverpressureCore).hp
	return -1.0


func debug_boss_shield() -> float:
	for b in squad.alive_bots():
		if b is OverpressureCore:
			return (b as OverpressureCore).shield_hp
	return -1.0


func debug_mode() -> String:
	return _mode


func debug_weather() -> String:
	return arena.debug_weather()


func debug_draw_calls() -> int:
	return arena.debug_draw_calls()


func debug_hazard() -> String:
	return arena.debug_hazard()


func debug_grip() -> float:
	return Arena.floor_grip


func debug_best_score(chapter: int) -> int:
	return int(Game.get_best(chapter, "campaign").get("score", -1))


func debug_destroy_relay(index: int = 0) -> void:
	var relays := get_tree().get_nodes_in_group("relays")
	if index >= 0 and index < relays.size():
		var r := relays[index] as Relay
		if r != null and r.alive:
			r._take_hit(999.0, player, true)


func debug_set_ng_plus(on: bool) -> void:
	ng_plus = on


func debug_training_count() -> int:
	return squad.alive_count() if _mode == "training" else -1


## Starts the interplanetary / dropship transit cutscene toward chapter n (always plays).
func debug_begin_transit(n: int) -> void:
	_begin_transit_to(clampi(n, 1, Campaign.CHAPTER_COUNT))


func debug_transit_active() -> bool:
	return state == St.TRANSIT and transit != null and transit.active


func debug_transit_progress() -> float:
	return transit.progress() if transit != null else 0.0


func debug_transit_title() -> String:
	return hud.debug_transit_title()


func debug_complete_transit() -> void:
	if state == St.TRANSIT:
		_finish_transit()


func debug_skip_intermission() -> void:
	if intermission_t > 0.0:
		intermission_t = 0.02


## Kills every bot, drops pending spawns and fast-forwards the wave timeline (wave clear).
func debug_force_wave_clear() -> void:
	for b in squad.alive_bots():
		b.take_damage(
			99999.0,
			{
				"weapon_kind": "pulse",
				"weapon": "vulcan",
				"kind": "weapon",
				"source": player,
				"player_credit": true,
				"point": b.blast_center()
			}
		)
	pending_spawns.clear()
	if wave_active:
		wave_event_idx = wave_events.size()


func debug_kill_all() -> void:
	for b in squad.alive_bots():
		b.take_damage(
			99999.0,
			{
				"weapon_kind": "pulse",
				"weapon": "vulcan",
				"kind": "weapon",
				"source": player,
				"player_credit": true,
				"point": b.blast_center()
			}
		)


func debug_set_wave_time(t: float) -> void:
	if wave_active:
		wave_time = t


func debug_reset_arena() -> void:
	squad.clear()
	pending_spawns.clear()
	wave_active = false
	intermission_t = 0.0
	wave_events = []
	wave_event_idx = 0
	for c in entities.get_children():
		if is_instance_valid(c):
			c.queue_free()


func debug_freeze(on: bool) -> void:
	squad.combat_active = not on
	for b in squad.alive_bots():
		b.set_physics_process(not on)


func debug_place_player_3d(x: float, y: float, z: float, yaw_deg: float = 0.0) -> void:
	player.teleport(Vector3(x, y, z), yaw_deg)
	player._pitch = 0.0
	player.head.rotation.x = 0.0


func debug_open_settings(tab: String = "graphics") -> void:
	hud.open_settings(tab)


func debug_settings_open() -> bool:
	return hud.is_settings_open()


func debug_close_settings() -> void:
	hud.close_settings()


## Simulates a left click on empty title space (event that reaches _unhandled_input).
func debug_simulate_title_click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	_unhandled_input(ev)


func debug_save_chapter() -> int:
	return int(Game.load_game(0).get("chapter", 0))


func debug_title_deploy_text() -> String:
	return hud.debug_title_deploy_text()


func debug_chapter_title() -> String:
	return str(_chapter().title)


func debug_results_text() -> String:
	return hud.debug_results_text()


func debug_place_player(x: float, z: float, yaw_deg: float = 0.0) -> void:
	player.teleport(Vector3(x, 0.06, z), yaw_deg)
	player._pitch = 0.0
	player.head.rotation.x = 0.0


func debug_aim_at(x: float, y: float, z: float) -> void:
	player.aim_at(Vector3(x, y, z))


func debug_aim_at_bot(index: int = 0) -> void:
	var bots := squad.alive_bots()
	if index >= 0 and index < bots.size():
		player.aim_at(bots[index].blast_center())


func debug_set_hp(hp: float) -> void:
	player.hp = clampf(hp, 0.0, player.max_hp)


func debug_spawn_bolt() -> EnemyProjectile:
	var origin := player.global_position + Vector3(0.0, 1.1, 0.0) + player.get_aim_dir() * 5.5
	var proj := EnemyProjectile.new()
	proj.team = 1
	proj.damage = 11.0
	proj.velocity = ((player.global_position + Vector3(0.0, 1.0, 0.0) - origin).normalized() * 30.0)
	entities.add_child(proj)
	proj.global_position = origin
	return proj


func debug_muzzle() -> String:
	var w := player.weapons
	var mz: Node3D = w._muzzles[w.current]
	var out := (
		"muzzle=%s cam=%s fwd=%s vmpos=%s vmrot=%s"
		% [
			str(w._muzzle_pos().snapped(Vector3.ONE * 0.01)),
			str(player.camera.global_position.snapped(Vector3.ONE * 0.01)),
			str(player.get_aim_dir().snapped(Vector3.ONE * 0.01)),
			str(w._vm_root.position.snapped(Vector3.ONE * 0.01)),
			str(w._vm_root.rotation_degrees.snapped(Vector3.ONE * 0.1)),
		]
	)
	if mz != null:
		out += (
			" mzlocal=%s mzparent=%s modelpos=%s modelrot=%s"
			% [
				str(mz.position.snapped(Vector3.ONE * 0.01)),
				str(mz.get_parent().name),
				str(w._models[w.current].position.snapped(Vector3.ONE * 0.01)),
				str(w._models[w.current].rotation_degrees.snapped(Vector3.ONE * 0.1))
			]
		)
	return out


func debug_rocket_ray() -> String:
	var from := Vector3(0.26, 0.13, 11.73)
	var to := from + Vector3(0.0, -38.5, -10.7) * (1.0 / 60.0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var q2 := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit2 := get_world_3d().direct_space_state.intersect_ray(q2)
	var q3 := PhysicsRayQueryParameters3D.create(
		Vector3(1.5, 0.3, 11.5),
		Vector3(1.5, 0.3, 11.5) + Vector3(0.0, -38.5, -10.7) * (1.0 / 60.0),
		1
	)
	var hit3 := get_world_3d().direct_space_state.intersect_ray(q3)
	return (
		"A(excl,mask148)=%s | B(mask1)=%s | C(x1.5)=%s"
		% [
			"hit" if not hit.is_empty() else "none",
			"hit" if not hit2.is_empty() else "none",
			"hit" if not hit3.is_empty() else "none",
		]
	)


func debug_entities() -> String:
	var names: Array[String] = []
	for c in entities.get_children():
		if c is RocketProjectile:
			(
				names
				. append(
					(
						"ROCKET pos=%s vel=%s alive=%s"
						% [
							str(
								(c as RocketProjectile).global_position.snapped(Vector3.ONE * 0.01)
							),
							str((c as RocketProjectile).velocity.snapped(Vector3.ONE * 0.01)),
							str((c as RocketProjectile).alive),
						]
					)
				)
			)
		elif c is Shockwave:
			names.append("WAVE front=%.1f" % (c as Shockwave).front)
		elif c is BotBase:
			(
				names
				. append(
					(
						"BOT:%s hp=%.0f pos=%s"
						% [
							(c as BotBase).kind,
							(c as BotBase).hp,
							str((c as BotBase).global_position.snapped(Vector3.ONE * 0.1)),
						]
					)
				)
			)
		elif c is EnemyProjectile:
			(
				names
				. append(
					(
						"BOLT pos=%s vel=%s"
						% [
							str((c as EnemyProjectile).global_position.snapped(Vector3.ONE * 0.01)),
							str((c as EnemyProjectile).velocity.snapped(Vector3.ONE * 0.01)),
						]
					)
				)
			)
	return " | ".join(names) if not names.is_empty() else "(none)"


func debug_ammo() -> int:
	return int(player.weapons.ammo[player.weapons.current])


func debug_alive() -> int:
	return squad.alive_count()


func debug_hp() -> float:
	return player.hp


func debug_bhop_count() -> int:
	return player.bhop_count


func debug_player_y() -> float:
	return player.global_position.y


func debug_player_z() -> float:
	return player.global_position.z


func debug_player_x() -> float:
	return player.global_position.x


func debug_weapon(index: int) -> void:
	player.weapons.switch_to(index)
	player.weapons._switch_lock = 0.0
	player.weapons._cooldown = 0.0
	player.weapons._raise = 1.0


func debug_lights() -> String:
	return arena.debug_light_info()


func debug_chapter() -> int:
	return chapter_idx + 1


func debug_planet() -> String:
	return str(_chapter().planet)


func debug_world() -> String:
	return ArenaLayout.world


func debug_zone_name() -> String:
	return str(ArenaLayout.zone(int(_chapter().zone)).name)


func debug_state() -> int:
	return state


func debug_bot_count() -> int:
	return get_tree().get_nodes_in_group("bots").size()


func debug_bot_hp(index: int = 0) -> float:
	var bots := squad.alive_bots()
	return bots[index].hp if index >= 0 and index < bots.size() else -1.0


func debug_bot_pos(index: int = 0) -> Vector3:
	var bots := squad.alive_bots()
	return bots[index].global_position if index >= 0 and index < bots.size() else Vector3.ZERO


func debug_prop_pos(index: int = 0) -> Vector3:
	var props := get_tree().get_nodes_in_group("physics_props")
	if index >= 0 and index < props.size():
		return (props[index] as Node3D).global_position
	return Vector3.ZERO


## Test hook: launches the player with an exact velocity (used by the world-bounds regression).
func debug_launch_player(vx: float, vy: float, vz: float) -> void:
	player.velocity = Vector3(vx, vy, vz)


func debug_bot_y(index: int = 0) -> float:
	var bots := squad.alive_bots()
	return bots[index].global_position.y if index >= 0 and index < bots.size() else -1.0


func debug_prop_dist_from(index: int, x: float, z: float) -> float:
	var p := debug_prop_pos(index)
	return Vector2(p.x - x, p.z - z).length()


func debug_debris_count() -> int:
	return get_tree().get_nodes_in_group("physics_debris").size()


## Detonates a blast for physics/visual tests (no sound, no damage by default).
func debug_blast(
	x: float, y: float, z: float, power: float = 22.0, radius: float = 7.0, damage: float = 0.0
) -> void:
	(
		Blast
		. detonate(
			get_tree(),
			Vector3(x, y, z),
			{
				"power": power,
				"radius": radius,
				"damage": damage,
				"team": -1,
				"kind": "debug",
				"fx_scale": 0.8,
				"source": null,
				"player_credit": false,
			}
		)
	)


func debug_spawn_barrel(x: float, z: float) -> ExplosiveBarrel:
	var b := ExplosiveBarrel.new()
	entities.add_child(b)
	b.global_position = Vector3(x, 0.0, z)
	return b


func debug_probe_ray(x: float, y: float, z: float) -> String:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, y - 6.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (
		(
			"hit %s on %s"
			% [
				str(hit.position),
				str(hit.collider.get_parent().name if hit.collider != null else "?")
			]
		)
		if not hit.is_empty()
		else "no hit"
	)


func debug_pressure() -> float:
	return player.pressure


func debug_add_pressure(v: float) -> void:
	player.add_pressure(v, "debug")


func debug_vent() -> bool:
	return player.vent_pressure()


func debug_tether_to(x: float, y: float, z: float) -> void:
	player.start_tether_to(Vector3(x, y, z))


func debug_tether_active() -> bool:
	return player.tether_active


func debug_disarm_bot(index: int, part: String = "") -> bool:
	var bots := squad.alive_bots()
	if index < 0 or index >= bots.size():
		return false
	var b := bots[index]
	var p := part if part != "" else b.default_part()
	return b.apply_part_damage(p, 99999.0)


func debug_bot_part_alive(index: int, part: String) -> bool:
	var bots := squad.alive_bots()
	if index < 0 or index >= bots.size():
		return false
	return bots[index].part_alive(part)


func debug_bot_speed(index: int = 0) -> float:
	var bots := squad.alive_bots()
	return bots[index].move_speed if index >= 0 and index < bots.size() else -1.0


func debug_spawn_overload(x: float, z: float, auto: bool = true) -> void:
	var ro := RelayOverload.new()
	ro.setup(Vector3(x, 0.0, z), auto, true)
	entities.add_child(ro)


func debug_move_to_relay(index: int) -> bool:
	var relays := get_tree().get_nodes_in_group("relays")
	if index < 0 or index >= relays.size():
		return false
	var r := relays[index] as Node3D
	player.teleport(Vector3(r.global_position.x + 1.2, 0.06, r.global_position.z), 0.0)
	player._pitch = 0.0
	player.head.rotation.x = 0.0
	return true


func debug_wave_dash_cd() -> float:
	return player._wave_dash_cd


func debug_open_wave_window() -> void:
	player._wave_window = Player.WAVE_JUMP_WINDOW


func debug_enemy_wave(
	x: float, z: float, power: float = 20.0, radius: float = 7.0, damage: float = 30.0
) -> void:
	(
		Blast
		. detonate(
			get_tree(),
			Vector3(x, 0.5, z),
			{
				"power": power,
				"radius": radius,
				"damage": damage,
				"team": 1,
				"kind": "sapper",
				"source": null,
				"reflect_factor": 0.25,
				"self_damage_mult": 0.0,
				"self_impulse_mult": 0.0,
				"sound": "",
				"fx_scale": 0.7,
			}
		)
	)


func debug_relay_overload(index: int = 0) -> void:
	var relays := get_tree().get_nodes_in_group("relays")
	if index >= 0 and index < relays.size():
		var r := relays[index] as Relay
		if r != null and r.alive:
			r._destroy(true, true)


# ------------------------------------------------------------------ v3.0 M3 debug hooks
func debug_seed() -> int:
	return run_seed


func debug_signature() -> int:
	return ArenaLayout.layout_sig


func debug_generated() -> bool:
	return ArenaLayout.generated


func debug_world_summary() -> Dictionary:
	var lay := ArenaLayout.layout_data
	return {
		"planet": ArenaLayout.world,
		"seed": run_seed,
		"chapter": int(lay.get("chapter", 0)),
		"sig": ArenaLayout.layout_sig,
		"gen": ArenaLayout.generated,
		"ground_mode": ArenaLayout.ground_mode,
		"islands": ArenaLayout.islands.size(),
		"terraces": ArenaLayout.terraces.size(),
		"plates": ArenaLayout.plates.size(),
		"bridges": ArenaLayout.bridges.size(),
		"ramps": ArenaLayout.ramps.size(),
		"roofs": ArenaLayout.roofs.size(),
		"canals": ArenaLayout.canals.size(),
		"obstacles": ArenaLayout.obstacles.size(),
		"platforms": ArenaLayout.platforms.size(),
		"relays": ArenaLayout.relays.size(),
		"pois": ArenaLayout.pois.size(),
		"chunks": arena.debug_generated_chunks(),
		"nature": ArenaLayout.nature,
	}


func debug_nature() -> Dictionary:
	return arena.debug_nature()


func debug_nature_force() -> void:
	arena.debug_nature_force()


func debug_nature_text() -> String:
	return hud.debug_nature_text()


func debug_title_hint() -> String:
	return hud.debug_title_hint_text()


func debug_pause_seed_text() -> String:
	return hud.debug_pause_seed_text()


func debug_endless_planet() -> String:
	return _endless_planet


func debug_endless_switch(planet: String = "", seed_value: int = -1) -> void:
	if _mode == "endless" and state == St.PLAYING:
		_begin_endless_transit(planet, seed_value)


func debug_data_cores() -> int:
	return get_tree().get_nodes_in_group("data_cores").size()


func debug_collect_core(index: int = 0) -> bool:
	var cores := get_tree().get_nodes_in_group("data_cores")
	if index < 0 or index >= cores.size():
		return false
	var c := cores[index] as DataCore
	if c == null or c.taken:
		return false
	return c.collect()


func debug_water_y() -> float:
	return arena._water_level


func debug_lightning_count() -> int:
	return int(arena.debug_nature().get("lightning", 0))


func debug_poi_taken(index: int = 0) -> bool:
	if index >= 0 and index < ArenaLayout.pois.size():
		return bool(ArenaLayout.pois[index].get("taken", false))
	return false


func debug_place_player_near_prop(index: int) -> Vector3:
	var props := get_tree().get_nodes_in_group("physics_props")
	if index < 0 or index >= props.size():
		return Vector3.ZERO
	var p := (props[index] as Node3D).global_position
	_prop_marker[index] = p
	for off: Vector2 in [
		Vector2(0.0, 4.2),
		Vector2(4.2, 0.0),
		Vector2(-4.2, 0.0),
		Vector2(0.0, -4.2),
		Vector2(3.0, 3.0),
		Vector2(-3.0, 3.0),
		Vector2(3.0, -3.0),
		Vector2(-3.0, -3.0)
	]:
		var tx := p.x + off.x
		var tz := p.z + off.y
		if absf(tx) > ArenaLayout.half - 2.0 or absf(tz) > ArenaLayout.half - 2.0:
			continue
		if ArenaLayout.point_in_walk(tx, tz) == false:
			continue
		debug_place_player(tx, tz, rad_to_deg(atan2(-(p.x - tx), -(p.z - tz))))
		player._pitch = 0.0
		player.aim_at(p + Vector3(0.0, 0.3, 0.0))
		return p
	return p


func debug_prop_moved(index: int) -> float:
	var props := get_tree().get_nodes_in_group("physics_props")
	if index < 0 or index >= props.size() or not _prop_marker.has(index):
		return -1.0
	return ((props[index] as Node3D).global_position - (_prop_marker[index] as Vector3)).length()


func debug_blast_at_prop(index: int, power: float = 24.0, radius: float = 7.0) -> void:
	var props := get_tree().get_nodes_in_group("physics_props")
	if index < 0 or index >= props.size():
		return
	var p := (props[index] as Node3D).global_position
	var lim := ArenaLayout.half - 1.5
	var side := -1.0 if p.x > 0.0 else 1.0
	var ox := clampf(p.x + side * 1.45, -lim, lim)
	var oz := clampf(p.z + 0.2, -lim, lim)
	debug_blast(ox, p.y + 0.5, oz, power, radius, 0.0)


func debug_place_player_near_core(index: int = 0) -> Vector3:
	var cores := get_tree().get_nodes_in_group("data_cores")
	if index < 0 or index >= cores.size():
		return Vector3.ZERO
	var c := cores[index] as DataCore
	if c == null:
		return Vector3.ZERO
	var cp := c.global_position
	# POI y is 1.0 m above the deck on arc9 overpasses (5.2) and 1.2 m on atolls/plates
	var floor_y := (cp.y - 1.0) if cp.y > 2.5 else 0.0
	var stand_y := floor_y + 0.08
	for off: Vector2 in [
		Vector2(3.6, 0.0),
		Vector2(-3.6, 0.0),
		Vector2(2.6, 1.2),
		Vector2(-2.6, -1.2),
		Vector2(0.0, 3.6),
		Vector2(0.0, -3.6)
	]:
		var tx := cp.x + off.x
		var tz := cp.z + off.y
		if absf(tx) > ArenaLayout.half - 1.0 or absf(tz) > ArenaLayout.half - 1.0:
			continue
		if not ArenaLayout.point_in_walk(tx, tz):
			continue
		# on elevated decks keep to the deck footprint (x-offsets); don't pick the ramp below
		if floor_y > 0.5 and absf(off.y) > 0.5:
			continue
		debug_place_player_3d(tx, stand_y, tz, 0.0)
		player.aim_at(cp)
		return cp
	return cp


func debug_title_has_seed() -> bool:
	return hud.debug_title_hint_text().find("RUN SEED") >= 0


func debug_pause_has_seed() -> bool:
	return hud.debug_pause_seed_text().find(str(run_seed)) >= 0


func debug_results_has_seed() -> bool:
	return hud.debug_results_text().find("SEED") >= 0


func debug_nature_active() -> bool:
	return arena._nature_active


func debug_nature_kind() -> String:
	return arena._nature_kind


func debug_nature_wind() -> float:
	return arena._nature_wind


func debug_fog_density() -> float:
	return arena._env.fog_density if arena._env != null else 0.0


func debug_sky_horizon() -> Color:
	return arena._env.fog_light_color if arena._env != null else Color.BLACK


func debug_grip_at(x: float, z: float) -> float:
	return Arena.grip_for(Vector3(x, 0.1, z))


func debug_place_near_relay(index: int = 0) -> Vector3:
	var relays := get_tree().get_nodes_in_group("relays")
	if index < 0 or index >= relays.size():
		return Vector3.ZERO
	var rp := (relays[index] as Node3D).global_position
	for off: Vector2 in [
		Vector2(4.0, 0.0), Vector2(-4.0, 0.0), Vector2(0.0, 4.0), Vector2(0.0, -4.0)
	]:
		var tx := rp.x + off.x
		var tz := rp.z + off.y
		if absf(tx) > ArenaLayout.half - 1.0 or absf(tz) > ArenaLayout.half - 1.0:
			continue
		if not ArenaLayout.point_in_walk(tx, tz):
			continue
		debug_place_player(tx, tz, 0.0)
		player.aim_at(rp + Vector3(0.0, 1.6, 0.0))
		return rp
	return rp


func debug_endless_consistent() -> bool:
	return (
		_mode == "endless"
		and ArenaLayout.generated
		and ArenaLayout.world == _endless_planet
		and _prepared_planet == _endless_planet
		and run_seed > 0
	)


func debug_grip_here() -> float:
	return Arena.grip_for(player.global_position)


func debug_floor_zone() -> int:
	return int(_chapter().zone)


func debug_draw_stats() -> Dictionary:
	return arena.debug_draw_stats()


func debug_weather_matches_world() -> bool:
	var w := arena.debug_weather()
	match ArenaLayout.world:
		"arc9":
			return w == "rain"
		"kepler":
			return w == "spores"
		"vesta":
			return w == "snow"
	return false
