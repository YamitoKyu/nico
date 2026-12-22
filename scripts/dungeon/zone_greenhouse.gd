extends RefCounted
## Zone 1 - Gewächshaus-Trakt: curved wrought-iron conservatory vault with real glazing (greenhouse_glass shader),
## masonry planter beds with sculpted soil, multi-frond ferns, broadleaf shrubs, twisting flowering vines, hanging baskets.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const Lib := preload("res://scripts/dungeon/prop_lib.gd")
const C := 4.0
const T := 0.4
const WALL_LOW := 1.4
const WALL_TOP := 3.0
const CROWN := 4.7

static var _frond: ArrayMesh
static var _leaf: ArrayMesh


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var i := int(c["i"])
	var j := int(c["j"])
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919 + j * 104729 + 11
	var body := StaticBody3D.new()
	body.name = "FloorBody"
	root.add_child(body)
	kit._mesh_box(root, Vector3(C, 0.4, C), Vector3(2, -0.2, 2), kit.floor_mat)
	kit._solid(body, Vector3(C, 0.4, C), Vector3(2, -0.2, 2))
	kit._solid(body, Vector3(C, 0.2, C), Vector3(2, CROWN + 0.25, 2))
	_floor_detail(kit, root, rng)
	var openings := 0
	for s in range(4):
		if int(e[s]) != 0:
			openings += 1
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
			kit._mesh_box(seg, Vector3(kit.OPEN_W + 0.3, 0.1, 0.14), Vector3(2, 0.05, T * 0.5), kit.coping_mat)
	_vault(kit, root, e, along_z, rng)
	if (i + j) % 2 == 0:
		kit.accent_light(root, Vector3(2, 4.1, 2), 7.0)
	else:
		kit.hanging_lantern(root, Vector3(2.0, CROWN - 0.1, 2.0))
	# Hanging baskets.
	if (i * 3 + j) % 2 == 0:
		_basket(kit, root, Vector3(2.0 + rng.randf_range(-0.9, 0.9), CROWN - 0.95, 2.0 + rng.randf_range(-1.0, 1.0)), rng)
	# Potted shrubs in free corners, loot niche in dead ends.
	if openings == 1:
		kit.pedestal_orb(root, Vector3(2, 0, 2))
		_pot(kit, root, Vector3(0.8, 0, 3.2), rng)
		_pot(kit, root, Vector3(3.2, 0, 0.8), rng)
	elif (i * 5 + j * 3) % 4 == 0:
		var corners := [Vector3(0.75, 0, 0.75), Vector3(3.25, 0, 0.75), Vector3(0.75, 0, 3.25), Vector3(3.25, 0, 3.25)]
		var cn: Vector3 = corners[(i + j) % 4]
		if _corner_free(e, (i + j) % 4):
			_pot(kit, root, cn, rng)


static func _corner_free(e: Array, idx: int) -> bool:
	# corners: 0 NW, 1 NE, 2 SW, 3 SE; free when neither adjacent side is a planter wall bed (closed) or the cell is a crossing
	var sides: Array = [[0, 3], [0, 1], [2, 3], [2, 1]]
	var pair: Array = sides[idx]
	return int(e[pair[0]]) != 0 or int(e[pair[1]]) != 0


static func _floor_detail(kit: KitScript, root: Node3D, rng: RandomNumberGenerator) -> void:
	for k in range(6):
		kit._mesh_box(root, Vector3(rng.randf_range(0.4, 0.9), 0.05, rng.randf_range(0.35, 0.8)), Vector3(rng.randf_range(0.7, 3.3), 0.012, rng.randf_range(0.7, 3.3)), kit.floor_mat, Vector3(0, rng.randf_range(0.0, PI), 0))
	for k in range(2):
		var len_c := rng.randf_range(0.8, 1.8)
		kit._mesh_box(root, Vector3(len_c, 0.012, 0.025), Vector3(rng.randf_range(0.8, 3.2), 0.03, rng.randf_range(0.8, 3.2)), kit.humus_mat, Vector3(0, rng.randf_range(0.0, PI), 0))
	if rng.randf() < 0.45:
		kit.moss_patch(root, Vector3(rng.randf_range(1.0, 3.0), 0.02, rng.randf_range(1.0, 3.0)), Vector3.UP, rng.randf_range(0.35, 0.6))


