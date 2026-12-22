extends RefCounted
## Zone 1 - Gewächshaus-Trakt: curved wrought-iron + frosted-glass barrel vault, raised brick planter beds,
## cracked paving, tangled 3D vines, hanging fern clusters, glowing moss mounds.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const C := 4.0
const T := 0.4
const WALL_LOW := 1.4
const WALL_TOP := 3.0
const CROWN := 4.7


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["i"]) * 7919 + int(c["j"]) * 104729 + 11
	var body := StaticBody3D.new()
	body.name = "FloorBody"
	root.add_child(body)
	kit._mesh_box(root, Vector3(C, 0.4, C), Vector3(2, -0.2, 2), kit.floor_mat)
	kit._solid(body, Vector3(C, 0.4, C), Vector3(2, -0.2, 2))
	kit._solid(body, Vector3(C, 0.2, C), Vector3(2, CROWN + 0.25, 2))
	for k in range(3):
		kit._mesh_box(root, Vector3(rng.randf_range(0.5, 0.9), 0.05, rng.randf_range(0.4, 0.8)), Vector3(rng.randf_range(0.9, 3.1), 0.012, rng.randf_range(0.9, 3.1)), kit.floor_mat, Vector3(0, rng.randf_range(0.0, PI), 0))
	var along_z := int(e[0]) != 0 or int(e[2]) != 0
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		if et == 0:
			_glass_wall(kit, seg)
			_planter(kit, seg, e, s, rng)
		else:
			kit.door_panel(seg, WALL_TOP, kit.wall_mat, 0.0, "round")
	_vault(kit, root, e, along_z, rng)
	if (int(c["i"]) + int(c["j"])) % 2 == 0:
		kit.accent_light(root, Vector3(2, 4.1, 2), 7.0)
	if (int(c["i"]) + int(c["j"])) % 2 == 1:
		kit.hanging_lantern(root, Vector3(2.0, CROWN - 0.1, 2.0))


static func _glass_wall(kit: KitScript, seg: Node3D) -> void:
	kit.wall_panel(seg, WALL_LOW, kit.wall_mat)
	var gb := StaticBody3D.new()
	seg.add_child(gb)
	kit._solid(gb, Vector3(C, WALL_TOP - WALL_LOW, T), Vector3(2, (WALL_TOP + WALL_LOW) * 0.5, T * 0.5))
	kit._mesh_box(seg, Vector3(C, 0.12, T + 0.12), Vector3(2, WALL_LOW + 0.04, T * 0.5), kit.trim_mat)
	kit._mesh_box(seg, Vector3(C, WALL_TOP - WALL_LOW - 0.1, 0.03), Vector3(2, (WALL_TOP + WALL_LOW) * 0.5, T * 0.5), kit.glass_mat)
	for k in range(5):
		kit._mesh_box(seg, Vector3(0.08, WALL_TOP - WALL_LOW, 0.12), Vector3(0.04 + k * 0.98, (WALL_TOP + WALL_LOW) * 0.5, T * 0.5), kit.trim_mat)
	kit._mesh_box(seg, Vector3(C, 0.08, 0.12), Vector3(2, WALL_TOP - 0.04, T * 0.5), kit.trim_mat)


static func _planter(kit: KitScript, seg: Node3D, e: Array, s: int, rng: RandomNumberGenerator) -> void:
	var sp: Vector2 = kit.side_span(e, s)
	var plen := sp.y - sp.x
	var cx := (sp.x + sp.y) * 0.5
	var pb := StaticBody3D.new()
	seg.add_child(pb)
	var size := Vector3(plen, 0.55, 0.65)
	var pos := Vector3(cx, 0.275, T + 0.325)
	kit._mesh_box(seg, size, pos, kit.wall_mat)
	kit._solid(pb, size, pos)
	kit._mesh_box(seg, Vector3(plen + 0.06, 0.07, 0.76), Vector3(cx, 0.57, T + 0.36), kit.floor_mat)
	kit._mesh_box(seg, Vector3(plen - 0.1, 0.08, 0.52), Vector3(cx, 0.61, T + 0.34), kit.soil_mat)
	for k in range(4):
		kit.mound(seg, Vector3(sp.x + rng.randf_range(0.2, plen - 0.2), 0.62, T + rng.randf_range(0.22, 0.5)), rng.randf_range(0.18, 0.3), kit.soil_mat, 0.6)
	for k in range(3):
		kit.mound(seg, Vector3(sp.x + rng.randf_range(0.2, plen - 0.2), 0.64, T + rng.randf_range(0.22, 0.5)), rng.randf_range(0.14, 0.26), kit.accent_mat, 0.7)
	# Ferns growing out of the bed.
	for k in range(2):
		_fern(kit, seg, Vector3(sp.x + rng.randf_range(0.3, plen - 0.3), 0.66, T + 0.34), rng, false)


