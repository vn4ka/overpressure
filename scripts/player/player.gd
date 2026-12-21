class_name Player
extends CharacterBody3D
## First-person player controller for OVERPRESSURE.
## Movement: Quake-ish ground accel/friction, air strafing, coyote time, jump buffer.
## Dash: 2 recharging charges, brief i-frames, preserves momentum.
## Slide: crouch-slide boost, slide-hop keeps speed. Wave-jump: jump right after a blast
## wave hits you for a bonus launch. Parry: short window that reflects projectiles,
## staggers melee attackers, heals and triggers slow-motion.

signal health_changed(hp: float, max_hp: float)
signal died
signal damaged(amount: float, info: Dictionary)
signal parry_succeeded
signal wave_jumped
signal dash_changed(charges: int, max_charges: int)
signal slammed(power: float, height: float)
signal pressure_changed(value: float)
signal pressure_vented
signal wave_dashed
signal line_rode
signal rescued

const LAYER_PLAYER := 2
const WALK_SPEED := 8.6
const GROUND_ACCEL := 95.0
const GROUND_FRICTION := 70.0
const AIR_ACCEL := 30.0
const AIR_SPEED_CAP := 9.5
const GRAVITY := 26.0
const JUMP_VELOCITY := 9.6
const MAX_FALL_SPEED := 52.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const DASH_SPEED := 31.0
const DASH_TIME := 0.16
const DASH_MAX_CHARGES := 2
const DASH_RECHARGE := 1.2
const DASH_IFRAMES := 0.17
const SLIDE_BOOST := 13.0
const SLIDE_MIN_SPEED := 4.6
const SLIDE_FRICTION := 12.0
const SLIDE_HEIGHT := 0.95
const STAND_HEIGHT := 1.8
const EYE_HEIGHT := 1.62
const PARRY_WINDOW := 0.24
const PARRY_COOLDOWN := 0.42
const PARRY_RANGE := 3.1
const PARRY_CONE := 0.1
const PARRY_HEAL := 12.0
const WAVE_JUMP_WINDOW := 0.24
const WAVE_JUMP_BONUS := 3.4
const BASE_FOV := 92.0
const ZOOM_FOV := 58.0
const MOUSE_SENS := 0.0022
const BHOP_BONUS := 1.04
const BHOP_SPEED_CAP := 12.5
const SLAM_SPEED := 42.0
const SLAM_POWER := 14.0
const SLAM_RADIUS := 5.6
const SLAM_DAMAGE := 40.0
# v3.0 pressure / wave dash / mag-line
const PRESSURE_MAX := 100.0
const PRESSURE_DECAY := 4.0
const PRESSURE_DECAY_DELAY := 5.0
const VENT_IFRAMES := 0.25
const WAVE_DASH_SPEED := 34.0
const WAVE_DASH_CD := 0.9
const TETHER_RANGE := 30.0
const TETHER_PULL_SPEED := 26.0
const TETHER_BOT_IMPULSE := 18.0
const TETHER_RELEASE_DIST := 3.0
const TETHER_MAX_TIME := 3.0
const TETHER_CD := 1.2
const STEP_SOUNDS := [
	"res://assets/audio/sfx/step_1.wav",
	"res://assets/audio/sfx/step_2.wav",
	"res://assets/audio/sfx/step_3.wav",
	"res://assets/audio/sfx/step_4.wav",
]

var max_hp := 100.0
var hp := 100.0
var alive := true
var active := false
var training_mode := false
var camera: Camera3D
var head: Node3D
var weapons: Weapons

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _yaw := 0.0
var _pitch := 0.0
var _tilt := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _dash_charges := float(DASH_MAX_CHARGES)
var _last_dash_int := DASH_MAX_CHARGES
var _dash_time := 0.0
var _dash_dir := Vector3.ZERO
var _iframe_time := 0.0
var _sliding := false
var _wave_window := 0.0
var _wave_style_cd := 0.0
var _parry_time := 0.0
var _parry_cd := 0.0
var _speed_mult := 1.0
var _style_boost := false
var _fov_cur := 92.0
var _trauma := 0.0
var _land_dip := 0.0
var _step_dist := 0.0
var _was_on_floor := true
var _slide_puff_cd := 0.0
var _shake_t := 0.0
var _jump_latch := false
var _dash_latch := false
var _slide_latch := false
var _slam_latch := false
var slam_active := false
var _slam_cd := 0.0
var _slam_start_y := 0.0
var bhop_count := 0
var _just_teleported := false
# M2 mechanics state
var pressure := 0.0
var _pressure_still_t := 0.0
var _pressure_ready_sounded := false
var _vent_latch := false
var _wave_dash_cd := 0.0
var _dash_spd := DASH_SPEED
var _dash_flash_t := 0.0
var tether_active := false
var _tether_cd := 0.0
var _tether_stall := 0.0
var _tether_dir := Vector3.ZERO
var _tether_anchor := Vector3.ZERO
var _tether_t := 0.0
var _tether_wave_used := false
var _tether_line: MeshInstance3D
var _tether_line_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = LAYER_PLAYER
	collision_mask = 1 | 4 | 8
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	add_to_group("player")
	add_to_group("blast_targets")
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = STAND_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	add_child(_shape)
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	add_child(head)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = Game.view_fov()
	camera.near = 0.03
	camera.far = 480.0
	camera.current = true
	head.add_child(camera)
	weapons = Weapons.new()
	weapons.name = "Weapons"
	weapons.player = self
	weapons.camera = camera
	add_child(weapons)
	_tether_line = MeshInstance3D.new()
	_tether_line.name = "TetherLine"
	var tbm := BoxMesh.new()
	tbm.size = Vector3(0.055, 0.055, 1.0)
	_tether_line.mesh = tbm
	_tether_line_mat = StandardMaterial3D.new()
	_tether_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tether_line_mat.albedo_color = Color(0.45, 0.92, 1.0, 0.9)
	_tether_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tether_line_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tether_line_mat.emission_enabled = true
	_tether_line_mat.emission = Color(0.35, 0.88, 1.0)
	_tether_line_mat.emission_energy_multiplier = 2.5
	_tether_line.material_override = _tether_line_mat
	_tether_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether_line.top_level = true
	_tether_line.visible = false
	add_child(_tether_line)


