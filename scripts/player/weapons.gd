class_name Weapons
extends Node
## Weapon controller + first-person viewmodels (5 weapons).
##   1 BREACHER — pump shotgun (12 pellets). Alt: CORE EJECT (bouncy core, shoot it to airburst).
##   2 LANCE    — railgun: hold LMB to charge, release for a piercing beam. RMB zooms.
##   3 TREMOR   — rocket launcher: rockets explode on impact, can be shot mid-air (AIRBURST)
##                or remote-detonated (RMB). Shockwaves launch you (rocket jumps).
##   4 REAVER   — plasma cleaver: 3-hit slash combo, wide arcs, deflects enemy bolts,
##                launches bots on the finisher.
##   5 THUMPER  — kinetic shock projector: LMB forward concussive blast, RMB self-launch
##                shockwave at your feet (NO self damage — ride the wave, press jump to WAVE JUMP).

const SFX := "res://assets/audio/sfx/"
const WEAPON_DEFS: Array[Dictionary] = [
	{
		"id": "breacher",
		"name": "BREACHER",
		"model": "res://assets/models/weapons/viewmodel_breacher.glb",
		"mag": 8,
		"base_pos": Vector3(0.235, -0.225, -0.40),
		"base_rot": Vector3(0.0, -1.5, 0.0)
	},
	{
		"id": "lance",
		"name": "LANCE",
		"model": "res://assets/models/weapons/viewmodel_lance.glb",
		"mag": -1,
		"base_pos": Vector3(0.225, -0.215, -0.36),
		"base_rot": Vector3(0.0, -1.5, 0.0)
	},
	{
		"id": "tremor",
		"name": "TREMOR",
		"model": "res://assets/models/weapons/viewmodel_tremor.glb",
		"mag": 4,
		"base_pos": Vector3(0.26, -0.235, -0.36),
		"base_rot": Vector3(0.0, -1.5, 0.0)
	},
	{
		"id": "reaver",
		"name": "REAVER",
		"model": "res://assets/models/weapons/viewmodel_reaver.glb",
		"mag": -1,
		"base_pos": Vector3(0.285, -0.235, -0.40),
		"base_rot": Vector3(-6.0, -9.0, 8.0)
	},
	{
		"id": "thumper",
		"name": "THUMPER",
		"model": "res://assets/models/weapons/viewmodel_thumper.glb",
		"mag": 3,
		"base_pos": Vector3(0.25, -0.235, -0.40),
		"base_rot": Vector3(0.0, -1.5, 0.0)
	},
]
const PELLETS := 12
const PELLET_DAMAGE := 9.0
const PELLET_SPREAD_DEG := 5.2
const PELLET_RANGE := 60.0
const BREACHER_FIRE_INTERVAL := 0.56
const BREACHER_RELOAD := 1.55
const CORE_COOLDOWN := 1.45
const RAIL_CHARGE_TIME := 0.7
const RAIL_MIN_DAMAGE := 48.0
const RAIL_MAX_DAMAGE := 185.0
const RAIL_RANGE := 90.0
const TREMOR_FIRE_INTERVAL := 0.82
const TREMOR_RELOAD := 2.25
const HITSCAN_MASK := 1 | 4 | 8
const SFX_FIRE := [
	"res://assets/audio/sfx/shotgun_fire_1.wav",
	"res://assets/audio/sfx/shotgun_fire_2.wav",
	"res://assets/audio/sfx/shotgun_fire_3.wav"
]
# Reaver (melee)
const BLADE_SWING_TIME := 0.27
const BLADE_DAMAGE: Array[float] = [55.0, 60.0, 95.0]
const BLADE_RANGE: Array[float] = [3.0, 3.0, 3.5]
const BLADE_HALF_ANGLE_DEG: Array[float] = [55.0, 55.0, 72.0]
const BLADE_COOLDOWN: Array[float] = [0.36, 0.36, 0.54]
const BLADE_HIT_DELAY := 0.07
const PARRY_STRIKE_DAMAGE := 78.0
const PARRY_STRIKE_RANGE := 3.4
const PARRY_STRIKE_HALF_ANGLE_DEG := 76.0
# Thumper (kinetic projector)
const THUMPER_MAX_CHARGES := 3
const THUMPER_REGEN := 1.9
const THUMPER_FIRE_CD := 0.5

var player: Player = null
var camera: Camera3D = null
var enabled := false
var current := 0
var ammo: Array[int] = [8, -1, 4, -1, 3]

var _vm_root: Node3D
var _models: Array[Node3D] = []
var _muzzles: Array[Node3D] = []
var _pump_node: Node3D = null
var _pump_base := Vector3.ZERO
var _flash_quad: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _flash_light: OmniLight3D
var _flash_t := 0.0
var _parry_arc: MeshInstance3D
var _parry_anim_t := 0.0

var _cooldown := 0.0
var _alt_cd := 0.0
var _switch_lock := 0.0
var _reload_t := 0.0
var _reload_total := 1.0
var _pump_t := -1.0
var _pump_stage := 0
var _charging := false
var _charge := 0.0
var _full_played := false
var _zooming := false
var _rockets: Array = []
var _raise := 1.0

# reaver state
var _melee_cd := 0.0
var _combo_idx := 0
var _combo_reset := 0.0
var _swing_t := 0.0
var _swing_idx := 0
var _pending_hit := false
var _pending_t := 0.0
var _parry_strike := false

# thumper state
var _thumper_fire_cd := 0.0
var _thumper_regen := 0.0

