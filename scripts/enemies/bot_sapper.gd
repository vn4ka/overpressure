class_name Sapper
extends BotBase
## Kamikaze bomb drone. Chases the player; inside fuse range it starts a loud accelerating
## beep and detonates a shockwave. Shooting it (or letting it die) also explodes. Parrying
## it while it is close cancels the fuse, staggers it and hurts it.

const FUSE_RANGE := 2.9
const FUSE_TIME := 0.78
const BLAST_POWER := 20.0
const BLAST_RADIUS := 6.8
const BLAST_DAMAGE := 56.0

var fusing := false
var fuse_t := 0.0
var beep_t := 0.0
var _beacon_light: OmniLight3D


func _init() -> void:
	kind = "sapper"
	display_name = "SAPPER"
	max_hp = 42.0
	move_speed = 6.6
	model_path = "res://assets/models/bots/sapper.glb"
	collider_radius = 0.38
	collider_height = 0.95
	collider_y = 0.62
	eye_height = 0.7
	turn_rate = 10.0
	score_value = 110.0
	death_sound = "sapper_explode"
	blast_resist = 0.75


func _build_collider() -> void:
	var shape := SphereShape3D.new()
	shape.radius = 0.38
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, collider_y, 0.0)
	add_child(cs)


func _setup() -> void:
	_beacon_light = OmniLight3D.new()
	_beacon_light.light_color = Color(1.0, 0.45, 0.1)
	_beacon_light.light_energy = 0.0
	_beacon_light.omni_range = 6.0
	_beacon_light.shadow_enabled = false
	_beacon_light.position = Vector3(0.0, 1.1, 0.0)
	add_child(_beacon_light)


func blast_damage_mult() -> float:
	return 1.25


func cancel_windup() -> void:
	if fusing:
		fusing = false
		fuse_t = 0.0
		if _beacon_light != null:
			_beacon_light.light_energy = 0.0


func _on_damaged(_amount: float, _info: Dictionary) -> void:
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 4, Color(1.0, 0.6, 0.3))


func _on_parried() -> void:
	var was_fuse := fusing
	fusing = false
	fuse_t = 0.0
	beep_t = 0.0
	if _beacon_light != null:
		_beacon_light.light_energy = 0.0
	stagger_timer = 1.8 if was_fuse else 0.9
	_dodge_cd = 2.0
	_dash_t = 0.0
	if player != null:
		var away := global_position - player.global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = forward
		velocity += away.normalized() * 9.0 + Vector3(0.0, 2.5, 0.0)
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 10, Color(0.55, 0.9, 1.0))
	take_damage(
		30.0 if was_fuse else 12.0,
		{"weapon_kind": "parry", "kind": "parry", "source": player, "point": blast_center()}
	)


func _steer(delta: float, horiz: Vector3) -> Vector3:
	if player == null or squad == null:
		return horiz
	var to_p := _dir_to_player()
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	var dy := absf(player.global_position.y - global_position.y)
	_face_dir(flat if flat.length() > 0.1 else forward, delta, 1.3)
	if fusing:
		fuse_t -= delta
		beep_t -= delta
		if beep_t <= 0.0:
			var prog := 1.0 - clampf(fuse_t / FUSE_TIME, 0.0, 1.0)
			beep_t = lerpf(0.2, 0.06, prog)
			Audio.play_sfx_3d(
				"res://assets/audio/sfx/sapper_beep.wav",
				blast_center(),
				-3.0 + 5.0 * prog,
				1.0 + 0.7 * prog,
				45.0
			)
		if (
			player.alive
			and dist < 2.4
			and player.is_parrying()
			and player.parry_check(blast_center(), self)
		):
			_on_parried()
			return Vector3.ZERO
		if fuse_t <= 0.0:
			_detonate_self()
			return Vector3.ZERO
		if dist > 1.4 and dy < 2.0:
			return _move_to(player.global_position, delta, horiz, 0.5, 0.5)
		return horiz.move_toward(Vector3.ZERO, 22.0 * delta)
	# chasing
	if (
		player.alive
		and dist < 2.4
		and player.is_parrying()
		and has_los_to(player_chest())
		and player.parry_check(blast_center(), self)
	):
		_on_parried()
		return Vector3.ZERO
	if dist < FUSE_RANGE and dy < 2.5 and player.alive and has_los_to(player_chest()):
		fusing = true
		fuse_t = FUSE_TIME
		beep_t = 0.0
		return horiz.move_toward(Vector3.ZERO, 22.0 * delta)
	_try_aimed_dodge(delta)
	var goal := Vector3(player.global_position.x, 0.0, player.global_position.z)
	return _move_to(goal, delta, horiz, 1.0, 0.6)