func set_active(on: bool) -> void:
	active = on
	if weapons != null:
		weapons.set_enabled(on and alive)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not active or not alive or Dev.no_mouselook:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		var sens := Game.look_sensitivity()
		var inv := -1.0 if bool(Game.settings.get("invert_y", false)) else 1.0
		_yaw -= rel.x * sens
		_pitch = clampf(_pitch - rel.y * sens * inv, -1.52, 1.52)


func _process(delta: float) -> void:
	_parry_time = maxf(0.0, _parry_time - delta)
	_parry_cd = maxf(0.0, _parry_cd - delta)
	_iframe_time = maxf(0.0, _iframe_time - delta)
	_wave_dash_cd = maxf(0.0, _wave_dash_cd - delta)
	_dash_flash_t = maxf(0.0, _dash_flash_t - delta)
	_tether_cd = maxf(0.0, _tether_cd - delta)
	# pressure decay after 5 s without a gain
	_pressure_still_t += delta
	if _pressure_still_t > PRESSURE_DECAY_DELAY and pressure > 0.0:
		set_pressure(maxf(0.0, pressure - PRESSURE_DECAY * delta))
	if pressure < 50.0:
		_pressure_ready_sounded = false
	if active and alive:
		if Input.is_action_just_pressed("vent_pressure") or _vent_latch:
			_vent_latch = false
			vent_pressure()
		if Input.is_action_just_pressed("tether") and _tether_cd <= 0.0 and not tether_active:
			_try_tether()
		if tether_active and Input.is_action_just_pressed("jump"):
			_end_tether()
	if tether_active:
		_update_tether_line()
	_wave_window = maxf(0.0, _wave_window - delta)
	_wave_style_cd = maxf(0.0, _wave_style_cd - delta)
	_slam_cd = maxf(0.0, _slam_cd - delta)
	_trauma = maxf(0.0, _trauma - 1.6 * delta)
	_shake_t += delta
	_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-11.0 * delta))
	# latch frame-local presses in _process so physics and process loops agree (also testable)
	if active and alive:
		if Input.is_action_just_pressed("jump"):
			_jump_latch = true
		if Input.is_action_just_pressed("dash"):
			_dash_latch = true
		if Input.is_action_just_pressed("slide"):
			_slide_latch = true
		if Input.is_action_just_pressed("slam"):
			_slam_latch = true
		if Input.is_action_just_pressed("parry"):
			try_parry()
		if Input.is_action_just_pressed("vent_pressure"):
			_vent_latch = true
	# body yaw + camera pitch
	rotation.y = _yaw
	head.rotation.x = _pitch
	head.position.y = lerpf(
		head.position.y, 0.86 if _sliding else EYE_HEIGHT, 1.0 - exp(-16.0 * delta)
	)
	# FOV: user setting + optional speed / dash kick + zoom
	var speed := Vector2(velocity.x, velocity.z).length()
	var base_fov := Game.view_fov()
	var target_fov := base_fov
	if weapons != null and weapons.is_zooming():
		target_fov = maxf(base_fov - 34.0, 50.0)
	elif bool(Game.settings.get("fov_kick", true)):
		target_fov += clampf((speed - 10.0) * 0.45, -2.0, 4.5)
		if _dash_time > 0.0:
			target_fov += 10.0
	_fov_cur = lerpf(_fov_cur, target_fov, 1.0 - exp(-10.0 * delta))
	camera.fov = _fov_cur
	# gamepad right-stick look (mouse look stays in _unhandled_input)
	if active and alive and not Dev.no_mouselook:
		var lx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ly := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(lx) > 0.16 or absf(ly) > 0.16:
			var pad_rate := 0.0038 * clampf(float(Game.settings.get("mouse_sens", 1.0)), 0.2, 3.0)
			var inv_pad := -1.0 if bool(Game.settings.get("invert_y", false)) else 1.0
			_yaw -= lx * pad_rate * delta * 60.0
			_pitch = clampf(_pitch - ly * pad_rate * delta * 60.0 * inv_pad, -1.52, 1.52)
	# camera tilt + shake
	var strafe := Input.get_axis("move_left", "move_right") if (active and alive) else 0.0
	_tilt = lerpf(_tilt, -strafe * 1.8, 1.0 - exp(-8.0 * delta))
	var sh := _trauma * _trauma
	var t := _shake_t
	camera.position = Vector3(
		sin(t * 53.0) * 0.03 * sh, -_land_dip + sin(t * 61.0 + 1.3) * 0.028 * sh, 0.0
	)
	camera.rotation = Vector3(
		sin(t * 47.0 + 0.5) * 0.022 * sh,
		sin(t * 41.0 + 2.1) * 0.02 * sh,
		deg_to_rad(_tilt) + sin(t * 37.0) * 0.028 * sh
	)
	Dev.set_overlay_info(
		(
			"pos %.1f %.1f %.1f | hp %d | dash %.1f | parry %s | weapon %d"
			% [
				global_position.x,
				global_position.y,
				global_position.z,
				int(hp),
				_dash_charges,
				"READY" if _parry_cd <= 0.0 else "%.2f" % _parry_cd,
				weapons.current if weapons != null else -1
			]
		)
	)


