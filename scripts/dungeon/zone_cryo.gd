extends RefCounted
## Zone 3 - Kryo-Labor: chamfered octagonal sci-fi containment corridor (45 degree bulkhead struts), steel rib rings
## every 2 m, wall-mounted cabinets / consoles / hexagonal stasis pods, jagged ice crystals, hanging icicles.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const C := 4.0
const T := 0.4
const H := 3.3
const D_LOW := 0.7
const D_UP := 0.9


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var i := int(c["i"])
	var j := int(c["j"])
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 3571 + j * 70001 + 3
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	kit._mesh_box(root, Vector3(C, 0.4, C), Vector3(2, -0.2, 2), kit.floor_mat)
	kit._solid(body, Vector3(C, 0.4, C), Vector3(2, -0.2, 2))
	kit._mesh_box(root, Vector3(C, 0.3, C), Vector3(2, H + 0.15, 2), kit.steel_dark_mat)
	kit._solid(body, Vector3(C, 0.3, C), Vector3(2, H + 0.15, 2))
	var along_z := int(e[0]) != 0 or int(e[2]) != 0
	var openings := 0
	for s in range(4):
		if int(e[s]) != 0:
			openings += 1
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		if et == 0:
			kit.wall_panel(seg, H, kit.wall_mat)
			_struts(kit, seg, e, s)
			_bay(kit, seg, e, s, rng, i, j)
		else:
			kit.door_panel(seg, H, kit.wall_mat, 0.0, "octa")
	# Rib rings every 2 m (corridors only).
	var ax := kit.axis_frame(root, along_z)
	var through := openings == 2 and ((int(e[0]) != 0 and int(e[2]) != 0) or (int(e[1]) != 0 and int(e[3]) != 0))
	if through:
		var ring: Array[Vector2] = [Vector2(1.1, 0.0), Vector2(0.4, D_LOW), Vector2(0.4, H - D_UP), Vector2(0.4 + D_UP, H), Vector2(C - 0.4 - D_UP, H), Vector2(C - 0.4, H - D_UP), Vector2(C - 0.4, D_LOW), Vector2(C - 1.1, 0.0)]
		for v in [1.0, 3.0]:
			for k in range(ring.size() - 1):
				var a := ring[k]
				var b := ring[k + 1]
				var d := b - a
				kit._mesh_box(ax, Vector3(d.length() + 0.04, 0.14, 0.18), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, v), kit.trim_mat, Vector3(0, 0, atan2(d.y, d.x)))
		# Insulated cryo ducts with icicles.
		for u in [1.0, 3.0]:
			kit.pipe(ax, Vector3(u, 2.95, 0.1), Vector3(u, 2.95, 3.9), 0.15)
			for k in range(6):
				var len_i := rng.randf_range(0.25, 0.7)
				kit._mesh_cyl(ax, 0.0, len_i, Vector3(u + rng.randf_range(-0.08, 0.08), 2.85 - len_i * 0.5, 0.4 + k * 0.6), kit.ice_mat, 0.05, 5)
	kit.accent_light(root, Vector3(2, 2.6, 2), 6.5)
	# Frost / ice crystals bursting out of corners and seams.
	var corners := [Vector2(0.9, 0.9), Vector2(3.1, 0.9), Vector2(0.9, 3.1), Vector2(3.1, 3.1)]
	for k in range(2):
		var cn: Vector2 = corners[(i + j + k * 2) % 4]
		_ice_cluster(kit, root, Vector3(cn.x, 0.15, cn.y), rng)


static func _struts(kit: KitScript, seg: Node3D, e: Array, s: int) -> void:
	var sp: Vector2 = kit.side_span(e, s)
	var len_s := sp.y - sp.x
	var cx := (sp.x + sp.y) * 0.5
	var sb := StaticBody3D.new()
	seg.add_child(sb)
	for spec in [[0.0, D_LOW, kit.trim_mat], [H, D_UP, kit.trim_mat]]:
		var y: float = spec[0]
		var d: float = spec[1]
		var sz := d * 1.4142
		kit._mesh_box(seg, Vector3(len_s, sz, sz), Vector3(cx, y, T), spec[2], Vector3(PI * 0.25, 0, 0))
		kit._solid(sb, Vector3(len_s, sz, sz), Vector3(cx, y, T), Vector3(PI * 0.25, 0, 0))
		var face_y := y + d * 0.5 if y < 1.0 else y - d * 0.5
		kit._mesh_box(seg, Vector3(len_s - 0.1, 0.045, 0.045), Vector3(cx, face_y, T + d * 0.5), kit.accent_mat)


