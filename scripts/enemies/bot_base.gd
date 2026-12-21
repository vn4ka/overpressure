class_name BotBase
extends CharacterBody3D
## Shared enemy robot: physics, steering along the nav grid, knockback/stagger, blast
## reactions, hitscan damage entry point, part animation. Subclasses: Trooper, Stinger,
## Sapper, Bulwark (see scripts/enemies/bot_*.gd).

const LAYER_BOT := 4
const GRAVITY := 26.0
const PART_NAMES := [
	"Head",
	"ArmL",
	"ArmR",
	"ShoulderL",
	"ShoulderR",
	"LegL",
	"LegR",
	"ShinL",
	"ShinR",
	"BladeArmL",
	"BladeArmR",
	"BladeL",
	"BladeR",
	"LegFL",
	"LegFR",
	"LegBL",
	"LegBR",
	"Beacon",
	"BackCore",
	"BladeGlowL",
	"BladeGlowR",
	"Torso",
	"FootL",
	"FootR",
	"Weapon",
	"Cannon",
	"Shield",
	"WingL",
	"WingR",
	"WingB",
]

# --- identity / stats (subclass sets these in _init) ---
var kind := "bot"
var display_name := "BOT"
var elite := false
var max_hp := 60.0
var move_speed := 5.0
var model_path := ""
var collider_radius := 0.4
var collider_height := 1.8
var collider_y := 0.9
var eye_height := 1.6
var blast_resist := 1.0
var turn_rate := 7.0
var is_heavy := false
var score_value := 100.0
var death_sound := "trooper_death"

# --- runtime ---
var hp := 60.0
var alive := true
var player: Player = null
var nav: NavGrid = null
var squad: SquadDirector = null
var model: Node3D = null
var forward := Vector3(0.0, 0.0, -1.0)
var desired_pos := Vector3.ZERO
var has_desired := false
var stagger_timer := 0.0
var knock_timer := 0.0
var attack_active := false
var _repath_t := 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i := 0
var _yaw := 0.0
var _flash_t := 0.0
var _anim_t := 0.0
var _dodge_cd := 0.0
var _dash_t := 0.0
var _dash_dir := Vector3.ZERO
var _dash_speed := 0.0
var _aimed_t := 0.0
var _parts: Dictionary = {}
var _part_base_rot: Dictionary = {}
var _rng := RandomNumberGenerator.new()
# M2: disarmable part HP + overload/slow modifiers
var base_move_speed := 0.0
var part_hps: Dictionary = {}
var part_max: Dictionary = {}
var disarmed: Dictionary = {}


func _setup_parts() -> void:
	match kind:
		"trooper":
			part_hps["weapon"] = 45.0
			part_max["weapon"] = 45.0
		"bulwark":
			part_hps["shield"] = 120.0
			part_max["shield"] = 120.0
		"warden":
			part_hps["cannon"] = 40.0
			part_max["cannon"] = 40.0


func default_part() -> String:
	match kind:
		"trooper":
			return "weapon"
		"warden":
			return "cannon"
	return ""


func part_alive(part: String) -> bool:
	return part_hps.has(part) and float(part_hps[part]) > 0.0 and not disarmed.has(part)


func part_frac(part: String) -> float:
	if not part_max.has(part):
		return 0.0
	return clampf(float(part_hps.get(part, 0.0)) / maxf(float(part_max[part]), 1.0), 0.0, 1.0)


## Damages a specific part; returns true when that damage breaks the part (disarm).
func apply_part_damage(part: String, dmg: float) -> bool:
	if dmg <= 0.0 or not part_alive(part):
		return false
	part_hps[part] = maxf(0.0, float(part_hps[part]) - dmg)
	if float(part_hps[part]) <= 0.0:
		_disarm_part(part)
		return true
	return false


