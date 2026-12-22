extends Node3D
## Animation driver for the VRoid Studio character (VRM 0.x exported as a plain .glb,
## 52 J_Bip_* humanoid bones + J_Sec_* hair / coat / bust bones).
##
## Primary mode: Quaternius "Universal Animation Library" (CC0, Godot Standard). The
## clips are retargeted onto the VRoid skeleton at load time by
## res://assets/animations/quaternius_retargeter.gd (no editor clicks needed) and played
## through an AnimationPlayer with 0.1-0.25 s crossfades:
##   Idle, Walk, Run (Jog_Fwd), Sprint, Jump_Start -> Jump (loop) -> Jump_Land,
##   Crouch_Idle, Crouch_Walk (Crouch_Fwd).
## The state is derived from the CharacterBody3D parent (velocity, is_on_floor(), and the
## "is_crouching" property that scripts/player.gd exposes). Hair, coat tails and bust
## bones are not part of the library; they keep the procedural secondary motion below.
##
## Fallback mode: if the library cannot be loaded (file missing, import failed) the old
## procedural idle / walk / run (sine cycles) takes over, so the character never freezes
## in a T-pose. The model is still the same VRoid rig: all J_Bip_* rest rotations are
## identity, the rest pose is a T-pose and the model faces -Z.
##
## Axis notes for the procedural fallback:
##  - rotating about X by a positive angle swings a downward limb forward (-Z)
##  - rotating about Z by a positive angle lowers the left arm, negative the right

const Retargeter := preload("res://assets/animations/quaternius_retargeter.gd")
const LIBRARY_PATH := "res://assets/animations/quaternius/AnimationLibrary_Godot_Standard.gltf"

## Seconds off the floor before the character counts as airborne (steps, slopes).
const AIR_GRACE := 0.10
## Jump_Start: skip the wind-up crouch (the physics jump is instant) and hand over
## to the looping Jump pose after this many seconds of clip time.
const JUMP_START_OFFSET := 0.06
const JUMP_START_MAX := 0.55
## Jump_Land: clip time where the landing crouch is over (recovered to standing).
const LAND_DONE_AT := 0.80
## Approximate ground speed (m/s, scene scale) each locomotion clip covers at 1x
## playback; the playback speed follows the real speed to limit foot sliding.
const NATURAL_SPEED := {&"Walk": 0.95, &"Run": 4.8, &"Sprint": 5.6, &"Crouch_Walk": 0.6}
## Where in its cycle each locomotion clip has the left foot crossing the right one,
## so Walk <-> Run <-> Sprint switches keep the legs in phase.
const GAIT_PHASE := {&"Walk": 0.27, &"Run": 0.14, &"Sprint": 0.15, &"Crouch_Walk": 0.26}

@export var walk_threshold := 0.3
@export var run_threshold := 4.2
## Shoulder angle: 0 = T-pose, 90 = arms straight down.
@export_range(40.0, 90.0) var arm_down_deg := 70.0
@export var upgrade_materials := true

const SIDES := ["L", "R"]
const SPINE_KEYS := ["C_Hips", "C_Spine", "C_Chest", "C_UpperChest", "C_Neck", "C_Head"]
const FINGERS := ["Index", "Middle", "Ring", "Little"]

var _skeleton: Skeleton3D
var _bone := {}        # short key ("L_UpperArm") -> bone index
var _rest_q := {}      # bone index -> rest rotation
var _rest_p := {}      # bone index -> rest position
var _secondary := []   # [{ "idx": int, "phase": float, "kind": String, "side": String }]

var _time := 0.0
var _phase := 0.0
var _walk_amt := 0.0
var _run_amt := 0.0
var _speed := 0.0

var _material_cache := {}

# Quaternius clip playback
var _anim: AnimationPlayer
var _clips_ok := false
var _body: CharacterBody3D
var _state := &""
var _air_time := 0.0
var _air_total := 0.0
var _was_airborne := false
var _land_t := -1.0
var _moving := false
var _running := false
var _sprinting := false


func _ready() -> void:
	_skeleton = _find_skeleton(self)
	if upgrade_materials:
		_upgrade_materials(self)
	if _skeleton == null:
		push_warning("anime_girl_animator: no Skeleton3D found in the VRoid model.")
		return
	_body = _find_body()
	_map_bones()
	_clips_ok = _setup_quaternius()
	if not _clips_ok:
		print("[AnimeGirl/Quaternius] FALLBACK: using the procedural idle / walk / run.")
		_apply_pose(0.0)


