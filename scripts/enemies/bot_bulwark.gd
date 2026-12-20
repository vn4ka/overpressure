class_name Bulwark
extends BotBase
## Heavy elite. Slow, huge HP, frontal tower shield blocks bullets/railgun (flank it, rocket it,
## or shoot the glowing back core for 2.2x damage). Fires 5-bolt heavy volleys and a telegraphed
## ground-slam shockwave when the player gets close (parry-able, wave-jump-able).

const VOLLEY_BOLTS := 5
const VOLLEY_INTERVAL := 0.11
const VOLLEY_CD := 3.1
const STOMP_RANGE := 4.6
const STOMP_WINDUP := 0.72
const STOMP_CD := 2.8
const STOMP_RADIUS := 5.6

var desired_range := 8.0
var volley_cd := 1.5
var volley_left := 0
var volley_t := 0.0
var stomp_cd := 0.6
var stomp_windup := -1.0
var _muzzle: Node3D = null
var _step_t := 0.0


func _init() -> void:
	kind = "bulwark"
	display_name = "BULWARK"
	max_hp = 420.0
	move_speed = 3.3
	model_path = "res://assets/models/bots/bulwark.glb"
	collider_radius = 0.78
	collider_height = 2.6
	collider_y = 1.3
	eye_height = 2.3
	turn_rate = 2.6
	score_value = 400.0
	death_sound = "bulwark_death"
	blast_resist = 0.32
	is_heavy = true


func _setup() -> void:
	volley_cd = _rng.randf_range(1.0, 2.2)
	stomp_cd = _rng.randf_range(0.4, 1.2)
	_muzzle = model.find_child("Muzzle", true, false) as Node3D


func blast_damage_mult() -> float:
	return 1.15


func modify_incoming(info: Dictionary) -> Dictionary:
	var origin: Vector3 = info.get("origin", global_position)
	var to_src := origin - global_position
	to_src.y = 0.0
	var point: Vector3 = info.get("point", global_position)
	var local := to_local(point)
	var weak := false
	var mult := 1.0
	if local.z > 0.15 and absf(local.x) < 0.55 and local.y > 1.45 and local.y < 2.6:
		weak = true
		mult = 2.2
	if to_src.length() > 0.2 and forward.dot(to_src.normalized()) > 0.15:
		return {"damage": 1.0, "blocked": true, "weakpoint": false}
	return {"damage": mult, "blocked": false, "weakpoint": weak}


func cancel_windup() -> void:
	if stomp_windup >= 0.0:
		stomp_windup = -1.0
		stomp_cd = maxf(stomp_cd, 1.0)
	if volley_left > 0:
		volley_left = 0
		_end_attack()


func _on_damaged(_amount: float, _info: Dictionary) -> void:
	Fx.sparks(get_tree(), blast_center() + Vector3(0, 0.5, 0), Vector3.UP, 5, Color(1.0, 0.6, 0.3))


func _steer(delta: float, horiz: Vector3) -> Vector3:
	if player == null or squad == null:
		return horiz
	var to_p := _dir_to_player()
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	var dy := absf(player.global_position.y - global_position.y)
	_face_dir(flat, delta, 1.0)
	if stagger_timer > 0.0 or knock_timer > 0.3:
		stomp_windup = -1.0
		volley_left = 0
		return horiz.move_toward(Vector3.ZERO, 20.0 * delta)
	volley_cd -= delta
	stomp_cd -= delta
	if stomp_windup >= 0.0:
		stomp_windup -= delta
		if stomp_windup <= 0.0:
			stomp_windup = -1.0
			_do_stomp()
		return horiz.move_toward(Vector3.ZERO, 55.0 * delta)
	if dist < STOMP_RANGE and dy < 2.3 and stomp_cd <= 0.0 and player.alive:
		stomp_windup = STOMP_WINDUP
		stomp_cd = STOMP_CD
		volley_left = 0
		_end_attack()
		Audio.play_sfx_3d("res://assets/audio/sfx/core_fire.wav", blast_center(), 0.0, 0.55, 60.0)
		return horiz.move_toward(Vector3.ZERO, 55.0 * delta)
	if volley_left > 0:
		volley_t -= delta
		if volley_t <= 0.0:
			volley_t = VOLLEY_INTERVAL
			_fire_heavy_bolt()
			volley_left -= 1
			if volley_left <= 0:
				_end_attack()
	elif (
		volley_cd <= 0.0
		and player.alive
		and dist < 34.0
		and dist > 2.5
		and has_los_to(player_chest())
	):
		if squad.try_begin_attack(self):
			attack_active = true
			volley_left = VOLLEY_BOLTS
			volley_t = 0.0
			volley_cd = VOLLEY_CD / maxf(squad.difficulty, 0.5)
		else:
			volley_cd = 0.3
	var goal: Vector3 = (
		desired_pos
		if has_desired
		else Vector3(player.global_position.x, 0.0, player.global_position.z)
	)
	if _dist_flat(goal) > 1.6:
		return _move_to(goal, delta, horiz, 1.0, 1.3)
	return horiz.move_toward(Vector3.ZERO, 24.0 * delta)