func _disarm_part(part: String) -> void:
	if disarmed.has(part):
		return
	disarmed[part] = true
	_on_disarmed(part)
	# detached scrap chunk + sparks + SFX
	PhysicsProp.spawn_debris(
		get_tree(),
		blast_center() + Vector3(0.0, 0.55, 0.0),
		Vector3(
			_rng.randf_range(-4.0, 4.0), _rng.randf_range(3.0, 6.0), _rng.randf_range(-4.0, 4.0)
		),
		0.62,
		Color(0.72, 0.56, 0.26)
	)
	Fx.sparks(
		get_tree(), blast_center() + Vector3(0.0, 0.5, 0.0), Vector3.UP, 14, Color(1.0, 0.75, 0.35)
	)
	Audio.play_sfx_3d(
		"res://assets/audio/sfx/disarm.wav", blast_center(), 0.0, _rng.randf_range(0.95, 1.06), 50.0
	)
	stagger_timer = maxf(stagger_timer, 0.35)
	_update_part_modifiers()
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_bot_disarmed"):
		gf.call("on_bot_disarmed", self, part)


func _hide_part_node(part: String) -> void:
	var names: Array[String] = []
	match part:
		"weapon":
			names = ["Weapon"]
		"shield":
			names = ["Shield"]
		"cannon":
			names = ["Cannon"]
	for pn in names:
		var n := _get_part(pn)
		if n != null:
			n.visible = false


func _on_disarmed(part: String) -> void:
	_hide_part_node(part)


## Hook for blasts: THUMPER LMB (kind "thump") and explosions chip part HP.
func _on_blast_part_damage(dmg: float, kind_name: String) -> void:
	if kind_name == "thump" and default_part() != "":
		apply_part_damage(default_part(), dmg * 1.25)


## Checks the Relay Overload slow/damage zone ("overload_zones" group).
func _in_overload_zone() -> bool:
	if not is_inside_tree():
		return false
	for z: Node in get_tree().get_nodes_in_group("overload_zones"):
		if z is Node3D:
			var zp := (z as Node3D).global_position
			var dx := global_position.x - zp.x
			var dz := global_position.z - zp.z
			var rad := (
				float(z.get("radius")) if z.get("radius") != null else RelayOverload.ZONE_RADIUS
			)
			if dx * dx + dz * dz <= rad * rad:
				return true
	return false


func _part_speed_mult() -> float:
	if kind == "bulwark" and disarmed.has("shield"):
		return 0.75
	return 1.0


func _update_part_modifiers() -> void:
	if base_move_speed <= 0.0:
		base_move_speed = move_speed
	var slow := RelayOverload.slow_mult(_in_overload_zone())
	move_speed = base_move_speed * _part_speed_mult() * slow


func _ready() -> void:
	_rng.randomize()
	collision_layer = LAYER_BOT
	collision_mask = 1 | 4 | 8
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(55.0)
	add_to_group("bots")
	add_to_group("blast_targets")
	if elite:
		max_hp *= 1.62
		display_name = "ELITE " + display_name
		score_value *= 1.5
	base_move_speed = move_speed
	_setup_parts()
	hp = max_hp
	_build_collider()
	if model_path != "":
		model = (load(model_path) as PackedScene).instantiate()
		add_child(model)
		if elite:
			_tint_elite(model)
		for pn: String in PART_NAMES:
			var n := model.find_child(pn, true, false) as Node3D
			if n != null:
				_parts[pn] = n
				_part_base_rot[pn] = n.rotation
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if squad == null:
		squad = get_tree().get_first_node_in_group("squad_director") as SquadDirector
	if squad != null:
		squad.register(self)
		if nav == null:
			nav = squad.nav
	desired_pos = global_position
	_setup()