func _detonate_self() -> void:
	if not alive:
		return
	alive = false
	attack_active = false
	if squad != null:
		squad.unregister(self)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_bot_killed"):
		gf.call("on_bot_killed", self, {"weapon_kind": "sapper", "kind": "self", "source": self})
	(
		Blast
		. detonate(
			get_tree(),
			blast_center(),
			{
				"power": BLAST_POWER,
				"radius": BLAST_RADIUS,
				"damage": BLAST_DAMAGE,
				"kind": "sapper",
				"team": 1,
				"self_damage_mult": 0.0,
				"sound": "sapper_explode",
				"sound_db": 2.0,
				"source": self,
				"fx_scale": 0.9,
			}
		)
	)
	queue_free()


## Shooting a sapper before it detonates still sets it off (chain reactions!).
func _blow_up(info: Dictionary) -> void:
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
				"power": BLAST_POWER * 0.92,
				"radius": BLAST_RADIUS * 0.95,
				"damage": BLAST_DAMAGE * 0.9,
				"kind": "sapper",
				"team": 1,
				"self_damage_mult": 0.0,
				"sound": death_sound,
				"sound_db": 1.0,
				"source": self,
				"fx_scale": 0.88,
			}
		)
	)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_bot_killed"):
		gf.call("on_bot_killed", self, info)
	queue_free()


func _anim_parts(_delta: float, _moving: float) -> void:
	var bob := sin(_anim_t * 0.9) * 0.07
	var prog := 0.0
	if fusing:
		prog = 1.0 - clampf(fuse_t / FUSE_TIME, 0.0, 1.0)
		bob += sin(_anim_t * (10.0 + 26.0 * prog)) * 0.03
		if _beacon_light != null:
			_beacon_light.light_energy = (
				(2.0 + 4.0 * prog) * (0.5 + 0.5 * sin(_anim_t * (16.0 + 34.0 * prog)))
			)
	model.position.y = bob
	model.rotation.y = sin(_anim_t * 0.45) * 0.18
	model.rotation.z = sin(_anim_t * 1.1) * 0.04 + sin(_anim_t * 38.0) * 0.035 * prog
	model.rotation.x = sin(_anim_t * 0.8 + 1.0) * 0.04
	var beacon := _get_part("Beacon")
	if beacon != null:
		var bs := 1.0 + (0.5 + 0.5 * sin(_anim_t * 22.0)) * (0.9 if fusing else 0.15)
		beacon.scale = Vector3.ONE * bs
		beacon.rotation.y = _anim_t * (1.2 + 9.0 * prog)
	var legs := ["LegFL", "LegFR", "LegBL", "LegBR"]
	for i in 4:
		var n := _get_part(legs[i])
		if n != null:
			var b: Vector3 = _part_base_rot.get(legs[i], Vector3.ZERO)
			var sway := sin(_anim_t * 2.2 + float(i) * 1.6) * (0.2 + 0.25 * prog)
			n.rotation = Vector3(b.x + sway, 0.0, b.z + cos(_anim_t * 1.7 + float(i) * 1.3) * 0.09)