static func _glass_wall(kit: KitScript, seg: Node3D) -> void:
	kit.wall_panel(seg, WALL_LOW, kit.wall_mat)
	var gb := StaticBody3D.new()
	seg.add_child(gb)
	var gh := WALL_TOP - WALL_LOW
	kit._solid(gb, Vector3(C, gh, T), Vector3(2, (WALL_TOP + WALL_LOW) * 0.5, T * 0.5))
	# Stone sill + iron base rail.
	kit._mesh_box(seg, Vector3(C, 0.08, T + 0.16), Vector3(2, WALL_LOW + 0.04, T * 0.5), kit.coping_mat)
	kit._mesh_box(seg, Vector3(C, 0.1, 0.16), Vector3(2, WALL_LOW + 0.13, T * 0.5), kit.trim_mat)
	# The glass pane band.
	kit._mesh_box(seg, Vector3(C, gh - 0.2, 0.025), Vector3(2, (WALL_TOP + WALL_LOW) * 0.5 - 0.02, T * 0.5), kit.gh_glass_mat)
	# Wrought-iron frame: mullions every metre, two transoms, head rail.
	for k in range(5):
		var x := 0.035 + float(k) * 0.9825
		kit._mesh_box(seg, Vector3(0.07, gh, 0.14), Vector3(x, (WALL_TOP + WALL_LOW) * 0.5, T * 0.5), kit.trim_mat)
		kit._mesh_box(seg, Vector3(0.16, gh, 0.04), Vector3(x, (WALL_TOP + WALL_LOW) * 0.5, T * 0.5 + 0.07), kit.trim_mat)
	for y in [WALL_LOW + 0.53, WALL_LOW + 1.06]:
		kit._mesh_box(seg, Vector3(C, 0.05, 0.1), Vector3(2, y, T * 0.5), kit.trim_mat)
		for k in range(5):
			Lib.ball(kit, seg, 0.04, Vector3(0.035 + float(k) * 0.9825, y, T * 0.5 + 0.08), kit.trim_mat, Vector3.ONE, 5)
	kit._mesh_box(seg, Vector3(C, 0.1, 0.18), Vector3(2, WALL_TOP - 0.05, T * 0.5), kit.trim_mat)
	# Pointed finials on the head rail.
	for k in range(5):
		kit._mesh_cyl(seg, 0.05, 0.16, Vector3(0.035 + float(k) * 0.9825, WALL_TOP + 0.04, T * 0.5), kit.trim_mat, 0.0, 4)


