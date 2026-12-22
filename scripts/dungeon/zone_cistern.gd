extends RefCounted
## Zone 4 - Versunkene Sandstein-Zisterne: Romanesque sandstone vaults, raised walkable ledges (+0.25 m) with wide
## stone steps descending into recessed open water basins (floor -0.35 m, water -0.05 m), massive stepped colonnade
## pillars in the basin, stone water spouts, fallen masonry. Corridors are dry causeways flanked by water channels.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const C := 4.0
const T := 0.4
const TOP := 0.25
const BASIN := -0.35
const WATER := -0.05
const CORR_H := 3.6
const HALL_H := 4.4


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var nz: Array = c["nz"]
	var i := int(c["i"])
	var j := int(c["j"])
	var hall: bool = c["hall"]
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 4421 + j * 90001 + 9
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	kit._mesh_box(root, Vector3(C, 0.4, C), Vector3(2, BASIN - 0.2, 2), kit.floor_mat)
	kit._solid(body, Vector3(C, 0.4, C), Vector3(2, BASIN - 0.2, 2))
	var wmi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(C, C)
	pm.material = kit.water_mat
	wmi.mesh = pm
	wmi.position = Vector3(2, WATER, 2)
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wmi.name = "Water"
	root.add_child(wmi)
	var h := HALL_H if hall else CORR_H
	kit._solid(body, Vector3(C, 0.2, C), Vector3(2, h + 0.3, 2))
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		if et == 0:
			kit.wall_panel(seg, h, kit.wall_mat, BASIN)
		else:
			kit.door_panel(seg, h, kit.wall_mat, BASIN, "round")
	if hall:
		_hall(kit, root, e, c, h, rng)
	else:
		_corridor(kit, root, body, e, nz, h, rng)


static func _arc(spring: float, crown: float, x0: float, x1: float, segs: int) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var xc := (x0 + x1) * 0.5
	var hw := (x1 - x0) * 0.5
	for k in range(segs + 1):
		var a := PI * float(k) / float(segs)
		pts.append(Vector2(xc - hw * cos(a), spring + (crown - spring) * sin(a)))
	return pts


## Thick stone arch ring (+ keystone) in the local XY plane at depth z.
static func _ring(kit: KitScript, parent: Node3D, pts: Array[Vector2], z: float, thick: float, depth: float) -> void:
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var d := b - a
		var mid := (a + b) * 0.5
		var n := Vector2(d.y, -d.x).normalized()
		kit._mesh_box(parent, Vector3(d.length() + 0.04, thick, depth), Vector3(mid.x + n.x * thick * 0.5, mid.y + n.y * thick * 0.5, z), kit.wall_mat, Vector3(0, 0, atan2(d.y, d.x)))
	var top := pts[pts.size() / 2]
	kit._mesh_box(parent, Vector3(0.38, thick + 0.25, depth + 0.1), Vector3(top.x, top.y + thick * 0.5 + 0.05, z), kit.floor_mat)


