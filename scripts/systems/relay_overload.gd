class_name RelayOverload
extends Node3D
## Relay Overload (M2): a destroyed relay leaves a 4 m EMP ring for 1.5 s. Pressing INTERACT
## inside it (or destroying the relay with a Wave-Parry counterblast) overloads the relay:
## a 7 m pulsing zone for 10 s that slows bots by 35% and makes them take +25% damage.

const PICKUP_TIME := 1.5
const PICKUP_RADIUS := 4.0
const ZONE_TIME := 10.0
const ZONE_RADIUS := 7.0
const BOT_SLOW := 0.65
const BOT_DAMAGE_MULT := 1.25

var auto_activate := false
var credit := true
var active_zone := false
var radius := ZONE_RADIUS
var _pickup_t := PICKUP_TIME
var _zone_t := ZONE_TIME
var _t := 0.0
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D
var _started := false


static func damage_mult(in_zone: bool) -> float:
	return BOT_DAMAGE_MULT if in_zone else 1.0


static func slow_mult(in_zone: bool) -> float:
	return BOT_SLOW if in_zone else 1.0


func setup(pos: Vector3, auto_on: bool, player_credit: bool) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	auto_activate = auto_on
	credit = player_credit


func _ready() -> void:
	add_to_group("overload_pickups")
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 8
	_ring = MeshInstance3D.new()
	_ring.mesh = tm
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(1.0, 0.55, 0.18, 0.6)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.5, 0.15)
	_ring_mat.emission_energy_multiplier = 2.6
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.scale = Vector3(PICKUP_RADIUS, 0.35, PICKUP_RADIUS)
	_ring.position = Vector3(0.0, 0.12, 0.0)
	add_child(_ring)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.24)
	_light.light_energy = 2.2
	_light.omni_range = 11.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.6, 0.0)
	add_child(_light)
	_started = true
	if auto_activate:
		_activate()


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _process(delta: float) -> void:
	_t += delta
	if not active_zone:
		_pickup_t -= delta
		radius = PICKUP_RADIUS
		var pulse := 0.5 + 0.5 * sin(_t * 9.0)
		_ring_mat.albedo_color = Color(1.0, 0.55, 0.18, 0.35 + 0.45 * pulse)
		_ring_mat.emission_energy_multiplier = 1.6 + 1.6 * pulse
		var p := _player()
		if p != null and p.alive:
			var d := (
				Vector2(
					p.global_position.x - global_position.x, p.global_position.z - global_position.z
				)
				. length()
			)
			if d <= PICKUP_RADIUS and Input.is_action_just_pressed("interact"):
				_activate()
				return
		if _pickup_t <= 0.0:
			queue_free()
		return
	_zone_t -= delta
	radius = ZONE_RADIUS
	var pulse2 := 0.5 + 0.5 * sin(_t * 5.2)
	var k := clampf(_zone_t / 1.2, 0.0, 1.0)
	_ring.scale = Vector3(
		ZONE_RADIUS * (0.96 + 0.04 * pulse2), 0.4, ZONE_RADIUS * (0.96 + 0.04 * pulse2)
	)
	_ring_mat.albedo_color = Color(0.35, 0.92, 1.0, (0.45 + 0.35 * pulse2) * k)
	_ring_mat.emission = Color(0.35, 0.9, 1.0)
	_ring_mat.emission_energy_multiplier = 2.0 + 1.8 * pulse2
	_light.light_color = Color(0.4, 0.88, 1.0)
	_light.light_energy = (2.2 + 0.8 * pulse2) * k
	if _zone_t <= 0.0:
		active_zone = false
		remove_from_group("overload_zones")
		queue_free()


func _activate() -> void:
	if active_zone:
		return
	active_zone = true
	_pickup_t = 0.0
	_zone_t = ZONE_TIME
	radius = ZONE_RADIUS
	add_to_group("overload_zones")
	_ring_mat.albedo_color = Color(0.35, 0.92, 1.0, 0.75)
	_light.light_color = Color(0.4, 0.88, 1.0)
	Audio.play_sfx_3d("res://assets/audio/sfx/relay_overload.wav", global_position, 0.0, 1.0, 60.0)
	(
		Fx
		. burst(
			get_tree(),
			global_position + Vector3(0.0, 0.6, 0.0),
			{
				"amount": 26,
				"lifetime": 0.65,
				"explosiveness": 0.9,
				"direction": Vector3.UP,
				"spread": 180.0,
				"vel_min": 3.0,
				"vel_max": 11.0,
				"gravity": Vector3(0, -3, 0),
				"scale_min": 0.1,
				"scale_max": 0.32,
				"tex": "spark.png",
				"color": Color(0.4, 0.9, 1.0, 0.9),
				"additive": true,
			}
		)
	)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_relay_overloaded"):
		gf.call("on_relay_overloaded", global_position, credit)