static func _bay(kit: KitScript, seg: Node3D, e: Array, s: int, rng: RandomNumberGenerator, i: int, j: int) -> void:
	if (i * 5 + j * 3 + s) % 2 != 0:
		return
	var kind := (i + j * 2 + s) % 3
	var sb := StaticBody3D.new()
	seg.add_child(sb)
	# Recessed bay frame.
	kit._mesh_box(seg, Vector3(3.0, 1.9, 0.08), Vector3(2, 1.6, T + 0.04), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(3.14, 0.08, 0.14), Vector3(2, 2.58, T + 0.07), kit.trim_mat)
	kit._mesh_box(seg, Vector3(3.14, 0.08, 0.14), Vector3(2, 0.64, T + 0.07), kit.trim_mat)
	if kind == 0:
		# Angular heavy steel cryo-containers / ribbed cooling cabinets.
		for x in [0.95, 2.0, 3.05]:
			kit._mesh_box(seg, Vector3(0.9, 1.5, 0.38), Vector3(x, 1.6, T + 0.27), kit.trim_mat)
			for k in range(6):
				kit._mesh_box(seg, Vector3(0.8, 0.04, 0.06), Vector3(x, 1.0 + k * 0.22, T + 0.49), kit.steel_dark_mat)
			kit._mesh_box(seg, Vector3(0.12, 0.12, 0.04), Vector3(x + 0.28, 2.15, T + 0.48), kit.accent_mat)
		kit._solid(sb, Vector3(3.0, 1.5, 0.38), Vector3(2, 1.6, T + 0.27))
	elif kind == 1:
		# Slanted control console with glowing blue indicator panels.
		kit._mesh_box(seg, Vector3(2.4, 0.8, 0.5), Vector3(2, 0.4, T + 0.55), kit.steel_dark_mat)
		var top := kit._mesh_box(seg, Vector3(2.4, 0.07, 0.62), Vector3(2, 0.95, T + 0.6), kit.trim_mat)
		top.rotation.x = -0.55
		var scr := kit._mesh_box(seg, Vector3(2.0, 0.04, 0.4), Vector3(2, 0.99, T + 0.62), kit.accent_mat)
		scr.rotation.x = -0.55
		kit._mesh_box(seg, Vector3(2.2, 0.7, 0.06), Vector3(2, 1.75, T + 0.1), kit.accent_mat)
		kit._solid(sb, Vector3(2.4, 1.0, 0.7), Vector3(2, 0.5, T + 0.55))
	else:
		# Tall hexagonal frosted stasis pods with steel caps and glowing cores.
		for x in [1.1, 2.9]:
			hex_pod(kit, seg, Vector3(x, 0.0, T + 0.62))


static func hex_pod(kit: KitScript, parent: Node3D, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "StasisPod"
	body.position = pos
	parent.add_child(body)
	kit._mesh_cyl(body, 0.46, 0.22, Vector3(0, 0.11, 0), kit.trim_mat, -1.0, 6)
	kit._mesh_cyl(body, 0.46, 0.22, Vector3(0, 2.29, 0), kit.trim_mat, -1.0, 6)
	kit._mesh_cyl(body, 0.4, 2.1, Vector3(0, 1.2, 0), kit.glass_mat, -1.0, 6)
	kit._mesh_cyl(body, 0.15, 1.9, Vector3(0, 1.2, 0), kit.accent_mat, -1.0, 8)
	kit._mesh_cyl(body, 0.43, 0.06, Vector3(0, 0.3, 0), kit.steel_dark_mat, -1.0, 6)
	kit._mesh_cyl(body, 0.43, 0.06, Vector3(0, 2.1, 0), kit.steel_dark_mat, -1.0, 6)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.45
	sh.height = 2.4
	cs.shape = sh
	cs.position = Vector3(0, 1.2, 0)
	body.add_child(cs)


static func _ice_cluster(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.name = "IceCluster"
	n.position = pos
	parent.add_child(n)
	for k in range(6):
		var h := rng.randf_range(0.5, 1.5)
		var shard := kit._mesh_cyl(n, rng.randf_range(0.09, 0.2), h, Vector3(rng.randf_range(-0.25, 0.25), h * 0.5, rng.randf_range(-0.25, 0.25)), kit.ice_mat, 0.0, 5 + k % 2)
		shard.rotation = Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.0, PI), rng.randf_range(-0.45, 0.45))
