class_name Stinger
extends BotBase
## Fast melee rusher. Circles, telegraphs a lunge (screech + crouch), then dashes at the
## player. A well-timed parry staggers it for 2 s and deals heavy damage.

enum St { CHASE, WINDUP, LUNGE, RECOVER }

const TRIGGER_RANGE := 6.8
const WINDUP_TIME := 0.44
const LUNGE_TIME := 0.3
const LUNGE_SPEED := 23.0
const HIT_RANGE := 1.75
const DAMAGE := 18.0
const COOLDOWN := 1.0

var st: int = St.CHASE
var st_t := 0.0
var lunge_dir := Vector3.ZERO
var lunge_hit := false
var cooldown := 0.0


func _init() -> void:
	kind = "stinger"
	display_name = "STINGER"
	max_hp = 55.0
	move_speed = 8.4
	model_path = "res://assets/models/bots/stinger.glb"
	collider_radius = 0.45
	collider_height = 1.1
	collider_y = 0.55
	eye_height = 0.7
	turn_rate = 14.0
	score_value = 120.0
	death_sound = "stinger_death"
	blast_resist = 0.9


func _setup() -> void:
	cooldown = _rng.randf_range(0.2, 0.8)


func cancel_windup() -> void:
	if st == St.WINDUP:
		st = St.CHASE
		st_t = 0.0
		cooldown = maxf(cooldown, 0.8)
	elif st == St.LUNGE:
		st = St.RECOVER
		st_t = 0.3
		_dash_t = 0.0


func _on_damaged(_amount: float, _info: Dictionary) -> void:
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 4, Color(1.0, 0.6, 0.3))
	if (
		_dodge_cd <= 0.0
		and _dash_t <= 0.0
		and stagger_timer <= 0.0
		and _rng.randf() < 0.3
		and player != null
	):
		var away := global_position - player.global_position
		away.y = 0.0
		var side := away.normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
		start_dodge(side, 12.0, 0.2, 1.3)


func _dash_tick(delta: float) -> void:
	if st != St.LUNGE or player == null:
		return
	st_t -= delta
	var flat := Vector3(
		player.global_position.x - global_position.x,
		0.0,
		player.global_position.z - global_position.z
	)
	var dist := flat.length()
	if st_t > LUNGE_TIME * 0.5 and dist > 0.6:
		lunge_dir = lunge_dir.lerp(flat.normalized(), 0.5 * delta * 6.0).normalized()
		_dash_dir = lunge_dir
	_face_dir(lunge_dir, delta, 2.2)
	if player.alive and dist < 2.4:
		if player.parry_check(global_position + forward * 0.8, self):
			_on_parried()
			return
		if not lunge_hit and dist < HIT_RANGE:
			lunge_hit = true
			player.take_damage(
				DAMAGE, {"source": self, "kind": "melee", "point": blast_center(), "dir": lunge_dir}
			)
			player.velocity += lunge_dir * 7.0 + Vector3(0.0, 1.8, 0.0)
			Fx.sparks(get_tree(), player_chest(), -lunge_dir, 8, Color(1.0, 0.45, 0.2))
			Audio.play_sfx_3d("res://assets/audio/sfx/hit.wav", player_chest(), -2.0, 1.0, 40.0)
	if st_t <= 0.0:
		st = St.RECOVER
		st_t = 0.5
		_dash_t = 0.0


func _on_parried() -> void:
	st = St.RECOVER
	st_t = 1.2
	_dash_t = 0.0
	lunge_hit = true
	cooldown = 1.5
	velocity -= lunge_dir * 5.0
	stagger_timer = 2.0
	Fx.sparks(get_tree(), blast_center() + forward * 0.6, Vector3.UP, 12, Color(0.55, 0.9, 1.0))
	take_damage(
		36.0, {"weapon_kind": "parry", "kind": "parry", "source": player, "point": blast_center()}
	)


