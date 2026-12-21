class_name Shockwave
extends Node3D
## One expanding blast front. Created by Blast.detonate(). Applies impulse + damage to every
## node in the "blast_targets" group as the front reaches it (once per target).

const SPHERE_SHADER := preload("res://shaders/shockwave.gdshader")
const TEX_FX := "res://assets/textures/fx/"
const TEX_DECAL := "res://assets/textures/decals/"
const MAX_SCORCH_DECALS := 22

var power := 20.0
var radius := 8.0
var damage := 90.0
var speed := 85.0
var self_damage_mult := 0.3
var kind := "rocket"
var team := -1
var sound := "explosion_rocket"
var sound_db := 2.0
var reflect_factor := 0.35
var reflect_range := 1.25
var fx_scale := 1.0
var self_impulse_mult := 1.0
var player_credit := false
var can_be_wave_parried := true
var parry_return := false
var actors_only := false
var source: Node = null

var front := 0.0
var elapsed := 0.0
var has_ground := false
var ground_y := -1.0e9

var _source_rid: RID
var _has_source_rid := false
var _source_is_player := false
var _hit: Dictionary = {}
var _finished := false
var _fade_t := 0.0
var _origin := Vector3.ZERO

var _shell: MeshInstance3D
var _shell_mat: ShaderMaterial
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D
var _light_energy := 8.0
var _particles: Array[Node] = []

const CFG_KEYS: Array[String] = [
	"power",
	"radius",
	"damage",
	"speed",
	"self_damage_mult",
	"kind",
	"team",
	"sound",
	"sound_db",
	"reflect_factor",
	"reflect_range",
	"fx_scale",
	"player_credit",
	"can_be_wave_parried",
	"parry_return",
	"actors_only",
]


func setup(origin: Vector3, cfg: Dictionary) -> void:
	_origin = origin
	for key: String in cfg:
		if key == "source":
			source = cfg[key] if cfg[key] is Node else null
			if source is CollisionObject3D:
				_source_rid = (source as CollisionObject3D).get_rid()
				_has_source_rid = true
			_source_is_player = source is Player
		elif key in CFG_KEYS:
			set(key, cfg[key])


func _ready() -> void:
	add_to_group("shockwaves")
	_detect_ground()
	_build_visuals()
	if sound != "":
		Audio.play_sfx_3d("res://assets/audio/sfx/" + sound + ".wav", _origin, sound_db, 1.0, 110.0)
	# Nudge the front a little so the first tick always processes point-blank targets.
	front = 0.01


func _detect_ground() -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var exclude: Array[RID] = []
	if _has_source_rid:
		exclude.append(_source_rid)
	var q := PhysicsRayQueryParameters3D.create(
		_origin + Vector3(0.0, 0.25, 0.0), _origin + Vector3(0.0, -8.0, 0.0), 1, exclude
	)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		has_ground = true
		ground_y = (hit.position as Vector3).y


