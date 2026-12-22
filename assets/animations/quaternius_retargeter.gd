extends RefCounted
## Load-time retargeter: Quaternius "Universal Animation Library" (Godot Standard,
## CC0) -> VRoid Studio skeleton (J_Bip_*). No editor clicks needed.
##
## The library is read as a PackedScene (editor-imported glTF) or, if Godot has not
## imported it yet, straight from the .gltf file with GLTFDocument. For every clip a
## new Animation is baked on the VRoid skeleton:
##   1. Both rigs are T-pose rigs, but their bones have different local axes, so the
##      motion is transferred in MODEL space instead of per local axis:
##        D       = Gpose_src * Grest_src^-1            (what the source bone did)
##        Gpose_t = Ralign * D * Ralign^-1 * Grest_tgt  (same motion on the target)
##        q_local = Gpose_tgt_parent^-1 * Gpose_t       (value of the rotation key)
##   2. Ralign is a yaw that turns the Quaternius facing direction (+Z) into the
##      VRoid facing direction (-Z). Both facings are measured from foot -> toe, not
##      hard-coded.
##   3. Hips position: height is scaled by (target hips height / source hips height),
##      sideways / forward offsets from the source rest pose are scaled by the same
##      factor and rotated by Ralign. These clips contain no horizontal root motion
##      (hips drift is < 6 cm), so the character is moved by the physics body only.
##   4. All other target bones (hair, coat, bust, eyes) are left untouched so
##      the secondary motion in anime_girl_animator.gd keeps working.

const SAMPLE_FPS := 30.0
const LOG_PREFIX := "[AnimeGirl/Quaternius] "

## target clip name -> [candidate source clip names, loop]
const CLIPS := {
	"Idle": [["Idle", "Idle_Loop"], true],
	"Walk": [["Walk", "Walk_Loop"], true],
	"Run": [["Jog_Fwd", "Jog_Fwd_Loop"], true],
	"Sprint": [["Sprint", "Sprint_Loop"], true],
	"Jump_Start": [["Jump_Start"], false],
	"Jump": [["Jump", "Jump_Loop"], true],
	"Jump_Land": [["Jump_Land"], false],
	"Crouch_Idle": [["Crouch_Idle", "Crouch_Idle_Loop"], true],
	"Crouch_Walk": [["Crouch_Fwd", "Crouch_Fwd_Loop"], true],
}

const SIDES := ["L", "R"]
const FINGERS := {"Index": "f_index", "Middle": "f_middle", "Ring": "f_ring", "Little": "f_pinky"}


## VRoid bone name -> Quaternius bone name.
static func bone_map() -> Dictionary:
	var m := {
		"J_Bip_C_Hips": "DEF-hips",
		"J_Bip_C_Spine": "DEF-spine.001",
		"J_Bip_C_Chest": "DEF-spine.002",
		"J_Bip_C_UpperChest": "DEF-spine.003",
		"J_Bip_C_Neck": "DEF-neck",
		"J_Bip_C_Head": "DEF-head",
	}
	for s in SIDES:
		m["J_Bip_%s_Shoulder" % s] = "DEF-shoulder.%s" % s
		m["J_Bip_%s_UpperArm" % s] = "DEF-upper_arm.%s" % s
		m["J_Bip_%s_LowerArm" % s] = "DEF-forearm.%s" % s
		m["J_Bip_%s_Hand" % s] = "DEF-hand.%s" % s
		m["J_Bip_%s_UpperLeg" % s] = "DEF-thigh.%s" % s
		m["J_Bip_%s_LowerLeg" % s] = "DEF-shin.%s" % s
		m["J_Bip_%s_Foot" % s] = "DEF-foot.%s" % s
		m["J_Bip_%s_ToeBase" % s] = "DEF-toe.%s" % s
		for finger in FINGERS:
			for n in [1, 2, 3]:
				m["J_Bip_%s_%s%d" % [s, finger, n]] = "%s.%02d.%s" % [FINGERS[finger], n, s]
		for n in [1, 2, 3]:
			m["J_Bip_%s_Thumb%d" % [s, n]] = "thumb.%02d.%s" % [n, s]
	for k in m.keys():
		if not String(m[k]).begins_with("DEF-"):
			m[k] = "DEF-" + String(m[k])
	return m


