class_name CoreProjectile
extends Node3D
## Shotgun alt-fire "Core Eject": bouncy explosive core. Detonates on fuse, after bounces,
## or instantly when shot by the player (airburst). Blast wave can be ridden.

const GRAVITY := 9.0

var velocity := Vector3.ZERO
var owner_player: Player = null
var fuse := 1.45
var bounces := 2
var alive := true
var _life := 0.0
var _puff_t := 0.0
var _blast_cfg: Dictionary = {}


func _ready() -> void:
	add_to_group("shootable")
	add_to_group("cores")
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.30
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.45, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.08)
	mat.emission_energy_multiplier = 5.0
	mat.roughness = 0.35
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.2)
	light.light_energy = 2.2
	light.omni_range = 5.0
	light.shadow_enabled = false
	add_child(light)
	if owner_player == null:
		owner_player = get_tree().get_first_node_in_group("player") as Player
	_blast_cfg = {
		"power": 16.5,
		"radius": 6.6,
		"damage": 72.0,
		"speed": 85.0,
		"self_damage_mult": 0.26,
		"kind": "core",
		"team": 0,
		"sound": "explosion_small",
		"source": owner_player,
		"sound_db": 0.0,
		"player_credit": true,
	}


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_life += delta
	fuse -= delta
	if fuse <= 0.0:
		detonate(false)
		return
	velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	q.exclude = _exclude_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
	else:
		var n: Vector3 = hit.normal
		global_position = (hit.position as Vector3) + n * 0.16
		velocity = velocity.bounce(n) * 0.55
		bounces -= 1
		Audio.play_sfx_3d(
			"res://assets/audio/sfx/core_bounce.wav",
			global_position,
			-2.0,
			randf_range(0.9, 1.1),
			40.0
		)
		Fx.sparks(get_tree(), global_position, n, 5, Color(1.0, 0.6, 0.25))
		if bounces < 0:
			detonate(false)
			return
	_puff_t -= delta
	if _puff_t <= 0.0:
		_puff_t = 0.035
		(
			Fx
			. burst(
				get_tree(),
				global_position,
				{
					"amount": 1,
					"lifetime": 0.45,
					"explosiveness": 0.2,
					"direction": Vector3.UP,
					"spread": 30.0,
					"vel_min": 0.2,
					"vel_max": 0.8,
					"gravity": Vector3(0, 0.5, 0),
					"scale_min": 0.18,
					"scale_max": 0.32,
					"tex": "glow.png",
					"color": Color(1.0, 0.5, 0.2, 0.85),
					"additive": true,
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


func hitscan_radius() -> float:
	return 0.22


func on_hitscan(_info: Dictionary) -> Dictionary:
	if alive:
		detonate(true)
	return {"handled": true, "hit": true, "kill": false, "weakpoint": false, "detonated": true}


func detonate(airburst: bool) -> void:
	if not alive:
		return
	alive = false
	var cfg := _blast_cfg.duplicate()
	if airburst:
		cfg["damage"] = float(cfg["damage"]) * 1.15
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_core_detonated"):
		gf.call("on_core_detonated", global_position, airburst, owner_player)
	Blast.detonate(get_tree(), global_position, cfg)
	queue_free()