func _steer(delta: float, horiz: Vector3) -> Vector3:
	if player == null or squad == null:
		return horiz
	var to_p := _dir_to_player()
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	var dy := absf(player.global_position.y - global_position.y)
	st_t -= delta
	cooldown = maxf(0.0, cooldown - delta)
	match st:
		St.CHASE:
			_face_dir(flat, delta, 1.2)
			if (
				dist < TRIGGER_RANGE
				and dy < 2.4
				and cooldown <= 0.0
				and player.alive
				and has_los_to(player_chest())
			):
				st = St.WINDUP
				st_t = WINDUP_TIME
				Audio.play_sfx_3d(
					"res://assets/audio/sfx/stinger_screech.wav",
					blast_center(),
					-1.0,
					_rng.randf_range(0.95, 1.12),
					55.0
				)
				return horiz.move_toward(Vector3.ZERO, 44.0 * delta)
			_try_aimed_dodge(delta)
			var goal: Vector3 = desired_pos
			if dist < 3.0:
				# orbit instead of hugging the player
				var radial := flat.normalized() if dist > 0.05 else forward
				var tangent := (
					Vector3(-radial.z, 0.0, radial.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
				)
				goal = player.global_position + radial * 4.4 + tangent * 2.2
				if nav != null and not nav.is_free(goal):
					goal = player.global_position + radial * 4.4
			elif dist < 7.5 and has_los_to(player_chest()):
				goal = player.global_position
			return _move_to(goal, delta, horiz, 1.0, 0.7)
		St.WINDUP:
			_face_dir(flat, delta, 1.8)
			if st_t <= 0.0:
				st = St.LUNGE
				st_t = LUNGE_TIME
				lunge_hit = false
				lunge_dir = flat.normalized() if flat.length() > 0.1 else forward
				_dash_dir = lunge_dir
				_dash_speed = LUNGE_SPEED
				_dash_t = LUNGE_TIME
				Audio.play_sfx_3d(
					"res://assets/audio/sfx/stinger_lunge.wav",
					blast_center(),
					0.0,
					_rng.randf_range(0.95, 1.1),
					55.0
				)
			return horiz.move_toward(Vector3.ZERO, 55.0 * delta)
		St.LUNGE:
			# Movement, hit detection and parry handling happen in _dash_tick while dashing.
			return horiz
		St.RECOVER:
			_face_dir(flat, delta, 1.0)
			if st_t <= 0.0:
				st = St.CHASE
				cooldown = COOLDOWN * (0.65 if elite else 1.0)
			return horiz.move_toward(_separation() - flat.normalized() * 2.0, 20.0 * delta)
	return horiz


func _anim_parts(_delta: float, moving: float) -> void:
	var bob := absf(sin(_anim_t * 1.3)) * 0.03 * moving
	var crouch := 0.0
	var windup_k := 0.0
	if st == St.WINDUP:
		windup_k = clampf(1.0 - st_t / WINDUP_TIME, 0.0, 1.0)
		crouch = -0.14 * windup_k
	elif st == St.LUNGE:
		crouch = 0.1
	model.position.y = bob + crouch + 0.012 * sin(_anim_t * 2.1)
	var leg_names := ["LegFL", "LegFR", "LegBL", "LegBR"]
	var phases := [0.0, PI, PI, 0.0]
	for i in 4:
		var n := _get_part(leg_names[i])
		if n != null:
			var b: Vector3 = _part_base_rot.get(leg_names[i], Vector3.ZERO)
			var swing := sin(_anim_t * 1.7 + float(phases[i])) * 0.55 * moving
			var tuck := 0.22 * windup_k if i >= 2 else -0.08 * windup_k
			n.rotation = Vector3(
				b.x + swing + tuck, b.y, b.z + sin(_anim_t * 1.3 + float(i)) * 0.05 * moving
			)
	for s: String in ["BladeArmL", "BladeArmR"]:
		var n2 := _get_part(s)
		if n2 != null:
			var b2: Vector3 = _part_base_rot.get(s, Vector3.ZERO)
			var raise_amt := 0.0
			if st == St.WINDUP:
				raise_amt = 0.9 * windup_k
			elif st == St.LUNGE:
				raise_amt = -0.45
			else:
				raise_amt = sin(_anim_t * 1.4 + (0.0 if s.ends_with("L") else 1.4)) * 0.08 * moving
			n2.rotation = Vector3(b2.x + raise_amt, b2.y, b2.z + raise_amt * 0.15)
	for g: String in ["BladeGlowL", "BladeGlowR"]:
		var gn := _get_part(g)
		if gn != null:
			var glow := (
				1.0 + (1.6 * windup_k if st == St.WINDUP else 0.0) + 0.08 * sin(_anim_t * 9.0)
			)
			gn.scale = Vector3.ONE * glow
	# head: snaps toward the player, snarls (pitch) in a windup, sways when moving
	var hd := _get_part("Head")
	if hd != null:
		var hb: Vector3 = _part_base_rot.get("Head", Vector3.ZERO)
		var yaw := 0.0
		var pitch := 0.0
		if player != null and player.alive:
			var to_p := (
				player.global_position
				+ Vector3(0.0, 1.0, 0.0)
				- (global_position + Vector3(0.0, 0.7, 0.0))
			)
			var flat_d := Vector2(to_p.x, to_p.z).length()
			if flat_d < 24.0:
				yaw = clampf(wrapf(atan2(-to_p.x, -to_p.z) - _yaw, -PI, PI), -0.55, 0.55)
				pitch = clampf(-atan2(to_p.y, maxf(flat_d, 0.01)), -0.3, 0.3)
		pitch += 0.28 * windup_k - 0.18 * (1.0 if st == St.LUNGE else 0.0)
		yaw += sin(_anim_t * 0.9) * 0.12 * moving
		hd.rotation = Vector3(hb.x + pitch, hb.y + yaw, hb.z + sin(_anim_t * 1.7) * 0.06 * moving)
	# body bank into the strafing direction and flinch when staggered
	model.rotation.z = (
		sin(_anim_t * 1.35) * 0.06 * moving
		+ 0.22 * clampf(stagger_timer * 3.0, 0.0, 1.0) * sin(_anim_t * 30.0)
	)
	model.rotation.x = 0.05 * moving + 0.12 * windup_k