## Gold-trimmed elite variants: emissive gold tint + slightly larger silhouette.
func _tint_elite(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var src := mi.get_active_material(si)
				if src is StandardMaterial3D:
					var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					m.albedo_color = m.albedo_color.lerp(Color(0.95, 0.66, 0.2), 0.35)
					m.emission_enabled = true
					m.emission = Color(1.0, 0.62, 0.12)
					m.emission_energy_multiplier = maxf(m.emission_energy_multiplier, 0.35) + 0.45
					mi.set_surface_override_material(si, m)
	for c in node.get_children():
		_tint_elite(c)


func _build_collider() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = collider_radius
	shape.height = collider_height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, collider_y, 0.0)
	add_child(cs)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_update_part_modifiers()
	forward = Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	if squad == null or not squad.combat_active or player == null or not player.alive:
		# idle: settle on the ground, slow to a stop
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		elif velocity.y < 0.0:
			velocity.y = -0.6
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		move_and_slide()
		_animate(delta, 0.0)
		return
	_tick_timers(delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.6
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if _dash_t > 0.0:
		_dash_t -= delta
		horiz = _dash_dir * _dash_speed
		_dash_tick(delta)
	elif knock_timer > 0.0 or stagger_timer > 0.0:
		horiz = horiz.move_toward(Vector3.ZERO, 20.0 * delta)
		_on_incapacitated(delta)
		if horiz.length() > 0.8:
			_face_dir(horiz, delta, 0.5)
	else:
		horiz = _steer(delta, horiz)
	velocity.x = horiz.x
	velocity.z = horiz.z
	move_and_slide()
	var moving := clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.1), 0.0, 2.0)
	_animate(delta, moving)


# ------------------------------------------------------------------ virtual hooks
func _setup() -> void:
	pass


func _dash_tick(_delta: float) -> void:
	pass


func _steer(_delta: float, horiz: Vector3) -> Vector3:
	return horiz


func _anim_parts(_delta: float, _moving: float) -> void:
	pass


func _on_damaged(_amount: float, _info: Dictionary) -> void:
	pass


func _on_death(_info: Dictionary) -> void:
	pass


func _on_incapacitated(_delta: float) -> void:
	if attack_active:
		_end_attack()


func cancel_windup() -> void:
	pass


func modify_incoming(info: Dictionary) -> Dictionary:
	var mult := 1.0
	var weak := false
	var point: Vector3 = info.get("point", global_position)
	var head_y := collider_height * 0.86
	if kind == "trooper" and point.y - global_position.y > head_y:
		mult = 2.0
		weak = true
	elif kind == "stinger":
		var local := to_local(point)
		if local.y > 0.62 and local.z < -0.35:
			mult = 1.5
			weak = true
	elif kind == "sapper":
		var local2 := to_local(point)
		if local2.y > 0.45 and local2.y < 0.85:
			mult = 1.4
			weak = true
	var part := ""
	if weak:
		part = default_part()
	return {"damage": mult, "blocked": false, "weakpoint": weak, "part": part}


func blast_damage_mult() -> float:
	return 1.0


# ------------------------------------------------------------------ blast interface
func blast_center() -> Vector3:
	return global_position + Vector3(0.0, collider_y, 0.0)


func blast_exclude_rids() -> Array[RID]:
	return [get_rid()]


func blast_team() -> int:
	return 1


func blast_enabled() -> bool:
	return alive


func apply_blast(b: Dictionary) -> void:
	if not alive:
		return
	var imp: Vector3 = (b.get("impulse", Vector3.ZERO) as Vector3) * blast_resist
	velocity += imp
	if imp.length() > 5.0:
		knock_timer = 0.5
		_dash_t = 0.0
		cancel_windup()
		if imp.length() > 10.0:
			stagger_timer = maxf(stagger_timer, 0.55)
	var dmg := float(b.get("damage", 0.0)) * blast_damage_mult()
	if dmg > 0.5:
		var bk := str(b.get("kind", "blast"))
		_on_blast_part_damage(dmg, bk)
		take_damage(
			dmg,
			{
				"weapon_kind": bk,
				"blast_kind": bk,
				"kind": "blast",
				"source": b.get("source"),
				"origin": b.get("origin", global_position),
				"point": blast_center(),
				"dir": imp.normalized(),
				"player_credit": bool(b.get("player_credit", false)),
			}
		)


func on_blast_warning(pos: Vector3, radius: float, _source: Node = null) -> void:
	if not alive or is_heavy or stagger_timer > 0.0 or _dodge_cd > 0.0 or _dash_t > 0.0:
		return
	cancel_windup()
	var flat := Vector3(global_position.x - pos.x, 0.0, global_position.z - pos.z)
	if flat.length() > radius * 1.2:
		return
	if flat.length() < 0.3:
		flat = Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1))
	start_dodge(flat.normalized(), 11.5, 0.24, 1.25)


