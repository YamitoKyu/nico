extends RefCounted
## Zone 2 - Alte Gießerei: tall steel-truss factory hall (4.2 m), overhead I-beam crane rail with bridge crane,
## chains and hooks, glowing ember pits (-0.65 m) crossed by walkable grate catwalks, riveted buttresses,
## copper pipe manifolds, furnace vents.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const C := 4.0
const T := 0.4
const H := 4.2
const PIT := -0.65


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var i := int(c["i"])
	var j := int(c["j"])
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 6151 + j * 98317 + 5
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	# Pit floor + glowing slag.
	kit._mesh_box(root, Vector3(C, 0.3, C), Vector3(2, PIT - 0.15, 2), kit.steel_dark_mat)
	kit._solid(body, Vector3(C, 0.3, C), Vector3(2, PIT - 0.15, 2))
	var slag := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.2, 3.2)
	pm.material = kit.accent_mat
	slag.mesh = pm
	slag.position = Vector3(2, PIT + 0.06, 2)
	slag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slag.name = "EmberSlag"
	root.add_child(slag)
	kit.accent_light(root, Vector3(2, -0.2, 2), 6.0)
	kit._solid(body, Vector3(C, 0.2, C), Vector3(2, H + 1.3, 2))
	# Walls.
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		if et == 0:
			kit.wall_panel(seg, H, kit.wall_mat, PIT)
			_wall_details(kit, seg, e, s, rng, i, j)
		else:
			kit.door_panel(seg, H, kit.wall_mat, PIT, "flat")
			var sb := StaticBody3D.new()
			seg.add_child(sb)
			var ts := Vector3(kit.OPEN_W, 0.2, T)
			kit._mesh_box(seg, ts, Vector3(2, -0.1, T * 0.5), kit.steel_dark_mat)
			kit._solid(sb, ts, Vector3(2, -0.1, T * 0.5))
	_catwalks(kit, root, body, e)
	_roof(kit, root, e, i, j, rng)


static func _catwalks(kit: KitScript, root: Node3D, body: StaticBody3D, e: Array) -> void:
	var th := 0.12
	kit._mesh_box(root, Vector3(1.6, th, 1.6), Vector3(2, -th * 0.5, 2), kit.steel_dark_mat)
	kit._solid(body, Vector3(1.6, th, 1.6), Vector3(2, -th * 0.5, 2))
	var dirs: Array = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for s in range(4):
		var d: Vector2 = dirs[s]
		var along_z := absf(d.y) > 0.5
		if int(e[s]) != 0:
			var mid := Vector3(2 + d.x * 1.0, -th * 0.5, 2 + d.y * 1.0)
			var size := Vector3(1.6, th, 2.0) if along_z else Vector3(2.0, th, 1.6)
			kit._mesh_box(root, size, mid, kit.steel_dark_mat)
			kit._solid(body, size, mid)
			for k in range(5):
				var off := 0.2 + float(k) * 0.4
				var bpos := Vector3(2 + d.x * off, 0.012, 2 + d.y * off)
				kit._mesh_box(root, Vector3(1.6, 0.035, 0.05) if along_z else Vector3(0.05, 0.035, 1.6), bpos, kit.trim_mat)
			# Side rails along the strip.
			for side in [-0.8, 0.8]:
				var a := Vector3(2 + d.x * 0.8 + (side if along_z else 0.0), 0, 2 + d.y * 0.8 + (0.0 if along_z else side))
				var b := Vector3(2 + d.x * 2.0 + (side if along_z else 0.0), 0, 2 + d.y * 2.0 + (0.0 if along_z else side))
				_rail(kit, root, body, a, b)
		else:
			# Closed side: rail along the square edge.
			var a := Vector3(2 + d.x * 0.8 + (0.8 if not along_z else 0.0) * 0.0, 0, 2 + d.y * 0.8)
			var b := a
			if along_z:
				a = Vector3(2 - 0.8, 0, 2 + d.y * 0.8)
				b = Vector3(2 + 0.8, 0, 2 + d.y * 0.8)
			else:
				a = Vector3(2 + d.x * 0.8, 0, 2 - 0.8)
				b = Vector3(2 + d.x * 0.8, 0, 2 + 0.8)
			_rail(kit, root, body, a, b)


static func _rail(kit: KitScript, root: Node3D, body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	var mid := (a + b) * 0.5
	var yaw := atan2(d.x, d.z)
	kit._mesh_box(root, Vector3(0.1, 0.14, length), mid + Vector3(0, 0.07, 0), kit.hazard_mat, Vector3(0, yaw, 0))
	kit._mesh_box(root, Vector3(0.05, 0.05, length), mid + Vector3(0, 0.95, 0), kit.steel_dark_mat, Vector3(0, yaw, 0))
	kit._mesh_box(root, Vector3(0.04, 0.04, length), mid + Vector3(0, 0.5, 0), kit.steel_dark_mat, Vector3(0, yaw, 0))
	for p in [a, b]:
		kit._mesh_box(root, Vector3(0.07, 0.95, 0.07), p + Vector3(0, 0.475, 0), kit.steel_dark_mat)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.1, 0.95, length)
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0, 0.475, 0))
	body.add_child(cs)


