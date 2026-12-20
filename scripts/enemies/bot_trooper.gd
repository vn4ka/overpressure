class_name Trooper
extends BotBase
## Ranged bot: takes a flank slot around the player, strafes, fires 3-round plasma bursts
## (parry-able bolts), jukes when kept in the player's crosshair or when a blast is incoming.

var desired_range := 11.0
var fire_cd := 1.2
var burst_left := 0
var burst_t := 0.0
var _strafe_sign := 1.0
var _strafe_phase := 0.0
var _muzzle: Node3D = null


func _init() -> void:
	kind = "trooper"
	display_name = "TROOPER"
	max_hp = 70.0
	move_speed = 4.7
	model_path = "res://assets/models/bots/trooper.glb"
	collider_radius = 0.4
	collider_height = 1.85
	collider_y = 0.93
	eye_height = 1.65
	turn_rate = 8.0
	score_value = 100.0
	death_sound = "trooper_death"
	blast_resist = 0.85


func _setup() -> void:
	desired_range = _rng.randf_range(9.5, 14.5)
	fire_cd = _rng.randf_range(0.9, 2.2)
	_strafe_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	_strafe_phase = 0.0
	_muzzle = model.find_child("Muzzle", true, false) as Node3D


func cancel_windup() -> void:
	burst_left = 0
	if attack_active:
		_end_attack()


func _on_damaged(_amount: float, _info: Dictionary) -> void:
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 4, Color(1.0, 0.6, 0.3))
	if (
		_dodge_cd <= 0.0
		and _dash_t <= 0.0
		and stagger_timer <= 0.0
		and _rng.randf() < 0.38
		and player != null
	):
		var away := global_position - player.global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = forward
		var side := away.normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
		start_dodge(side, 11.0, 0.22, 1.4)


func _steer(delta: float, horiz: Vector3) -> Vector3:
	if player == null or squad == null:
		return horiz
	var to_p := _dir_to_player()
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	var chest := player_chest()
	var los := has_los_to(chest)
	_face_point(chest, delta, 1.0)
	# --- firing burst ---
	if burst_left > 0:
		if stagger_timer > 0.0:
			burst_left = 0
			_end_attack()
		else:
			burst_t -= delta
			if burst_t <= 0.0:
				burst_t = 0.13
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
		and dist < 30.0
		and dist > 3.0
		and _dash_t <= 0.0
	):
		if squad.try_begin_attack(self):
			attack_active = true
			burst_left = 3
			burst_t = 0.0
			fire_cd = _rng.randf_range(2.0, 2.8) / maxf(squad.difficulty, 0.5)
		else:
			fire_cd = 0.25
	_try_aimed_dodge(delta)
	# --- movement ---
	var near_slot := _dist_flat(desired_pos) < 1.8
	if near_slot and los and dist < 24.0 and _dash_t <= 0.0:
		var radial := flat.normalized() if dist > 0.1 else forward
		var tangent := Vector3(-radial.z, 0.0, radial.x) * _strafe_sign
		_strafe_phase += delta
		if _strafe_phase > _rng.randf_range(2.2, 3.6):
			_strafe_phase = 0.0
			_strafe_sign = -_strafe_sign
		var radial_err := dist - desired_range
		var wish := (
			tangent * 2.7 + radial * clampf(radial_err * 1.1, -3.0, 3.0) + _separation() * 1.4
		)
		var probe := global_position + wish.normalized() * 1.1
		if nav != null and not nav.is_free(probe):
			wish = (
				tangent * 2.7 + radial * clampf(radial_err * 1.1, -3.0, 3.0) + _separation() * 1.4
			)
			# try the opposite strafe direction if that side is blocked too
			if not nav.is_free(global_position + wish.normalized() * 1.1):
				wish = -tangent * 2.7 + radial * clampf(radial_err * 1.1, -3.0, 3.0)
		wish.y = 0.0
		return horiz.move_toward(wish.limit_length(move_speed), 30.0 * delta)
	var goal: Vector3 = desired_pos if has_desired else player.global_position
	return _move_to(goal, delta, horiz, 1.0, 0.9)


func _fire_bolt() -> void:
	if player == null:
		return
	var muzzle: Vector3 = (
		_muzzle.global_position if _muzzle != null else blast_center() + forward * 0.6
	)
	var target := player_chest()
	var speed := 30.0
	var dist := muzzle.distance_to(target)
	var lead := player.velocity * (dist / speed) * 0.55
	var aim := (target + lead - muzzle).normalized()
	var basis := Basis.looking_at(aim, Vector3.UP)
	basis = basis.rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-2.2, 2.2)))
	basis = basis.rotated(basis.x, deg_to_rad(_rng.randf_range(-2.0, 2.0)))
	var dir := -basis.z
	var proj := EnemyProjectile.new()
	proj.shooter = self
	proj.damage = 11.0
	proj.team = 1
	proj.velocity = dir * speed
	var ent := get_tree().get_first_node_in_group("entities")
	if ent == null:
		ent = get_parent()
	ent.add_child(proj)
	proj.global_position = muzzle
	Audio.play_sfx_3d(
		(
			"res://assets/audio/sfx/bolt_fire_1.wav"
			if _rng.randf() < 0.5
			else "res://assets/audio/sfx/bolt_fire_2.wav"
		),
		muzzle,
		-3.0,
		_rng.randf_range(0.92, 1.1),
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
				"spread": 25.0,
				"vel_min": 2.0,
				"vel_max": 6.0,
				"gravity": Vector3.ZERO,
				"scale_min": 0.16,
				"scale_max": 0.3,
				"tex": "glow.png",
				"color": Color(1.0, 0.5, 0.2, 0.9),
				"additive": true,
			}
		)
	)


func _anim_parts(_delta: float, moving: float) -> void:
	var sw := sin(_anim_t) * 0.5 * moving
	_set_part_rot(
		"LegL", Vector3(_base_rot("LegL").x + sw, _base_rot("LegL").y, _base_rot("LegL").z)
	)
	_set_part_rot(
		"LegR", Vector3(_base_rot("LegR").x - sw, _base_rot("LegR").y, _base_rot("LegR").z)
	)
	_set_part_rot(
		"ShinL",
		Vector3(_base_rot("ShinL").x - sw * 0.6, _base_rot("ShinL").y, _base_rot("ShinL").z)
	)
	_set_part_rot(
		"ShinR",
		Vector3(_base_rot("ShinR").x + sw * 0.6, _base_rot("ShinR").y, _base_rot("ShinR").z)
	)
	_set_part_rot(
		"ArmL", Vector3(_base_rot("ArmL").x - sw * 0.55, _base_rot("ArmL").y, _base_rot("ArmL").z)
	)
	model.position.y = absf(sin(_anim_t)) * 0.035 * moving - 0.06 * clampf(stagger_timer, 0.0, 0.3)


func _base_rot(part: String) -> Vector3:
	return _part_base_rot.get(part, Vector3.ZERO)