static func _vault(kit: KitScript, root: Node3D, e: Array, along_z: bool, rng: RandomNumberGenerator) -> void:
	var ax := kit.axis_frame(root, along_z)
	var pts: Array[Vector2] = []
	for k in range(13):
		var a := PI * float(k) / 12.0
		pts.append(Vector2(2.0 - 1.6 * cos(a), WALL_TOP + (CROWN - WALL_TOP) * sin(a)))
	kit.vault_surface(ax, pts, C, kit.glass_mat)
	# Gables on closed vault ends.
	var end_sides: Array = [0, 2] if along_z else [3, 1]
	for idx in range(2):
		if int(e[end_sides[idx]]) == 0:
			kit.gable(ax, pts, 0.0 if idx == 0 else C, 1.0 if idx == 0 else -1.0, WALL_TOP, kit.glass_mat)
	# Wrought-iron ribs every 2 m.
	for v in [1.0, 3.0]:
		for k in range(pts.size() - 1):
			var a := pts[k]
			var b := pts[k + 1]
			var d := b - a
			var mid := (a + b) * 0.5
			kit._mesh_box(ax, Vector3(d.length() + 0.03, 0.15, 0.17), Vector3(mid.x, mid.y - 0.03, v), kit.trim_mat, Vector3(0, 0, atan2(d.y, d.x)))
		_vine_strand(kit, ax, pts, v, rng, 0.0)
		_vine_strand(kit, ax, pts, v + 0.12, rng, 2.1)
	kit._mesh_box(ax, Vector3(0.14, 0.14, C), Vector3(2, CROWN - 0.05, 2), kit.trim_mat)
	for k in range(3):
		_fern(kit, ax, Vector3(2.0 + rng.randf_range(-0.7, 0.7), CROWN - 0.12, rng.randf_range(0.5, 3.5)), rng, true)
	# Vines draping down the glass walls (only along closed long sides).
	var long_sides: Array = [3, 1] if along_z else [0, 2]
	for idx in range(2):
		if int(e[long_sides[idx]]) == 0:
			var u := 0.5 if idx == 0 else 3.5
			for k in range(2):
				_drape(kit, ax, u, rng.randf_range(0.5, 3.5), rng)


static func _vine_strand(kit: KitScript, parent: Node3D, pts: Array[Vector2], v: float, rng: RandomNumberGenerator, phase: float) -> void:
	var prev := Vector3.ZERO
	for k in range(pts.size()):
		var p := pts[k]
		var inward := Vector2(2.0 - p.x, 0.0).normalized() * 0.07
		var wob := Vector3(inward.x + 0.07 * sin(float(k) * 1.7 + phase), -0.09 - 0.07 * sin(float(k) * 1.1 + phase), 0.06 * cos(float(k) * 1.3 + phase))
		var cur := Vector3(p.x, p.y, v) + wob
		if k > 0:
			kit.limb(parent, prev, cur, 0.028, kit.vine_mat, 5)
			if k % 3 == 0:
				var leaf := kit._mesh_box(parent, Vector3(0.24, 0.012, 0.1), cur + Vector3(0, -0.04, 0), kit.leaf_mat, Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, PI), rng.randf_range(-0.6, 0.6)))
				leaf.name = "Leaf"
		prev = cur


static func _drape(kit: KitScript, parent: Node3D, u: float, v: float, rng: RandomNumberGenerator) -> void:
	var prev := Vector3(u, WALL_TOP, v)
	var y := WALL_TOP
	var steps := 6
	for k in range(steps):
		y -= rng.randf_range(0.2, 0.3)
		var cur := Vector3(u + rng.randf_range(-0.07, 0.07), y, v + 0.12 * sin(float(k) * 1.4))
		kit.limb(parent, prev, cur, 0.025, kit.vine_mat, 5)
		if k % 2 == 1:
			kit._mesh_box(parent, Vector3(0.22, 0.012, 0.1), cur, kit.leaf_mat, Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, PI), rng.randf_range(-0.7, 0.7)))
		prev = cur
	kit.mound(parent, prev, 0.06, kit.accent_mat, 1.0)


## Layered hanging (or standing) fern: a stem plus 7 crossed leaf cards at varied angles.
static func _fern(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, hanging: bool) -> void:
	var n := Node3D.new()
	n.name = "Fern"
	n.position = pos
	parent.add_child(n)
	var stem := rng.randf_range(0.4, 1.2) if hanging else 0.0
	var tip := Vector3(0, -stem, 0)
	if hanging:
		kit.limb(n, Vector3.ZERO, tip, 0.012, kit.vine_mat, 4)
	for k in range(7):
		var yaw := float(k) * 0.9 + rng.randf_range(-0.2, 0.2)
		var pitch := rng.randf_range(0.5, 1.1)
		var leaf := kit._mesh_box(n, Vector3(0.55, 0.012, 0.16), tip + Vector3(0, -0.05 if hanging else 0.1, 0), kit.leaf_mat)
		leaf.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, pitch if hanging else -pitch)
		leaf.position += leaf.basis * Vector3(0.22, 0, 0)
