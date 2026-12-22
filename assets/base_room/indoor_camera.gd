extends Camera3D
## Keeps the fixed third-person boom inside the bunker.
##
## The player script reads this camera's basis for movement and expects a direct
## child named Camera3D, so the boom stays parented here and only its position
## is pulled in when a wall or prop blocks the rest pose.

@export var focus_local := Vector3(0.0, 0.42, 0.0)
@export var probe_radius := 0.18
@export var clearance := 0.05
@export var min_distance := 0.62

var _rest_local := Vector3.ZERO
var _probe: SphereShape3D


func _ready() -> void:
	_rest_local = position
	_probe = SphereShape3D.new()
	_probe.radius = probe_radius


func _physics_process(_delta: float) -> void:
	if bool(get_meta("first_person", false)):
		return
	var body := get_parent() as Node3D
	if body == null or not is_inside_tree():
		return
	var world := body.get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	if space == null:
		return

	var focus := body.global_transform * focus_local
	var desired: Vector3 = get_meta("desired_local", _rest_local)
	var rest := body.global_transform * desired
	var travel := rest - focus
	var distance := travel.length()
	if distance < 0.001:
		return

	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe
	params.transform = Transform3D(Basis.IDENTITY, focus)
	params.motion = travel
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var excluded: Array[RID] = [body.get_rid()]
	params.exclude = excluded

	var safe := 1.0
	var fractions: Variant = space.cast_motion(params)
	var kind := typeof(fractions)
	if kind == TYPE_VECTOR2:
		safe = (fractions as Vector2).x
	elif kind == TYPE_PACKED_FLOAT32_ARRAY:
		safe = (fractions as PackedFloat32Array)[0]
	elif kind == TYPE_PACKED_FLOAT64_ARRAY:
		safe = (fractions as PackedFloat64Array)[0]
	elif kind == TYPE_ARRAY and not (fractions as Array).is_empty():
		safe = float((fractions as Array)[0])
	safe = clampf(safe, 0.0, 1.0)

	var limit := distance * safe
	var allowed := limit
	if safe < 0.999:
		allowed = maxf(0.0, limit - clearance)
	if allowed < min_distance and min_distance <= limit:
		allowed = min_distance

	global_position = focus + (travel / distance) * allowed