## Safety net: keeps the player inside the district even after extreme shockwave / ground-slam
## chains (invisible 48 m wall + ceiling colliders handle normal cases, this catches the rest).
func _clamp_to_world() -> void:
	var half := ArenaLayout.half
	var lim := half - 0.9
	var gx := global_position.x
	var gz := global_position.z
	if absf(gx) > lim or absf(gz) > lim:
		var cx := clampf(gx, -lim, lim)
		var cz := clampf(gz, -lim, lim)
		global_position = Vector3(cx, maxf(global_position.y, 0.06), cz)
		if (gx > lim and velocity.x > 0.0) or (gx < -lim and velocity.x < 0.0):
			velocity.x = 0.0
		if (gz > lim and velocity.z > 0.0) or (gz < -lim and velocity.z < 0.0):
			velocity.z = 0.0
	if global_position.y > 44.0:
		global_position.y = 44.0
		velocity.y = minf(velocity.y, 0.0)
	if global_position.y < ArenaLayout.rescue_y:
		# fell off the walkable surface / thrown out: rescue on the nearest safe point
		var sp := Vector3(ArenaLayout.player_spawn.x, 0.06, ArenaLayout.player_spawn.y)
		if ArenaLayout.generated:
			var np := ArenaLayout.nearest_safe_point(global_position.x, global_position.z)
			sp = Vector3(np.x, 0.06, np.y)
			rescued.emit()
		elif ArenaLayout.zones.size() > 0:
			var z: Dictionary = ArenaLayout.zone(0)
			sp = Vector3(float(z.spawn_x), 0.06, float(z.spawn_z))
		teleport(sp, rad_to_deg(_yaw))
		velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if not alive:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	if _dash_charges < float(DASH_MAX_CHARGES):
		_dash_charges = minf(
			float(DASH_MAX_CHARGES), _dash_charges + delta / DASH_RECHARGE * dash_recharge_mult()
		)
	var di := int(floor(_dash_charges))
	if di != _last_dash_int:
		_last_dash_int = di
		dash_changed.emit(di, DASH_MAX_CHARGES)
	_slide_puff_cd = maxf(0.0, _slide_puff_cd - delta)
	if not active:
		if tether_active:
			_end_tether()
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	# --- mag-line: reel the player toward the anchor, gravity disabled ---
	if tether_active:
		_tether_t += delta
		var hand := global_position + Vector3(0.0, 1.0, 0.0)
		var to_a := _tether_anchor - hand
		var dist_a := to_a.length()
		if dist_a <= TETHER_RELEASE_DIST or _tether_t >= TETHER_MAX_TIME:
			_end_tether()
		else:
			var before := global_position
			velocity = tether_pull_velocity(hand, _tether_anchor, TETHER_PULL_SPEED)
			move_and_slide()
			_clamp_to_world()
			_update_tether_line()
			# auto-detach when snagged on debris / geometry (no progress for 0.3 s)
			if global_position.distance_to(before) < 0.02 and _tether_t > 0.08:
				_tether_stall += delta
				if _tether_stall >= 0.3:
					_end_tether()
			else:
				_tether_stall = 0.0
			return

	var on_floor := is_on_floor() and not _just_teleported
	_just_teleported = false
	if on_floor:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - delta)
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Vector3(iv.x, 0.0, iv.y).rotated(Vector3.UP, _yaw)
	var has_input := iv.length() > 0.08
	var wish_n := wish.normalized() if has_input else Vector3.ZERO
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)

	var just_jump := Input.is_action_just_pressed("jump") or _jump_latch
	_jump_latch = false
	if just_jump:
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	var jump_held := Input.is_action_pressed("jump")
	var bhop_jump := jump_held and on_floor and _coyote > 0.0 and not _sliding

	# --- wave-jump bonus: jump right as a shockwave hits you ---
	if just_jump and _wave_window > 0.0:
		_wave_window = 0.0
		velocity.y = maxf(velocity.y, 0.0) + WAVE_JUMP_BONUS
		wave_jumped.emit()
		Audio.play_sfx("res://assets/audio/sfx/wave_jump.wav", -2.0)
		(
			Fx
			. burst(
				get_tree(),
				global_position + Vector3(0.0, 0.1, 0.0),
				{
					"amount": 10,
					"lifetime": 0.4,
					"explosiveness": 0.9,
					"direction": Vector3.DOWN,
					"spread": 60.0,
					"vel_min": 3.0,
					"vel_max": 8.0,
					"gravity": Vector3(0, -6, 0),
					"scale_min": 0.1,
					"scale_max": 0.26,
					"tex": "spark.png",
					"color": Color(0.6, 0.88, 1.0, 0.9),
					"additive": true,
				}
			)
		)

	# --- dash ---
	var dash_pressed := Input.is_action_just_pressed("dash") or _dash_latch
	_dash_latch = false
	if dash_pressed and _wave_window > 0.0 and _wave_dash_cd <= 0.0 and _dash_time <= 0.0:
		# WAVE DASH: inside a wave window the dash is free, refunds a charge and is faster.
		var wdir := wish_n if has_input else Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		_wave_dash_cd = WAVE_DASH_CD
		_dash_charges = minf(float(DASH_MAX_CHARGES), _dash_charges + 1.0)
		_dash_time = DASH_TIME
		_dash_dir = wdir
		_dash_spd = WAVE_DASH_SPEED
		_iframe_time = DASH_IFRAMES
		_sliding = false
		slam_active = false
		velocity.y = maxf(velocity.y * 0.25, 0.4)
		_dash_flash_t = 0.28
		wave_dashed.emit()
		Audio.play_sfx("res://assets/audio/sfx/dash.wav", -1.0, 1.24)
		(
			Fx
			. burst(
				get_tree(),
				global_position + Vector3(0.0, 1.0, 0.0),
				{
					"amount": 14,
					"lifetime": 0.35,
					"explosiveness": 0.95,
					"direction": -wdir,
					"spread": 22.0,
					"vel_min": 1.5,
					"vel_max": 5.0,
					"gravity": Vector3.ZERO,
					"scale_min": 0.12,
					"scale_max": 0.32,
					"tex": "glow.png",
					"color": Color(0.6, 0.92, 1.0, 0.65),
					"additive": true,
				}
			)
		)
		_last_dash_int = int(floor(_dash_charges))
		dash_changed.emit(_last_dash_int, DASH_MAX_CHARGES)
	elif dash_pressed and _dash_charges >= 1.0 and _dash_time <= 0.0:
		var dash_dir := wish_n if has_input else Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		_dash_charges -= 1.0
		_dash_time = DASH_TIME
		_dash_dir = dash_dir
		_dash_spd = DASH_SPEED
		_iframe_time = DASH_IFRAMES
		_sliding = false
		slam_active = false
		velocity.y = maxf(velocity.y * 0.25, 0.4)
		Audio.play_sfx("res://assets/audio/sfx/dash.wav", -1.0, randf_range(0.95, 1.06))
		(
			Fx
			. burst(
				get_tree(),
				global_position + Vector3(0.0, 1.0, 0.0),
				{
					"amount": 10,
					"lifetime": 0.35,
					"explosiveness": 0.9,
					"direction": -dash_dir,
					"spread": 20.0,
					"vel_min": 1.0,
					"vel_max": 4.0,
					"gravity": Vector3.ZERO,
					"scale_min": 0.12,
					"scale_max": 0.3,
					"tex": "glow.png",
					"color": Color(0.6, 0.85, 1.0, 0.5),
					"additive": true,
				}
			)
		)
		_last_dash_int = int(floor(_dash_charges))
		dash_changed.emit(_last_dash_int, DASH_MAX_CHARGES)

	if _dash_time > 0.0:
		_dash_time -= delta
		horizontal = _dash_dir * _dash_spd
		velocity.y -= GRAVITY * 0.12 * delta
		if _dash_time <= 0.0:
			horizontal = _dash_dir * (WALK_SPEED * 1.05)
			_dash_time = 0.0
	else:
		# --- slide ---
		var slide_pressed := Input.is_action_just_pressed("slide") or _slide_latch
		_slide_latch = false
		if slide_pressed and on_floor and not _sliding and horizontal.length() > 3.0:
			_sliding = true
			horizontal = horizontal.normalized() * maxf(horizontal.length(), SLIDE_BOOST)
			Audio.play_sfx("res://assets/audio/sfx/slide.wav", -4.0)
		if _sliding:
			if (
				not Input.is_action_pressed("slide")
				or not on_floor
				or horizontal.length() < SLIDE_MIN_SPEED
			):
				_sliding = false
			else:
				horizontal = horizontal.move_toward(
					Vector3.ZERO, SLIDE_FRICTION * Arena.grip_for(global_position) * delta
				)
				if has_input:
					horizontal += wish_n * 5.0 * delta
				if _slide_puff_cd <= 0.0:
					_slide_puff_cd = 0.1
					(
						Fx
						. burst(
							get_tree(),
							global_position + Vector3(0.0, 0.08, 0.0),
							{
								"amount": 2,
								"lifetime": 0.45,
								"explosiveness": 0.4,
								"direction": -horizontal.normalized(),
								"spread": 35.0,
								"vel_min": 0.4,
								"vel_max": 1.6,
								"gravity": Vector3(0, 0.8, 0),
								"scale_min": 0.2,
								"scale_max": 0.45,
								"tex": "smoke.png",
								"color": Color(0.55, 0.53, 0.5, 0.3),
								"additive": false,
							}
						)
					)
		if not _sliding:
			if on_floor and not bhop_jump:
				if has_input:
					horizontal = horizontal.move_toward(
						wish_n * WALK_SPEED * _speed_mult,
						GROUND_ACCEL * Arena.grip_for(global_position) * delta
					)
				else:
					horizontal = horizontal.move_toward(
						Vector3.ZERO, GROUND_FRICTION * Arena.grip_for(global_position) * delta
					)
			elif has_input:
				var cur_along := horizontal.dot(wish_n)
				var cap := (AIR_SPEED_CAP + (1.6 if jump_held else 0.0)) * maxf(_speed_mult, 1.0)
				if cur_along < cap:
					horizontal += wish_n * minf(AIR_ACCEL * delta, cap - cur_along)
		# --- jump (press / buffer / coyote) + bunny-hop while holding jump ---
		if (_jump_buffer > 0.0 or bhop_jump) and _coyote > 0.0:
			var was_bhop := bhop_jump and _jump_buffer <= 0.0
			velocity.y = JUMP_VELOCITY
			_coyote = 0.0
			_jump_buffer = 0.0
			_sliding = false
			if was_bhop:
				bhop_count += 1
				if has_input and horizontal.length() >= WALK_SPEED * 0.85:
					horizontal = (horizontal * BHOP_BONUS).limit_length(BHOP_SPEED_CAP)
			Audio.play_sfx(
				"res://assets/audio/sfx/jump.wav",
				-9.0 if was_bhop else -7.0,
				randf_range(0.95, 1.05)
			)
		if Input.is_action_just_released("jump") and velocity.y > 3.5:
			velocity.y *= 0.62

	# --- ground slam: press SLAM in the air to plummet and detonate on landing (no self damage) ---
	var slam_pressed := Input.is_action_just_pressed("slam") or _slam_latch
	_slam_latch = false
	if (
		slam_pressed
		and not on_floor
		and not slam_active
		and _slam_cd <= 0.0
		and _dash_time <= 0.0
		and velocity.y < 8.0
	):
		slam_active = true
		_sliding = false
		_slam_start_y = global_position.y
		velocity = Vector3(velocity.x * 0.15, -SLAM_SPEED, velocity.z * 0.15)
		Audio.play_sfx("res://assets/audio/sfx/slam_start.wav", -2.0, randf_range(0.95, 1.06))
		add_trauma(0.15)
	if slam_active:
		horizontal = Vector3.ZERO
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -SLAM_SPEED
		if _slide_puff_cd <= 0.0:
			_slide_puff_cd = 0.035
			Fx.burst(
				get_tree(),
				global_position + Vector3(0, 1.0, 0),
				{
					"amount": 2,
					"lifetime": 0.3,
					"explosiveness": 0.2,
					"direction": Vector3.UP,
					"spread": 25.0,
					"vel_min": 0.5,
					"vel_max": 2.0,
					"gravity": Vector3.ZERO,
					"scale_min": 0.12,
					"scale_max": 0.28,
					"tex": "glow.png",
					"color": Color(0.55, 0.85, 1.0, 0.6),
					"additive": true
				}
			)

	if not on_floor:
		velocity.y -= GRAVITY * delta
		if velocity.y < -MAX_FALL_SPEED:
			velocity.y = -MAX_FALL_SPEED
	elif velocity.y < 0.0 and _dash_time <= 0.0:
		velocity.y = -0.5
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var pre_fall := velocity.y
	move_and_slide()

	# collider height for slide / stand
	var target_h := SLIDE_HEIGHT if _sliding else STAND_HEIGHT
	if not is_equal_approx(_capsule.height, target_h):
		_capsule.height = target_h
		_shape.position.y = target_h * 0.5

	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		var did_slam := slam_active
		if did_slam:
			_do_slam()
		if pre_fall < -7.0 and not did_slam:
			var hard := clampf((-pre_fall - 7.0) / 18.0, 0.0, 1.0)
			_land_dip = 0.03 + 0.07 * hard
			add_trauma(0.08 + 0.2 * hard)
			Audio.play_random(
				["res://assets/audio/sfx/land_1.wav", "res://assets/audio/sfx/land_2.wav"],
				-6.0 + 4.0 * hard
			)
			Fx.puff(
				get_tree(),
				global_position + Vector3(0, 0.06, 0),
				Vector3.UP,
				Color(0.55, 0.53, 0.5, 0.35),
				5,
				0.8 + hard
			)
	_was_on_floor = now_floor

	# footsteps
	if now_floor and not _sliding:
		var hs := horizontal.length()
		if hs > 2.5:
			_step_dist += hs * delta
			if _step_dist >= 2.7:
				_step_dist = 0.0
				Audio.play_random(STEP_SOUNDS, -10.0, randf_range(0.92, 1.08))
		else:
			_step_dist = 2.2
	_clamp_to_world()


