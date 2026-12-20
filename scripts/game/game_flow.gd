class_name GameFlow
extends Node3D
## Main game orchestrator: builds the world, runs title -> 10 waves -> victory/defeat,
## style/score system, slow-motion, announcer, HUD updates, debug hooks for playtests.

enum St { TITLE, PLAYING, VICTORY, DEFEATED }

const MAX_ALIVE := 8
const SPAWN_WARN_TIME := 0.85
const INTERMISSION_TIME := 4.5
const ANN := "res://assets/audio/voice/announcer/"
const SFX := "res://assets/audio/sfx/"
const MUS := "res://assets/audio/music/"

## Wave timelines: each event spawns bots at time t (seconds from wave start).
const WAVES: Array = [
	[{"t": 0.0, "trooper": 3}],
	[{"t": 0.0, "trooper": 3}, {"t": 5.0, "stinger": 2}, {"t": 11.0, "trooper": 1}],
	[
		{"t": 0.0, "trooper": 2, "stinger": 2},
		{"t": 6.0, "sapper": 2},
		{"t": 10.0, "trooper": 1, "stinger": 2}
	],
	[
		{"t": 0.0, "bulwark": 1},
		{"t": 2.0, "trooper": 2},
		{"t": 8.0, "stinger": 2},
		{"t": 13.0, "sapper": 2}
	],
	[
		{"t": 0.0, "trooper": 4},
		{"t": 5.0, "stinger": 3},
		{"t": 9.0, "sapper": 2},
		{"t": 14.0, "trooper": 1, "stinger": 1}
	],
	[
		{"t": 0.0, "bulwark": 1},
		{"t": 1.5, "trooper": 3},
		{"t": 7.0, "stinger": 3},
		{"t": 12.0, "sapper": 2},
		{"t": 16.0, "trooper": 1}
	],
	[
		{"t": 0.0, "trooper": 3, "stinger": 2},
		{"t": 6.0, "sapper": 3},
		{"t": 10.0, "bulwark": 1},
		{"t": 12.0, "stinger": 2},
		{"t": 16.0, "trooper": 1}
	],
	[
		{"t": 0.0, "bulwark": 2},
		{"t": 2.0, "trooper": 3},
		{"t": 8.0, "sapper": 3},
		{"t": 13.0, "stinger": 2},
		{"t": 17.0, "trooper": 1}
	],
	[
		{"t": 0.0, "trooper": 4, "stinger": 2},
		{"t": 6.0, "bulwark": 1},
		{"t": 8.0, "sapper": 3},
		{"t": 12.0, "stinger": 3},
		{"t": 17.0, "trooper": 1}
	],
	[
		{"t": 0.0, "bulwark": 2},
		{"t": 1.0, "trooper": 3},
		{"t": 6.0, "stinger": 3},
		{"t": 11.0, "sapper": 4},
		{"t": 16.0, "trooper": 2},
		{"t": 20.0, "stinger": 2}
	],
]

var state: int = St.TITLE
var paused := false
var arena: Arena
var player: Player
var squad: SquadDirector
var hud: Hud
var entities: Node3D
var title_cam: Camera3D

# wave state
var wave := 0
var wave_time := 0.0
var wave_events: Array = []
var wave_event_idx := 0
var wave_active := false
var intermission_t := 0.0
var pending_spawns: Array = []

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
var gpu_swarm: GpuSwarm


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_flow")
	Engine.time_scale = 1.0
	get_tree().paused = false
	_rng.randomize()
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
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.menu_action.connect(_on_menu_action)
	title_cam = Camera3D.new()
	title_cam.fov = 58.0
	title_cam.near = 0.05
	title_cam.far = 260.0
	add_child(title_cam)
	go_title()