static func _planter(kit: KitScript, seg: Node3D, e: Array, s: int, rng: RandomNumberGenerator) -> void:
	var sp: Vector2 = kit.side_span(e, s)
	var plen := sp.y - sp.x
	var cx := (sp.x + sp.y) * 0.5
	var pb := StaticBody3D.new()
	seg.add_child(pb)
	var size := Vector3(plen, 0.5, 0.62)
	var pos := Vector3(cx, 0.25, T + 0.31)
	kit._mesh_box(seg, size, pos, kit.wall_mat)
	kit._solid(pb, Vector3(plen, 0.62, 0.7), Vector3(cx, 0.31, T + 0.35))
	# Stone coping with a beveled front edge, timber edging and corner posts.
	kit._mesh_box(seg, Vector3(plen + 0.08, 0.06, 0.74), Vector3(cx, 0.53, T + 0.35), kit.coping_mat)
	var bev := kit._mesh_box(seg, Vector3(plen + 0.08, 0.07, 0.07), Vector3(cx, 0.52, T + 0.73), kit.coping_mat)
	bev.rotation.x = PI * 0.25
	kit._mesh_box(seg, Vector3(plen - 0.1, 0.14, 0.04), Vector3(cx, 0.3, T + 0.64), kit.prop_mat)
	for xe in [sp.x + 0.09, sp.y - 0.09]:
		kit._mesh_box(seg, Vector3(0.15, 0.7, 0.15), Vector3(xe, 0.35, T + 0.63), kit.wall_mat)
		kit._mesh_cyl(seg, 0.12, 0.1, Vector3(xe, 0.75, T + 0.63), kit.coping_mat, 0.0, 4).rotation.y = PI * 0.25
	# Soil: layered humus, sculpted mounds, furrows, pebbles, roots, mossy patches.
	kit._mesh_box(seg, Vector3(plen - 0.16, 0.1, 0.5), Vector3(cx, 0.52, T + 0.3), kit.humus_mat)
	for k in range(8):
		var mat: Material = kit.soil_mat if k % 3 != 0 else kit.humus_mat
		kit.mound(seg, Vector3(sp.x + rng.randf_range(0.25, plen - 0.25), 0.57, T + rng.randf_range(0.14, 0.5)), rng.randf_range(0.12, 0.26), mat, rng.randf_range(0.35, 0.6))
	for k in range(3):
		var fz := T + 0.14 + float(k) * 0.17
		kit._mesh_box(seg, Vector3(plen * 0.75, 0.025, 0.05), Vector3(cx + rng.randf_range(-0.1, 0.1), 0.585, fz), kit.humus_mat, Vector3(0, rng.randf_range(-0.05, 0.05), 0))
	for k in range(7):
		Lib.ball(kit, seg, rng.randf_range(0.025, 0.055), Vector3(sp.x + rng.randf_range(0.15, plen - 0.15), 0.585, T + rng.randf_range(0.12, 0.52)), kit.pebble_mat, Vector3(1, 0.6, 1), 5)
	for k in range(2):
		var rx := sp.x + rng.randf_range(0.3, plen - 0.3)
		var rz := T + rng.randf_range(0.2, 0.45)
		var p0 := Vector3(rx, 0.58, rz)
		for q in range(3):
			var p1 := p0 + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.02, 0.06) * (1.0 if q == 0 else -0.4), rng.randf_range(-0.08, 0.1))
			kit.limb(seg, p0, p1, 0.018 - 0.004 * q, kit.root_mat, 4)
			p0 = p1
	for k in range(3):
		kit.mound(seg, Vector3(sp.x + rng.randf_range(0.25, plen - 0.25), 0.585, T + rng.randf_range(0.16, 0.48)), rng.randf_range(0.12, 0.2), kit.moss_soft_mat, 0.35)
	for k in range(2):
		kit.mound(seg, Vector3(sp.x + rng.randf_range(0.25, plen - 0.25), 0.59, T + rng.randf_range(0.16, 0.48)), rng.randf_range(0.1, 0.17), kit.accent_mat, 0.5)
	# Planting: fern rosettes, one broadleaf shrub, a few flowering stems.
	var nfern := 2 if plen > 2.0 else 1
	for k in range(nfern):
		fern(kit, seg, Vector3(sp.x + (float(k) + 0.5) * plen / float(nfern + 1) + rng.randf_range(-0.2, 0.2), 0.58, T + rng.randf_range(0.25, 0.4)), rng, rng.randf_range(0.8, 1.2), false)
	shrub(kit, seg, Vector3(sp.x + plen * rng.randf_range(0.55, 0.85), 0.58, T + 0.3), rng, 1.0)
	for k in range(3):
		_flower(kit, seg, Vector3(sp.x + rng.randf_range(0.25, plen - 0.25), 0.58, T + rng.randf_range(0.18, 0.46)), rng)


# ----------------------------------------------------------------------------------------------
# Plant meshes
# ----------------------------------------------------------------------------------------------