# ------------------------------------------------------------------ blast / waves
func blast_center() -> Vector3:
	return global_position + Vector3(0.0, 0.55 if _sliding else 0.95, 0.0)


func blast_exclude_rids() -> Array[RID]:
	return [get_rid()]


func blast_team() -> int:
	return 0


func blast_enabled() -> bool:
	return alive


func apply_blast(b: Dictionary) -> void:
	if not alive:
		return
	var imp: Vector3 = b.get("impulse", Vector3.ZERO)
	velocity += imp
	if imp.y > 1.5:
		_wave_window = WAVE_JUMP_WINDOW
	if imp.length() > 6.0:
		_sliding = false
		_dash_time = 0.0
	var dmg := float(b.get("damage", 0.0))
	var k := clampf(imp.length() / 26.0, 0.0, 1.0)
	if k > 0.04:
		add_trauma(0.2 + 0.4 * k)
		Audio.play_sfx(
			"res://assets/audio/sfx/shockwave_pass.wav",
			-8.0 + 11.0 * k,
			clampf(1.15 - 0.3 * k, 0.8, 1.2)
		)
	if dmg > 0.5:
		take_damage(
			dmg,
			{
				"kind": "blast",
				"blast_kind": b.get("kind", "blast"),
				"source": b.get("source"),
				"origin": b.get("origin", global_position),
				"impulse": imp,
			}
		)


