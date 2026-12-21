extends CharacterBody3D
## Third-person bean. WASD or arrows move, Space jumps, and falling respawns on the platform.

const MOVE_SPEED := 6.0
const ACCELERATION := 32.0
const FRICTION := 40.0
const JUMP_VELOCITY := 6.0
const FALL_LIMIT := -10.0

@onready var _visual: Node3D = $Visual
@onready var _camera: Camera3D = $Camera3D

var _spawn := Vector3.ZERO
var _space_was_down := false


func _ready() -> void:
	_spawn = global_position


func _physics_process(delta: float) -> void:
	if global_position.y < FALL_LIMIT:
		_respawn()

	if not is_on_floor():
		velocity += get_gravity() * delta

	var jump := _jump_pressed()
	if jump and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var wish := _wish_direction()
	var target := wish * MOVE_SPEED
	var rate := FRICTION if wish.length_squared() < 0.0001 else ACCELERATION
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)

	if wish.length_squared() > 0.0001:
		_visual.look_at(_visual.global_position + wish, Vector3.UP)

	move_and_slide()


func _wish_direction() -> Vector3:
	var input := Vector2.ZERO
	if _has_move_actions():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length_squared() < 0.0001:
		input = _fallback_axes()

	var cam_basis := _camera.global_transform.basis
	var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z)
	var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z)
	if forward.length_squared() < 0.0001:
		forward = Vector3(0.0, 0.0, -1.0)
	else:
		forward = forward.normalized()
	if right.length_squared() < 0.0001:
		right = Vector3(1.0, 0.0, 0.0)
	else:
		right = right.normalized()

	# get_vector and the key fallback both treat -Y as forward.
	var direction := right * input.x + forward * (-input.y)
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	return direction


func _has_move_actions() -> bool:
	return (
		InputMap.has_action("move_left")
		and InputMap.has_action("move_right")
		and InputMap.has_action("move_forward")
		and InputMap.has_action("move_back")
	)


func _fallback_axes() -> Vector2:
	var x := 0.0
	var y := 0.0
	if _down(KEY_A) or _down(KEY_LEFT):
		x -= 1.0
	if _down(KEY_D) or _down(KEY_RIGHT):
		x += 1.0
	if _down(KEY_W) or _down(KEY_UP):
		y -= 1.0
	if _down(KEY_S) or _down(KEY_DOWN):
		y += 1.0
	return Vector2(x, y)


func _down(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)


func _jump_pressed() -> bool:
	var from_action := InputMap.has_action("jump") and Input.is_action_just_pressed("jump")
	var space_down := _down(KEY_SPACE)
	var from_key := space_down and not _space_was_down
	_space_was_down = space_down
	return from_action or from_key


func _respawn() -> void:
	velocity = Vector3.ZERO
	global_position = _spawn
	_visual.rotation = Vector3.ZERO
	force_update_transform()