static func frond_mesh() -> ArrayMesh:
	if _frond != null:
		return _frond
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var length := 0.75
	var width := 0.11
	var pl: Array[Vector3] = []
	var pr: Array[Vector3] = []
	for k in range(segs + 1):
		var t := float(k) / float(segs)
		var cx := length * t
		var cy := length * (0.85 * t - 1.1 * t * t)
		var w := width * sin(PI * pow(t, 0.75)) * (1.0 if k % 2 == 0 else 0.68)
		if k == segs:
			w = 0.0
		pl.append(Vector3(cx, cy + w * 0.35, -w))
		pr.append(Vector3(cx, cy + w * 0.35, w))
	for k in range(segs):
		var a := Vector2(float(k) / float(segs), 0.0)
		var b := Vector2(float(k + 1) / float(segs), 1.0)
		var vs: Array = [[pl[k], Vector2(a.x, 0.0)], [pr[k], Vector2(a.x, 1.0)], [pl[k + 1], Vector2(b.x, 0.0)], [pr[k], Vector2(a.x, 1.0)], [pr[k + 1], Vector2(b.x, 1.0)], [pl[k + 1], Vector2(b.x, 0.0)]]
		for v in vs:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	st.generate_normals()
	_frond = st.commit()
	return _frond


static func leaf_mesh() -> ArrayMesh:
	if _leaf != null:
		return _leaf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(0, 0, 0)
	var m := Vector3(0.09, 0.02, 0)
	var l := Vector3(0.09, 0.0, -0.055)
	var r := Vector3(0.09, 0.0, 0.055)
	var t := Vector3(0.24, -0.03, 0)
	var tris: Array = [[a, l, m], [a, m, r], [l, t, m], [m, t, r]]
	for tri in tris:
		for p in tri:
			st.set_uv(Vector2(p.x * 4.0, p.z * 8.0 + 0.5))
			st.add_vertex(p)
	st.generate_normals()
	_leaf = st.commit()
	return _leaf


static func _leaf_instance(kit: KitScript, parent: Node3D, pos: Vector3, basis: Basis, scale: float, mat_idx: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = leaf_mesh()
	mi.material_override = kit.leaf_mats[mat_idx % kit.leaf_mats.size()]
	mi.transform = Transform3D(basis.scaled(Vector3.ONE * scale), pos)
	parent.add_child(mi)


static func fern(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, scale: float, hanging: bool) -> void:
	var n := Node3D.new()
	n.name = "Fern"
	n.position = pos
	parent.add_child(n)
	var count := 11
	for k in range(count):
		var yaw := TAU * float(k) / float(count) + rng.randf_range(-0.2, 0.2)
		var tilt := rng.randf_range(0.15, 0.85) if not hanging else rng.randf_range(-0.9, -0.2)
		var mi := MeshInstance3D.new()
		mi.mesh = frond_mesh()
		mi.material_override = kit.leaf_mats[k % 3]
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), tilt)
		mi.transform = Transform3D(b.scaled(Vector3.ONE * scale * rng.randf_range(0.75, 1.15)), Vector3(0, 0.02, 0))
		n.add_child(mi)
	# Small inner curl so the rosette has a tight heart.
	Lib.ball(kit, n, 0.05 * scale, Vector3(0, 0.03, 0), kit.moss_soft_mat, Vector3(1, 0.7, 1), 5)


static func shrub(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, scale: float) -> void:
	var n := Node3D.new()
	n.name = "Shrub"
	n.position = pos
	parent.add_child(n)
	var stem_h := 0.32 * scale
	kit.limb(n, Vector3.ZERO, Vector3(0.02, stem_h, 0.0), 0.022, kit.root_mat, 5, 0.014)
	for k in range(18):
		var yaw := rng.randf_range(0.0, TAU)
		var pitch := rng.randf_range(0.2, 1.2)
		var lift := rng.randf_range(0.12, 0.34) * scale
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), pitch)
		_leaf_instance(kit, n, Vector3(0, lift, 0), b, rng.randf_range(1.6, 2.4) * scale, k)
	for k in range(3):
		Lib.ball(kit, n, 0.03, Vector3(rng.randf_range(-0.12, 0.12), stem_h + rng.randf_range(0.0, 0.12), rng.randf_range(-0.12, 0.12)), kit.blossom_mats[rng.randi() % 3], Vector3.ONE, 5)


