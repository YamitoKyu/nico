extends CharacterBody3D
## Third-person character controller.
## WASD/arrows walk, hold Shift to run (keep running ~1 s to sprint), Space jumps,
## hold Ctrl or toggle C to crouch, mouse wheel zooms in/out, right-mouse drag orbits camera.
## anime_girl_animator.gd reads velocity, is_on_floor() and is_crouching to pick the
## Quaternius Idle / Walk / Run / Sprint / Jump / Crouch clips.

const WALK_SPEED := 2.6
const RUN_SPEED := 4.8
const SPRINT_SPEED := 6.5
const CROUCH_SPEED := 1.0
const SPRINT_AFTER_SECONDS := 1.0   # continuous Shift-running before the sprint kicks in
const SPEED_RAMP := 9.0             # m/s^2 for changing the top speed (walk -> run -> sprint)
const ACCELERATION := 32.0
const FRICTION := 40.0
const JUMP_VELOCITY := 6.0
const FALL_LIMIT := -10.0

# Collision capsule while crouching (standing: 1.6 m tall, radius 0.3, see the scene).
const CROUCH_HEIGHT := 1.1
const CROUCH_CAMERA_DROP := 0.3

# Metric scale (1 unit = 1 m, see metric_scale.gd): the player origin is the capsule centre,
# 0.8 m above the feet, so 0.42 here is the 1.22 m chest / shoulder height.
const CAM_TARGET := Vector3(0.0, 0.42, 0.0)
const MIN_ZOOM_DIST := 0.85
const MAX_ZOOM_DIST := 6.5
const ZOOM_STEP := 0.45
const ZOOM_SMOOTH := 12.0
const ORBIT_SENSITIVITY := 0.0045   # rad/px at 100 % (Optionen -> Mausgeschwindigkeit)
const MIN_PITCH := -1.15
const MAX_PITCH := 0.35
const FP_EYE_TARGET := Vector3(0.0, 0.66, 0.0)
const FP_CROUCH_DROP := 0.45
const FP_MIN_PITCH := -1.35
const FP_MAX_PITCH := 1.35
const FP_LOOK_SENSITIVITY := 0.0012  # rad/px at 100 % (was 0.003, too fast)

const GameSettings := preload("res://scripts/game_settings.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")

@onready var _visual: Node3D = $Visual
@onready var _camera: Camera3D = $Camera3D
@onready var _collision: CollisionShape3D = get_node_or_null("CollisionShape3D")

## True while crouched (read by anime_girl_animator.gd).
var is_crouching := false
## True while Shift-running / sprinting (informational).
var is_running := false
## True while in first-person perspective (toggle with V).
var is_first_person := false

var _spawn := Vector3.ZERO
var _space_was_down := false
var _cam_dist := 2.4
var _cam_target_dist := 2.4
var _cam_yaw := 0.42
var _cam_pitch := -0.43
var _orbiting := false
var _shape: CapsuleShape3D
var _stand_height := 1.6
var _collision_base_y := 0.0
var _crouch_toggle := false
var _c_was_down := false
var _run_time := 0.0
var _speed_cap := WALK_SPEED
var _cam_focus := CAM_TARGET