## Returns {"library": AnimationLibrary or null, "loaded": Array, "missing": Array,
## "natural": Dictionary, "log": String}. "skeleton_path" is the NodePath (as String)
## of the target Skeleton3D relative to the AnimationPlayer's root node.
static func build(target: Skeleton3D, skeleton_path: String, source_resource: String) -> Dictionary:
	var result := {"library": null, "loaded": [], "missing": [], "log": "", "source": ""}
	var loaded := _load_source(source_resource)
	var src_root: Node = loaded["root"]
	if src_root == null:
		result["log"] = LOG_PREFIX + "could not load %s (%s)" % [source_resource, loaded["error"]]
		return result
	result["source"] = loaded["how"]
	var src_skel := _find_node_of_type(src_root, "Skeleton3D") as Skeleton3D
	var src_player := _find_node_of_type(src_root, "AnimationPlayer") as AnimationPlayer
	if src_skel == null or src_player == null:
		src_root.free()
		result["log"] = LOG_PREFIX + "library has no Skeleton3D / AnimationPlayer"
		return result

	# ---- rest data
	var src_n := src_skel.get_bone_count()
	var src_parent: Array[int] = []
	var src_grest: Array[Quaternion] = []
	var src_idx := {}
	for i in src_n:
		src_parent.append(src_skel.get_bone_parent(i))
		src_grest.append(src_skel.get_bone_global_rest(i).basis.get_rotation_quaternion())
		src_idx[src_skel.get_bone_name(i)] = i
	var tgt_n := target.get_bone_count()
	var tgt_parent: Array[int] = []
	var tgt_grest: Array[Quaternion] = []
	var tgt_idx := {}
	for i in tgt_n:
		tgt_parent.append(target.get_bone_parent(i))
		tgt_grest.append(target.get_bone_global_rest(i).basis.get_rotation_quaternion())
		tgt_idx[target.get_bone_name(i)] = i

	# ---- map bones (target index -> source index), parents first
	var map := bone_map()
	var pairs: Array = []  # [tgt_idx, src_idx]
	var unmapped := []
	for tname in map:
		var sname: String = map[tname]
		if tgt_idx.has(tname) and src_idx.has(sname):
			pairs.append([tgt_idx[tname], src_idx[sname]])
		else:
			unmapped.append(tname)
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	if not (tgt_idx.has("J_Bip_C_Hips") and src_idx.has("DEF-hips")):
		src_root.free()
		result["log"] = LOG_PREFIX + "hips bone missing, retarget aborted"
		return result

	# ---- facing alignment (yaw) measured from foot -> toe
	var src_fwd := _foot_forward(src_skel, "DEF-foot.L", "DEF-toe.L")
	var tgt_fwd := _foot_forward(target, "J_Bip_L_Foot", "J_Bip_L_ToeBase")
	var yaw := atan2(tgt_fwd.x, tgt_fwd.z) - atan2(src_fwd.x, src_fwd.z)
	var align := Quaternion(Vector3.UP, yaw)
	var side_ok := true
	var src_l := src_skel.get_bone_global_rest(src_idx["DEF-thigh.L"]).origin
	var tgt_l := target.get_bone_global_rest(tgt_idx["J_Bip_L_UpperLeg"]).origin
	if (align * src_l).x * tgt_l.x < 0.0:
		side_ok = false

	# ---- hips scaling
	var src_hips: int = src_idx["DEF-hips"]
	var tgt_hips: int = tgt_idx["J_Bip_C_Hips"]
	var src_hips_rest := src_skel.get_bone_global_rest(src_hips).origin
	var tgt_hips_rest := target.get_bone_global_rest(tgt_hips).origin
	var height_k := tgt_hips_rest.y / maxf(src_hips_rest.y, 0.001)
	var src_hips_parent := src_parent[src_hips]
	var src_hips_parent_basis := Basis.IDENTITY
	if src_hips_parent >= 0:
		src_hips_parent_basis = src_skel.get_bone_global_rest(src_hips_parent).basis
	var tgt_hips_parent := tgt_parent[tgt_hips]

	var lib := AnimationLibrary.new()
	var clip_report := []
	for out_name in CLIPS:
		var spec: Array = CLIPS[out_name]
		var src_name := ""
		for candidate in spec[0]:
			if src_player.has_animation(candidate):
				src_name = candidate
				break
		if src_name == "":
			result["missing"].append(out_name)
			continue
		var looped: bool = spec[1]
		var src_anim := src_player.get_animation(src_name)
		var baked := _bake_clip(src_anim, looped, pairs, src_skel, target, skeleton_path, src_parent, src_grest, tgt_parent, tgt_grest, align, src_idx, tgt_idx, src_hips, tgt_hips, src_hips_parent_basis, src_hips_rest, tgt_hips_rest, height_k, tgt_hips_parent)
		lib.add_animation(out_name, baked)
		result["loaded"].append(out_name)
		clip_report.append("%s<-%s(%.2fs)" % [out_name, src_name, src_anim.length])
	src_root.free()
	result["library"] = lib
	var text := LOG_PREFIX + "loaded via %s; %d/%d bones mapped; yaw align %.0f deg; hips height x%.3f; L/R %s\n" % [
		result["source"], pairs.size(), map.size(), rad_to_deg(yaw), height_k, "ok" if side_ok else "MIRRORED?"]
	text += LOG_PREFIX + "clips: " + ", ".join(clip_report)
	if result["missing"].size() > 0:
		text += "\n" + LOG_PREFIX + "missing clips: " + str(result["missing"])
	if unmapped.size() > 0:
		text += "\n" + LOG_PREFIX + "unmapped bones (left in rest pose): " + str(unmapped)
	result["log"] = text
	return result