static func _flower(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(0.25, 0.5)
	var top := pos + Vector3(rng.randf_range(-0.05, 0.05), h, rng.randf_range(-0.05, 0.05))
	kit.limb(parent, pos, top, 0.01, kit.vine_mat, 4)
	var bm: Material = kit.blossom_mats[rng.randi() % 3]
	for k in range(5):
		var a := TAU * float(k) / 5.0
		var p := kit._mesh_box(parent, Vector3(0.07, 0.012, 0.035), top + Vector3(cos(a) * 0.04, 0.0, sin(a) * 0.04), bm, Vector3(0, -a, 0.3))
		p.name = "Petal"
	Lib.ball(kit, parent, 0.02, top + Vector3(0, 0.01, 0), kit.brass_mat, Vector3.ONE, 4)
	_leaf_instance(kit, parent, pos + Vector3(0, 0.08, 0), Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3(0, 0, 1), 0.6), 1.2, rng.randi() % 3)


static func _pot(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var body := StaticBody3D.new()
	body.name = "Pot"
	body.position = pos
	parent.add_child(body)
	kit._mesh_cyl(body, 0.15, 0.36, Vector3(0, 0.18, 0), kit.pot_mat, 0.22, 10)
	kit._mesh_cyl(body, 0.235, 0.06, Vector3(0, 0.38, 0), kit.pot_mat, -1.0, 10)
	kit._mesh_cyl(body, 0.2, 0.03, Vector3(0, 0.395, 0), kit.humus_mat, -1.0, 10)
	Lib.col_cyl(body, 0.26, 0.9, Vector3(0, 0.45, 0))
	if rng.randf() < 0.5:
		shrub(kit, body, Vector3(0, 0.4, 0), rng, 1.5)
	else:
		fern(kit, body, Vector3(0, 0.4, 0), rng, 1.3, false)


static func _basket(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "HangingBasket"
	n.position = pos
	parent.add_child(n)
	kit._mesh_cyl(n, 0.1, 0.16, Vector3(0, 0, 0), kit.trim_mat, 0.22, 8)
	kit._mesh_cyl(n, 0.24, 0.03, Vector3(0, 0.09, 0), kit.trim_mat, -1.0, 8)
	var top := Vector3(0, CROWN - 0.12 - pos.y, 0)
	for k in range(3):
		var a := TAU * float(k) / 3.0
		kit.limb(n, Vector3(cos(a) * 0.23, 0.09, sin(a) * 0.23), top, 0.008, kit.trim_mat, 4)
	kit._mesh_cyl(n, 0.05, 0.05, top, kit.trim_mat, -1.0, 6)
	fern(kit, n, Vector3(0, 0.08, 0), rng, 1.0, false)
	fern(kit, n, Vector3(0, 0.05, 0), rng, 1.0, true)
	for k in range(4):
		var a := rng.randf_range(0.0, TAU)
		var ln := rng.randf_range(0.35, 0.7)
		kit.limb(n, Vector3(cos(a) * 0.18, 0.05, sin(a) * 0.18), Vector3(cos(a) * 0.2, 0.05 - ln, sin(a) * 0.2), 0.008, kit.moss_soft_mat, 4)


# ----------------------------------------------------------------------------------------------
# Vault
# ----------------------------------------------------------------------------------------------

static func _vault(kit: KitScript, root: Node3D, e: Array, along_z: bool, rng: RandomNumberGenerator) -> void:
	var ax := kit.axis_frame(root, along_z)
	var pts: Array[Vector2] = []
	for k in range(13):
		var a := PI * float(k) / 12.0
		pts.append(Vector2(2.0 - 1.6 * cos(a), WALL_TOP + (CROWN - WALL_TOP) * sin(a)))
	kit.vault_surface(ax, pts, C, kit.gh_glass_mat)
	var end_sides: Array = [0, 2] if along_z else [3, 1]
	var ribs: Array = [0.0, 1.0, 2.0, 3.0]
	for idx in range(2):
		if int(e[end_sides[idx]]) == 0:
			kit.gable(ax, pts, 0.0 if idx == 0 else C, 1.0 if idx == 0 else -1.0, WALL_TOP, kit.gh_glass_mat)
			if idx == 1:
				ribs.append(4.0)
	for v in ribs:
		var primary := int(v) % 2 == 0
		var th := 0.16 if primary else 0.09
		for k in range(pts.size() - 1):
			var a := pts[k]
			var b := pts[k + 1]
			var d := b - a
			var mid := (a + b) * 0.5
			kit._mesh_box(ax, Vector3(d.length() + 0.04, th, th), Vector3(mid.x, mid.y - 0.03, v), kit.trim_mat, Vector3(0, 0, atan2(d.y, d.x)))
		if primary:
			for k in [2, 4, 6, 8, 10]:
				Lib.ball(kit, ax, 0.055, Vector3(pts[k].x, pts[k].y - 0.03, v), kit.trim_mat, Vector3.ONE, 5)
	# Purlins running along the vault frame the individual panes.
	for k in [2, 4, 6, 8, 10]:
		var thick := 0.13 if k == 6 else 0.07
		kit._mesh_box(ax, Vector3(thick, thick, C), Vector3(pts[k].x, pts[k].y - 0.03, 2.0), kit.trim_mat)
	for xs in [pts[0].x, pts[12].x]:
		kit._mesh_box(ax, Vector3(0.16, 0.16, C), Vector3(xs, WALL_TOP + 0.04, 2.0), kit.trim_mat)
	# Vines twisting along the primary ribs, hanging moss.
	for v in [0.0, 2.0]:
		if rng.randf() < 0.8:
			_vine_strand(kit, ax, pts, v + 0.1, rng, rng.randf_range(0.0, 3.0))
	for k in range(4):
		var pk := pts[rng.randi_range(3, 9)]
		var hv := rng.randf_range(0.3, 3.7)
		var ln := rng.randf_range(0.3, 0.8)
		kit.limb(ax, Vector3(pk.x, pk.y - 0.08, hv), Vector3(pk.x + rng.randf_range(-0.05, 0.05), pk.y - 0.08 - ln, hv), 0.01, kit.moss_soft_mat, 4)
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
		var inward := Vector2(2.0 - p.x, 2.0 - p.y + 1.0).normalized() * (0.07 + 0.05 * sin(float(k) * 1.3 + phase))
		var cur := Vector3(p.x + inward.x * 0.6, p.y - 0.06 + inward.y * 0.4, v + 0.16 * sin(float(k) * 1.1 + phase))
		if k > 0:
			kit.limb(parent, prev, cur, 0.026, kit.vine_mat, 5, 0.02)
			if k % 2 == 0:
				for q in range(2):
					var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3(0, 0, 1), rng.randf_range(-1.2, 0.2))
					_leaf_instance(kit, parent, cur, b, rng.randf_range(1.2, 1.9), rng.randi() % 3)
			if k % 4 == 1:
				Lib.ball(kit, parent, 0.035, cur + Vector3(0, -0.04, 0.03), kit.blossom_mats[rng.randi() % 3], Vector3.ONE, 5)
		prev = cur


static func _drape(kit: KitScript, parent: Node3D, u: float, v: float, rng: RandomNumberGenerator) -> void:
	var prev := Vector3(u, WALL_TOP, v)
	var y := WALL_TOP
	for k in range(6):
		y -= rng.randf_range(0.2, 0.3)
		var cur := Vector3(u + rng.randf_range(-0.07, 0.07), y, v + 0.12 * sin(float(k) * 1.4))
		kit.limb(parent, prev, cur, 0.022, kit.vine_mat, 4)
		if k % 2 == 1:
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3(0, 0, 1), rng.randf_range(-1.0, 0.2))
			_leaf_instance(kit, parent, cur, b, rng.randf_range(1.2, 1.7), rng.randi() % 3)
		prev = cur
	kit.mound(parent, prev, 0.05, kit.accent_mat, 1.0)