# ------------------------------------------------------------------ state transitions
func go_title() -> void:
	state = St.TITLE
	paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	_clear_world()
	wave = 0
	wave_active = false
	intermission_t = 0.0
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	_reset_stats()
	squad.combat_active = false
	player.hp = 100.0
	player.alive = true
	player.teleport(_spawn_pos(), 0.0)
	player.set_active(false)
	player.camera.current = false
	title_cam.current = true
	hud.show_title()
	Audio.play_music(MUS + "amb_loop.ogg", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func start_game() -> void:
	state = St.PLAYING
	paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	_clear_world()
	_reset_stats()
	wave = 0
	wave_active = false
	wave_events = []
	wave_event_idx = 0
	pending_spawns.clear()
	squad.combat_active = true
	squad.difficulty = 0.9
	squad.wave = 1
	player.hp = 100.0
	player.alive = true
	player.velocity = Vector3.ZERO
	player.bhop_count = 0
	player.slam_active = false
	player.teleport(_spawn_pos(), 0.0)
	player.aim_at(Vector3(0.0, 1.3, 0.0))
	player.weapons.reset_loadout()
	player.set_active(true)
	title_cam.current = false
	player.camera.current = true
	hud.show_play()
	Audio.play_sfx(SFX + "ui_start.wav", -2.0)
	_voice("vo_online", -1.0)
	Audio.play_music(MUS + "combat_loop.ogg", 1.4)
	_begin_intermission(2.4, 1)
	Dev.log_event("game_started")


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
	if player != null and player.weapons != null:
		player.set_style_boost(false)


func _spawn_pos() -> Vector3:
	return Vector3(ArenaLayout.PLAYER_SPAWN.x, 0.06, ArenaLayout.PLAYER_SPAWN.y)


func _clear_world() -> void:
	if squad != null:
		squad.clear()
	if entities != null:
		for c in entities.get_children():
			c.queue_free()
	pending_spawns.clear()


func _stats() -> Dictionary:
	return {
		"waves_cleared": waves_cleared,
		"kills": kills,
		"score": style_score,
		"peak_rank": Style.RANKS[clampi(peak_rank_idx, 0, Style.RANKS.size() - 1)],
		"parries": parries,
		"wave_jumps": wave_jumps,
		"airbursts": airbursts,
		"slams": slams,
		"time": "%d:%02d" % [int(run_time) / 60, int(run_time) % 60],
	}


# ------------------------------------------------------------------ waves
func _begin_intermission(seconds: float, next_wave: int) -> void:
	intermission_t = seconds
	wave = next_wave
	wave_active = false
	wave_events = []
	wave_event_idx = 0
	var txt := "FINAL WAVE" if wave >= WAVES.size() else "WAVE %02d" % wave
	hud.banner(txt, "INCOMING", 1.4, Hud.COL_CYAN)


func start_wave(n: int) -> void:
	wave = clampi(n, 1, WAVES.size())
	wave_events = WAVES[wave - 1]
	wave_event_idx = 0
	wave_time = 0.0
	wave_active = true
	intermission_t = 0.0
	squad.wave = wave
	squad.difficulty = 0.86 + 0.04 * float(wave)
	Audio.play_sfx(SFX + "wave_horn.wav", -4.0)
	_voice("vo_wave_%d" % wave, -1.0)
	hud.banner("WAVE %02d" % wave, "ENGAGE", 1.2, Hud.COL_TEXT)
	Dev.log_event("wave_started", {"wave": wave})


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
	# pending spawns (wait for the alive cap)
	var i := 0
	while i < pending_spawns.size():
		var p: Dictionary = pending_spawns[i]
		p["t"] = float(p["t"]) - delta
		if float(p["t"]) <= 0.0:
			if squad.alive_count() < MAX_ALIVE:
				_spawn_bot(str(p["kind"]), int(p["gate"]), 1.0 + 0.03 * float(wave - 1))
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
	var pz := Vector3(player.global_position.x, 0.0, player.global_position.z)
	var scored: Array = []
	for g: Dictionary in ArenaLayout.GATES:
		var d := pz.distance_to(Vector3(float(g.x), 0.0, float(g.z)))
		scored.append({"id": int(g.id), "d": d})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.d) > float(b.d))
	var pick := 0
	if scored.size() > 1 and _rng.randf() < 0.35:
		pick = 1
	return (
		int(scored[pick].id)
		if (order % 2 == 0 or scored.is_empty())
		else int(scored[(pick + 1) % scored.size()].id)
	)