# ------------------------------------------------------------------ pressure / vent (M2)
func set_pressure(v: float) -> void:
	var nv := clampf(v, 0.0, PRESSURE_MAX)
	if is_equal_approx(nv, pressure):
		return
	pressure = nv
	pressure_changed.emit(pressure)


func add_pressure(amount: float, _reason: String = "") -> void:
	if amount <= 0.0:
		return
	_pressure_still_t = 0.0
	set_pressure(pressure + amount)
	if pressure >= PRESSURE_MAX and not _pressure_ready_sounded:
		_pressure_ready_sounded = true
		Audio.play_sfx("res://assets/audio/sfx/pressure_ready.wav", -3.0)
		Dev.log_event("pressure_ready", {"pressure": pressure})


func vent_ready() -> bool:
	return pressure >= PRESSURE_MAX - 0.5


## VENT PRESSURE (Overpressure): consumes the full bar for a huge radial shockwave that also
## throws the player upward (wave-jump window) with brief i-frames.
func vent_pressure() -> bool:
	if not alive or pressure < PRESSURE_MAX - 0.5:
		return false
	_pressure_still_t = 0.0
	_pressure_ready_sounded = false
	set_pressure(0.0)
	_iframe_time = maxf(_iframe_time, VENT_IFRAMES)
	(
		Blast
		. detonate(
			get_tree(),
			global_position + Vector3(0.0, 0.7, 0.0),
			{
				"power": 30.0,
				"radius": 9.5,
				"damage": 70.0,
				"kind": "pressure_vent",
				"team": 0,
				"self_damage_mult": 0.0,
				"self_impulse_mult": 0.5,
				"reflect_factor": 0.25,
				"sound": "pressure_vent",
				"sound_db": 2.0,
				"fx_scale": 1.6,
				"source": self,
				"player_credit": true,
			}
		)
	)
	add_trauma(0.4)
	pressure_vented.emit()
	Dev.log_event("pressure_vent", {"pos": [global_position.x, global_position.z]})
	return true


