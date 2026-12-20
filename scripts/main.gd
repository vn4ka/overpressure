extends Node3D
## Starter demo scene: ground, sun, crates imported from Blender, simple player + follow camera.
## Replace with the real game scene once the design is set; keep Dev.playtest hooks working.

const EXTRA_CRATES := [
	{"pos": Vector3(-3.5, 0.0, -1.0), "yaw": 25.0, "scale": 1.0},
	{"pos": Vector3(-2.0, 0.0, -5.0), "yaw": -15.0, "scale": 1.4},
	{"pos": Vector3(4.5, 0.0, 2.5), "yaw": 40.0, "scale": 0.8},
	{"pos": Vector3(0.5, 0.0, -6.5), "yaw": 10.0, "scale": 1.8},
]

@onready var _player: CharacterBody3D = $Player
@onready var _crate: Node3D = $Props/Crate
@onready var _props: Node3D = $Props


func _ready() -> void:
	_spawn_extra_crates()


func _spawn_extra_crates() -> void:
	if _crate == null:
		return
	for spec: Dictionary in EXTRA_CRATES:
		var s := float(spec.scale)
		var pos: Vector3 = spec.pos
		var crate: Node3D = _crate.duplicate()
		crate.position = pos
		crate.rotation_degrees.y = float(spec.yaw)
		crate.scale = Vector3.ONE * s
		_props.add_child(crate)
		# Crates are 1 m cubes with their origin at the bottom center.
		_add_box_collider("CrateBody", pos + Vector3(0.0, 0.5 * s, 0.0), Vector3.ONE * s)
	# Make the source crate solid too.
	_add_box_collider("CrateBody", _crate.position + Vector3(0.0, 0.5, 0.0), Vector3.ONE)


func _add_box_collider(body_name: String, body_pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = body_pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_props.add_child(body)


func _process(_delta: float) -> void:
	if _player != null:
		var p := _player.position
		Dev.set_overlay_info("player  x %.2f  y %.2f  z %.2f" % [p.x, p.y, p.z])