func _build_visuals() -> void:
	# --- expanding shock shell ---
	_shell = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	_shell.mesh = sphere
	_shell_mat = ShaderMaterial.new()
	_shell_mat.shader = SPHERE_SHADER
	_shell_mat.set_shader_parameter("tint", Color(1.0, 0.6, 0.28))
	_shell_mat.set_shader_parameter("intensity", 1.0)
	_shell_mat.set_shader_parameter("hot", 1.0)
	_shell.material_override = _shell_mat
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.scale = Vector3.ONE * 0.05
	add_child(_shell)

	# --- ground dust ring ---
	if has_ground:
		_ring = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		_ring.mesh = quad
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_texture = load(TEX_FX + "ring.png")
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.vertex_color_use_as_albedo = true
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_ring_mat.albedo_color = Color(1.0, 0.86, 0.7, 0.0)
		_ring.material_override = _ring_mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_ring.position = Vector3(0.0, ground_y - _origin.y + 0.05, 0.0)
		add_child(_ring)

	# --- flash light ---
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.3)
	_light.omni_range = maxf(radius * 1.5, 6.0)
	_light.omni_attenuation = 1.4
	_light.light_energy = _light_energy
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.6, 0.0)
	add_child(_light)

	# --- particles: sparks, fire flash, smoke ---
	_spawn_burst(
		"Sparks",
		30,
		0.65,
		1.0,
		Vector3.UP,
		180.0,
		8.0 * fx_scale,
		24.0 * fx_scale,
		Vector3(0, -24, 0),
		0.07,
		0.2,
		"spark.png",
		Color(1.0, 0.8, 0.45, 1.0),
		true
	)
	_spawn_burst(
		"Fire",
		14,
		0.4,
		1.0,
		Vector3.UP,
		180.0,
		2.0,
		8.0 * fx_scale,
		Vector3(0, 2.0, 0),
		0.9 * fx_scale,
		2.2 * fx_scale,
		"flash.png",
		Color(1.0, 0.62, 0.28, 0.75),
		true
	)
	_spawn_burst(
		"Smoke",
		16,
		2.1,
		0.9,
		Vector3.UP,
		75.0,
		1.2,
		4.2 * fx_scale,
		Vector3(0, 1.2, 0),
		0.7 * fx_scale,
		1.9 * fx_scale,
		"smoke.png",
		Color(0.36, 0.34, 0.33, 0.30),
		false
	)

	# --- GPU physics debris (GPUParticles3D + height-field floor collision, Blackwell compute) ---
	var dens := clampf(float(Game.settings.get("particle_density", 1.0)), 0.25, 2.0)
	GpuFx.debris(
		get_tree(),
		_origin + Vector3(0.0, 0.25, 0.0),
		Vector3.UP,
		1.0,
		Color(0.72, 0.68, 0.62),
		int(round((14.0 + radius * 2.5) * fx_scale)),
		9.5 * fx_scale,
		0.055,
		1.9
	)
	if dens > 0.8:
		GpuFx.embers(get_tree(), _origin, radius, fx_scale)

	# --- scorch decal ---
	if has_ground:
		var decal := Decal.new()
		decal.texture_albedo = load(TEX_DECAL + "scorch.png")
		var size := radius * 0.72
		decal.size = Vector3(size, 1.4, size)
		decal.position = Vector3(0.0, ground_y - _origin.y + 0.02, 0.0)
		decal.albedo_mix = 0.85
		decal.upper_fade = 0.3
		decal.lower_fade = 0.3
		decal.add_to_group("scorch_decals")
		add_child(decal)
		var decals := get_tree().get_nodes_in_group("scorch_decals")
		if decals.size() > MAX_SCORCH_DECALS:
			var oldest: Node = decals[0]
			oldest.queue_free()


func _spawn_burst(
	node_name: String,
	amount: int,
	lifetime: float,
	explosiveness: float,
	direction: Vector3,
	spread: float,
	vel_min: float,
	vel_max: float,
	gravity: Vector3,
	scale_min: float,
	scale_max: float,
	texture: String,
	color: Color,
	additive: bool
) -> void:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = explosiveness
	p.randomness = 0.35
	p.direction = direction
	p.spread = spread
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = gravity
	p.damping_min = 1.5
	p.damping_max = 3.5
	p.scale_amount_min = scale_min
	p.scale_amount_max = scale_max
	p.color = color
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEX_FX + texture)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	else:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	_particles.append(p)


func _physics_process(delta: float) -> void:
	if _finished:
		_fade_t += delta
		_apply_fade(clampf(1.0 - _fade_t / 0.35, 0.0, 1.0))
		if _fade_t >= 0.4:
			queue_free()
		return
	elapsed += delta
	front = minf(front + speed * delta, radius)
	_process_targets()
	_update_visuals()
	if front >= radius - 0.0001:
		_finished = true
		_fade_t = 0.0