# viewmodel animation state
var _cur_pos := Vector3.ZERO
var _cur_rot := Vector3.ZERO
var _kick_pos := Vector3.ZERO
var _kick_rot := Vector3.ZERO
var _sway := Vector2.ZERO
var _sway_target := Vector2.ZERO
var _bob_t := 0.0
var _tilt := 0.0


func _ready() -> void:
	_vm_root = Node3D.new()
	_vm_root.name = "ViewModel"
	camera.add_child(_vm_root)
	for def: Dictionary in WEAPON_DEFS:
		var scene: PackedScene = load(def.model)
		var inst: Node3D = scene.instantiate()
		_vm_root.add_child(inst)
		# The container (_vm_root) carries the base offset/animation; models stay at local zero.
		inst.position = Vector3.ZERO
		inst.rotation_degrees = Vector3.ZERO
		inst.visible = false
		_models.append(inst)
		_muzzles.append(inst.find_child("Muzzle", true, false) as Node3D)
		if def.id == "breacher":
			_pump_node = inst.find_child("Pump", true, false) as Node3D
			if _pump_node != null:
				_pump_base = _pump_node.position
	_models[current].visible = true
	_cur_pos = WEAPON_DEFS[current].base_pos
	_cur_rot = WEAPON_DEFS[current].base_rot

	# muzzle flash quad + light
	_flash_quad = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	_flash_quad.mesh = quad
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_texture = load("res://assets/textures/fx/flash.png")
	_flash_mat.albedo_color = Color(1.0, 0.8, 0.5)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flash_mat.billboard_keep_scale = true
	_flash_mat.no_depth_test = true
	_flash_quad.material_override = _flash_mat
	_flash_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_quad.visible = false
	_flash_quad.top_level = true
	add_child(_flash_quad)

	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.72, 0.4)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 11.0
	_flash_light.shadow_enabled = false
	camera.add_child(_flash_light)
	_flash_light.position = Vector3(0.2, -0.1, -1.15)

	# parry arc flash
	_parry_arc = MeshInstance3D.new()
	var pquad := QuadMesh.new()
	pquad.size = Vector2(1.5, 0.9)
	_parry_arc.mesh = pquad
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = load("res://assets/textures/fx/glow.png")
	pmat.albedo_color = Color(0.55, 0.9, 1.0, 0.75)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.no_depth_test = true
	_parry_arc.material_override = pmat
	_parry_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parry_arc.visible = false
	camera.add_child(_parry_arc)
	_parry_arc.position = Vector3(0.0, -0.12, -0.72)
	_parry_arc.rotation_degrees = Vector3(0.0, 0.0, 18.0)


func set_enabled(on: bool) -> void:
	enabled = on
	if _vm_root != null:
		_vm_root.visible = on
	if not on:
		_cancel_charge()
		_pending_hit = false
		_parry_strike = false
		_swing_t = 0.0
		_flash_quad.visible = false
		_parry_arc.visible = false


