extends Node
## Headless smoke test for scenes/base_room.tscn.
##
## Freed immediately during normal play. Run with:
##   BASE_ROOM_CHECK=1 godot --headless --path . res://scenes/base_room.tscn

var _frames := 0
var _phase := 0
var _player: CharacterBody3D
var _camera: Camera3D


func _ready() -> void:
	if OS.get_environment("BASE_ROOM_CHECK") != "1":
		queue_free()


func _physics_process(_delta: float) -> void:
	if OS.get_environment("BASE_ROOM_CHECK") != "1":
		return
	_frames += 1
	if _player == null:
		_player = get_parent().get_node("Player") as CharacterBody3D
		_camera = _player.get_node("Camera3D") as Camera3D

	if _phase == 0:
		if _frames < 20:
			return
		var problem := _static_checks()
		if problem != "":
			_fail(problem)
			return
		if not _camera_inside():
			_fail("spawn camera is outside the room at %s" % _camera.global_position)
			return
		if _player.global_position.y < 0.7 or _player.global_position.y > 1.2:
			_fail("player did not settle on the floor at %s" % _player.global_position)
			return
		_phase = 1
		_frames = 0
		_player.global_position = Vector3(0.2, 1.2, -6.4)
		_player.velocity = Vector3.ZERO
		return

	if _phase == 1:
		if _frames < 25:
			return
		if not _camera_inside():
			_fail("south-wall camera left the room at %s" % _camera.global_position)
			return
		_phase = 2
		_frames = 0
		_player.global_position = Vector3(-6.4, 1.2, 0.35)
		_player.velocity = Vector3.ZERO
		return

	if _phase == 2:
		if _frames < 25:
			return
		if not _camera_inside():
			_fail("west-wall camera left the room at %s" % _camera.global_position)
			return
		_phase = 3
		_frames = 0
		_player.global_position = Vector3(6.25, 1.2, -1.1)
		_player.velocity = Vector3.ZERO
		return

	if _phase == 3:
		if _frames < 25:
			return
		if not _camera_inside():
			_fail("east-wall camera left the room at %s" % _camera.global_position)
			return
		_phase = 4
		_frames = 0
		_player.global_position = Vector3(-1.7, 1.05, 2.3)
		_player.velocity = Vector3.ZERO
		return

	if _phase == 4:
		if _frames < 25:
			return
		if not _camera_inside():
			_fail("bench-side camera left the room at %s" % _camera.global_position)
			return
		if _inside_bench(_camera.global_position):
			_fail("camera is inside the workbench at %s" % _camera.global_position)
			return
		var forward := -_camera.global_basis.z
		if forward.z < 0.55:
			_fail("camera is not looking into the room (forward %s)" % forward)
			return
		print("BASE_ROOM_OK cam=", _camera.global_position, " look=", forward)
		get_tree().quit(0)


func _static_checks() -> String:
	var room := get_parent()
	var env_node := room.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		return "missing WorldEnvironment"
	var env := env_node.environment
	if not env.fog_enabled:
		return "fog is off"
	if env.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
		return "ambient light is not a color"
	if env.background_mode != Environment.BG_COLOR:
		return "background is not a flat color"

	var spot := room.get_node_or_null("Lights/BenchSpot") as SpotLight3D
	var omni := room.get_node_or_null("Lights/BenchOmni") as OmniLight3D
	var warn := room.get_node_or_null("DungeonEntrance/WarningLamp/Glow") as OmniLight3D
	if spot == null or not spot.shadow_enabled:
		return "bench spot missing shadows"
	if omni == null or not omni.shadow_enabled:
		return "bench omni missing shadows"
	if warn == null or warn.light_color.r < 0.8:
		return "warning light missing"
	if spot.global_basis.z.y < 0.9:
		return "bench spot is not aimed downward (%s)" % spot.global_basis.z

	if _player == null or _camera == null:
		return "player or camera missing"
	var script := _player.get_script() as Script
	if script == null or not str(script.resource_path).ends_with("player.gd"):
		return "player is not using scripts/player.gd"
	if _player.get_node_or_null("Visual") == null:
		return "player visual missing"
	if _player.get_node_or_null("CollisionShape3D") == null:
		return "player collision missing"
	if not _camera.current:
		return "camera is not current"

	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return "no physics space"
	if not _ray_down(space, Vector3(1.4, 2.2, -1.0)):
		return "floor ray missed"
	if not _ray_down(space, Vector3(-1.7, 2.0, 1.05)):
		return "bench blocked the floor or floor is missing under the bench"
	var door_hit := _ray(space, Vector3(0.0, 1.4, 4.5), Vector3(0.0, 1.4, 7.4))
	if door_hit.is_empty():
		return "dungeon door does not block the north wall"
	var door_z := float((door_hit.position as Vector3).z)
	if door_z > 6.95:
		return "door ray hit the wall instead of the door (z=%s)" % door_z
	var ceil_hit := _ray(space, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 7.0, 0.0))
	if ceil_hit.is_empty() or float((ceil_hit.position as Vector3).y) > 5.85:
		return "ceiling collision missing or too high"
	return ""


func _ray_down(space: PhysicsDirectSpaceState3D, from: Vector3) -> bool:
	return not _ray(space, from, from + Vector3(0.0, -4.0, 0.0)).is_empty()


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	return space.intersect_ray(query)


func _inside_bench(p: Vector3) -> bool:
	return p.x > -3.05 and p.x < -0.4 and p.y < 1.25 and p.z > 0.28 and p.z < 1.78


func _camera_inside() -> bool:
	var p := _camera.global_position
	# Interior faces sit at 7.0. Keep the camera origin inside that shell.
	return absf(p.x) < 6.92 and absf(p.z) < 6.92 and p.y > 0.35 and p.y < 5.35


func _fail(message: String) -> void:
	push_error(message)
	print("BASE_ROOM_FAIL ", message)
	get_tree().quit(1)