static func _corridor(kit: KitScript, root: Node3D, body: StaticBody3D, e: Array, nz: Array, h: float, rng: RandomNumberGenerator) -> void:
	var ch := 0.6
	var xa := 0.0 if int(e[3]) != 0 else T + ch
	var xb := C if int(e[1]) != 0 else C - T - ch
	var za := 0.0 if int(e[0]) != 0 else T + ch
	var zb := C if int(e[2]) != 0 else C - T - ch
	var ramps: Array = []
	for s in range(4):
		if int(e[s]) != 0 and String(nz[s]) != "" and String(nz[s]) != "cistern":
			ramps.append(s)
	var cx0 := xa
	var cx1 := xb
	var cz0 := za
	var cz1 := zb
	for s in ramps:
		match int(s):
			0: za = 0.9; cz0 = 1.4
			1: xb = C - 0.9; cx1 = C - 1.4
			2: zb = C - 0.9; cz1 = C - 1.4
			3: xa = 0.9; cx0 = 1.4
	# Raised dry causeway: visual slab + collision (collision starts after the ramp).
	kit._mesh_box(root, Vector3(xb - xa, TOP - BASIN, zb - za), Vector3((xa + xb) * 0.5, (TOP + BASIN) * 0.5, (za + zb) * 0.5), kit.wall_mat)
	kit._mesh_box(root, Vector3(xb - xa + 0.0, 0.03, zb - za), Vector3((xa + xb) * 0.5, TOP + 0.005, (za + zb) * 0.5), kit.floor_mat)
	kit._solid(body, Vector3(cx1 - cx0, TOP - BASIN, cz1 - cz0), Vector3((cx0 + cx1) * 0.5, (TOP + BASIN) * 0.5, (cz0 + cz1) * 0.5))
	for s in ramps:
		var sx := (xa + xb) * 0.5
		var sz := (za + zb) * 0.5
		match int(s):
			0:
				kit._mesh_box(root, Vector3(xb - xa, 0.12 - BASIN, 0.9), Vector3(sx, (0.12 + BASIN) * 0.5, 0.45), kit.wall_mat)
				kit.ramp(body, Vector3(sx, 0.0, 0.0), Vector3(sx, TOP, 1.4), xb - xa)
			1:
				kit._mesh_box(root, Vector3(0.9, 0.12 - BASIN, zb - za), Vector3(C - 0.45, (0.12 + BASIN) * 0.5, sz), kit.wall_mat)
				kit.ramp(body, Vector3(C, 0.0, sz), Vector3(C - 1.4, TOP, sz), zb - za)
			2:
				kit._mesh_box(root, Vector3(xb - xa, 0.12 - BASIN, 0.9), Vector3(sx, (0.12 + BASIN) * 0.5, C - 0.45), kit.wall_mat)
				kit.ramp(body, Vector3(sx, 0.0, C), Vector3(sx, TOP, C - 1.4), xb - xa)
			3:
				kit._mesh_box(root, Vector3(0.9, 0.12 - BASIN, zb - za), Vector3(0.45, (0.12 + BASIN) * 0.5, sz), kit.wall_mat)
				kit.ramp(body, Vector3(0.0, 0.0, sz), Vector3(1.4, TOP, sz), zb - za)
	# Romanesque barrel vault with arch rings and keystones.
	var along_z := int(e[0]) != 0 or int(e[2]) != 0
	var ax := kit.axis_frame(root, along_z)
	var pts := _arc(2.0, h, 0.4, C - 0.4, 14)
	kit.vault_surface(ax, pts, C, kit.wall_mat)
	for v in [0.25, 2.0, 3.75]:
		_ring(kit, ax, pts, v, 0.38, 0.45)
	# Lanterns, moss and drains on the dry walkway / channel walls.
	for s in range(4):
		if int(e[s]) == 0 and (int(e[0]) + s * 2 + int(e[1])) % 2 == 0:
			kit.lantern(kit.seg_node(root, s), Vector3(2.0, 2.3, T), Vector3(0, 0, 1))
	kit.accent_light(root, Vector3(2, 0.7, 2), 6.0)
	if rng.randf() < 0.6:
		kit.floor_grate(root, Vector3(2, TOP + 0.01, 2), 0.7)


static func _hall(kit: KitScript, root: Node3D, e: Array, c: Dictionary, h: float, rng: RandomNumberGenerator) -> void:
	var hx := int(c["hx"])
	var hy := int(c["hy"])
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		var sb := StaticBody3D.new()
		seg.add_child(sb)
		# Raised perimeter ledge + two wide steps + smooth ramp collision down into the basin.
		kit._mesh_box(seg, Vector3(C, TOP - BASIN, 0.7), Vector3(2, (TOP + BASIN) * 0.5, T + 0.35), kit.wall_mat)
		kit._mesh_box(seg, Vector3(C, 0.04, 0.72), Vector3(2, TOP + 0.01, T + 0.35), kit.floor_mat)
		kit._mesh_box(seg, Vector3(C, STEPY(1) - BASIN, 0.5), Vector3(2, (STEPY(1) + BASIN) * 0.5, T + 0.95), kit.wall_mat)
		kit._mesh_box(seg, Vector3(C, STEPY(2) - BASIN, 0.5), Vector3(2, (STEPY(2) + BASIN) * 0.5, T + 1.45), kit.wall_mat)
		kit._solid(sb, Vector3(C, TOP - BASIN, 0.7), Vector3(2, (TOP + BASIN) * 0.5, T + 0.35))
		kit.ramp(sb, Vector3(2, TOP, T + 0.7), Vector3(2, BASIN, T + 2.2), C)
		if et != 0:
			kit._mesh_box(seg, Vector3(kit.OPEN_W, TOP - BASIN, T), Vector3(2, (TOP + BASIN) * 0.5, T * 0.5), kit.wall_mat)
			kit._solid(sb, Vector3(kit.OPEN_W, TOP - BASIN, T), Vector3(2, (TOP + BASIN) * 0.5, T * 0.5))
		else:
			# Blind arcade arch on the wall + carved water spout pouring into the basin.
			_ring(kit, seg, _arc(2.4, h - 0.4, 0.2, C - 0.2, 14), T + 0.12, 0.35, 0.25)
			if (hx + hy * 2 + s) % 3 == 0:
				_spout(kit, seg, h)
			else:
				kit.lantern(seg, Vector3(2.0, 2.4, T), Vector3(0, 0, 1))
	# Hall ceiling slab, colonnade arch rings between pillars, pillars rising out of the water.
	kit._mesh_box(root, Vector3(C, 0.4, C), Vector3(2, h + 0.2, 2), kit.wall_mat)
	var pts := _arc(2.4, h, 0.0, C, 16)
	if int(e[1]) == 2:
		var rf := Node3D.new()
		rf.position = Vector3(C, 0, 0)
		rf.rotation.y = -PI * 0.5
		root.add_child(rf)
		_ring(kit, rf, pts, 0.0, 0.5, 0.7)
	if int(e[2]) == 2:
		var rf2 := Node3D.new()
		rf2.position = Vector3(0, 0, C)
		root.add_child(rf2)
		_ring(kit, rf2, pts, 0.0, 0.5, 0.7)
	if hx < 2 and hy < 2:
		_pillar(kit, root, Vector3(C, 0, C), h)
	kit.accent_light(root, Vector3(2, 0.55, 2), 6.5)
	if (hx + hy) % 2 == 0 and not (hx == 1 and hy == 1):
		kit.hanging_lantern(root, Vector3(2, h, 2), false)
	if hx == 1 and hy == 1:
		kit.hanging_lantern(root, Vector3(2, h, 2), true)
		for k in range(3):
			_block(kit, root, [Vector3(0.9, 0, 3.0), Vector3(1.6, 0, 3.3), Vector3(3.2, 0, 0.9)][k], rng)