func _process(delta: float) -> void:
	if _skeleton == null:
		return
	_speed = _horizontal_speed()
	var want_walk := 0.0
	var want_run := 0.0
	if _speed >= run_threshold:
		want_run = 1.0
	elif _speed >= walk_threshold:
		want_walk = 1.0
	_walk_amt = move_toward(_walk_amt, want_walk, delta * 5.0)
	_run_amt = move_toward(_run_amt, want_run, delta * 4.0)
	_time += delta
	var moving := maxf(_walk_amt, _run_amt)
	var cycles_per_second := lerpf(1.5, 2.4, _run_amt)
	_phase = fmod(_phase + delta * TAU * cycles_per_second * moving, TAU)
	if _clips_ok:
		_update_clips(delta)
		_apply_secondary(moving, sin(_phase))
	else:
		_apply_pose(delta)


# ---------------------------------------------------------------- Quaternius clips

func _setup_quaternius() -> bool:
	var result: Dictionary = Retargeter.build(_skeleton, str(get_path_to(_skeleton)), LIBRARY_PATH)
	print(result["log"])
	var library = result["library"]
	if library == null or not (result["loaded"] as Array).has("Idle"):
		return false
	_anim = AnimationPlayer.new()
	_anim.name = "QuaterniusPlayer"
	add_child(_anim)
	_anim.root_node = NodePath("..")
	_anim.add_animation_library("", library)
	_anim.playback_default_blend_time = 0.15
	_play(&"Idle", 0.0)
	return true


func _find_body() -> CharacterBody3D:
	var node: Node = get_parent()
	while node != null:
		if node is CharacterBody3D:
			return node as CharacterBody3D
		node = node.get_parent()
	return null


func _resolve_clip(clip: StringName) -> StringName:
	if _anim.has_animation(clip):
		return clip
	match clip:
		&"Sprint":
			return _resolve_clip(&"Run")
		&"Run":
			return _resolve_clip(&"Walk")
		&"Crouch_Walk":
			return _resolve_clip(&"Crouch_Idle")
		&"Jump_Start", &"Jump_Land":
			return _resolve_clip(&"Jump")
		&"Walk", &"Crouch_Idle", &"Jump":
			return &"Idle"
	return &"Idle"


## Crossfade to a clip. "from" >= 0 starts it at that clip time; otherwise a gait
## clip inherits the leg phase of the gait clip it replaces.
func _play(clip: StringName, blend: float, from := -1.0) -> void:
	var resolved := _resolve_clip(clip)
	if resolved == _state and _anim.is_playing():
		return
	var carry := -1.0
	if from < 0.0 and _anim.is_playing() and GAIT_PHASE.has(_state) and GAIT_PHASE.has(resolved):
		var old_len := _anim.get_animation(_state).length
		var new_len := _anim.get_animation(resolved).length
		var norm := fposmod(_anim.current_animation_position / old_len - float(GAIT_PHASE[_state]) + float(GAIT_PHASE[resolved]), 1.0)
		carry = norm * new_len
	_anim.play(resolved, blend)
	if from >= 0.0:
		_anim.seek(from, false)
	elif carry >= 0.0:
		_anim.seek(carry, false)
	_state = resolved


func _set_gait_speed(clip: StringName) -> void:
	if NATURAL_SPEED.has(clip):
		_anim.speed_scale = clampf(_speed / float(NATURAL_SPEED[clip]), 0.6, 2.0)
	else:
		_anim.speed_scale = 1.0


func _update_clips(delta: float) -> void:
	var on_floor := true
	var vy := 0.0
	var crouching := false
	if _body != null:
		on_floor = _body.is_on_floor()
		vy = _body.velocity.y
		crouching = bool(_body.get("is_crouching"))
	if on_floor:
		_air_time = 0.0
	else:
		_air_time += delta
	var airborne := (not on_floor) and (_air_time > AIR_GRACE or vy > 2.0)

	if airborne:
		_air_total += delta
		_land_t = -1.0
		if not _was_airborne:
			if vy > 1.0:
				_play(&"Jump_Start", 0.08, JUMP_START_OFFSET)
			else:
				_play(&"Jump", 0.2)
		elif _state == &"Jump_Start":
			if _anim.current_animation_position > JUMP_START_MAX or vy < -0.5 or not _anim.is_playing():
				_play(&"Jump", 0.25)
		elif _state != &"Jump":
			_play(&"Jump", 0.2)
		_anim.speed_scale = 1.0
		_was_airborne = true
		return

	# ---- touched down
	if _was_airborne and on_floor:
		if _air_total > 0.3 and not crouching:
			_land_t = 0.0
			_play(&"Jump_Land", 0.06)
		_air_total = 0.0
	_was_airborne = false

	if _land_t >= 0.0:
		_land_t += delta
		var recovered := _anim.current_animation_position > LAND_DONE_AT or not _anim.is_playing()
		if crouching or recovered or (_land_t > 0.2 and _speed > 0.8):
			_land_t = -1.0
		else:
			_anim.speed_scale = 1.3
			return

	# ---- grounded locomotion
	var want := &"Idle"
	if crouching:
		_moving = _speed > (0.15 if _moving else 0.3)
		_running = false
		_sprinting = false
		want = &"Crouch_Walk" if _moving else &"Crouch_Idle"
	else:
		_moving = _speed > (0.2 if _moving else 0.35)
		if _moving:
			_running = _speed > (2.9 if _running else 3.3)
			_sprinting = _speed > (5.5 if _sprinting else 5.9)
			want = &"Sprint" if _sprinting else (&"Run" if _running else &"Walk")
		else:
			_running = false
			_sprinting = false
	_play(want, 0.18)
	_set_gait_speed(_state)