static func _wall_details(kit: KitScript, seg: Node3D, e: Array, s: int, rng: RandomNumberGenerator, i: int, j: int) -> void:
	var sp: Vector2 = kit.side_span(e, s)
	# Riveted steel buttresses.
	for x in [sp.x + 0.28, sp.y - 0.28]:
		kit._mesh_box(seg, Vector3(0.5, H - PIT, 0.5), Vector3(x, (H + PIT) * 0.5, T + 0.2), kit.steel_dark_mat)
		kit._mesh_box(seg, Vector3(0.62, 0.18, 0.62), Vector3(x, 0.1, T + 0.2), kit.trim_mat)
		for row in range(5):
			for dx in [-0.15, 0.15]:
				var riv := kit._mesh_cyl(seg, 0.035, 0.03, Vector3(x + dx, 0.4 + row * 0.7, T + 0.46), kit.trim_mat, -1.0, 8)
				riv.rotation.x = PI * 0.5
	var pick := (i * 3 + j * 5 + s) % 3
	if pick == 0:
		# Copper pipe manifold: two vertical runs and a diagonal feeding an overhead header.
		kit.pipe(seg, Vector3(1.2, PIT + 0.1, T + 0.22), Vector3(1.2, H - 0.5, T + 0.22), 0.14)
		kit.pipe(seg, Vector3(1.55, PIT + 0.1, T + 0.22), Vector3(1.55, 3.2, T + 0.22), 0.1)
		kit.pipe(seg, Vector3(1.55, 3.2, T + 0.22), Vector3(2.9, H - 0.5, T + 0.22), 0.1)
		kit.pipe(seg, Vector3(0.9, H - 0.5, T + 0.22), Vector3(3.1, H - 0.5, T + 0.22), 0.16)
	elif pick == 1:
		# Furnace vent with glowing orange louvers.
		kit._mesh_box(seg, Vector3(1.5, 1.3, 0.16), Vector3(2, 1.5, T + 0.08), kit.steel_dark_mat)
		for k in range(5):
			kit._mesh_box(seg, Vector3(1.25, 0.07, 0.06), Vector3(2, 1.05 + k * 0.2, T + 0.18), kit.accent_mat)
		kit._mesh_box(seg, Vector3(1.6, 0.1, 0.22), Vector3(2, 2.2, T + 0.11), kit.trim_mat)
		kit.accent_light(seg, Vector3(2, 1.5, T + 0.9), 5.0)
	else:
		kit.lantern(seg, Vector3(2.0, 2.4, T), Vector3(0, 0, 1))
		kit.pipe(seg, Vector3(0.7, 3.4, T + 0.2), Vector3(3.3, 3.4, T + 0.2), 0.12)