static func _bake_clip(src_anim: Animation, looped: bool, pairs: Array, src_skel: Skeleton3D, target: Skeleton3D, skeleton_path: String, src_parent: Array[int], src_grest: Array[Quaternion], tgt_parent: Array[int], tgt_grest: Array[Quaternion], align: Quaternion, src_idx: Dictionary, tgt_idx: Dictionary, src_hips: int, tgt_hips: int, src_hips_parent_basis: Basis, src_hips_rest: Vector3, tgt_hips_rest: Vector3, height_k: float, tgt_hips_parent: int) -> Animation:
	var out := Animation.new()
	out.length = src_anim.length
	out.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	out.step = 1.0 / SAMPLE_FPS

	# source tracks by bone name
	var rot_track := {}
	var pos_track := {}
	for t in src_anim.get_track_count():
		var path := String(src_anim.track_get_path(t))
		if path.find(":") < 0:
			continue
		var bone := path.get_slice(":", 1)
		match src_anim.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				rot_track[bone] = t
			Animation.TYPE_POSITION_3D:
				pos_track[bone] = t

	# output tracks
	var out_rot := {}   # tgt bone idx -> track idx
	for pair in pairs:
		var ti: int = pair[0]
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath("%s:%s" % [skeleton_path, target.get_bone_name(ti)]))
		out.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
		out_rot[ti] = tr
	var hips_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hips_track, NodePath("%s:%s" % [skeleton_path, target.get_bone_name(tgt_hips)]))
	out.track_set_interpolation_type(hips_track, Animation.INTERPOLATION_LINEAR)

	var frames := maxi(2, int(round(src_anim.length * SAMPLE_FPS)))
	var src_n := src_skel.get_bone_count()
	var tgt_n := target.get_bone_count()
	var src_pose: Array[Quaternion] = []
	src_pose.resize(src_n)
	var tgt_pose: Array[Quaternion] = []
	tgt_pose.resize(tgt_n)
	var align_inv := align.inverse()
	var last_q := {}

	for f in range(frames + 1):
		var t := minf(src_anim.length * float(f) / float(frames), src_anim.length)
		var sample_t := t
		if looped and f == frames:
			sample_t = 0.0   # close the loop exactly
		# source global poses (rotation only), parents first (index order is parent-first)
		for i in src_n:
			var bone_name := src_skel.get_bone_name(i)
			var local := src_skel.get_bone_rest(i).basis.get_rotation_quaternion()
			if rot_track.has(bone_name):
				local = src_anim.rotation_track_interpolate(rot_track[bone_name], sample_t)
			var p := src_parent[i]
			src_pose[i] = local if p < 0 else (src_pose[p] * local).normalized()
		# target: start from rest for every bone, overwrite mapped ones in parent-first order
		for i in tgt_n:
			tgt_pose[i] = tgt_grest[i]
		for pair in pairs:
			var ti: int = pair[0]
			var si: int = pair[1]
			var delta := src_pose[si] * src_grest[si].inverse()
			var desired := (align * delta * align_inv * tgt_grest[ti]).normalized()
			var tp := tgt_parent[ti]
			var parent_pose := Quaternion.IDENTITY if tp < 0 else tgt_pose[tp]
			var local_q := (parent_pose.inverse() * desired).normalized()
			tgt_pose[ti] = desired
			if f > 0 and local_q.dot(last_q.get(ti, local_q)) < 0.0:
				local_q = -local_q
			last_q[ti] = local_q
			out.rotation_track_insert_key(out_rot[ti], t, local_q)
		# hips position
		var hips_local := src_skel.get_bone_rest(src_hips).origin
		if pos_track.has(src_skel.get_bone_name(src_hips)):
			hips_local = src_anim.position_track_interpolate(pos_track[src_skel.get_bone_name(src_hips)], sample_t)
		var v := src_hips_parent_basis * hips_local
		var d := v - src_hips_rest
		var d_t := align * Vector3(d.x, 0.0, d.z) * height_k
		var y_t := tgt_hips_rest.y * (v.y / maxf(src_hips_rest.y, 0.001))
		var global_pos := Vector3(tgt_hips_rest.x + d_t.x, y_t, tgt_hips_rest.z + d_t.z)
		var local_pos := global_pos
		if tgt_hips_parent >= 0:
			local_pos = target.get_bone_global_rest(tgt_hips_parent).affine_inverse() * global_pos
		out.position_track_insert_key(hips_track, t, local_pos)
	return out