# ---------------------------------------------------------------- bones

func _map_bones() -> void:
	_bone.clear()
	_rest_q.clear()
	_rest_p.clear()
	_secondary.clear()
	var keys: Array = SPINE_KEYS.duplicate()
	for side in SIDES:
		for part in ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "ToeBase"]:
			keys.append("%s_%s" % [side, part])
		for finger in FINGERS:
			for n in [1, 2, 3]:
				keys.append("%s_%s%d" % [side, finger, n])
		for n in [1, 2, 3]:
			keys.append("%s_Thumb%d" % [side, n])
	for key in keys:
		var idx := _find_bone(String(key))
		if idx >= 0:
			_bone[key] = idx
			var rest := _skeleton.get_bone_rest(idx)
			_rest_q[idx] = rest.basis.get_rotation_quaternion()
			_rest_p[idx] = rest.origin
	# Hair, coat tails and bust bones: simple secondary motion.
	for i in _skeleton.get_bone_count():
		var bone_name := _skeleton.get_bone_name(i)
		var kind := ""
		var side := ""
		if bone_name.begins_with("J_Sec_Hair"):
			kind = "hair"
		elif bone_name.begins_with("J_Sec_L_CoatSkirt"):
			kind = "coat"
			side = "L"
		elif bone_name.begins_with("J_Sec_R_CoatSkirt"):
			kind = "coat"
			side = "R"
		elif bone_name.contains("_Bust"):
			kind = "bust"
		if kind == "":
			continue
		var rest := _skeleton.get_bone_rest(i)
		_rest_q[i] = rest.basis.get_rotation_quaternion()
		_rest_p[i] = rest.origin
		_secondary.append({"idx": i, "phase": float(i) * 0.83, "kind": kind, "side": side})
	var missing := []
	for must in ["C_Hips", "C_Head", "L_UpperArm", "R_UpperArm", "L_UpperLeg", "R_UpperLeg"]:
		if not _bone.has(must):
			missing.append(must)
	if missing.size() > 0:
		push_warning("anime_girl_animator: missing humanoid bones: %s" % str(missing))


## Exact "J_Bip_<key>" first, then a tolerant search (case-insensitive, any prefix,
## accepting "_L_" / ".L" / "Left" spellings) so a re-exported model still works.
func _find_bone(key: String) -> int:
	var exact := _skeleton.find_bone("J_Bip_" + key)
	if exact >= 0:
		return exact
	var side := ""
	var part := key
	if key.begins_with("L_") or key.begins_with("R_"):
		side = key.substr(0, 1)
		part = key.substr(2)
	var want := part.to_lower()
	for i in _skeleton.get_bone_count():
		var n := _skeleton.get_bone_name(i).to_lower()
		if not n.ends_with(want):
			continue
		if n.begins_with("j_sec") or n.begins_with("j_adj"):
			continue
		if side == "":
			if not (n.contains("_l_") or n.contains("_r_") or n.contains("left") or n.contains("right")):
				return i
		else:
			var lower_side := side.to_lower()
			var long_side := "left" if side == "L" else "right"
			if n.contains("_%s_" % lower_side) or n.contains(".%s" % lower_side) or n.contains(long_side):
				return i
	return -1


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _horizontal_speed() -> float:
	if _body != null:
		var velocity := _body.velocity
		return Vector2(velocity.x, velocity.z).length()
	return 0.0


# ---------------------------------------------------------------- posing

static func _qx(deg: float) -> Quaternion:
	return Quaternion(Vector3(1, 0, 0), deg_to_rad(deg))