func _fire_heavy_bolt() -> void:
	if player == null:
		return
	var muzzle: Vector3 = (
		_muzzle.global_position if _muzzle != null else blast_center() + forward * 1.2
	)
	var target := player_chest()
	var speed := 27.0
	var dist := muzzle.distance_to(target)
	var lead := player.velocity * (dist / speed) * 0.45
	var aim := (target + lead - muzzle).normalized()
	var basis := Basis.looking_at(aim, Vector3.UP)
	basis = basis.rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-2.4, 2.4)))
	basis = basis.rotated(basis.x, deg_to_rad(_rng.randf_range(-1.8, 1.8)))
	var dir := -basis.z
	var proj := EnemyProjectile.new()
	proj.shooter = self
	proj.damage = 11.0
	proj.team = 1
	proj.size = 1.55
	proj.velocity = dir * speed
	var ent := get_tree().get_first_node_in_group("entities")
	if ent == null:
		ent = get_parent()
	ent.add_child(proj)
	proj.global_position = muzzle
	Audio.play_sfx_3d(
		"res://assets/audio/sfx/bulwark_fire.wav", muzzle, -1.0, _rng.randf_range(0.95, 1.06), 70.0
	)
	(
		Fx
		. burst(
			get_tree(),
			muzzle,
			{
				"amount": 5,
				"lifetime": 0.25,
				"explosiveness": 1.0,
				"direction": dir,
				"spread": 25.0,
				"vel_min": 3.0,
				"vel_max": 8.0,
				"gravity": Vector3.ZERO,
				"scale_min": 0.22,
				"scale_max": 0.45,
				"tex": "glow.png",
				"color": Color(1.0, 0.45, 0.18, 0.9),
				"additive": true,
			}
		)
	)


func _do_stomp() -> void:
	var origin := global_position + forward * 0.9 + Vector3(0.0, 0.15, 0.0)
	if player != null and player.alive and player.parry_check(origin, self):
		# parried stomp: no damage, only a harmless push, and the Bulwark is staggered
		(
			Blast
			. detonate(
				get_tree(),
				origin,
				{
					"power": 9.0,
					"radius": 4.2,
					"damage": 0.0,
					"kind": "stomp",
					"team": 1,
					"sound": "bulwark_stomp",
					"sound_db": -4.0,
					"fx_scale": 0.7,
					"source": self,
				}
			)
		)
		stagger_timer = 1.3
		Fx.sparks(get_tree(), blast_center(), Vector3.UP, 14, Color(0.55, 0.9, 1.0))
		return
	(
		Blast
		. detonate(
			get_tree(),
			origin,
			{
				"power": 15.0,
				"radius": STOMP_RADIUS,
				"damage": 34.0,
				"kind": "stomp",
				"team": 1,
				"self_damage_mult": 0.0,
				"sound": "bulwark_stomp",
				"sound_db": 2.0,
				"source": self,
				"fx_scale": 1.0,
			}
		)
	)


func _blow_up(info: Dictionary) -> void:
	if not alive:
		return
	alive = false
	attack_active = false
	if squad != null:
		squad.unregister(self)
	(
		Blast
		. detonate(
			get_tree(),
			blast_center(),
			{
				"power": 16.0,
				"radius": 6.5,
				"damage": 0.0,
				"kind": "bulwark_death",
				"team": -1,
				"sound": death_sound,
				"sound_db": 3.0,
				"fx_scale": 1.35,
				"source": self,
			}
		)
	)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_bot_killed"):
		gf.call("on_bot_killed", self, info)
	queue_free()


func _anim_parts(delta: float, moving: float) -> void:
	var sw := sin(_anim_t * 0.9) * 0.32 * moving
	_set_part_rot("ThighL", Vector3(_br("ThighL").x + sw, _br("ThighL").y, _br("ThighL").z))
	_set_part_rot("ThighR", Vector3(_br("ThighR").x - sw, _br("ThighR").y, _br("ThighR").z))
	_set_part_rot("ShinL", Vector3(_br("ShinL").x - sw * 0.5, _br("ShinL").y, _br("ShinL").z))
	_set_part_rot("ShinR", Vector3(_br("ShinR").x + sw * 0.5, _br("ShinR").y, _br("ShinR").z))
	var crouch := 0.0
	if stomp_windup >= 0.0:
		crouch = -0.22 * clampf(1.0 - stomp_windup / STOMP_WINDUP, 0.0, 1.0)
	model.position.y = absf(sin(_anim_t * 0.9)) * 0.05 * moving + crouch
	if moving > 0.3:
		_step_t -= delta * moving
		if _step_t <= 0.0:
			_step_t = 0.55
			Audio.play_sfx_3d(
				"res://assets/audio/sfx/bulwark_step.wav",
				global_position,
				-4.0,
				_rng.randf_range(0.92, 1.06),
				50.0
			)


func _br(part: String) -> Vector3:
	return _part_base_rot.get(part, Vector3.ZERO)