func start_dodge(dir: Vector3, speed: float, time: float, cd: float) -> void:
	_dash_dir = dir.normalized()
	_dash_speed = speed
	_dash_t = time
	_dodge_cd = maxf(_dodge_cd, cd)


# ------------------------------------------------------------------ damage
func on_hitscan(info: Dictionary) -> Dictionary:
	if not alive:
		return {"handled": true, "hit": false, "kill": false, "weakpoint": false, "blocked": false}
	var mod := modify_incoming(info)
	if bool(mod.get("blocked", false)):
		var p: Vector3 = info.get("point", global_position)
		Fx.sparks(
			get_tree(), p, info.get("normal", Vector3.UP) as Vector3, 7, Color(0.45, 0.82, 1.0)
		)
		Audio.play_sfx_3d(
			"res://assets/audio/sfx/bulwark_shield_hit.wav",
			p,
			-3.0,
			_rng.randf_range(0.95, 1.08),
			45.0
		)
		var bpart := str(mod.get("part", ""))
		if bpart != "":
			apply_part_damage(bpart, float(info.get("damage", 0.0)))
		return {"handled": true, "hit": false, "kill": false, "weakpoint": false, "blocked": true}
	var weak := bool(mod.get("weakpoint", false))
	var dmg := float(info.get("damage", 0.0)) * float(mod.get("damage", 1.0))
	var wk := str(info.get("kind", "shotgun"))
	# route weakpoint / parried-bolt damage into the part HP (disarm system)
	var part_hit := str(mod.get("part", ""))
	if part_hit == "" and (weak or wk == "parry_bolt"):
		part_hit = default_part()
	if part_hit != "":
		apply_part_damage(part_hit, dmg)
	var weapon := str(info.get("weapon", ""))
	if wk == "shotgun":
		weapon = "breacher"
	elif wk == "railgun":
		weapon = "lance"
	elif wk == "pulse":
		weapon = "vulcan"
	elif wk == "rocket":
		weapon = "havoc"
	var died := take_damage(
		dmg,
		{
			"weapon_kind": wk,
			"weapon": weapon,
			"kind": "weapon",
			"source": info.get("source"),
			"point": info.get("point", global_position),
			"dir": info.get("dir", Vector3.ZERO),
			"weakpoint": weak,
			"origin": info.get("origin", Vector3.ZERO),
			"player_credit": info.get("source") is Player,
		}
	)
	return {"handled": true, "hit": true, "kill": died, "weakpoint": weak, "blocked": false}


func take_damage(amount: float, info: Dictionary = {}) -> bool:
	if not alive or amount <= 0.0:
		return false
	if _in_overload_zone():
		amount *= RelayOverload.damage_mult(true)
	hp -= amount
	_flash_t = 0.12
	_on_damaged(amount, info)
	if hp <= 0.0:
		_die(info)
		return true
	return false


func _die(info: Dictionary) -> void:
	if not alive:
		return
	alive = false
	attack_active = false
	if squad != null:
		squad.unregister(self)
	_blow_up(info)


func _blow_up(info: Dictionary) -> void:
	var center := blast_center()
	_on_death(info)
	(
		Blast
		. detonate(
			get_tree(),
			center,
			{
				"power": 7.0,
				"radius": 3.0,
				"damage": 0.0,
				"team": -1,
				"kind": "bot_death",
				"sound": death_sound,
				"sound_db": -1.0,
				"fx_scale": 0.65,
				"source": self,
				"reflect_factor": 0.0,
			}
		)
	)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_bot_killed"):
		gf.call("on_bot_killed", self, info)
	queue_free()


# ------------------------------------------------------------------ helpers for subclasses
func _tick_timers(delta: float) -> void:
	_flash_t = maxf(0.0, _flash_t - delta)
	stagger_timer = maxf(0.0, stagger_timer - delta)
	knock_timer = maxf(0.0, knock_timer - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)


func _face_dir(dir: Vector3, delta: float, mult: float = 1.0) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		return
	flat = flat.normalized()
	var target := atan2(-flat.x, -flat.z)
	_yaw = lerp_angle(_yaw, target, clampf(turn_rate * mult * delta, 0.0, 1.0))
	rotation.y = _yaw
	forward = Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func _face_point(pos: Vector3, delta: float, mult: float = 1.0) -> void:
	_face_dir(pos - global_position, delta, mult)