# ------------------------------------------------------------------ wave parry (M2)
## Checks a parry window against an incoming enemy shockwave origin (facing check only;
## the wave front has reached the player). Healing + feedback happen here, reward in GameFlow.
func wave_parry_check(wave_origin: Vector3) -> bool:
	if not alive or _parry_time <= 0.0:
		return false
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0.0
	var to_src := wave_origin - global_position
	to_src.y = 0.0
	if fwd.length_squared() > 0.001 and to_src.length() > 0.25:
		if fwd.normalized().dot(to_src.normalized()) < PARRY_CONE:
			return false
	heal(PARRY_HEAL)
	add_trauma(0.24)
	if weapons != null:
		weapons.play_parry_anim()
	Audio.play_sfx("res://assets/audio/sfx/wave_parry.wav", -1.0, randf_range(0.97, 1.04))
	return true


# ------------------------------------------------------------------ mag-line / tether (M2)
## Pure helper: pull velocity toward an anchor (used by physics + unit test).
static func tether_pull_velocity(
	from_pos: Vector3, anchor: Vector3, speed: float = TETHER_PULL_SPEED
) -> Vector3:
	var to := anchor - from_pos
	if to.length_squared() < 0.0001:
		return Vector3.ZERO
	return to.normalized() * speed


## Pure helper: decides how a tether hit behaves. "pull_bot" / "pull_self".
static func tether_mode_for(collider: Object) -> String:
	if collider is BotBase:
		var bot := collider as BotBase
		if bot.is_heavy or bot.kind == "overpressure_core" or bot.kind == "bulwark":
			return "pull_self"
		return "pull_bot"
	return "pull_self"


