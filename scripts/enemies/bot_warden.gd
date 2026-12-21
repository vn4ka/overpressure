class_name Warden
extends BotBase
## Flying sentinel drone (5th archetype, from chapter 3 onward): hovers ~2.9 m above the
## ground, orbits the player in bursts and fires fast 3-bolt salvos. Its exposed eye core
## takes 1.6x damage. Three wing shards flap/blade-spin procedurally.

const HOVER_HEIGHT := 2.85
const HOVER_BOB := 0.22

var desired_range := 11.5
var fire_cd := 1.4
var burst_left := 0
var burst_t := 0.0
var _orbit_sign := 1.0
var _muzzle: Node3D = null
var _wings: Array[Node3D] = []
var _wing_base: Array[Vector3] = []
var _recoil := 0.0
var _bank := 0.0
var _dash_roll := 0.0
var _kamikaze := false


func _init() -> void:
	kind = "warden"
	display_name = "WARDEN"
	max_hp = 62.0
	move_speed = 5.3
	model_path = "res://assets/models/bots/warden.glb"
	collider_radius = 0.55
	collider_height = 1.15
	collider_y = 0.0
	eye_height = 0.0
	turn_rate = 6.5
	score_value = 160.0
	death_sound = "trooper_death"
	blast_resist = 1.15


func _setup() -> void:
	fire_cd = _rng.randf_range(0.9, 2.0)
	_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	_muzzle = model.find_child("Muzzle", true, false) as Node3D
	for wn: String in ["WingL", "WingR", "WingB"]:
		var n := _get_part(wn)
		if n != null:
			_wings.append(n)
			_wing_base.append(n.rotation)
	# spawn hovering: start at altitude when placed on the ground
	global_position.y = HOVER_HEIGHT - 0.4


func modify_incoming(info: Dictionary) -> Dictionary:
	var point: Vector3 = info.get("point", global_position)
	var local := to_local(point)
	# eye core sits near the centre/front of the drone
	var weak := local.length() < 0.42 and local.z < 0.28
	return {
		"damage": 1.6 if weak else 1.0,
		"blocked": false,
		"weakpoint": weak,
		"part": "cannon" if weak else "",
	}


func can_fire_cannon() -> bool:
	return not disarmed.has("cannon")


func is_kamikaze() -> bool:
	return _kamikaze


func _on_disarmed(part: String) -> void:
	super._on_disarmed(part)
	if part == "cannon":
		_kamikaze = true
		burst_left = 0
		_end_attack()


func cancel_windup() -> void:
	burst_left = 0
	if attack_active:
		_end_attack()


func _on_damaged(_amount: float, _info: Dictionary) -> void:
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 5, Color(0.4, 0.85, 1.0))


func _physics_process(delta: float) -> void:
	# keep hovering while combat is inactive (the base idle branch would apply gravity)
	if alive and (squad == null or not squad.combat_active or player == null or not player.alive):
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		var ty := HOVER_HEIGHT + HOVER_BOB * sin(_anim_t * 0.8 + float(get_instance_id() % 5))
		velocity.y = clampf((ty - global_position.y) * 3.0, -4.5, 5.5)
		move_and_slide()
		_animate(delta, 0.0)
		_bank = 0.0
		return
	_hover_altitude()
	super(delta)


func _hover_altitude() -> void:
	if _kamikaze and player != null and player.alive:
		velocity.y = clampf((player.global_position.y + 1.15 - global_position.y) * 4.0, -13.0, 8.0)
		return
	var ty := HOVER_HEIGHT + HOVER_BOB * sin(_anim_t * 0.9 + float(get_instance_id() % 7))
	velocity.y = clampf((ty - global_position.y) * 3.6, -5.0, 6.0)


func _dash_tick(delta: float) -> void:
	_dash_roll = move_toward(
		_dash_roll, signf(_dash_dir.dot(forward.cross(Vector3.UP))) * 0.45, delta * 4.0
	)
	velocity.y = clampf((HOVER_HEIGHT - global_position.y) * 2.4, -3.5, 4.0)