static func STEPY(n: int) -> float:
	return TOP - 0.2 * float(n)


static func _pillar(kit: KitScript, parent: Node3D, pos: Vector3, h: float) -> void:
	var p := StaticBody3D.new()
	p.name = "ColonnadePillar"
	p.position = pos
	parent.add_child(p)
	var y := BASIN
	for sz in [1.7, 1.4, 1.15]:
		kit._mesh_box(p, Vector3(sz, 0.3, sz), Vector3(0, y + 0.15, 0), kit.wall_mat)
		y += 0.3
	kit._mesh_cyl(p, 0.52, h - 1.9, Vector3(0, y + (h - 1.9) * 0.5, 0), kit.wall_mat, 0.48, 14)
	for k in range(10):
		var a := float(k) * TAU / 10.0
		var fl := kit._mesh_box(p, Vector3(0.07, h - 2.2, 0.1), Vector3(cos(a) * 0.5, y + (h - 1.9) * 0.5, sin(a) * 0.5), kit.floor_mat)
		fl.rotation.y = -a
	var top := h - 0.3
	for sz in [1.15, 1.4, 1.7]:
		kit._mesh_box(p, Vector3(sz, 0.28, sz), Vector3(0, top, 0), kit.wall_mat)
		top -= 0.0
		top += 0.0
	kit._mesh_box(p, Vector3(1.7, 0.3, 1.7), Vector3(0, h - 0.15, 0), kit.floor_mat)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.8
	sh.height = h - BASIN
	cs.shape = sh
	cs.position = Vector3(0, (h + BASIN) * 0.5, 0)
	p.add_child(cs)


static func _spout(kit: KitScript, seg: Node3D, h: float) -> void:
	kit._mesh_box(seg, Vector3(1.4, 0.25, 0.5), Vector3(2, h - 0.8, T + 0.25), kit.floor_mat)
	kit._mesh_box(seg, Vector3(0.5, 0.4, 2.0), Vector3(2, 3.1, T + 1.0), kit.wall_mat)
	kit._mesh_box(seg, Vector3(0.34, 0.08, 1.9), Vector3(2, 3.32, T + 1.0), kit.water_mat)
	var col := kit._mesh_cyl(seg, 0.07, 3.15, Vector3(2, 3.0 - 1.575, T + 1.95), kit.fall_mat, -1.0, 8)
	col.name = "WaterColumn"
	var splash := kit._mesh_cyl(seg, 0.28, 0.03, Vector3(2, WATER + 0.02, T + 1.95), kit.fall_mat, -1.0, 12)
	splash.name = "Splash"
	kit.accent_light(seg, Vector3(2, 0.4, T + 1.95), 5.0)


static func _block(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var b := StaticBody3D.new()
	b.name = "FallenMasonry"
	b.position = Vector3(pos.x, -0.1, pos.z)
	b.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.0, PI), rng.randf_range(-0.15, 0.15))
	parent.add_child(b)
	var size := Vector3(rng.randf_range(0.8, 1.2), 0.6, rng.randf_range(0.6, 0.9))
	kit._mesh_box(b, size, Vector3.ZERO, kit.wall_mat)
	kit._solid(b, size, Vector3.ZERO)
