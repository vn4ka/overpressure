class_name RocketProjectile
extends Node3D
## Tremor rocket: fast explosive with a 4s fuse. Can be shot or remote-detonated mid-air.
## The explosion drives the shockwave system (rocket jumps, airbursts, bot dodging).

const GRAVITY := 0.0

var velocity := Vector3.ZERO
var owner_player: Player = null
var alive := true
var _life := 0.0
var _trail_t := 0.0
var _blast_cfg: Dictionary = {}


func _ready() -> void:
	add_to_group("shootable")
	add_to_group("rockets")
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.065
	cm.height = 0.56
	body.mesh = cm
	body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.2)
	mat.metallic = 0.6
	mat.roughness = 0.45
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	var tip := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.17
	sm.radial_segments = 12
	sm.rings = 6
	tip.mesh = sm
	tip.position = Vector3(0, 0, -0.25)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(1.0, 0.35, 0.1)
	tmat.emission_enabled = true
	tmat.emission = Color(1.0, 0.4, 0.1)
	tmat.emission_energy_multiplier = 4.0
	tip.material_override = tmat
	add_child(tip)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 2.4
	light.omni_range = 6.0
	light.shadow_enabled = false
	add_child(light)
	if owner_player == null:
		owner_player = get_tree().get_first_node_in_group("player") as Player
	if _blast_cfg.is_empty():
		_blast_cfg = {
			"power": 19.5,
			"radius": 8.5,
			"damage": 112.0,
			"speed": 85.0,
			"self_damage_mult": 0.27,
			"kind": "rocket",
			"team": 0,
			"sound": "explosion_rocket",
			"source": owner_player,
			"sound_db": 3.0,
			"player_credit": true,
		}
	elif _blast_cfg.get("source", null) == null:
		_blast_cfg["source"] = owner_player


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_life += delta
	if _life > 4.0:
		detonate(global_position, Vector3.UP, false)
		return
	velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	q.exclude = _exclude_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		if velocity.length_squared() > 1.0:
			look_at(
				global_position + velocity,
				Vector3.UP if absf(velocity.normalized().y) < 0.95 else Vector3.RIGHT
			)
	else:
		var hp: Vector3 = hit.position
		var hn: Vector3 = hit.normal
		detonate(hp + hn * 0.12, hn, false)
		return
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.035
		(
			Fx
			. burst(
				get_tree(),
				global_position - velocity.normalized() * 0.25,
				{
					"amount": 2,
					"lifetime": 0.7,
					"explosiveness": 0.3,
					"direction": -velocity.normalized(),
					"spread": 18.0,
					"vel_min": 0.4,
					"vel_max": 1.8,
					"gravity": Vector3(0, 1.4, 0),
					"scale_min": 0.22,
					"scale_max": 0.5,
					"tex": "smoke.png",
					"color": Color(0.7, 0.68, 0.66, 0.42),
					"additive": false,
					"damping": 1.5,
				}
			)
		)
		(
			Fx
			. burst(
				get_tree(),
				global_position - velocity.normalized() * 0.3,
				{
					"amount": 2,
					"lifetime": 0.22,
					"explosiveness": 0.3,
					"direction": -velocity.normalized(),
					"spread": 30.0,
					"vel_min": 1.0,
					"vel_max": 4.0,
					"gravity": Vector3.ZERO,
					"scale_min": 0.12,
					"scale_max": 0.3,
					"tex": "spark.png",
					"color": Color(1.0, 0.62, 0.25, 0.9),
					"additive": true,
					"damping": 2.0,
				}
			)
		)


func _exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	if owner_player != null and is_instance_valid(owner_player):
		out.append(owner_player.get_rid())
	return out


func shootable_alive() -> bool:
	return alive


func age() -> float:
	return _life


func hitscan_radius() -> float:
	return 0.26


func on_hitscan(_info: Dictionary) -> Dictionary:
	if alive:
		detonate(global_position, Vector3.UP, true)
	return {"handled": true, "hit": true, "kill": false, "weakpoint": false, "detonated": true}


func detonate(at: Vector3, _normal: Vector3, airburst: bool) -> void:
	if not alive:
		return
	alive = false
	var cfg := _blast_cfg.duplicate()
	if airburst:
		cfg["damage"] = float(cfg["damage"]) * 1.1
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_rocket_detonated"):
		gf.call("on_rocket_detonated", at, airburst, owner_player)
	Blast.detonate(get_tree(), at, cfg)
	queue_free()