func _queue_spawn(kind: String, gate: int, delay: float) -> void:
	pending_spawns.append({"kind": kind, "gate": gate, "t": delay})
	arena.alert_gate(gate)


func _spawn_bot(kind: String, gate: int, hp_mult: float = 1.0) -> BotBase:
	var g: Dictionary = ArenaLayout.GATES[clampi(gate, 0, ArenaLayout.GATES.size() - 1)]
	var bot := BotFactory.create(kind)
	bot.max_hp *= hp_mult
	bot.nav = squad.nav
	bot.player = player
	entities.add_child(bot)
	bot.global_position = Vector3(float(g.x), 0.05, float(g.z))
	var to_center := Vector3(-float(g.x), 0.0, -float(g.z)).normalized()
	bot._yaw = atan2(-to_center.x, -to_center.z)
	bot.rotation.y = bot._yaw
	bot.forward = Vector3(-sin(bot._yaw), 0.0, -cos(bot._yaw))
	Fx.spawn_flash(get_tree(), bot.global_position, Color(1.0, 0.45, 0.12))
	return bot


func _on_wave_cleared() -> void:
	wave_active = false
	waves_cleared = wave
	add_style("wave_clear", "WAVE CLEARED")
	player.heal(20.0)
	Audio.play_sfx(SFX + "wave_clear.wav", -2.0)
	_voice("vo_clear", -2.0)
	Dev.log_event("wave_cleared", {"wave": wave})
	if wave >= WAVES.size():
		_victory()
	else:
		_begin_intermission(INTERMISSION_TIME, wave + 1)