static func _qy(deg: float) -> Quaternion:
	return Quaternion(Vector3(0, 1, 0), deg_to_rad(deg))


static func _qz(deg: float) -> Quaternion:
	return Quaternion(Vector3(0, 0, 1), deg_to_rad(deg))


## Rotate bone by "delta" (expressed in the parent's frame) on top of its rest rotation.
func _set_rot(key: String, delta: Quaternion) -> void:
	if not _bone.has(key):
		return
	var idx: int = _bone[key]
	var rest_q: Quaternion = _rest_q[idx]
	_skeleton.set_bone_pose_rotation(idx, delta * rest_q)


func _apply_pose(_delta: float) -> void:
	var t := _time
	var p := _phase
	var w := _walk_amt
	var r := _run_amt
	var m := maxf(w, r)
	var idle := 1.0 - m

	# ---- idle motion: breathing, weight shift, head drift
	var breath := sin(t * 1.7)
	var shift := sin(t * 0.55)
	var head_yaw := sin(t * 0.37) * 3.0 * idle
	var head_pitch := sin(t * 0.61 + 1.0) * 1.5 * idle

	# ---- gait values
	var leg_amp := lerpf(26.0, 46.0, r) * m
	var knee_amp := lerpf(34.0, 85.0, r) * m
	var arm_swing := lerpf(20.0, 45.0, r) * m
	var lean := lerpf(2.0, 11.0, r) * m
	var s := sin(p)

	# ---- hips: bounce, sway, roll, yaw
	if _bone.has("C_Hips"):
		var hips: int = _bone["C_Hips"]
		var rest_p: Vector3 = _rest_p[hips]
		var bounce := cos(p * 2.0) * lerpf(0.012, 0.035, r) * m
		var sink := -lerpf(0.012, 0.05, r) * m
		var sway_x := shift * 0.010 * idle + sin(p) * 0.012 * m
		_skeleton.set_bone_pose_position(hips, rest_p + Vector3(sway_x, bounce + sink + breath * 0.0015 * idle, 0.0))
		var roll := shift * 1.6 * idle + s * 2.5 * m
		var yaw := -s * lerpf(4.0, 7.0, r) * m
		_set_rot("C_Hips", _qy(yaw) * _qz(roll) * _qx(-lean * 0.25))

	# ---- spine: lean forward, counter-twist, breathing
	_set_rot("C_Spine", _qy(s * lerpf(3.0, 5.0, r) * m) * _qz(-shift * 0.8 * idle) * _qx(-lean * 0.3 + breath * 0.4 * idle))
	_set_rot("C_Chest", _qy(s * lerpf(3.0, 5.0, r) * m) * _qx(-lean * 0.25 + breath * 1.1 * idle + breath * 0.6 * m))
	_set_rot("C_UpperChest", _qy(s * 2.0 * m) * _qx(-lean * 0.2 + breath * 0.9 * idle + breath * 0.5 * m))
	_set_rot("C_Neck", _qy(head_yaw * 0.4) * _qx(lean * 0.35 + head_pitch * 0.4))
	_set_rot("C_Head", _qy(head_yaw * 0.6 - s * 2.0 * m) * _qz(-shift * 0.8 * idle) * _qx(lean * 0.45 + head_pitch * 0.6 + sin(p * 2.0) * 1.0 * m))

	# ---- arms, legs, fingers per side
	for side in SIDES:
		var sign_arm := 1.0 if side == "L" else -1.0        # +Z lowers the left arm
		var leg_phase := p if side == "L" else p + PI
		var ls := sin(leg_phase)
		var leg_swing := leg_amp * ls                       # +X = forward
		var knee := knee_amp * maxf(0.0, cos(leg_phase)) + lerpf(2.0, 5.0, m) * m
		var arm_fwd := -arm_swing * ls                      # opposite to the same-side leg

		_set_rot(side + "_Shoulder", _qz(sign_arm * (breath * 1.2 * idle + 2.0 * m)))
		var idle_arm := sin(t * 0.9 + (0.0 if side == "L" else 1.7)) * 1.2 * idle
		_set_rot(side + "_UpperArm", _qx(arm_fwd + 3.0 + idle_arm) * _qz(sign_arm * arm_down_deg))
		# Elbow bends forward (-Z): negative Y rotation for L, positive for R.
		var elbow := 12.0 * idle + 18.0 * w + 80.0 * r
		elbow += maxf(0.0, -ls * arm_swing * 0.4) * m
		_set_rot(side + "_LowerArm", _qy(-sign_arm * elbow))
		_set_rot(side + "_Hand", _qz(sign_arm * (6.0 + 4.0 * r)) * _qx(-4.0 * r))

		# Relaxed fingers: progressive curl toward the palm (same sense as lowering the arm).
		var curl_base := 14.0 + 22.0 * r
		for finger in FINGERS:
			for n in [1, 2, 3]:
				var curl := curl_base * (0.8 + 0.35 * float(n)) * (1.15 if finger == "Little" or finger == "Ring" else 1.0)
				_set_rot("%s_%s%d" % [side, finger, n], _qz(sign_arm * curl))

		# Legs: swing from the hip, knee flexes while the leg passes forward.
		var weight_side := shift * 1.2 * idle * (1.0 if side == "L" else -1.0)
		_set_rot(side + "_UpperLeg", _qx(leg_swing) * _qz(-sign_arm * (0.6 + maxf(0.0, weight_side) * 0.5)))
		_set_rot(side + "_LowerLeg", _qx(-knee))
		_set_rot(side + "_Foot", _qx((-leg_swing + knee) * 0.6))
		_set_rot(side + "_ToeBase", _qx(maxf(0.0, -ls) * 12.0 * m))

	_apply_secondary(m, s)