func _steer(delta: float, horiz: Vector3) -> Vector3:
	if player == null or squad == null:
		return horiz
	var to_p := _dir_to_player()
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	# disarmed cannon: turns into a kamikaze drone (no more bolts)
	if _kamikaze:
		if flat.length() < 1.7 and absf(to_p.y) < 2.4:
			_explode_kamikaze()
			return horiz
		_face_dir(flat, delta, 1.0)
		return _move_to(player.global_position, delta, horiz, 1.55, 0.4)
	var chest := player_chest()
	var los := has_los_to(chest)
	_face_point(chest, delta, 1.0)
	_recoil = maxf(0.0, _recoil - delta * 7.0)
	# --- firing bursts ---
	if burst_left > 0:
		if stagger_timer > 0.0:
			burst_left = 0
			_end_attack()
		else:
			burst_t -= delta
			if burst_t <= 0.0:
				burst_t = 0.12
				_fire_bolt()
				burst_left -= 1
				if burst_left <= 0:
					_end_attack()
	if stagger_timer > 0.0:
		return horiz.move_toward(Vector3.ZERO, 24.0 * delta)
	fire_cd -= delta
	if (
		burst_left == 0
		and fire_cd <= 0.0
		and los
		and player.alive
		and dist < 36.0
		and dist > 3.0
		and _dash_t <= 0.0
	):
		if squad.try_begin_attack(self):
			attack_active = true
			burst_left = 5 if elite else 3
			burst_t = 0.0
			fire_cd = (
				(_rng.randf_range(1.4, 2.0) if elite else _rng.randf_range(1.9, 2.7))
				/ maxf(squad.difficulty, 0.5)
			)
		else:
			fire_cd = 0.25
	_try_aimed_dodge(delta)
	# --- orbit strafing at range ---
	var radial := flat.normalized() if dist > 0.1 else forward
	var tangent := Vector3(-radial.z, 0.0, radial.x) * _orbit_sign
	if _rng.randf() < delta * 0.5:
		_orbit_sign = -_orbit_sign
	var radial_err := dist - desired_range
	var wish := tangent * 3.6 + radial * clampf(radial_err * 1.2, -3.8, 3.8) + _separation() * 1.2
	wish.y = 0.0
	var probe := global_position + wish.normalized() * 1.6
	if nav != null and not nav.is_free(probe):
		wish = -tangent * 3.6 + radial * clampf(radial_err * 1.2, -3.8, 3.8)
		if not nav.is_free(global_position + wish.normalized() * 1.6):
			wish = radial * clampf(radial_err * 1.2, -3.8, 3.8) - radial * 2.0
	var target := horiz.move_toward(wish.limit_length(move_speed), 26.0 * delta)
	_bank = lerp_angle(_bank, tangent.normalized().dot(wish) * 0.25, clampf(delta * 5.0, 0.0, 1.0))
	return target


func _explode_kamikaze() -> void:
	if not alive:
		return
	(
		Blast
		. detonate(
			get_tree(),
			blast_center(),
			{
				"power": 14.0,
				"radius": 4.5,
				"damage": 28.0,
				"team": 1,
				"kind": "warden_kamikaze",
				"self_damage_mult": 0.0,
				"self_impulse_mult": 0.0,
				"sound": "explosion_small",
				"source": self,
				"fx_scale": 0.9,
			}
		)
	)
	_die({"weapon_kind": "kamikaze", "kind": "kamikaze", "source": self})


func _fire_bolt() -> void:
	if player == null or not can_fire_cannon():
		return
	var muzzle: Vector3 = (
		_muzzle.global_position if _muzzle != null else blast_center() + forward * 0.6
	)
	var target := player_chest()
	var speed := 34.0
	var dist := muzzle.distance_to(target)
	var lead := player.velocity * (dist / speed) * 0.6
	var aim := (target + lead - muzzle).normalized()
	var basis := Basis.looking_at(aim, Vector3.UP)
	basis = basis.rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-1.8, 1.8)))
	basis = basis.rotated(basis.x, deg_to_rad(_rng.randf_range(-1.6, 1.6)))
	var dir := -basis.z
	var proj := EnemyProjectile.new()
	proj.shooter = self
	proj.damage = 9.0
	proj.team = 1
	proj.velocity = dir * speed
	var ent := get_tree().get_first_node_in_group("entities")
	if ent == null:
		ent = get_parent()
	ent.add_child(proj)
	proj.global_position = muzzle
	_recoil = 1.0
	Audio.play_sfx_3d(
		(
			"res://assets/audio/sfx/bolt_fire_1.wav"
			if _rng.randf() < 0.5
			else "res://assets/audio/sfx/bolt_fire_2.wav"
		),
		muzzle,
		-4.0,
		_rng.randf_range(1.15, 1.32),
		60.0
	)
	(
		Fx
		. burst(
			get_tree(),
			muzzle,
			{
				"amount": 3,
				"lifetime": 0.2,
				"explosiveness": 1.0,
				"direction": dir,
				"spread": 22.0,
				"vel_min": 2.0,
				"vel_max": 6.0,
				"gravity": Vector3.ZERO,
				"scale_min": 0.16,
				"scale_max": 0.3,
				"tex": "glow.png",
				"color": Color(0.4, 0.85, 1.0, 0.9),
				"additive": true,
			}
		)
	)


func _animate(delta: float, moving: float) -> void:
	_anim_t += delta * (2.4 + moving * 3.2)
	if model != null:
		var s := 1.0 + 0.06 * clampf(_flash_t / 0.12, 0.0, 1.0)
		model.scale = Vector3.ONE * s
	_anim_parts(delta, moving)


func _anim_parts(delta: float, moving: float) -> void:
	_dash_roll = move_toward(_dash_roll, 0.0, delta * 3.0)
	var ph := _anim_t * 1.6
	for i in _wings.size():
		var b: Vector3 = _wing_base[i]
		var amp := 0.26 + 0.06 * float(i)
		# wings pitch up/down like stabiliser fins and flare during a dodge
		_wings[i].rotation = Vector3(
			b.x + sin(ph + float(i) * 1.9) * amp + _recoil * 0.25,
			b.y,
			b.z + sin(ph * 0.7 + float(i) * 2.3) * 0.08 + _dash_roll
		)
	model.position = Vector3(0.0, sin(_anim_t * 1.8) * 0.045, -_recoil * 0.08)
	model.rotation = Vector3(
		0.07 * moving + _recoil * 0.14 + clampf(stagger_timer, 0.0, 0.4) * 0.5,
		sin(_anim_t * 0.6) * 0.08,
		_bank + _dash_roll + sin(_anim_t * 34.0) * 0.04 * clampf(stagger_timer * 3.0, 0.0, 1.0)
	)
