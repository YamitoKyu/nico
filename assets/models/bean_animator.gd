extends Node3D
## Idle breathing and a bouncy walk for the bean visual.
##
## The scene origin matches CapsuleShape3D (radius 0.42, height 1.6):
## feet rest near y = -0.8 and the crown near y = 0.8, facing -Z.
## Parent it to a CharacterBody3D (or drop it in as Player/Visual) and the
## walk reads that body's horizontal velocity. With no body nearby, it idles.
## Turn on preview_walk to alternate idle and walk in a showcase.

@export var preview_walk := false
@export var breath_speed := 1.65
@export var breath_amount := 0.032
@export var bob_height := 0.062
@export var stride_rate := 9.2
@export var arm_swing := 0.72
@export var foot_swing := 0.58

@onready var _rig: Node3D = $Rig
@onready var _body: Node3D = $Rig/Body
@onready var _eye_l: Node3D = $Rig/Body/Eyes/EyeL
@onready var _eye_r: Node3D = $Rig/Body/Eyes/EyeR
@onready var _pupil_l: Node3D = $Rig/Body/Eyes/EyeL/Pupil
@onready var _pupil_r: Node3D = $Rig/Body/Eyes/EyeR/Pupil
@onready var _sprout: Node3D = $Rig/Body/Sprout
@onready var _arm_l: Node3D = $Rig/ArmL
@onready var _arm_r: Node3D = $Rig/ArmR
@onready var _leg_l: Node3D = $Rig/LegL
@onready var _leg_r: Node3D = $Rig/LegR

var _time := 0.0
var _stride := 0.0
var _smoothed := 0.0
var _body_y := 0.0
var _arm_l_y := 0.0
var _arm_r_y := 0.0
var _arm_l_x := 0.0
var _arm_r_x := 0.0
var _leg_l_x := 0.0
var _leg_r_x := 0.0
var _pupil_l_pos := Vector3.ZERO
var _pupil_r_pos := Vector3.ZERO


func _ready() -> void:
	_body_y = _body.position.y
	_arm_l_y = _arm_l.position.y
	_arm_r_y = _arm_r.position.y
	_arm_l_x = _arm_l.rotation.x
	_arm_r_x = _arm_r.rotation.x
	_leg_l_x = _leg_l.rotation.x
	_leg_r_x = _leg_r.rotation.x
	_pupil_l_pos = _pupil_l.position
	_pupil_r_pos = _pupil_r.position


func _process(delta: float) -> void:
	_time += delta
	var speed := _horizontal_speed()
	if speed < 0.08:
		speed = _preview_speed()
	_smoothed = lerpf(_smoothed, speed, 1.0 - exp(-7.0 * delta))
	var blend := clampf((_smoothed - 0.1) / 2.0, 0.0, 1.0)
	if blend > 0.001:
		var rate := stride_rate * clampf(_smoothed / 4.2, 0.7, 1.4)
		_stride += delta * rate

	var breath := sin(_time * breath_speed)
	var hop := absf(sin(_stride))
	var swing := sin(_stride)
	var idle := 1.0 - blend

	# Squash on the step, stretch over the hop, and a slow breath while standing.
	var sy := 1.0 + breath * breath_amount * idle
	sy += hop * 0.05 * blend
	sy -= (1.0 - hop) * 0.065 * blend
	var sx := 1.0 - (sy - 1.0) * 0.62
	_body.scale = Vector3(sx, sy, sx)
	_body.position.y = _body_y - (1.0 - sy) * 0.5

	_rig.position.y = hop * bob_height * blend + sin(_time * breath_speed) * 0.012 * idle
	_rig.rotation = Vector3(
		-0.06 * blend + sin(_time * breath_speed * 0.5) * 0.014 * idle,
		0.0,
		swing * 0.06 * blend + sin(_time * 0.8) * 0.016 * idle
	)

	var shoulder := _body.position.y - _body_y
	_arm_l.position.y = _arm_l_y + shoulder
	_arm_r.position.y = _arm_r_y + shoulder
	_arm_l.rotation.x = _arm_l_x - swing * arm_swing * blend
	_arm_r.rotation.x = _arm_r_x + swing * arm_swing * blend
	_leg_l.rotation.x = _leg_l_x + swing * foot_swing * blend
	_leg_r.rotation.x = _leg_r_x - swing * foot_swing * blend

	_sprout.rotation = Vector3(
		cos(_time * 1.5) * 0.05,
		0.0,
		sin(_time * 2.2) * 0.11 + swing * 0.14 * blend
	)

	var blink := _blink_scale()
	_eye_l.scale.y = blink
	_eye_r.scale.y = blink

	var look := Vector3(
		sin(_time * 0.43) * 0.013,
		sin(_time * 0.61 + 1.2) * 0.008,
		0.0
	)
	if blend > 0.4:
		look.x *= 0.3
		look.y -= 0.007
	_pupil_l.position = _pupil_l_pos + look
	_pupil_r.position = _pupil_r_pos + look


func _horizontal_speed() -> float:
	var node: Node = get_parent()
	while node != null:
		if node is CharacterBody3D:
			var velocity := (node as CharacterBody3D).velocity
			return Vector2(velocity.x, velocity.z).length()
		node = node.get_parent()
	return 0.0


func _preview_speed() -> float:
	if not preview_walk:
		return 0.0
	# Idle, then a short run-in-place, so a showcase shows both moods.
	var phase := fposmod(_time, 7.2)
	if phase < 3.3:
		return 0.0
	return 3.6 * clampf((phase - 3.3) / 0.28, 0.0, 1.0)


func _blink_scale() -> float:
	var cycle := fposmod(_time + 0.4, 3.7)
	var dip := _blink_dip(cycle, 0.04, 0.11)
	if fposmod(_time, 14.8) < 3.7:
		dip = maxf(dip, _blink_dip(cycle, 0.26, 0.09))
	return 1.0 - dip * 0.9


func _blink_dip(cycle: float, start: float, width: float) -> float:
	if cycle < start or cycle > start + width:
		return 0.0
	return sin((cycle - start) / width * PI)