static func _roof(kit: KitScript, root: Node3D, e: Array, i: int, j: int, rng: RandomNumberGenerator) -> void:
	var along_z := int(e[0]) != 0 or int(e[2]) != 0
	var ax := kit.axis_frame(root, along_z)
	for v in [1.0, 3.0]:
		kit._mesh_box(ax, Vector3(3.2, 0.16, 0.16), Vector3(2, H - 0.08, v), kit.steel_dark_mat)
		kit.beam(ax, Vector3(0.4, H, v), Vector3(2, H + 0.9, v), 0.16, kit.steel_dark_mat)
		kit.beam(ax, Vector3(3.6, H, v), Vector3(2, H + 0.9, v), 0.16, kit.steel_dark_mat)
		kit.beam(ax, Vector3(2, H, v), Vector3(2, H + 0.9, v), 0.1, kit.steel_dark_mat)
		for x in [1.2, 2.8]:
			kit.beam(ax, Vector3(x, H, v), Vector3(x, H + 0.45, v), 0.08, kit.steel_dark_mat)
			kit.beam(ax, Vector3(x, H + 0.45, v), Vector3(2, H, v), 0.08, kit.steel_dark_mat)
		kit._mesh_box(ax, Vector3(0.1, 0.5, 0.1), Vector3(2, H - 0.4, v), kit.steel_dark_mat)
	for x in [0.9, 3.1]:
		kit._mesh_box(ax, Vector3(0.12, 0.12, C), Vector3(x, H + 0.45, 2), kit.steel_dark_mat)
	# I-beam crane rail running along the corridor.
	var ry := 3.55
	kit._mesh_box(ax, Vector3(0.5, 0.06, C), Vector3(2, ry + 0.17, 2), kit.trim_mat)
	kit._mesh_box(ax, Vector3(0.5, 0.06, C), Vector3(2, ry - 0.17, 2), kit.trim_mat)
	kit._mesh_box(ax, Vector3(0.07, 0.3, C), Vector3(2, ry, 2), kit.trim_mat)
	var carriage := (i * 7 + j * 3) % 3 == 0
	if carriage:
		var cz := 2.0
		kit._mesh_box(ax, Vector3(0.95, 0.28, 0.7), Vector3(2, ry - 0.34, cz), kit.steel_dark_mat)
		for dx in [-0.4, 0.4]:
			for dz in [-0.25, 0.25]:
				var wheel := kit._mesh_cyl(ax, 0.1, 0.06, Vector3(2 + dx, ry - 0.17, cz + dz), kit.trim_mat, -1.0, 10)
				wheel.rotation.z = PI * 0.5
		kit._mesh_box(ax, Vector3(0.4, 0.5, 0.4), Vector3(2, ry - 0.73, cz), kit.hazard_mat)
		var link_y := ry - 1.0
		for k in range(6):
			var ln := kit._mesh_box(ax, Vector3(0.09, 0.15, 0.035) if k % 2 == 0 else Vector3(0.035, 0.15, 0.09), Vector3(2, link_y - float(k) * 0.12, cz), kit.steel_dark_mat)
			ln.name = "ChainLink"
		var hook := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.06
		tm.outer_radius = 0.13
		tm.material = kit.steel_dark_mat
		hook.mesh = tm
		hook.position = Vector3(2, link_y - 0.85, cz)
		hook.rotation.x = PI * 0.5
		hook.name = "Hook"
		ax.add_child(hook)
		kit._mesh_cyl(ax, 0.0, 0.18, Vector3(2, link_y - 1.0, cz), kit.steel_dark_mat, 0.05, 6)
	else:
		for k in range(2):
			var cx := rng.randf_range(0.9, 1.3) if k == 0 else rng.randf_range(2.7, 3.1)
			var cz2 := rng.randf_range(0.6, 3.4)
			var length := rng.randf_range(0.8, 1.6)
			for n in range(int(length / 0.12)):
				kit._mesh_box(ax, Vector3(0.07, 0.14, 0.03) if n % 2 == 0 else Vector3(0.03, 0.14, 0.07), Vector3(cx, H - 0.1 - float(n) * 0.12, cz2), kit.steel_dark_mat)


## Heavy generator / casting machinery on an island in the middle of the hall pit.
static func machine(kit: KitScript, parent: Node3D, pos: Vector3) -> void:
	var n := StaticBody3D.new()
	n.name = "CastingMachine"
	n.position = pos
	parent.add_child(n)
	kit._mesh_box(n, Vector3(2.0, 0.65, 2.0), Vector3(0, PIT * 0.5, 0), kit.steel_dark_mat)
	kit._mesh_box(n, Vector3(1.6, 1.3, 1.6), Vector3(0, 0.65, 0), kit.steel_dark_mat)
	kit._mesh_box(n, Vector3(1.75, 0.15, 1.75), Vector3(0, 1.35, 0), kit.trim_mat)
	kit._mesh_cyl(n, 0.52, 1.0, Vector3(0, 1.95, 0), kit.trim_mat, 0.42, 14)
	kit._mesh_cyl(n, 0.2, 1.4, Vector3(0.55, 2.7, 0.55), kit.trim_mat, -1.0, 10)
	kit._mesh_cyl(n, 0.25, 0.12, Vector3(0.55, 3.45, 0.55), kit.accent_mat, -1.0, 10)
	var wheel := kit._mesh_cyl(n, 0.36, 0.07, Vector3(0, 0.95, 0.84), kit.trim_mat, -1.0, 16)
	wheel.rotation.x = PI * 0.5
	for k in range(3):
		var spoke := kit._mesh_box(n, Vector3(0.72, 0.05, 0.05), Vector3(0, 0.95, 0.88), kit.steel_dark_mat)
		spoke.rotation.z = float(k) * PI / 3.0
	for gx in [-0.55, -0.25, 0.55]:
		var g := kit._mesh_cyl(n, 0.09, 0.04, Vector3(gx, 1.15, 0.82), kit.accent_mat, -1.0, 12)
		g.rotation.x = PI * 0.5
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]:
		kit._mesh_box(n, Vector3(0.1, 1.0, 0.1) if dir.x != 0 else Vector3(0.1, 1.0, 0.1), Vector3(dir.x * 0.85, 0.9, dir.z * 0.85), kit.trim_mat)
	kit.pipe(n, Vector3(-0.6, 1.4, -0.6), Vector3(-0.6, 4.1, -0.6), 0.16)
	kit.accent_light(n, Vector3(0, 1.0, 1.2), 7.0)
	kit._solid(n, Vector3(2.0, 0.65, 2.0), Vector3(0, PIT * 0.5, 0))
	kit._solid(n, Vector3(1.6, 2.3, 1.6), Vector3(0, 1.15, 0))