static func _foot_forward(skel: Skeleton3D, foot: String, toe: String) -> Vector3:
	var f := skel.find_bone(foot)
	var t := skel.find_bone(toe)
	if f < 0 or t < 0:
		return Vector3(0, 0, -1)
	var d := skel.get_bone_global_rest(t).origin - skel.get_bone_global_rest(f).origin
	d.y = 0.0
	if d.length_squared() < 0.000001:
		return Vector3(0, 0, -1)
	return d.normalized()


static func _find_node_of_type(root: Node, type_name: String) -> Node:
	if root.is_class(type_name):
		return root
	for c in root.get_children():
		var found := _find_node_of_type(c, type_name)
		if found != null:
			return found
	return null


## {"root": Node or null, "how": String, "error": String}
static func _load_source(path: String) -> Dictionary:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			return {"root": (res as PackedScene).instantiate(), "how": "imported PackedScene", "error": ""}
	# Not imported yet (editor still scanning)? Read the .gltf directly.
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
	if err != OK:
		return {"root": null, "how": "", "error": "GLTFDocument error %d" % err}
	var scene := doc.generate_scene(state)
	if scene == null:
		return {"root": null, "how": "", "error": "generate_scene failed"}
	return {"root": scene, "how": "runtime glTF", "error": ""}