func _victory() -> void:
	state = St.VICTORY
	paused = false
	squad.combat_active = false
	pending_spawns.clear()
	Engine.time_scale = 1.0
	Audio.stop_music(0.8)
	Audio.play_sfx(SFX + "victory_sting.wav", -2.0)
	_voice("vo_victory", 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_active(false)
	hud.show_results(true, _stats())
	Dev.log_event("victory", _stats())


func _on_player_died() -> void:
	if state != St.PLAYING:
		return
	state = St.DEFEATED
	paused = false
	wave_active = false
	squad.combat_active = false
	pending_spawns.clear()
	player.set_active(false)
	slowmo(0.3, 0.9)
	Audio.stop_music(0.9)
	Audio.play_sfx(SFX + "defeat_sting.wav", -2.0)
	_voice("vo_defeat", -1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_results(false, _stats())
	Dev.log_event("defeat", _stats())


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
	var label := text if text != "" else key.to_upper().replace("_", " ")
	hud.popup(label, pts, Style.COLORS[clampi(rank_idx, 0, Style.COLORS.size() - 1)])


func on_player_hit_confirm(_hit: bool, _kill: bool, weakpoint: bool, blocked: bool) -> void:
	hud.hitmarker(_kill, weakpoint, blocked)


func on_player_parry(_attack_pos: Vector3, _source: Node = null) -> void:
	hitstop(0.055)
	slowmo(0.35, 0.3)


func _on_player_parry_succeeded() -> void:
	parries += 1
	add_style("parry", "PARRY")
	Dev.log_event("parry", {"total": parries})


func _on_player_slammed(_power: float, height: float) -> void:
	slams += 1
	if height >= 3.0:
		add_style("slam_aerial", "AERIAL SLAM")
	else:
		add_style("slam", "GROUND SLAM")
	Dev.log_event("slam", {"height": height})


func _on_menu_action(action: String) -> void:
	match action:
		"deploy":
			if state == St.TITLE:
				start_game()
		"resume":
			_set_pause(false)
		"restart":
			_restart()
		"title":
			go_title()
		"quit":
			get_tree().quit()


func _on_player_wave_jumped() -> void:
	wave_jumps += 1
	add_style("wave_rider", "WAVE RIDER")
	Dev.log_event("wave_jump", {"total": wave_jumps})


func _on_player_damaged(amount: float, _info: Dictionary) -> void:
	hud.damage_flash(amount)


func on_bot_killed(bot: Node, info: Dictionary) -> void:
	var kind := str(bot.get("kind"))
	kills += 1
	var credit := bool(info.get("player_credit", false)) or info.get("source") is Player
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
		_:
			add_style("kill", "KILL")
	var wk := str(info.get("weapon_kind", ""))
	if wk == "parry_bolt" or wk == "parry":
		add_style("parry_kill", "PARRY KILL")
	elif wk == "barrel":
		add_style("barrel_kill", "BARREL KILL")
	elif wk == "melee_blade":
		add_style("blade_kill", "REAVER KILL")
	elif wk == "slam":
		add_style("thump_kill", "SLAM KILL")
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
		add_style("airburst", "AIRBURST")


func on_core_detonated(_at: Vector3, airburst: bool, owner: Node) -> void:
	if airburst and owner == player:
		airbursts += 1
		add_style("airburst", "CORE AIRBURST")


# ------------------------------------------------------------------ time effects
func slowmo(scale: float, real_dur: float) -> void:
	_slowmo_token += 1
	var tok := _slowmo_token
	Engine.time_scale = scale
	await get_tree().create_timer(real_dur, true, false, true).timeout
	if tok == _slowmo_token and state == St.PLAYING and not paused:
		Engine.time_scale = 1.0


func hitstop(real_dur: float) -> void:
	_slowmo_token += 1
	var tok := _slowmo_token
	Engine.time_scale = 0.04
	await get_tree().create_timer(real_dur, true, false, true).timeout
	if tok == _slowmo_token and state == St.PLAYING and not paused:
		Engine.time_scale = 1.0


func _voice(name: String, vol: float = 0.0) -> void:
	Audio.play_sfx(ANN + name + ".wav", vol, 1.0, "Voice")


# ------------------------------------------------------------------ input & loop
func _unhandled_input(event: InputEvent) -> void:
	# Click on empty title space deploys (clicks on title buttons are consumed by the GUI).
	if state == St.TITLE and hud != null and not hud.is_settings_open():
		if (
			event is InputEventMouseButton
			and (event as InputEventMouseButton).pressed
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		):
			start_game()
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
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_t += delta
	if state == St.TITLE:
		var a := _t * 0.11
		title_cam.global_position = Vector3(cos(a) * 16.5, 8.2 + sin(_t * 0.3) * 0.8, sin(a) * 16.5)
		title_cam.look_at(Vector3(0.0, 1.4, 0.0), Vector3.UP)
		if gpu_swarm != null:
			gpu_swarm.set_emitter(Vector3(0.0, 1.2, 0.0), 3.2)
		if hud.is_settings_open():
			if Input.is_action_just_pressed("pause"):
				hud.close_settings()
			return
		# NOTE: do NOT poll the "fire" action here — LMB also triggers it while clicking the
		# title buttons (SETTINGS / QUIT) and would start the game on mouse-press.
		if Input.is_action_just_pressed("ui_accept"):
			start_game()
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
		_style_idle += delta
		if _style_idle > 2.6 and style_points > 0.0:
			style_points = maxf(0.0, style_points - 34.0 * delta)
			_update_rank()
		_update_wave(delta)
		_hud_update()
		return
	# VICTORY / DEFEATED
	if Input.is_action_just_pressed("restart"):
		_restart()
	elif Input.is_action_just_pressed("weapon_next"):
		go_title()


func _hud_update() -> void:
	var ws: Dictionary = player.weapons.get_hud_state()
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var spread := 7.0 + clampf(speed * 0.8, 0.0, 16.0)
	if player._sliding:
		spread += 5.0
	if bool(ws.charging):
		spread = 2.0
	elif int(ws.index) == 1:
		spread = 3.0
	var inter_txt := ""
	if (
		intermission_t > 0.0
		and wave_active == false
		and squad.alive_count() == 0
		and state == St.PLAYING
	):
		inter_txt = ""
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
				"total_waves": WAVES.size(),
				"alive": squad.alive_count(),
				"intermission_text": inter_txt,
				"crosshair_spread": spread,
			}
		)
	)