## Projectile launch point: near the camera axis (so shots follow the crosshair) and clamped
## in front of walls.
func _projectile_spawn(forward: Vector3) -> Vector3:
	var eye := player.get_eye_pos()
	var dist := 0.55
	var q := PhysicsRayQueryParameters3D.create(eye, eye + forward * 1.4, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		dist = maxf((hit.position as Vector3).distance_to(eye) - 0.35, 0.05)
	return eye + forward * dist


func _entities_root() -> Node:
	var e := get_tree().get_first_node_in_group("entities")
	if e != null:
		return e
	return player.get_parent()


func _squad() -> Node:
	return get_tree().get_first_node_in_group("squad_director")


func _input(event: InputEvent) -> void:
	if Dev.no_mouselook:
		return
	if event is InputEventMouseMotion and enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		_sway_target = (_sway_target + rel * 0.0009).limit_length(1.0)


func _process(delta: float) -> void:
	_tick_timers(delta)
	if enabled and player != null and player.alive:
		_handle_input(delta)
	_update_viewmodel(delta)
	_update_fx_timers(delta)


func _tick_timers(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_alt_cd = maxf(0.0, _alt_cd - delta)
	_switch_lock = maxf(0.0, _switch_lock - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_thumper_fire_cd = maxf(0.0, _thumper_fire_cd - delta)
	_combo_reset = maxf(0.0, _combo_reset - delta)
	if _combo_reset <= 0.0:
		_combo_idx = 0
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - delta)
	if _pending_hit:
		_pending_t -= delta
		if _pending_t <= 0.0:
			_pending_hit = false
			_resolve_blade_hit(_swing_idx)
	# thumper charges regenerate
	if ammo[4] < THUMPER_MAX_CHARGES:
		_thumper_regen += delta
		if _thumper_regen >= THUMPER_REGEN:
			_thumper_regen = 0.0
			ammo[4] = mini(THUMPER_MAX_CHARGES, ammo[4] + 1)
	_raise = minf(1.0, _raise + delta * 6.0)
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_reload_t = 0.0
			var mag := int(WEAPON_DEFS[current].mag)
			if mag > 0 and current != 4:
				ammo[current] = mag
	if _pump_t >= 0.0:
		_pump_t += delta
		if _pump_stage == 0 and _pump_t >= 0.2:
			_pump_stage = 1
			Audio.play_sfx("res://assets/audio/sfx/shotgun_pump.wav", -3.0, randf_range(0.96, 1.04))
		if _pump_t >= 0.52:
			_pump_t = -1.0
			_pump_stage = 2
	if _pump_node != null:
		var slide := 0.0
		if _pump_t >= 0.0:
			slide = sin(clampf((_pump_t - 0.16) / 0.32, 0.0, 1.0) * PI) * 0.085
		_pump_node.position = _pump_base + Vector3(0.0, 0.0, slide)


func _handle_input(delta: float) -> void:
	if _switch_lock <= 0.0:
		if Input.is_action_just_pressed("weapon_1"):
			switch_to(0)
		elif Input.is_action_just_pressed("weapon_2"):
			switch_to(1)
		elif Input.is_action_just_pressed("weapon_3"):
			switch_to(2)
		elif Input.is_action_just_pressed("weapon_4"):
			switch_to(3)
		elif Input.is_action_just_pressed("weapon_5"):
			switch_to(4)
		elif Input.is_action_just_pressed("weapon_next"):
			switch_to((current + 1) % WEAPON_DEFS.size())
		elif Input.is_action_just_pressed("weapon_prev"):
			switch_to((current + WEAPON_DEFS.size() - 1) % WEAPON_DEFS.size())
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	match current:
		0:
			_tick_breacher()
		1:
			_tick_lance(delta)
		2:
			_tick_tremor()
		3:
			_tick_reaver()
		4:
			_tick_thumper()


func switch_to(index: int) -> void:
	if index == current or index < 0 or index >= WEAPON_DEFS.size():
		return
	if _charging:
		_cancel_charge()
	_reload_t = 0.0
	_pending_hit = false
	_parry_strike = false
	_swing_t = 0.0
	current = index
	for i in _models.size():
		_models[i].visible = i == current
	_raise = 0.0
	_switch_lock = 0.2
	_cooldown = maxf(_cooldown, 0.1)
	_cur_pos = WEAPON_DEFS[current].base_pos + Vector3(0.02, -0.16, 0.04)
	Audio.play_sfx("res://assets/audio/sfx/weapon_switch.wav", -8.0, randf_range(0.95, 1.05))


func _cancel_charge() -> void:
	if _charging:
		_charging = false
		if player != null:
			player.set_speed_mult(1.0)


func _start_reload() -> void:
	if current == 3 or current == 4:
		return
	var mag := int(WEAPON_DEFS[current].mag)
	if mag <= 0 or _reload_t > 0.0 or ammo[current] >= mag:
		return
	_cancel_charge()
	_reload_total = BREACHER_RELOAD if current == 0 else TREMOR_RELOAD
	_reload_t = _reload_total
	if current == 0:
		Audio.play_sfx("res://assets/audio/sfx/shotgun_reload.wav", -4.0)
	else:
		Audio.play_sfx("res://assets/audio/sfx/shotgun_reload.wav", -3.0, 0.78)


func _can_fire() -> bool:
	return _cooldown <= 0.0 and _reload_t <= 0.0 and _switch_lock <= 0.0


# ------------------------------------------------------------------ 1 BREACHER
func _tick_breacher() -> void:
	if Input.is_action_just_pressed("alt_fire"):
		_fire_core()
	if Input.is_action_just_pressed("fire"):
		if _can_fire() and _pump_t < 0.0:
			if ammo[0] > 0:
				_fire_breacher()
			else:
				Audio.play_sfx("res://assets/audio/sfx/dry_fire.wav", -6.0)
				_start_reload()


func _fire_breacher() -> void:
	ammo[0] -= 1
	_cooldown = BREACHER_FIRE_INTERVAL
	_pump_t = 0.0
	_pump_stage = 0
	var origin := player.get_eye_pos()
	var basis := camera.global_transform.basis
	var forward := -basis.z
	var any_hit := false
	var any_kill := false
	var any_weak := false
	var any_blocked := false
	var muzzle_pos := _muzzle_pos()
	for i in PELLETS:
		var ang := randf() * TAU
		var rad := sqrt(randf()) * deg_to_rad(PELLET_SPREAD_DEG)
		var dir := (forward + (basis.x * cos(ang) + basis.y * sin(ang)) * tan(rad)).normalized()
		var res := _hitscan(
			origin,
			dir,
			PELLET_RANGE,
			{"damage": PELLET_DAMAGE, "kind": "shotgun", "weapon": "breacher"}
		)
		if res.hit:
			any_hit = true
		if res.kill:
			any_kill = true
		if res.weakpoint:
			any_weak = true
		if res.blocked:
			any_blocked = true
		if i % 4 == 0:
			Fx.tracer(get_tree(), muzzle_pos, res.end, Color(1.0, 0.82, 0.5, 0.45), 0.018, 0.05)
	_report_hit(any_hit, any_kill, any_weak, any_blocked)
	player.add_recoil(randf_range(1.3, 1.9), randf_range(-0.5, 0.5))
	player.add_trauma(0.16)
	Audio.play_random(SFX_FIRE, 0.0, randf_range(0.97, 1.03))
	_kick_pos += Vector3(0.0, 0.01, 0.085)
	_kick_rot += Vector3(-7.5, randf_range(-2.0, 2.0), 0.0)
	_show_flash(muzzle_pos, 1.0, Color(1.0, 0.78, 0.45))
	Fx.muzzle_smoke(get_tree(), muzzle_pos, forward)
	Fx.shell(get_tree(), origin + basis.x * 0.14 - basis.y * 0.1 + forward * 0.3, basis.x)
	if ammo[0] == 0:
		_start_reload()


func _fire_core() -> void:
	if _alt_cd > 0.0 or _switch_lock > 0.0 or _reload_t > 0.0 or ammo[0] <= 0:
		return
	ammo[0] -= 1
	_alt_cd = CORE_COOLDOWN
	_cooldown = maxf(_cooldown, 0.32)
	_pump_t = 0.0
	_pump_stage = 0
	var forward := player.get_aim_dir()
	var muzzle_pos := _muzzle_pos()
	var core := CoreProjectile.new()
	core.owner_player = player
	_entities_root().add_child(core)
	core.global_position = _projectile_spawn(forward)
	core.velocity = forward * 26.0 + player.velocity * 0.45 + Vector3(0.0, 1.4, 0.0)
	var squad := _squad()
	if squad != null and squad.has_method("alert_blast_warning"):
		squad.call("alert_blast_warning", core.global_position + forward * 4.0, 7.0, player, 0.5)
	Audio.play_sfx("res://assets/audio/sfx/core_fire.wav", -1.0, randf_range(0.97, 1.03))
	player.add_recoil(2.4, randf_range(-0.6, 0.6))
	player.add_trauma(0.2)
	_kick_pos += Vector3(0.0, 0.03, 0.1)
	_kick_rot += Vector3(-9.0, 0.0, 0.0)
	_show_flash(muzzle_pos, 0.8, Color(1.0, 0.55, 0.25))
	Fx.muzzle_smoke(get_tree(), muzzle_pos, forward)


# ------------------------------------------------------------------ 2 LANCE
func _tick_lance(delta: float) -> void:
	_zooming = (
		enabled and Input.is_action_pressed("alt_fire") and not _charging and _switch_lock <= 0.0
	)
	if Input.is_action_just_pressed("fire"):
		if _cooldown <= 0.0 and _switch_lock <= 0.0 and not _charging:
			_charging = true
			_charge = 0.0
			_full_played = false
			player.set_speed_mult(0.72)
			Audio.play_sfx("res://assets/audio/sfx/railgun_charge.wav", -3.0, 1.0)
	if _charging:
		if not Input.is_action_pressed("fire") or not player.alive:
			_cancel_charge()
			if player.alive and _switch_lock <= 0.0:
				_fire_rail()
			return
		_charge = minf(1.0, _charge + delta / RAIL_CHARGE_TIME)
		if _charge >= 1.0 and not _full_played:
			_full_played = true
			Audio.play_sfx("res://assets/audio/sfx/railgun_full.wav", -5.0)


func _fire_rail() -> void:
	var charge := clampf(_charge, 0.0, 1.0)
	_charge = 0.0
	_charging = false
	player.set_speed_mult(1.0)
	_cooldown = 0.4
	var damage := lerpf(RAIL_MIN_DAMAGE, RAIL_MAX_DAMAGE, charge)
	var origin := player.get_eye_pos()
	var forward := player.get_aim_dir()
	var res := _hitscan(
		origin,
		forward,
		RAIL_RANGE,
		{"damage": damage, "kind": "railgun", "weapon": "lance", "pierce": true, "charge": charge}
	)
	_report_hit(res.hit, res.kill, res.weakpoint, res.blocked)
	var muzzle_pos := _muzzle_pos()
	Fx.beam(
		get_tree(), muzzle_pos, res.end, Color(0.55, 0.9, 1.0, 0.95), 0.055 + 0.075 * charge, 0.3
	)
	Audio.play_sfx("res://assets/audio/sfx/railgun_fire.wav", 0.0, 0.92 + 0.14 * charge)
	player.add_recoil(2.0 + 2.8 * charge, randf_range(-0.4, 0.4))
	player.velocity -= forward * (0.5 + 1.9 * charge) * (1.0 if player.is_on_floor() else 0.5)
	player.add_trauma(0.22 + 0.3 * charge)
	_kick_pos += Vector3(0.0, 0.03 * (0.5 + charge), 0.13 * (0.5 + charge))
	_kick_rot += Vector3(-6.0 - 6.0 * charge, 0.0, 0.0)
	_show_flash(muzzle_pos, 1.1 + 0.8 * charge, Color(0.55, 0.88, 1.0))


# ------------------------------------------------------------------ 3 TREMOR
func _tick_tremor() -> void:
	if Input.is_action_just_pressed("alt_fire"):
		_detonate_rockets()
	if Input.is_action_just_pressed("fire"):
		if _can_fire():
			if ammo[2] > 0:
				_fire_rocket()
			else:
				Audio.play_sfx("res://assets/audio/sfx/dry_fire.wav", -6.0)
				_start_reload()


func _fire_rocket() -> void:
	ammo[2] -= 1
	_cooldown = TREMOR_FIRE_INTERVAL
	var forward := player.get_aim_dir()
	var muzzle_pos := _muzzle_pos()
	var rocket := RocketProjectile.new()
	rocket.owner_player = player
	_entities_root().add_child(rocket)
	rocket.global_position = _projectile_spawn(forward)
	rocket.velocity = forward * 40.0 + player.velocity * 0.3
	_rockets = _rockets.filter(func(r: Variant) -> bool: return is_instance_valid(r))
	_rockets.append(rocket)
	var squad := _squad()
	if squad != null and squad.has_method("alert_blast_warning"):
		squad.call("alert_blast_warning", rocket.global_position + forward * 9.0, 8.5, player, 1.0)
	Audio.play_sfx("res://assets/audio/sfx/rocket_fire.wav", 0.0, randf_range(0.96, 1.04))
	Audio.play_sfx("res://assets/audio/sfx/rocket_fly.wav", -6.0)
	player.add_recoil(2.4, randf_range(-0.6, 0.6))
	player.velocity -= forward * 1.1
	player.add_trauma(0.22)
	_kick_pos += Vector3(0.0, 0.02, 0.12)
	_kick_rot += Vector3(-6.0, 0.0, 0.0)
	_show_flash(muzzle_pos, 1.35, Color(1.0, 0.62, 0.3))
	Fx.muzzle_smoke(get_tree(), muzzle_pos, forward)
	if ammo[2] == 0:
		_start_reload()


func _detonate_rockets() -> void:
	if _alt_cd > 0.0:
		return
	var any := false
	for r: Variant in _rockets:
		if is_instance_valid(r) and r is RocketProjectile and (r as RocketProjectile).alive:
			(r as RocketProjectile).detonate(
				(r as RocketProjectile).global_position, Vector3.UP, false
			)
			any = true
	if any:
		_alt_cd = 0.3
		Audio.play_sfx("res://assets/audio/sfx/core_fire.wav", -6.0, 1.4)


# ------------------------------------------------------------------ 4 REAVER (melee)
func _tick_reaver() -> void:
	if Input.is_action_just_pressed("fire") and _switch_lock <= 0.0 and _melee_cd <= 0.0:
		var idx := _combo_idx if _combo_reset > 0.0 else 0
		_swing_idx = idx
		_combo_idx = (idx + 1) % 3
		_combo_reset = 1.15
		_swing_t = BLADE_SWING_TIME
		_pending_hit = true
		_pending_t = BLADE_HIT_DELAY
		_melee_cd = BLADE_COOLDOWN[idx]
		# short forward lunge (3rd hit lunges harder)
		var fwd := Vector3(-sin(player._yaw), 0.0, -cos(player._yaw))
		player.velocity += fwd * (3.2 if idx < 2 else 5.5) * (1.0 if player.is_on_floor() else 0.45)
		Audio.play_sfx("res://assets/audio/sfx/blade_swing.wav", -2.0, [0.95, 1.08, 0.86][idx])
		_kick_pos += Vector3(-0.02, 0.01, 0.02)


func _resolve_blade_hit(idx: int) -> void:
	var origin := player.get_eye_pos()
	var fwd := player.get_aim_dir()
	var reach: float = BLADE_RANGE[idx]
	var dmg: float = BLADE_DAMAGE[idx]
	var cos_half := cos(deg_to_rad(BLADE_HALF_ANGLE_DEG[idx]))
	var strike_kind := "melee_blade"
	if _parry_strike:
		_parry_strike = false
		reach = PARRY_STRIKE_RANGE
		dmg = PARRY_STRIKE_DAMAGE
		cos_half = cos(deg_to_rad(PARRY_STRIKE_HALF_ANGLE_DEG))
		strike_kind = "parry_blade"
	var space := player.get_world_3d().direct_space_state
	var any_hit := false
	var any_kill := false
	var any_weak := false
	var any_blocked := false
	for b: Node in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or not (b is BotBase) or not (b as BotBase).alive:
			continue
		var bot := b as BotBase
		var target := bot.blast_center()
		var to := target - origin
		var dist := to.length()
		if dist > reach + bot.collider_radius:
			continue
		var dir := to / maxf(dist, 0.001)
		if fwd.dot(dir) < cos_half:
			continue
		# cover blocks the swing
		var q := PhysicsRayQueryParameters3D.create(origin, target, 1, [player.get_rid()])
		var wall := space.intersect_ray(q)
		if not wall.is_empty() and (wall.position as Vector3).distance_to(origin) < dist - 0.5:
			continue
		var res: Dictionary = bot.on_hitscan(
			{
				"damage": dmg,
				"kind": strike_kind,
				"weapon": "reaver",
				"origin": origin,
				"dir": dir,
				"point": target,
				"normal": -dir,
				"source": player,
				"charge": 0.0
			}
		)
		if bool(res.get("hit", false)):
			any_hit = true
			bot.velocity += (
				dir * (9.5 if idx == 2 else 4.5) + Vector3(0.0, 3.5 if idx == 2 else 1.2, 0.0)
			)
			Fx.sparks(get_tree(), target, -dir, 10, Color(1.0, 0.65, 0.3))
		if bool(res.get("kill", false)):
			any_kill = true
		if bool(res.get("weakpoint", false)):
			any_weak = true
		if bool(res.get("blocked", false)):
			any_blocked = true
	# the plasma edge also deflects enemy bolts in the swing arc
	for p: Node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(p) or not (p is EnemyProjectile):
			continue
		var proj := p as EnemyProjectile
		if proj.team != 1:
			continue
		var to_p := proj.global_position - origin
		var d := to_p.length()
		if d > reach + 1.0 or d < 0.05:
			continue
		if fwd.dot(to_p / d) >= 0.3:
			proj.call("_reflect")
			any_hit = true
	_report_hit(any_hit, any_kill, any_weak, any_blocked)
	if any_hit:
		Audio.play_sfx("res://assets/audio/sfx/blade_hit.wav", -1.0, [1.0, 1.08, 0.9][idx])
		player.add_trauma(0.14 + (0.12 if idx == 2 else 0.0))
	else:
		Audio.play_sfx("res://assets/audio/sfx/blade_hit.wav", -9.0, 1.3)
	Fx.slash(
		get_tree(),
		origin,
		fwd,
		reach * 0.75,
		Color(1.0, 0.55, 0.2, 0.8) if idx < 2 else Color(1.0, 0.75, 0.35, 0.9),
		0.12
	)


# ------------------------------------------------------------------ 5 THUMPER (kinetic projector)
func _tick_thumper() -> void:
	if Input.is_action_just_pressed("fire"):
		if _can_fire() and _thumper_fire_cd <= 0.0:
			if ammo[4] > 0:
				_fire_thumper_blast()
			else:
				Audio.play_sfx("res://assets/audio/sfx/dry_fire.wav", -6.0)
	if Input.is_action_just_pressed("alt_fire"):
		_fire_thumper_launch()


func _fire_thumper_blast() -> void:
	ammo[4] -= 1
	_thumper_fire_cd = THUMPER_FIRE_CD
	_cooldown = THUMPER_FIRE_CD
	var forward := player.get_aim_dir()
	var muzzle_pos := _muzzle_pos()
	var origin := origin_ahead(forward, 1.4)
	(
		Blast
		. detonate(
			get_tree(),
			origin,
			{
				"power": 16.5,
				"radius": 5.5,
				"damage": 44.0,
				"kind": "thump",
				"team": 0,
				"self_damage_mult": 0.0,
				"self_impulse_mult": 0.25,
				"reflect_factor": 0.2,
				"sound": "thumper_fire",
				"sound_db": 0.0,
				"source": player,
				"fx_scale": 0.8,
				"player_credit": true,
			}
		)
	)
	var squad := _squad()
	if squad != null and squad.has_method("alert_blast_warning"):
		squad.call("alert_blast_warning", origin, 5.5, player, 0.5)
	player.velocity -= forward * 2.2
	player.add_recoil(2.2, randf_range(-0.5, 0.5))
	player.add_trauma(0.3)
	_kick_pos += Vector3(0.0, 0.02, 0.12)
	_kick_rot += Vector3(-7.0, 0.0, 0.0)
	_show_flash(muzzle_pos, 1.4, Color(1.0, 0.65, 0.3))
	Fx.muzzle_smoke(get_tree(), muzzle_pos, forward)


func _fire_thumper_launch() -> void:
	if _alt_cd > 0.0 or _switch_lock > 0.0 or ammo[4] <= 0:
		return
	ammo[4] -= 1
	_alt_cd = 0.7
	_cooldown = maxf(_cooldown, 0.3)
	var fwd := Vector3(-sin(player._yaw), 0.0, -cos(player._yaw))
	var origin := player.global_position + Vector3(0.0, 0.12, 0.0) + fwd * 0.3
	(
		Blast
		. detonate(
			get_tree(),
			origin,
			{
				"power": 19.5,
				"radius": 6.4,
				"damage": 22.0,
				"kind": "launch",
				"team": 0,
				"self_damage_mult": 0.0,
				"self_impulse_mult": 1.0,
				"reflect_factor": 0.42,
				"sound": "thumper_launch",
				"sound_db": 0.0,
				"source": player,
				"fx_scale": 0.8,
				"player_credit": true,
			}
		)
	)
	player.add_recoil(1.0, 0.0)
	player.add_trauma(0.2)
	_kick_pos += Vector3(0.0, 0.04, 0.06)
	_kick_rot += Vector3(10.0, 0.0, 0.0)


func origin_ahead(forward: Vector3, dist: float) -> Vector3:
	return _projectile_spawn(forward) + forward * maxf(dist - 0.55, 0.0)


# ------------------------------------------------------------------ shared
## Parry + melee combo: called by Player.try_parry() when REAVER is equipped and the
## "parry_melee" setting is on. Starts an immediate wide parry-slash (78 dmg, 76 deg arc,
## deflects bolts) in addition to the normal parry.
func trigger_parry_strike() -> void:
	if current != 3 or not enabled or _pending_hit:
		return
	_swing_idx = 2
	_swing_t = BLADE_SWING_TIME * 0.85
	_pending_hit = true
	_pending_t = 0.045
	_parry_strike = true
	_melee_cd = maxf(_melee_cd, 0.28)
	_kick_pos += Vector3(-0.03, 0.03, -0.08)
	_kick_rot += Vector3(-10.0, 0.0, 12.0)
	Audio.play_sfx("res://assets/audio/sfx/blade_swing.wav", -1.0, 0.8)


func _ray_sphere(origin: Vector3, dir: Vector3, center: Vector3, radius: float) -> float:
	var oc := center - origin
	var t := oc.dot(dir)
	if t < 0.0:
		return -1.0
	var d2 := oc.length_squared() - t * t
	var r2 := radius * radius
	if d2 > r2:
		return -1.0
	return t - sqrt(r2 - d2)


func _hitscan(origin: Vector3, dir: Vector3, length: float, info: Dictionary) -> Dictionary:
	var space := player.get_world_3d().direct_space_state
	var from := origin
	var exclude: Array[RID] = [player.get_rid()]
	var result := {
		"hit": false,
		"kill": false,
		"weakpoint": false,
		"blocked": false,
		"detonated": false,
		"end": origin + dir * length
	}
	for _i in 10:
		# 1) analytic ray-sphere test against non-physics shootables (rockets, ejected cores)
		var best_t := 1.0e9
		var best_shoot: Node = null
		for s: Node in get_tree().get_nodes_in_group("shootable"):
			if not is_instance_valid(s) or s is CollisionObject3D or not s.has_method("on_hitscan"):
				continue
			if s.has_method("shootable_alive") and not bool(s.call("shootable_alive")):
				continue
			var rad := 0.24
			if s.has_method("hitscan_radius"):
				rad = float(s.call("hitscan_radius"))
			var th := _ray_sphere(from, dir, s.global_position, rad)
			if th >= 0.0 and th < best_t:
				best_t = th
				best_shoot = s
		# 2) physics raycast (world / bots / barrels / shielded bodies)
		var q := PhysicsRayQueryParameters3D.create(
			from, origin + dir * length, HITSCAN_MASK, exclude
		)
		var hit := space.intersect_ray(q)
		var hit_t := 1.0e9
		if not hit.is_empty():
			hit_t = from.distance_to(hit.position as Vector3)
		if best_shoot != null and best_t <= hit_t:
			var point_s := from + dir * best_t
			result.end = point_s
			var inf_s := info.duplicate()
			inf_s["origin"] = origin
			inf_s["dir"] = dir
			inf_s["point"] = point_s
			inf_s["normal"] = -dir
			inf_s["source"] = player
			var rs: Dictionary = best_shoot.call("on_hitscan", inf_s)
			if bool(rs.get("hit", false)):
				result.hit = true
			if bool(rs.get("detonated", false)):
				result.detonated = true
			if bool(info.get("pierce", false)):
				from = point_s + dir * 0.5
				continue
			break
		if hit.is_empty():
			result.end = origin + dir * length
			break
		var col: Object = hit.collider
		var point: Vector3 = hit.position
		result.end = point
		if col != null and col.has_method("on_hitscan"):
			var inf := info.duplicate()
			inf["origin"] = origin
			inf["dir"] = dir
			inf["point"] = point
			inf["normal"] = hit.normal
			inf["source"] = player
			var r: Dictionary = col.call("on_hitscan", inf)
			if bool(r.get("hit", false)):
				result.hit = true
			if bool(r.get("kill", false)):
				result.kill = true
			if bool(r.get("weakpoint", false)):
				result.weakpoint = true
			if bool(r.get("blocked", false)):
				result.blocked = true
			if bool(r.get("detonated", false)):
				result.detonated = true
			if bool(r.get("blocked", false)):
				break
			if bool(info.get("pierce", false)) and not bool(r.get("detonated", false)):
				from = point + dir * 0.3
				if col is CollisionObject3D:
					exclude.append((col as CollisionObject3D).get_rid())
				continue
			break
		else:
			result.end = point
			if info.get("kind", "") == "railgun":
				Fx.impact(get_tree(), point, hit.normal, Color(0.55, 0.9, 1.0))
			else:
				Fx.impact(get_tree(), point, hit.normal)
				if randf() < 0.3:
					Fx.bullet_decal(get_tree(), point, hit.normal)
			break
	return result


func _report_hit(hit: bool, kill: bool, weakpoint: bool, blocked: bool) -> void:
	if not hit and not blocked:
		return
	if hit:
		Audio.play_sfx("res://assets/audio/sfx/hitmarker.wav", -10.0, randf_range(0.95, 1.05))
	if weakpoint:
		Audio.play_sfx("res://assets/audio/sfx/weak_hit.wav", -6.0)
	if kill:
		Audio.play_sfx("res://assets/audio/sfx/kill_confirm.wav", -8.0)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_player_hit_confirm"):
		gf.call("on_player_hit_confirm", hit, kill, weakpoint, blocked)


func _muzzle_pos() -> Vector3:
	var mz := _muzzles[current]
	if mz != null:
		return mz.global_position
	return camera.global_position - camera.global_transform.basis.z * 1.0


func _show_flash(pos: Vector3, size: float, color: Color) -> void:
	_flash_t = 0.055
	_flash_quad.visible = true
	_flash_quad.global_position = pos
	_flash_quad.scale = Vector3.ONE * size * randf_range(0.85, 1.2)
	_flash_mat.albedo_color = color
	_flash_light.light_color = color
	_flash_light.light_energy = 5.0 * size


func _update_fx_timers(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash_quad.visible = false
	_flash_light.light_energy = lerpf(_flash_light.light_energy, 0.0, 1.0 - exp(-26.0 * delta))
	if _parry_anim_t > 0.0:
		_parry_anim_t -= delta
		_parry_arc.visible = _parry_anim_t > 0.0
		var k := clampf(_parry_anim_t / 0.16, 0.0, 1.0)
		_parry_arc.scale = Vector3.ONE * (1.25 - 0.45 * k)
	if _pump_node != null and _pump_t < 0.0:
		_pump_node.position = _pump_base


func _update_viewmodel(delta: float) -> void:
	if _vm_root == null:
		return
	_sway = _sway.lerp(_sway_target, 1.0 - exp(-10.0 * delta))
	_sway_target = _sway_target.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
	_kick_pos = _kick_pos.lerp(Vector3.ZERO, 1.0 - exp(-13.0 * delta))
	_kick_rot = _kick_rot.lerp(Vector3.ZERO, 1.0 - exp(-13.0 * delta))
	var def: Dictionary = WEAPON_DEFS[current]
	var base_pos: Vector3 = def.base_pos
	var base_rot: Vector3 = def.base_rot
	var speed := Vector2(player.velocity.x, player.velocity.z).length() if player != null else 0.0
	var grounded := player.is_on_floor() if player != null else true
	var bob_amp := clampf(speed / 8.6, 0.0, 1.6) * (1.0 if grounded else 0.25)
	_bob_t += delta * (4.5 + speed * 1.05)
	var bob := Vector3(sin(_bob_t * 0.5) * 0.011, absf(cos(_bob_t * 0.5)) * -0.013, 0.0) * bob_amp
	var strafe := Input.get_axis("move_left", "move_right") if enabled else 0.0
	_tilt = lerpf(_tilt, -strafe * 2.6, 1.0 - exp(-8.0 * delta))
	var euler := Vector3(0.0, 0.0, _tilt)
	var pos := base_pos + bob + _kick_pos
	var rot := base_rot + _kick_rot + euler
	pos += Vector3(-_sway.x * 0.025, _sway.y * 0.02, 0.0)
	rot += Vector3(_sway.y * 3.0, -_sway.x * 3.5, -_sway.x * 2.0)
	# reload dip
	if _reload_t > 0.0 and _reload_total > 0.0:
		var prog := clampf(1.0 - _reload_t / _reload_total, 0.0, 1.0)
		var dip := sin(prog * PI)
		pos += Vector3(-0.035, -0.17, 0.05) * dip
		rot += Vector3(-26.0, 10.0, 9.0) * dip
	# switch raise
	if _raise < 1.0:
		var r2 := 1.0 - ease(_raise, 0.35)
		pos += Vector3(0.03, -0.3, 0.06) * r2
		rot += Vector3(-24.0, 8.0, 0.0) * r2
	# lance charge jitter
	if current == 1 and _charging:
		pos += Vector3(0.0, 0.0, 0.03 * _charge)
		rot += Vector3(sin(_bob_t * 61.0) * 0.25 * _charge, 0.0, 0.0)
	# reaver slash animation (3 swings: right-to-left, left-to-right, overhead)
	if current == 3 and _swing_t > 0.0:
		var k := 1.0 - clampf(_swing_t / BLADE_SWING_TIME, 0.0, 1.0)
		var e := ease(k, 0.55)
		match _swing_idx:
			0:
				pos += Vector3(
					lerpf(0.10, -0.34, e), lerpf(0.06, -0.06, e), lerpf(0.02, -0.16, sin(e * PI))
				)
				rot += Vector3(lerpf(10.0, -24.0, e), lerpf(58.0, -74.0, e), lerpf(22.0, -34.0, e))
			1:
				pos += Vector3(
					lerpf(-0.30, 0.14, e), lerpf(-0.06, 0.05, e), lerpf(0.02, -0.16, sin(e * PI))
				)
				rot += Vector3(lerpf(-18.0, 14.0, e), lerpf(-70.0, 56.0, e), lerpf(30.0, -16.0, e))
			_:
				pos += Vector3(
					lerpf(0.06, -0.10, e), lerpf(0.16, -0.16, e), lerpf(0.04, -0.26, sin(e * PI))
				)
				rot += Vector3(lerpf(58.0, -66.0, e), lerpf(-16.0, 10.0, e), lerpf(-8.0, 6.0, e))
	# slide lower
	if player != null and player._sliding:
		pos += Vector3(0.0, -0.03, 0.02)
		rot += Vector3(0.0, 0.0, 9.0)
	# dash dip
	if player != null and player._dash_time > 0.0:
		pos += Vector3(0.02, -0.02, 0.06)
		rot += Vector3(4.0, 0.0, -6.0)
	# slam: weapon pulled up while plummeting
	if player != null and player.slam_active:
		pos += Vector3(0.0, 0.06, -0.04)
		rot += Vector3(18.0, 0.0, 0.0)
	_cur_pos = _cur_pos.lerp(pos, 1.0 - exp(-22.0 * delta))
	_cur_rot = _cur_rot.lerp(rot, 1.0 - exp(-22.0 * delta))
	_vm_root.position = _cur_pos
	_vm_root.rotation_degrees = _cur_rot


func play_parry_anim() -> void:
	_kick_pos += Vector3(-0.07, 0.06, -0.12)
	_kick_rot += Vector3(-8.0, 0.0, 16.0)
	_parry_anim_t = 0.16
	_parry_arc.visible = true
	_parry_arc.scale = Vector3.ONE * 1.25


func is_zooming() -> bool:
	return current == 1 and _zooming


func reset_loadout() -> void:
	_cancel_charge()
	_reload_t = 0.0
	_cooldown = 0.0
	_alt_cd = 0.0
	_pump_t = -1.0
	_pump_stage = 0
	_charge = 0.0
	_zooming = false
	_switch_lock = 0.0
	_rockets.clear()
	_melee_cd = 0.0
	_combo_idx = 0
	_combo_reset = 0.0
	_swing_t = 0.0
	_pending_hit = false
	_parry_strike = false
	_thumper_fire_cd = 0.0
	_thumper_regen = 0.0
	ammo = [8, -1, 4, -1, 3]
	current = 0
	for i in _models.size():
		_models[i].visible = i == current
	_raise = 1.0
	_cur_pos = WEAPON_DEFS[current].base_pos
	_cur_rot = WEAPON_DEFS[current].base_rot


## Snapshot for the HUD.
func get_hud_state() -> Dictionary:
	var def: Dictionary = WEAPON_DEFS[current]
	return {
		"index": current,
		"name": def.name,
		"ammo": ammo[current],
		"mag": int(def.mag),
		"reload_frac": (1.0 - _reload_t / _reload_total) if _reload_t > 0.0 else -1.0,
		"charge": _charge if current == 1 else -1.0,
		"charging": _charging,
		"core_cd": maxf(_alt_cd / CORE_COOLDOWN, 0.0),
		"regen_frac":
		(
			clampf(_thumper_regen / THUMPER_REGEN, 0.0, 1.0)
			if (current == 4 and ammo[4] < THUMPER_MAX_CHARGES)
			else -1.0
		),
		"melee_cd": clampf(_melee_cd / 0.54, 0.0, 1.0) if current == 3 else 0.0,
	}