func _try_tether() -> void:
	if _tether_cd > 0.0 or tether_active or not alive or not active:
		return
	_tether_cd = TETHER_CD
	var origin := get_eye_pos()
	var dir := get_aim_dir()
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var q := PhysicsRayQueryParameters3D.create(
		origin, origin + dir * TETHER_RANGE, 1 | 4 | 8, [get_rid()]
	)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_tether_cd = 0.35
		return
	var col: Object = hit.collider
	var hit_pos: Vector3 = hit.position
	var mode := tether_mode_for(col)
	if mode == "pull_bot" and col is BotBase:
		var bot := col as BotBase
		var to_me := (global_position + Vector3(0.0, 1.1, 0.0)) - bot.blast_center()
		if to_me.length_squared() > 0.001:
			bot.velocity = to_me.normalized() * TETHER_BOT_IMPULSE + Vector3(0.0, 2.5, 0.0)
		bot.stagger_timer = maxf(bot.stagger_timer, 0.4)
		bot.cancel_windup()
		Audio.play_sfx("res://assets/audio/sfx/tether.wav", -1.0)
		Fx.sparks(get_tree(), hit_pos, -dir, 10, Color(0.45, 0.9, 1.0))
		_check_line_rider()
		_tether_cd = 0.35
		return
	# pull the player toward anchor geometry / relay / heavy bot
	var hand := global_position + Vector3(0.0, 1.0, 0.0)
	_tether_anchor = hit_pos
	_tether_dir = tether_pull_velocity(hand, hit_pos, 1.0)
	tether_active = true
	_tether_t = 0.0
	_tether_line.visible = true
	_tether_line_mat.albedo_color = Color(0.4, 0.9, 1.0, 0.95)
	Audio.play_sfx("res://assets/audio/sfx/tether.wav", -1.0, 1.08)
	Fx.sparks(get_tree(), hit_pos, -dir, 10, Color(0.45, 0.9, 1.0))
	_update_tether_line()
	_check_line_rider()
	Dev.log_event("tether_started", {"kind": "anchor", "anchor": [hit_pos.x, hit_pos.y, hit_pos.z]})


## Deterministic hook used by tests/playtests: tether directly to a world point.
func start_tether_to(point: Vector3) -> void:
	_tether_anchor = point
	_tether_dir = tether_pull_velocity(global_position + Vector3(0.0, 1.0, 0.0), point, 1.0)
	tether_active = true
	_tether_t = 0.0
	_tether_stall = 0.0
	_tether_cd = TETHER_CD
	if _tether_line != null:
		_tether_line.visible = true
	_update_tether_line()
	_check_line_rider()


func _check_line_rider() -> void:
	if _tether_wave_used:
		return
	if _wave_window > 0.0:
		_tether_wave_used = true
		line_rode.emit()


func _update_tether_line() -> void:
	if _tether_line == null:
		return
	var from := global_position + Vector3(0.0, 1.15, 0.0)
	var to := _tether_anchor
	var k := to - from
	var length := k.length()
	if length < 0.05:
		_tether_line.visible = false
		return
	var mid := (from + to) * 0.5
	_tether_line.global_position = mid
	_tether_line.look_at(to, Vector3.UP if absf(k.normalized().y) < 0.98 else Vector3.RIGHT)
	_tether_line.scale = Vector3(1.0, 1.0, length)


func _end_tether() -> void:
	if not tether_active:
		return
	tether_active = false
	_tether_wave_used = false
	_tether_stall = 0.0
	if _tether_line != null:
		_tether_line.visible = false
	Dev.log_event("tether_end", {"pos": [global_position.x, global_position.y, global_position.z]})


# ------------------------------------------------------------------ parry
func try_parry() -> void:
	if _parry_cd > 0.0 or not alive:
		return
	_parry_time = PARRY_WINDOW
	_parry_cd = PARRY_COOLDOWN
	if weapons != null:
		weapons.play_parry_anim()
		# Setting "parry_melee": with the REAVER blade equipped, a parry also lashes out
		# with a wide blade strike (hits bots / deflects bolts in front of you).
		if bool(Game.settings.get("parry_melee", true)) and weapons.current == 2:
			weapons.trigger_parry_strike()


## Called by projectiles / melee attackers. Returns true when the attack is parried.
func parry_check(attack_pos: Vector3, source: Node = null) -> bool:
	if not alive or _parry_time <= 0.0:
		return false
	var eye := camera.global_position
	var to_attack := attack_pos - eye
	var dist := to_attack.length()
	if dist > PARRY_RANGE:
		return false
	var fwd := -camera.global_transform.basis.z
	if dist > 0.25 and fwd.dot(to_attack / dist) < PARRY_CONE:
		return false
	heal(PARRY_HEAL)
	Audio.play_sfx("res://assets/audio/sfx/parry.wav", 0.0, randf_range(0.97, 1.04))
	add_trauma(0.22)
	if weapons != null:
		weapons.play_parry_anim()
	parry_succeeded.emit()
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_player_parry"):
		gf.call("on_player_parry", attack_pos, source)
	return true


# ------------------------------------------------------------------ health / helpers
func take_damage(amount: float, info: Dictionary = {}) -> void:
	if not alive or amount <= 0.0:
		return
	if _iframe_time > 0.0:
		return
	# difficulty scales damage taken (easy 0.6x, hard 1.35x)
	if not bool(info.get("no_difficulty_scale", false)):
		amount *= Game.diff_player_damage()
	if training_mode:
		# Training Range: take feedback (flash/sound/shake) without losing HP
		hp = maxf(1.0, hp)
	else:
		hp = maxf(0.0, hp - amount)
	health_changed.emit(hp, max_hp)
	damaged.emit(amount, info)
	add_trauma(clampf(amount / 45.0, 0.12, 0.55))
	Audio.play_random(
		[
			"res://assets/audio/sfx/hurt_1.wav",
			"res://assets/audio/sfx/hurt_2.wav",
			"res://assets/audio/sfx/hurt_3.wav"
		],
		-3.0,
		randf_range(0.95, 1.05)
	)
	if hp <= 0.0:
		_die()


func heal(amount: float) -> float:
	if not alive:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	if hp != before:
		health_changed.emit(hp, max_hp)
	return hp - before