func _dist_flat(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()


func _dir_to_player() -> Vector3:
	if player == null:
		return Vector3.ZERO
	return player.global_position - global_position


func has_los_to(target: Vector3) -> bool:
	var from := global_position + Vector3(0.0, eye_height, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, target, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(target) < 0.8


func player_chest() -> Vector3:
	if player == null:
		return global_position
	return player.global_position + Vector3(0.0, 1.0, 0.0)


func _separation() -> Vector3:
	var push := Vector3.ZERO
	if squad == null:
		return push
	for b: BotBase in squad.bots:
		if b == self or not is_instance_valid(b) or not b.alive:
			continue
		var d := global_position - b.global_position
		d.y = 0.0
		var l := d.length()
		var min_d := collider_radius + b.collider_radius + 0.35
		if l < min_d and l > 0.001:
			push += d / l * (min_d - l) * 1.6
	return push


## Steer along the nav grid toward `target`; returns the new horizontal velocity.
func _move_to(
	target: Vector3, delta: float, horiz: Vector3, speed_mult: float = 1.0, arrival: float = 0.6
) -> Vector3:
	_repath_t -= delta
	var dist_goal := _dist_flat(target)
	var need := _path.is_empty() or _repath_t <= 0.0 or _path_i >= _path.size()
	if need and nav != null:
		_repath_t = _rng.randf_range(0.4, 0.65)
		_path = nav.find_path(global_position, target)
		_path_i = 0
	var aim_point := target
	if dist_goal > 2.5 and _path.size() > 0:
		while (
			_path_i < _path.size() - 1
			and (
				(
					Vector2(
						_path[_path_i].x - global_position.x, _path[_path_i].z - global_position.z
					)
					. length()
				)
				< 0.8
			)
		):
			_path_i += 1
		aim_point = _path[_path_i]
	var to := Vector3(aim_point.x - global_position.x, 0.0, aim_point.z - global_position.z)
	var d := to.length()
	if dist_goal < arrival:
		return horiz.move_toward(Vector3.ZERO, 30.0 * delta)
	var dir := to / maxf(d, 0.001)
	dir = (dir + _separation() * 0.6).normalized()
	var spd := move_speed * speed_mult
	if dist_goal < 1.8:
		spd *= 0.55
	return horiz.move_toward(dir * spd, 42.0 * delta)


func _try_aimed_dodge(delta: float) -> void:
	# Juke sideways when the player keeps the crosshair on us for a moment.
	if is_heavy or player == null or not player.alive or _dodge_cd > 0.0 or _dash_t > 0.0:
		return
	var aim := player.get_aim_dir()
	aim.y = 0.0
	var to_me := global_position - player.global_position
	to_me.y = 0.0
	var dist := to_me.length()
	if dist > 28.0 or dist < 2.0:
		_aimed_t = 0.0
		return
	if (
		aim.length_squared() > 0.01
		and to_me.length_squared() > 0.01
		and aim.normalized().dot(to_me.normalized()) > 0.9925
		and has_los_to(player_chest())
	):
		_aimed_t += delta
		if _aimed_t > 0.42 + 0.0025 * dist * 3.0:
			_aimed_t = 0.0
			var side := aim.normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
			start_dodge(side, 11.0, 0.22, 1.5)
	else:
		_aimed_t = maxf(0.0, _aimed_t - delta * 2.0)


func _end_attack() -> void:
	attack_active = false
	if squad != null:
		squad.end_attack(self)


func _set_part_rot(part_name: String, rot: Vector3) -> void:
	var n: Node3D = _parts.get(part_name)
	if n != null:
		n.rotation = rot


func _get_part(part_name: String) -> Node3D:
	return _parts.get(part_name)


func _animate(delta: float, moving: float) -> void:
	_anim_t += delta * (2.0 + moving * 7.0)
	if model != null:
		var s := 1.0 + 0.06 * clampf(_flash_t / 0.12, 0.0, 1.0)
		model.scale = Vector3.ONE * s * (1.13 if elite else 1.0)
	_anim_parts(delta, moving)