func _process_targets() -> void:
	var space := get_world_3d().direct_space_state
	for t: Node in get_tree().get_nodes_in_group("blast_targets"):
		if not is_instance_valid(t) or not t.is_inside_tree():
			continue
		var id := t.get_instance_id()
		if _hit.has(id):
			continue
		if t.has_method("blast_enabled") and not bool(t.call("blast_enabled")):
			continue
		if actors_only and not (t is Player or t is BotBase):
			_hit[id] = true
			continue
		var pos: Vector3 = t.call("blast_center")
		var dist := _origin.distance_to(pos)
		if dist > radius:
			_hit[id] = true
			continue
		if dist > front:
			continue
		_hit[id] = true
		# --- WAVE PARRY: an enemy shockwave reaching the player can be parried as a wave ---
		if (
			t is Player
			and team == 1
			and can_be_wave_parried
			and not _player_parried
			and (t as Player).wave_parry_check(_origin)
		):
			_player_parried = true
			_on_player_wave_parried(t as Player)
			continue
		var exclude: Array[RID] = []
		if t.has_method("blast_exclude_rids"):
			for r: Variant in t.call("blast_exclude_rids"):
				if r is RID:
					exclude.append(r)
		if _has_source_rid and not exclude.has(_source_rid):
			exclude.append(_source_rid)
		var los := 1.0
		if space != null and dist > 0.4:
			var q := PhysicsRayQueryParameters3D.create(_origin, pos, 1, exclude)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit.position
				if hp.distance_to(_origin) < dist - 0.2:
					los = 0.2
		var gy := ground_y if has_ground else -1.0e9
		var impulse := Blast.compute_impulse(
			_origin, pos, radius, power, gy, reflect_factor, reflect_range
		)
		var dmg := damage * Blast.damage_falloff(dist, radius) * (0.25 + 0.75 * los)
		var target_team := -2
		if t.has_method("blast_team"):
			target_team = int(t.call("blast_team"))
		if team >= 0 and target_team == team:
			dmg *= self_damage_mult
			impulse *= self_impulse_mult
		impulse *= los
		if impulse.length_squared() < 0.0001 and dmg < 0.5:
			continue
		(
			t
			. call(
				"apply_blast",
				{
					"origin": _origin,
					"impulse": impulse,
					"damage": dmg,
					"kind": kind,
					"source": source,
					"blast_radius": radius,
					"blast_power": power,
					"los": los,
					"wave_id": get_instance_id(),
					"player_credit": player_credit or _source_is_player,
				}
			)
		)


var _player_parried := false


## Pure maths for a Wave-Parry counterblast: power x1.4, radius x1.25, damage x0.6, friendly
## team 0, no self damage, full self impulse (wave-jump enabled), never parried again.
static func parry_return_cfg(src: Dictionary) -> Dictionary:
	var p := float(src.get("power", 20.0))
	var r := float(src.get("radius", 8.0))
	var d := float(src.get("damage", 0.0)) if src.has("damage") else 0.0
	return {
		"power": p * 1.4,
		"radius": r * 1.25,
		"damage": d * 0.6,
		"team": 0,
		"kind": "wave_parry",
		"self_damage_mult": 0.0,
		"self_impulse_mult": 1.0,
		"reflect_factor": 0.25,
		"fx_scale": 1.3,
		"speed": 92.0,
		"player_credit": true,
		"sound": "wave_parry",
		"sound_db": -1.0,
		"can_be_wave_parried": false,
		"parry_return": true,
	}


func _on_player_wave_parried(p: Player) -> void:
	var cfg := parry_return_cfg({"power": power, "radius": radius, "damage": damage})
	cfg["source"] = p
	Blast.detonate(get_tree(), p.global_position + Vector3(0.0, 0.7, 0.0), cfg)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_wave_parried"):
		gf.call("on_wave_parried", p.global_position, self)


func _update_visuals() -> void:
	var k := clampf(front / maxf(radius, 0.001), 0.0, 1.0)
	_shell.scale = Vector3.ONE * maxf(front, 0.05)
	_shell_mat.set_shader_parameter("hot", clampf(1.0 - elapsed * 1.9, 0.0, 1.0))
	_shell_mat.set_shader_parameter("intensity", pow(1.0 - k, 0.7))
	if _ring != null:
		_ring.scale = Vector3.ONE * maxf(front * 1.06, 0.3)
		_ring_mat.albedo_color.a = 0.55 * pow(1.0 - k, 0.8)
	if _light != null:
		_light.light_energy = _light_energy * exp(-elapsed * 7.0)


func _apply_fade(a: float) -> void:
	_shell_mat.set_shader_parameter("intensity", a * 0.0 if _finished else a)
	_shell.visible = false
	if _ring != null:
		_ring_mat.albedo_color.a *= a
	if _light != null:
		_light.light_energy = 0.0