func _die() -> void:
	alive = false
	active = false
	_sliding = false
	_dash_time = 0.0
	slam_active = false
	if weapons != null:
		weapons.set_enabled(false)
	Audio.play_sfx("res://assets/audio/sfx/death.wav", 0.0)
	died.emit()


func add_trauma(amount: float) -> void:
	if not bool(Game.settings.get("screen_shake", true)):
		_trauma = 0.0
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func add_recoil(pitch_deg: float, yaw_deg: float) -> void:
	_pitch = clampf(_pitch + deg_to_rad(pitch_deg), -1.52, 1.52)
	_yaw += deg_to_rad(yaw_deg)


func set_speed_mult(mult: float) -> void:
	_speed_mult = mult


func set_style_boost(on: bool) -> void:
	_style_boost = on


func dash_recharge_mult() -> float:
	return 1.25 if _style_boost else 1.0


func get_eye_pos() -> Vector3:
	return camera.global_position


func get_aim_dir() -> Vector3:
	return -camera.global_transform.basis.z


## Instantly aims the camera at a world point (used by tests / playtests).
func aim_at(point: Vector3) -> void:
	# Use the logical eye position (not camera.global_position) so aiming is correct even
	# right after a teleport, before child transforms are flushed.
	var eye := Vector3(global_position.x, global_position.y + head.position.y, global_position.z)
	var d := point - eye
	if d.length_squared() < 0.0001:
		return
	_yaw = atan2(-d.x, -d.z)
	_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.52, 1.52)
	rotation.y = _yaw
	head.rotation.x = _pitch


## Teleports the player (resets momentum, keeps camera yaw).
func _do_slam() -> void:
	var fall_h := maxf(0.0, _slam_start_y - global_position.y)
	var bonus := clampf(fall_h * 0.55, 0.0, 9.0)
	slam_active = false
	_slam_cd = 0.35
	_land_dip = 0.12
	add_trauma(0.55)
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var origin := (
		Vector3(global_position.x, global_position.y + 0.12, global_position.z) + fwd * 0.35
	)
	Blast.detonate(
		get_tree(),
		origin,
		{
			"power": SLAM_POWER + bonus * 0.5,
			"radius": SLAM_RADIUS + minf(1.5, fall_h * 0.15),
			"damage": SLAM_DAMAGE + bonus * 2.2,
			"kind": "slam_aerial" if fall_h >= 3.0 else "slam",
			"team": 0,
			"self_damage_mult": 0.0,
			"self_impulse_mult": 0.45,
			"sound": "slam_hit",
			"sound_db": 3.0,
			"source": self,
			"fx_scale": 0.85,
			"player_credit": true
		}
	)
	Fx.burst(
		get_tree(),
		origin + Vector3(0, 0.1, 0),
		{
			"amount": 16,
			"lifetime": 0.5,
			"explosiveness": 0.95,
			"direction": Vector3.UP,
			"spread": 75.0,
			"vel_min": 4.0,
			"vel_max": 13.0,
			"gravity": Vector3(0, -22, 0),
			"scale_min": 0.06,
			"scale_max": 0.18,
			"tex": "spark.png",
			"color": Color(0.6, 0.88, 1.0, 0.95),
			"additive": true
		}
	)
	GpuFx.debris(get_tree(), origin + Vector3(0, 0.2, 0), Vector3.UP, 1.0, Color(0.75, 0.72, 0.68))
	slammed.emit(SLAM_POWER + bonus * 0.5, fall_h)


func teleport(pos: Vector3, yaw_deg: float = NAN) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_dash_time = 0.0
	_sliding = false
	slam_active = false
	_just_teleported = true
	_was_on_floor = false
	_coyote = 0.0
	if not is_nan(yaw_deg):
		_yaw = deg_to_rad(yaw_deg)
		rotation.y = _yaw


func aim_point_at(pos: Vector3) -> void:
	_yaw = atan2(-(pos.x - global_position.x), -(pos.z - global_position.z))
	rotation.y = _yaw


func is_parrying() -> bool:
	return _parry_time > 0.0


func is_dashing() -> bool:
	return _dash_time > 0.0


func dash_charges_frac() -> float:
	return _dash_charges / float(DASH_MAX_CHARGES)


func parry_ready() -> bool:
	return _parry_cd <= 0.0


func get_state() -> Dictionary:
	return {
		"pos": global_position.snapped(Vector3.ONE * 0.01),
		"vel": velocity.snapped(Vector3.ONE * 0.01),
		"hp": hp,
		"alive": alive,
		"on_floor": is_on_floor(),
		"dash": _dash_charges,
		"weapon": weapons.current if weapons != null else -1,
		"ammo": weapons.ammo.duplicate() if weapons != null else [],
		"aim": get_aim_dir().snapped(Vector3.ONE * 0.001),
		"yaw_deg": snappedf(rad_to_deg(_yaw), 0.1),
		"pitch_deg": snappedf(rad_to_deg(_pitch), 0.1),
		"wave_window": snappedf(_wave_window, 0.01),
		"slam": slam_active,
		"pressure": pressure,
		"vent_ready": vent_ready(),
		"tether": tether_active,
		"wave_dash_cd": _wave_dash_cd,
		"iframe": _iframe_time,
	}