func _ready() -> void:
	_spawn = global_position
	var pause_menu := PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.player = self
	add_child(pause_menu)
	if _collision != null and _collision.shape is CapsuleShape3D:
		_shape = (_collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_collision.shape = _shape
		_stand_height = _shape.height
		_collision_base_y = _collision.position.y
	if _camera:
		var offset := _camera.position - CAM_TARGET
		_cam_dist = clamp(offset.length(), MIN_ZOOM_DIST, MAX_ZOOM_DIST)
		_cam_target_dist = _cam_dist
		_cam_yaw = atan2(offset.x, offset.z)
		var horiz := Vector2(offset.x, offset.z).length()
		_cam_pitch = clamp(-atan2(offset.y, max(horiz, 0.001)), MIN_PITCH, MAX_PITCH)
		_apply_camera_transform()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_V:
			_set_first_person(not is_first_person)
			return
	if is_first_person:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_cam_yaw -= event.relative.x * FP_LOOK_SENSITIVITY * GameSettings.get_mouse_sensitivity()
			_cam_pitch = clamp(_cam_pitch - event.relative.y * FP_LOOK_SENSITIVITY * GameSettings.get_mouse_sensitivity(), FP_MIN_PITCH, FP_MAX_PITCH)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_target_dist = clamp(_cam_target_dist - ZOOM_STEP, MIN_ZOOM_DIST, MAX_ZOOM_DIST)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_target_dist = clamp(_cam_target_dist + ZOOM_STEP, MIN_ZOOM_DIST, MAX_ZOOM_DIST)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = true
	elif event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_orbiting = false
	elif event is InputEventMouseMotion and _orbiting:
		_cam_yaw -= event.relative.x * ORBIT_SENSITIVITY * GameSettings.get_mouse_sensitivity()
		_cam_pitch = clamp(_cam_pitch - event.relative.y * ORBIT_SENSITIVITY * GameSettings.get_mouse_sensitivity(), MIN_PITCH, MAX_PITCH)


func _set_first_person(on: bool) -> void:
	is_first_person = on
	_orbiting = false
	if _visual:
		_visual.visible = not on
	if _camera:
		_camera.set_meta("first_person", on)
	if on:
		_cam_pitch = clamp(_cam_pitch, FP_MIN_PITCH, FP_MAX_PITCH)
		_cam_focus = FP_EYE_TARGET - Vector3(0.0, FP_CROUCH_DROP if is_crouching else 0.0, 0.0)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_cam_pitch = clamp(_cam_pitch, MIN_PITCH, MAX_PITCH)
		_cam_focus = CAM_TARGET - Vector3(0.0, CROUCH_CAMERA_DROP if is_crouching else 0.0, 0.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _camera:
		_apply_camera_transform()


func _process(delta: float) -> void:
	if not _camera:
		return
	if is_first_person:
		var eye := FP_EYE_TARGET - Vector3(0.0, FP_CROUCH_DROP if is_crouching else 0.0, 0.0)
		_cam_focus = _cam_focus.lerp(eye, clamp(10.0 * delta, 0.0, 1.0))
	else:
		_cam_dist = lerpf(_cam_dist, _cam_target_dist, clamp(ZOOM_SMOOTH * delta, 0.0, 1.0))
		var focus := CAM_TARGET - Vector3(0.0, CROUCH_CAMERA_DROP if is_crouching else 0.0, 0.0)
		_cam_focus = _cam_focus.lerp(focus, clamp(8.0 * delta, 0.0, 1.0))
	_apply_camera_transform()


func _apply_camera_transform() -> void:
	if is_first_person:
		_camera.position = _cam_focus
		_camera.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
		_camera.set_meta("desired_local", _camera.position)
		return
	var cos_p := cos(_cam_pitch)
	var offset := Vector3(
		sin(_cam_yaw) * cos_p,
		-sin(_cam_pitch),
		cos(_cam_yaw) * cos_p
	) * _cam_dist
	_camera.position = _cam_focus + offset
	_camera.set_meta("desired_local", _camera.position)
	_camera.look_at(global_position + _cam_focus, Vector3.UP)


func _physics_process(delta: float) -> void:
	if global_position.y < FALL_LIMIT:
		_respawn()

	if not is_on_floor():
		velocity += get_gravity() * delta

	var jump := _jump_pressed()
	var wish := _wish_direction()
	_update_crouch()
	if jump and is_on_floor():
		if is_crouching and _crouch_toggle and not _crouch_held():
			# Space while toggled-crouching stands up and jumps (if there is headroom).
			if _can_stand():
				_crouch_toggle = false
				_set_crouch(false)
		if not is_crouching:
			velocity.y = JUMP_VELOCITY

	# Top speed: walk by default, Shift immediately hits full sprint speed.
	var shift := _run_held() and not is_crouching
	is_running = shift
	var cap := WALK_SPEED
	if is_crouching:
		cap = CROUCH_SPEED
	elif shift:
		cap = SPRINT_SPEED
	_speed_cap = cap

	var target := wish * _speed_cap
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


func _run_held() -> bool:
	return (InputMap.has_action("sprint") and Input.is_action_pressed("sprint")) or _down(KEY_SHIFT)


func _crouch_held() -> bool:
	return (InputMap.has_action("crouch") and Input.is_action_pressed("crouch")) or _down(KEY_CTRL)


## Hold Ctrl or toggle C. Standing back up only happens when nothing is above the head.
## The state only changes on the floor so a jump keeps its pose.
func _update_crouch() -> void:
	var c_down := _down(KEY_C)
	if c_down and not _c_was_down:
		_crouch_toggle = not _crouch_toggle
	_c_was_down = c_down
	if not is_on_floor():
		return
	var want := _crouch_toggle or _crouch_held()
	if want and not is_crouching:
		_set_crouch(true)
	elif not want and is_crouching and _can_stand():
		_set_crouch(false)


func _set_crouch(on: bool) -> void:
	is_crouching = on
	if _shape == null or _collision == null:
		return
	var height := CROUCH_HEIGHT if on else _stand_height
	_shape.height = height
	# Keep the feet where they are: the capsule bottom stays at the standing bottom.
	_collision.position.y = _collision_base_y - (_stand_height - height) * 0.5


func _can_stand() -> bool:
	if _shape == null or _collision == null:
		return true
	var probe := CapsuleShape3D.new()
	probe.radius = maxf(_shape.radius - 0.03, 0.05)
	probe.height = _stand_height - 0.12   # clears the floor by 6 cm at the bottom, same top margin
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, _collision_base_y, 0.0))
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _jump_pressed() -> bool:
	var from_action := InputMap.has_action("jump") and Input.is_action_just_pressed("jump")
	var space_down := _down(KEY_SPACE)
	var from_key := space_down and not _space_was_down
	_space_was_down = space_down
	return from_action or from_key


func _respawn() -> void:
	velocity = Vector3.ZERO
	_crouch_toggle = false
	_set_crouch(false)
	global_position = _spawn
	_visual.rotation = Vector3.ZERO
	force_update_transform()