# ------------------------------------------------------------------ debug / playtest hooks
func get_state() -> Dictionary:
	var enemies: Array = []
	for b in squad.alive_bots():
		enemies.append(b.kind)
	return {
		"state": St.keys()[state],
		"wave": wave,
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
		"slams": slams,
		"wave_jumps": wave_jumps,
		"airbursts": airbursts,
		"waves_cleared": waves_cleared,
		"paused": paused,
		"weapon": player.weapons.current,
		"ammo": player.weapons.ammo.duplicate(),
		"player": player.get_state(),
		"barrels": get_tree().get_nodes_in_group("barrels").size(),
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


func debug_start_wave(n: int) -> void:
	squad.clear()
	pending_spawns.clear()
	wave_active = false
	intermission_t = 0.0
	if state != St.PLAYING:
		start_game()
	wave = clampi(n - 1, 0, WAVES.size() - 1)
	start_wave(n)


func debug_kill_all() -> void:
	for b in squad.alive_bots():
		b.take_damage(
			99999.0,
			{
				"weapon_kind": "railgun",
				"weapon": "lance",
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


## Simulates a left click on empty title space (event that reaches _unhandled_input).
func debug_simulate_title_click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	_unhandled_input(ev)


func debug_close_settings() -> void:
	hud.close_settings()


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
	proj.velocity = (player.global_position + Vector3(0.0, 1.0, 0.0) - origin).normalized() * 30.0
	entities.add_child(proj)
	proj.global_position = origin
	return proj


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
			"hit" if not hit3.is_empty() else "none"
		]
	)


func debug_entities() -> String:
	var names: Array[String] = []
	for c in entities.get_children():
		if c is RocketProjectile:
			names.append(
				(
					"ROCKET pos=%s vel=%s alive=%s"
					% [
						str((c as RocketProjectile).global_position.snapped(Vector3.ONE * 0.01)),
						str((c as RocketProjectile).velocity.snapped(Vector3.ONE * 0.01)),
						str((c as RocketProjectile).alive)
					]
				)
			)
		elif c is CoreProjectile:
			names.append(
				(
					"CORE pos=%s"
					% str((c as CoreProjectile).global_position.snapped(Vector3.ONE * 0.01))
				)
			)
		elif c is Shockwave:
			names.append("WAVE front=%.1f" % (c as Shockwave).front)
		elif c is BotBase:
			names.append(
				(
					"BOT:%s hp=%.0f pos=%s"
					% [
						(c as BotBase).kind,
						(c as BotBase).hp,
						str((c as BotBase).global_position.snapped(Vector3.ONE * 0.1))
					]
				)
			)
		elif c is EnemyProjectile:
			names.append(
				(
					"BOLT pos=%s vel=%s"
					% [
						str((c as EnemyProjectile).global_position.snapped(Vector3.ONE * 0.01)),
						str((c as EnemyProjectile).velocity.snapped(Vector3.ONE * 0.01))
					]
				)
			)
	return " | ".join(names) if not names.is_empty() else "(none)"


func debug_ammo() -> int:
	return int(player.weapons.ammo[player.weapons.current])


func debug_alive() -> int:
	return squad.alive_count()


func debug_bhop_count() -> int:
	return player.bhop_count


func debug_hp() -> float:
	return player.hp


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


func debug_spawn_barrel(x: float, z: float) -> ExplosiveBarrel:
	var b := ExplosiveBarrel.new()
	entities.add_child(b)
	b.global_position = Vector3(x, 0.0, z)
	return b