func _apply_secondary(m: float, s: float) -> void:
	var t := _time
	for entry in _secondary:
		var idx: int = entry["idx"]
		var ph: float = entry["phase"]
		var kind: String = entry["kind"]
		var rest_q: Quaternion = _rest_q[idx]
		var delta := Quaternion.IDENTITY
		match kind:
			"hair":
				var trail := -(1.2 * _walk_amt + 2.6 * _run_amt)           # tips trail backwards
				var sway := sin(t * 1.5 + ph) * (1.4 + 1.6 * m)
				var side_sway := sin(t * 1.1 + ph * 1.3) * (1.2 + 1.0 * m)
				delta = _qx(trail + sway) * _qz(side_sway)
			"coat":
				var leg_follow := s * (12.0 if entry["side"] == "L" else -12.0) * m
				var sway := sin(t * 1.3 + ph) * (1.0 + 1.0 * m)
				delta = _qx(-(3.0 * _walk_amt + 6.0 * _run_amt) * 0.5 + leg_follow * 0.25 + sway)
			"bust":
				delta = _qx(sin(t * 1.7) * 0.6 + cos(_phase * 2.0) * 1.4 * m)
		_skeleton.set_bone_pose_rotation(idx, delta * rest_q)


# ---------------------------------------------------------------- materials

## Crisper anime look for the VRoid materials. The importer turns the VRM's
## KHR_materials_unlit materials into unshaded ones; here body, face skin, hair
## and clothing are switched to a lit toon look with a soft rim light. Eyes,
## brows, lashes and mouth stay flat. Alpha mode, scissor threshold and culling
## are never touched, so lashes, brows, hair cards and eye highlights keep their
## transparency.
func _upgrade_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for surface in mesh.get_surface_count():
				var source := mesh.surface_get_material(surface) as BaseMaterial3D
				if source == null:
					continue
				if not _material_cache.has(source):
					var copy := source.duplicate() as BaseMaterial3D
					_tune_material(copy)
					_material_cache[source] = copy
				mi.set_surface_override_material(surface, _material_cache[source])
	for child in node.get_children():
		_upgrade_materials(child)


func _tune_material(mat: BaseMaterial3D) -> void:
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var lowered := mat.resource_name.to_lower()
	var is_skin := lowered.contains("skin") or lowered.contains("body") or lowered.contains("face")
	var is_face_detail := lowered.contains("eye") or lowered.contains("brow") or lowered.contains("mouth")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.metallic = 0.0
	if is_face_detail:
		mat.roughness = 0.9
		mat.metallic_specular = 0.08
		mat.albedo_color = Color(0.84, 0.82, 0.80, 1.0)
		mat.rim_enabled = false
		if mat.albedo_texture != null:
			mat.emission_enabled = true
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = 0.04
		return
	if is_skin:
		# Tone down pale VRoid skin and disable self-emission so it never blows out in dark rooms.
		mat.albedo_color = Color(0.74, 0.66, 0.62, 1.0)
		mat.roughness = 0.92
		mat.metallic_specular = 0.08
		mat.rim_enabled = true
		mat.rim = 0.06
		mat.rim_tint = 0.4
		mat.emission_enabled = false
		return
	mat.roughness = 0.85
	mat.metallic_specular = 0.18
	mat.rim_enabled = true
	mat.rim = 0.15
	mat.rim_tint = 0.3
	if mat.albedo_texture != null:
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = 0.04
