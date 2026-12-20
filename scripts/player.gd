extends CharacterBody3D
## Minimal starter controller: screen-relative WASD movement, jump, sprint.
## Swap this out (or extend it) when the real player controller is designed.

@export var walk_speed := 5.0
@export var sprint_speed := 8.0
@export var jump_velocity := 5.5
@export var acceleration := 40.0
@export var turn_speed := 12.0

var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

@onready var _visual: Node3D = get_node_or_null("Visual")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# Input.get_vector: x = right - left, y = back - forward, so y == -1 is "forward" (-Z).
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0.0, input.y)
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var target := direction * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	move_and_slide()

	if _visual != null and direction.length_squared() > 0.01:
		var target_yaw := atan2(direction.x, direction.z)
		_visual.rotation.y = lerp_angle(
			_visual.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0)
		)


## State snapshot for playtest checks (`{"type": "call", "method": "get_state"}`).
func get_state() -> Dictionary:
	return {
		"position": position.snapped(Vector3.ONE * 0.001),
		"velocity": velocity.snapped(Vector3.ONE * 0.001),
		"on_floor": is_on_floor(),
	}
