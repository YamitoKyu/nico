extends RefCounted
## Zone 4 - Versunkene Sandstein-Zisterne: a multi-chamber Romanesque water complex. Cell kinds:
##   s  dry causeway corridor with barrel vault, flanked by water channels
##   S  recessed turquoise basin (floor -0.35, water -0.05), with stepped ledges on walled sides
##   T  dry terrace / colonnade (+0.25); wide stairs descend into neighbouring basin cells; arcade arches + fluted columns
##   N / E  arched stone footbridge across a basin (along z / along x), humped deck with parapets
##   I  stepped island at the bridge crossing

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const Lib := preload("res://scripts/dungeon/prop_lib.gd")
const C := 4.0
const T := 0.4
const TOP := 0.25
const BASIN := -0.35
const WATER := -0.05
const CORR_H := 3.6
const HALL_H := 4.6


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var nz: Array = c["nz"]
	var nk: Array = c["nk"]
	var i := int(c["i"])
	var j := int(c["j"])
	var kind := String(c.get("kind", "S"))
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
	var h := CORR_H if kind == "s" else HALL_H
	kit._solid(body, Vector3(C, 0.2, C), Vector3(2, h + 0.3, 2))
	if kind == "s":
		for s in range(4):
			var et := int(e[s])
			if et == 2:
				continue
			var seg := kit.seg_node(root, s)
			if et == 0:
				kit.wall_panel(seg, h, kit.wall_mat, BASIN)
			else:
				kit.door_panel(seg, h, kit.wall_mat, BASIN, "round")
		_corridor(kit, root, body, e, nz, h, rng)
	else:
		_hall_cell(kit, root, body, e, nk, c, h, rng, kind)
	if int(e[0]) + int(e[1]) + int(e[2]) + int(e[3]) == 1 or _openings(e) == 1:
		_loot(kit, root, kind, rng)


static func _openings(e: Array) -> int:
	var n := 0
	for s in range(4):
		if int(e[s]) != 0:
			n += 1
	return n


static func _loot(kit: KitScript, root: Node3D, kind: String, rng: RandomNumberGenerator) -> void:
	if kind == "s" or kind == "T":
		kit.pedestal_orb(root, Vector3(2, TOP, 2))
		_drum(kit, root, Vector3(0.9, TOP, 3.1), rng, true)


# ----------------------------------------------------------------------------------------------
# Arches
# ----------------------------------------------------------------------------------------------

static func _arc(spring: float, crown: float, x0: float, x1: float, segs: int) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var xc := (x0 + x1) * 0.5
	var hw := (x1 - x0) * 0.5
	for k in range(segs + 1):
		var a := PI * float(k) / float(segs)
		pts.append(Vector2(xc - hw * cos(a), spring + (crown - spring) * sin(a)))
	return pts


## Thick stone arch ring (+ optional keystone) in the local XY plane at depth z. Thickness grows inward (below the line).
static func _ring(kit: KitScript, parent: Node3D, pts: Array[Vector2], z: float, thick: float, depth: float, keystone: bool = true) -> void:
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var d := b - a
		var mid := (a + b) * 0.5
		var n := Vector2(d.y, -d.x).normalized()
		kit._mesh_box(parent, Vector3(d.length() + 0.04, thick, depth), Vector3(mid.x + n.x * thick * 0.5, mid.y + n.y * thick * 0.5, z), kit.wall_mat, Vector3(0, 0, atan2(d.y, d.x)))
	if keystone:
		var top := pts[pts.size() / 2]
		kit._mesh_box(parent, Vector3(0.38, thick + 0.25, depth + 0.1), Vector3(top.x, top.y + thick * 0.5 + 0.05, z), kit.floor_mat)


# ----------------------------------------------------------------------------------------------
# Corridor 's'
# ----------------------------------------------------------------------------------------------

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
			0:
				za = 0.9
				cz0 = 1.4
			1:
				xb = C - 0.9
				cx1 = C - 1.4
			2:
				zb = C - 0.9
				cz1 = C - 1.4
			3:
				xa = 0.9
				cx0 = 1.4
	kit._mesh_box(root, Vector3(xb - xa, TOP - BASIN, zb - za), Vector3((xa + xb) * 0.5, (TOP + BASIN) * 0.5, (za + zb) * 0.5), kit.wall_mat)
	kit._mesh_box(root, Vector3(xb - xa, 0.03, zb - za), Vector3((xa + xb) * 0.5, TOP + 0.005, (za + zb) * 0.5), kit.floor_mat)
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
	var along_z := int(e[0]) != 0 or int(e[2]) != 0
	var ax := kit.axis_frame(root, along_z)
	var pts := _arc(2.0, h, 0.4, C - 0.4, 14)
	kit.vault_surface(ax, pts, C, kit.wall_mat)
	for v in [0.25, 2.0, 3.75]:
		_ring(kit, ax, pts, v, 0.38, 0.45)
	# Carved corbels where the arch rings land.
	for v in [2.0]:
		for sx in [0.4, C - 0.4]:
			kit._mesh_box(ax, Vector3(0.4, 0.25, 0.55), Vector3(sx, 1.9, v), kit.floor_mat)
	for s in range(4):
		if int(e[s]) == 0 and (int(e[0]) + s * 2 + int(e[1])) % 2 == 0:
			kit.lantern(kit.seg_node(root, s), Vector3(2.0, 2.3, T), Vector3(0, 0, 1))
	kit.accent_light(root, Vector3(2, 0.7, 2), 6.0)
	if rng.randf() < 0.6:
		kit.floor_grate(root, Vector3(2, TOP + 0.01, 2), 0.7)
	# Niche with bronze spout on a closed wall of the corridor.
	for s in range(4):
		if int(e[s]) == 0 and (int(e[0]) * 3 + s + int(e[2])) % 3 == 0 and _openings(e) <= 2:
			_spout(kit, kit.seg_node(root, s), h, TOP, true)
			break


# ----------------------------------------------------------------------------------------------
# Hall cells: S / T / N / E / I
# ----------------------------------------------------------------------------------------------

static func STEPY(n: int) -> float:
	return TOP - 0.2 * float(n)


static func _hall_cell(kit: KitScript, root: Node3D, body: StaticBody3D, e: Array, nk: Array, c: Dictionary, h: float, rng: RandomNumberGenerator, kind: String) -> void:
	var i := int(c["i"])
	var j := int(c["j"])
	var feat: Array = c.get("feat", [])
	# Ceiling slab with a recessed coffer frame.
	kit._mesh_box(root, Vector3(C, 0.4, C), Vector3(2, h + 0.2, 2), kit.wall_mat)
	kit._mesh_box(root, Vector3(3.2, 0.1, 3.2), Vector3(2, h - 0.04, 2), kit.floor_mat)
	var stairs: Array = []
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			if kind == "T" and String(nk[s]) == "S":
				stairs.append(s)
			continue
		var seg := kit.seg_node(root, s)
		var sb := StaticBody3D.new()
		seg.add_child(sb)
		if kind == "S":
			# Raised perimeter ledge + two wide steps + smooth ramp collision down into the basin.
			kit._mesh_box(seg, Vector3(C, TOP - BASIN, 0.7), Vector3(2, (TOP + BASIN) * 0.5, T + 0.35), kit.wall_mat)
			kit._mesh_box(seg, Vector3(C, 0.04, 0.72), Vector3(2, TOP + 0.01, T + 0.35), kit.floor_mat)
			kit._mesh_box(seg, Vector3(C, STEPY(1) - BASIN, 0.5), Vector3(2, (STEPY(1) + BASIN) * 0.5, T + 0.95), kit.wall_mat)
			kit._mesh_box(seg, Vector3(C, STEPY(2) - BASIN, 0.5), Vector3(2, (STEPY(2) + BASIN) * 0.5, T + 1.45), kit.wall_mat)
			kit._solid(sb, Vector3(C, TOP - BASIN, 0.7), Vector3(2, (TOP + BASIN) * 0.5, T + 0.35))
			kit.ramp(sb, Vector3(2, TOP, T + 0.7), Vector3(2, BASIN, T + 2.2), C)
			if et != 0:
				kit.door_panel(seg, h, kit.wall_mat, BASIN, "round")
				kit._mesh_box(seg, Vector3(kit.OPEN_W, TOP - BASIN, T), Vector3(2, (TOP + BASIN) * 0.5, T * 0.5), kit.wall_mat)
				kit._solid(sb, Vector3(kit.OPEN_W, TOP - BASIN, T), Vector3(2, (TOP + BASIN) * 0.5, T * 0.5))
			else:
				kit.wall_panel(seg, h, kit.wall_mat, BASIN)
				_wall_decor(kit, seg, h, i, j, s, WATER)
		else:
			if et == 0:
				kit.wall_panel(seg, h, kit.wall_mat, BASIN)
				_wall_decor(kit, seg, h, i, j, s, TOP if kind == "T" else WATER)
			else:
				kit.door_panel(seg, h, kit.wall_mat, BASIN, "round")
	match kind:
		"T":
			_terrace(kit, root, body, e, nk, stairs, h, i, j, rng)
		"N", "E":
			_bridge(kit, root, body, kind == "N", e)
		"I":
			_island(kit, root, body, h, rng)
		_:
			_basin_extras(kit, root, body, e, h, i, j, rng)
	for f in feat:
		var corner := Vector3.ZERO
		match String(f):
			"nw":
				corner = Vector3(0, BASIN, 0)
			"ne":
				corner = Vector3(C, BASIN, 0)
			"sw":
				corner = Vector3(0, BASIN, C)
			"se":
				corner = Vector3(C, BASIN, C)
		_column(kit, root, corner, h)
	# Light: hanging lanterns / turquoise glow.
	if kind == "S" or kind == "T":
		if (i + j) % 3 == 0:
			kit.hanging_lantern(root, Vector3(2, h, 2), false)
		elif (i * 2 + j) % 3 == 1:
			kit.accent_light(root, Vector3(2, 0.5, 2), 6.5)


static func _basin_extras(kit: KitScript, root: Node3D, body: StaticBody3D, e: Array, h: float, i: int, j: int, rng: RandomNumberGenerator) -> void:
	# Submerged stepping stones (visual) and a fallen column drum standing in the water.
	var n := 4 + (i + j) % 3
	for k in range(n):
		var p := Vector3(0.9 + float(k) * 0.55 + rng.randf_range(-0.12, 0.12), BASIN, 0.8 + 0.85 * float((k + i) % 4) + rng.randf_range(-0.1, 0.1))
		var st := kit._mesh_cyl(root, rng.randf_range(0.28, 0.38), 0.15, p + Vector3(0, 0.07, 0), kit.floor_mat, 0.26, 7)
		st.name = "StepStone"
	if (i * 3 + j * 5) % 4 == 0:
		_drum(kit, root, Vector3(3.2, BASIN, 0.85), rng, false)


## Fallen column drum (solid) lying in the water / on the floor.
static func _drum(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, dry: bool) -> void:
	var b := StaticBody3D.new()
	b.name = "FallenDrum"
	b.position = pos + Vector3(0, 0.38, 0)
	b.rotation = Vector3(0.0, rng.randf_range(0.0, PI), PI * 0.5 + rng.randf_range(-0.1, 0.1))
	parent.add_child(b)
	kit._mesh_cyl(b, 0.45, 0.7, Vector3.ZERO, kit.wall_mat, 0.45, 10)
	kit._mesh_cyl(b, 0.5, 0.08, Vector3(0, 0.35, 0), kit.floor_mat, -1.0, 10)
	kit._mesh_cyl(b, 0.5, 0.08, Vector3(0, -0.35, 0), kit.floor_mat, -1.0, 10)
	for k in range(6):
		var a := TAU * float(k) / 6.0
		var fl := kit._mesh_box(b, Vector3(0.07, 0.64, 0.08), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), kit.floor_mat)
		fl.rotation.y = -a
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.5
	sh.height = 0.8
	cs.shape = sh
	b.add_child(cs)


# ----------------------------------------------------------------------------------------------
# Terrace with stairs, arcade, colonnade
# ----------------------------------------------------------------------------------------------

static func _terrace(kit: KitScript, root: Node3D, body: StaticBody3D, e: Array, nk: Array, stairs: Array, h: float, i: int, j: int, rng: RandomNumberGenerator) -> void:
	var x0 := 0.0
	var x1 := C
	var z0 := 0.0
	var z1 := C
	for s in stairs:
		match int(s):
			0:
				z0 = 2.0
			1:
				x1 = C - 2.0
			2:
				z1 = C - 2.0
			3:
				x0 = 2.0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	# Doorways into other zones: the collision slab stops 1.4 m short and a smooth ramp climbs the 0.25 m step.
	var inset := Vector4.ZERO
	var ramp_sides: Array = []
	for s in range(4):
		if int(e[s]) != 0 and not (String(nk[s]) in ["s", "S", "T", "N", "E", "I"]):
			ramp_sides.append(s)
			if s == 3:
				inset.x = 1.4
			elif s == 1:
				inset.y = 1.4
			elif s == 0:
				inset.z = 1.4
			else:
				inset.w = 1.4
	kit_slab(kit, root, body, x0, x1, z0, z1, inset)
	for s in ramp_sides:
		var rs := kit.seg_node(root, int(s))
		var rb := StaticBody3D.new()
		rs.add_child(rb)
		kit.ramp(rb, Vector3(2, 0.0, 0.0), Vector3(2, TOP, 1.4), 2.2)
		var wedge := kit._mesh_box(rs, Vector3(2.2, 0.12, 1.44), Vector3(2, TOP * 0.5 - 0.06, 0.7), kit.floor_mat)
		wedge.rotation.x = -atan2(TOP, 1.4)
	# Stair strips (treads + smooth ramp collision) and arcade arches with columns.
	for s in stairs:
		var seg := kit.seg_node(root, int(s))
		var sb := StaticBody3D.new()
		seg.add_child(sb)
		kit._mesh_box(seg, Vector3(C, 0.05 - BASIN, 0.5), Vector3(2, (0.05 + BASIN) * 0.5, 1.75), kit.wall_mat)
		kit._mesh_box(seg, Vector3(C, 0.01, 0.5), Vector3(2, 0.055, 1.75), kit.floor_mat)
		kit._mesh_box(seg, Vector3(C, -0.15 - BASIN, 0.5), Vector3(2, (-0.15 + BASIN) * 0.5, 1.25), kit.wall_mat)
		kit._mesh_box(seg, Vector3(C, 0.01, 0.5), Vector3(2, -0.145, 1.25), kit.floor_mat)
		kit.ramp(sb, Vector3(2, TOP, 2.1), Vector3(2, BASIN, 0.9), C)
		# Chamfered stone nosing on the top step.
		kit._mesh_box(seg, Vector3(C, 0.05, 0.08), Vector3(2, TOP, 2.02), kit.coping_mat)
		var pts := _arc(2.5, h - 0.3, 0.0, C, 16)
		_ring(kit, seg, pts, 0.0, 0.42, 0.7)
		_column(kit, seg, Vector3(0.0, BASIN, 0.0), h)
		# last cell in a row also closes the arcade with its second column
		var side_idx := (int(s) + 1) % 4
		if not (int(e[side_idx]) == 2 and String(nk[side_idx]) == "T"):
			_column(kit, seg, Vector3(C, BASIN, 0.0), h)
	# Low curbs where an open side faces a footbridge / island (deck stays open).
	for s in range(4):
		if int(e[s]) == 2 and (String(nk[s]) == "N" or String(nk[s]) == "E" or String(nk[s]) == "I"):
			var seg2 := kit.seg_node(root, s)
			var cb := StaticBody3D.new()
			seg2.add_child(cb)
			for rng_x in [[0.0, 1.0], [3.0, 4.0]]:
				var wx: float = (float(rng_x[0]) + float(rng_x[1])) * 0.5
				kit._mesh_box(seg2, Vector3(1.0, 0.45, 0.3), Vector3(wx, TOP + 0.22, 0.15), kit.wall_mat)
				kit._mesh_box(seg2, Vector3(1.06, 0.06, 0.38), Vector3(wx, TOP + 0.47, 0.15), kit.coping_mat)
				kit._solid(cb, Vector3(1.0, 0.45, 0.3), Vector3(wx, TOP + 0.22, 0.15))
	# Colonnade: transverse arch ring + engaged pilasters in straight through-corridors.
	var through_x := int(e[1]) != 0 and int(e[3]) != 0 and int(e[0]) == 0 and int(e[2]) == 0
	var through_z := int(e[0]) != 0 and int(e[2]) != 0 and int(e[1]) == 0 and int(e[3]) == 0
	if through_x or through_z:
		var ax := kit.axis_frame(root, through_z)
		var pts2 := _arc(2.6, h - 0.35, 0.4, C - 0.4, 16)
		_ring(kit, ax, pts2, 2.0, 0.4, 0.55)
		for sx in [0.4, C - 0.4]:
			_pilaster(kit, ax, Vector3(sx, TOP, 2.0), 2.6, 1.0 if sx < 2.0 else -1.0)
		if (i + j) % 2 == 0:
			kit.lantern(kit.seg_node(root, 0 if through_x else 3), Vector3(2.0, 2.3, T), Vector3(0, 0, 1))
	# Wall alcove with loot niche for some closed single-wall terraces.
	if _openings(e) == 3 and (i * 5 + j) % 4 == 0:
		_drum(kit, root, Vector3(0.85, TOP, 0.85), rng, true)


static func kit_slab(kit: KitScript, root: Node3D, body: StaticBody3D, x0: float, x1: float, z0: float, z1: float, inset := Vector4.ZERO) -> void:
	var sx := x1 - x0
	var sz := z1 - z0
	var mid := Vector3((x0 + x1) * 0.5, (TOP + BASIN) * 0.5, (z0 + z1) * 0.5)
	kit._mesh_box(root, Vector3(sx, TOP - BASIN, sz), mid, kit.wall_mat)
	kit._mesh_box(root, Vector3(sx, 0.03, sz), Vector3(mid.x, TOP + 0.005, mid.z), kit.floor_mat)
	var cx0 := x0 + inset.x
	var cx1 := x1 - inset.y
	var cz0 := z0 + inset.z
	var cz1 := z1 - inset.w
	kit._solid(body, Vector3(cx1 - cx0, TOP - BASIN, cz1 - cz0), Vector3((cx0 + cx1) * 0.5, (TOP + BASIN) * 0.5, (cz0 + cz1) * 0.5))
	# paving joints
	var nlines := int(sz / 1.0)
	for k in range(1, nlines):
		kit._mesh_box(root, Vector3(sx, 0.006, 0.015), Vector3(mid.x, TOP + 0.022, z0 + float(k) * sz / float(nlines)), kit.vent_mat)


## Engaged half-round pilaster against a wall (frame given by 'parent'; wall at local z = 0..T on the -z side, bulging toward +/- x).
static func _pilaster(kit: KitScript, parent: Node3D, pos: Vector3, spring: float, side: float) -> void:
	var z := pos.z
	var wall_z := 0.0
	kit._mesh_box(parent, Vector3(0.7, 0.4, 0.7), Vector3(pos.x, pos.y + 0.2, z), kit.wall_mat)
	kit._mesh_cyl(parent, 0.3, spring - 0.1, Vector3(pos.x + side * 0.12, pos.y + 0.4 + (spring - 0.5) * 0.5, z), kit.wall_mat, 0.28, 10)
	kit._mesh_box(parent, Vector3(0.62, 0.2, 0.62), Vector3(pos.x, pos.y + spring + 0.1, z), kit.floor_mat)
	kit._mesh_box(parent, Vector3(0.78, 0.14, 0.78), Vector3(pos.x, pos.y + spring + 0.27, z), kit.wall_mat)


static func _column(kit: KitScript, parent: Node3D, pos: Vector3, h: float) -> void:
	var p := StaticBody3D.new()
	p.name = "ColonnadePillar"
	p.position = pos
	parent.add_child(p)
	var y := 0.0
	for sz in [1.7, 1.4, 1.15]:
		kit._mesh_box(p, Vector3(sz, 0.3, sz), Vector3(0, y + 0.15, 0), kit.wall_mat)
		y += 0.3
	kit._mesh_cyl(p, 0.58, 0.1, Vector3(0, y + 0.05, 0), kit.floor_mat, 0.52, 12)
	y += 0.1
	var cap_h := 0.75
	var shaft_h := (h - BASIN) - y - cap_h
	kit._mesh_cyl(p, 0.5, shaft_h, Vector3(0, y + shaft_h * 0.5, 0), kit.wall_mat, 0.44, 14)
	for k in range(12):
		var a := float(k) * TAU / 12.0
		var fl := kit._mesh_box(p, Vector3(0.06, shaft_h - 0.2, 0.09), Vector3(cos(a) * 0.46, y + shaft_h * 0.5, sin(a) * 0.46), kit.floor_mat)
		fl.rotation.y = -a
	var top := y + shaft_h
	# carved capital: neck ring, echinus with carved blocks, abacus, impost
	kit._mesh_cyl(p, 0.47, 0.08, Vector3(0, top + 0.04, 0), kit.floor_mat, -1.0, 12)
	kit._mesh_cyl(p, 0.46, 0.3, Vector3(0, top + 0.23, 0), kit.wall_mat, 0.72, 12)
	for k in range(8):
		var a2 := float(k) * TAU / 8.0
		Lib.ball(kit, p, 0.1, Vector3(cos(a2) * 0.6, top + 0.3, sin(a2) * 0.6), kit.floor_mat, Vector3(1.0, 1.5, 1.0), 6)
	kit._mesh_box(p, Vector3(1.25, 0.16, 1.25), Vector3(0, top + 0.46, 0), kit.floor_mat)
	kit._mesh_box(p, Vector3(1.5, 0.18, 1.5), Vector3(0, top + 0.63, 0), kit.wall_mat)
	Lib.col_cyl(p, 0.8, h - BASIN, Vector3(0, (h - BASIN) * 0.5, 0))


# ----------------------------------------------------------------------------------------------
# Footbridge, island
# ----------------------------------------------------------------------------------------------

static func _bridge(kit: KitScript, root: Node3D, body: StaticBody3D, along_z: bool, e: Array) -> void:
	var bf := kit.axis_frame(root, not along_z)
	# local x runs along the bridge, local z across (deck centre z = 2).
	var hump: Array[Vector2] = []
	var par: Array[Vector2] = []
	for k in range(13):
		var x := C * float(k) / 12.0
		var y := TOP + 0.45 * sin(PI * x / C)
		hump.append(Vector2(x, y))
		par.append(Vector2(x, y + 0.42))
	_ring(kit, bf, hump, 2.0, 0.2, 1.8, false)
	var arch := _arc(BASIN - 0.05, TOP + 0.45 - 0.2, 0.2, C - 0.2, 14)
	_ring(kit, bf, arch, 2.0, 0.34, 1.7, false)
	for px in [0.25, C - 0.25]:
		kit._mesh_box(bf, Vector3(0.5, TOP - BASIN, 1.8), Vector3(px, (TOP + BASIN) * 0.5, 2.0), kit.wall_mat)
	for zz in [1.1, 2.9]:
		_ring(kit, bf, par, zz, 0.42, 0.22, false)
		kit._mesh_box(bf, Vector3(0.3, 0.55, 0.3), Vector3(0.15, TOP + 0.27, zz), kit.floor_mat)
		kit._mesh_box(bf, Vector3(0.3, 0.55, 0.3), Vector3(C - 0.15, TOP + 0.27, zz), kit.floor_mat)
		kit._mesh_box(bf, Vector3(0.38, 0.08, 0.38), Vector3(0.15, TOP + 0.58, zz), kit.coping_mat)
		kit._mesh_box(bf, Vector3(0.38, 0.08, 0.38), Vector3(C - 0.15, TOP + 0.58, zz), kit.coping_mat)
	# Collision: humped deck as two ramps + parapets (cell space).
	var mid := Vector3(2, TOP + 0.45, 2)
	var a := Vector3(2, TOP, 0)
	var b := Vector3(2, TOP, C)
	var side := Vector3(0.9, 0, 0)
	if not along_z:
		a = Vector3(0, TOP, 2)
		b = Vector3(C, TOP, 2)
		side = Vector3(0, 0, 0.9)
	kit.ramp(body, a, mid, 1.8)
	kit.ramp(body, mid, b, 1.8)
	for sgn in [-1.0, 1.0]:
		var up := Vector3(0, 0.45, 0)
		kit.ramp(body, a + side * sgn + up, mid + side * sgn + up, 0.22, 1.0)
		kit.ramp(body, mid + side * sgn + up, b + side * sgn + up, 0.22, 1.0)


static func _island(kit: KitScript, root: Node3D, body: StaticBody3D, h: float, rng: RandomNumberGenerator) -> void:
	# Stepped plinth: submerged tier, waterline tier, top platform; deck arms toward the four bridge ends.
	kit._mesh_box(root, Vector3(3.4, -0.15 - BASIN, 3.4), Vector3(2, (-0.15 + BASIN) * 0.5, 2), kit.wall_mat)
	kit._mesh_box(root, Vector3(3.0, 0.05 - BASIN, 3.0), Vector3(2, (0.05 + BASIN) * 0.5, 2), kit.wall_mat)
	kit._mesh_box(root, Vector3(2.6, TOP - BASIN, 2.6), Vector3(2, (TOP + BASIN) * 0.5, 2), kit.wall_mat)
	kit._mesh_box(root, Vector3(2.6, 0.03, 2.6), Vector3(2, TOP + 0.005, 2), kit.floor_mat)
	for k in range(2):
		kit._mesh_box(root, Vector3(0.18, 0.06, 2.62), Vector3(1.1 + float(k) * 1.8, TOP + 0.03, 2), kit.coping_mat)
	kit._solid(body, Vector3(2.6, TOP - BASIN, 2.6), Vector3(2, (TOP + BASIN) * 0.5, 2))
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var along_x := absf(d.x) > 0.5
		var size := Vector3(0.8, TOP - BASIN, 1.8) if along_x else Vector3(1.8, TOP - BASIN, 0.8)
		var pos := Vector3(2 + d.x * 1.7, (TOP + BASIN) * 0.5, 2 + d.z * 1.7)
		kit._mesh_box(root, size, pos, kit.wall_mat)
		kit._solid(body, size, pos)
	# Stone urn basin with glowing water on the north-east quarter of the platform (keeps the bridge axes clear).
	var uc := Vector3(2.95, TOP, 1.05)
	kit._mesh_cyl(root, 0.38, 0.32, uc + Vector3(0, 0.16, 0), kit.floor_mat, 0.38, 10)
	kit._mesh_cyl(root, 0.32, 0.04, uc + Vector3(0, 0.33, 0), kit.fall_mat, -1.0, 10)
	kit._mesh_cyl(root, 0.1, 0.5, uc + Vector3(0, 0.55, 0), kit.wall_mat, 0.08, 8)
	kit._mesh_cyl(root, 0.2, 0.16, uc + Vector3(0, 0.88, 0), kit.floor_mat, 0.28, 8)
	Lib.col_cyl(body, 0.4, 1.0, uc + Vector3(0, 0.5, 0))
	kit.accent_light(root, uc + Vector3(0, 1.2, 0), 6.5)
	kit.hanging_lantern(root, Vector3(2, h, 2), true)


# ----------------------------------------------------------------------------------------------
# Wall decoration: blind arcade, niche with bronze spout and splash rings, lanterns
# ----------------------------------------------------------------------------------------------

static func _wall_decor(kit: KitScript, seg: Node3D, h: float, i: int, j: int, s: int, floor_y: float) -> void:
	_ring(kit, seg, _arc(2.4, h - 0.4, 0.2, C - 0.2, 14), T + 0.12, 0.35, 0.25)
	for sx in [0.35, C - 0.35]:
		kit._mesh_box(seg, Vector3(0.3, h - 1.2, 0.3), Vector3(sx, (h - 1.2) * 0.5 + 0.2, T + 0.15), kit.wall_mat)
		kit._mesh_box(seg, Vector3(0.42, 0.14, 0.42), Vector3(sx, 2.35, T + 0.18), kit.floor_mat)
	var pick := (i * 2 + j + s) % 3
	if pick == 0:
		_spout(kit, seg, h, floor_y, floor_y > WATER + 0.1)
	else:
		kit.lantern(seg, Vector3(2.0, 2.4, T), Vector3(0, 0, 1))


## Wall niche with a bronze spout; water falls into the basin (or a stone trough on dry floors) with rippling splash rings.
static func _spout(kit: KitScript, seg: Node3D, h: float, floor_y: float, trough: bool) -> void:
	# recessed arched niche
	kit._mesh_box(seg, Vector3(1.5, 1.7, 0.06), Vector3(2, 2.0, T + 0.04), kit.vent_mat)
	_ring(kit, seg, _arc(2.3, 2.95, 1.25, 2.75, 12), T + 0.1, 0.2, 0.2, false)
	kit._mesh_box(seg, Vector3(1.4, 0.2, 0.7), Vector3(2, 1.5, T + 0.3), kit.floor_mat)
	# bronze spout pipe with flange and lion-nose boss
	kit.limb(seg, Vector3(2, 2.1, T + 0.05), Vector3(2, 2.1, T + 0.72), 0.07, kit.brass_mat, 8, 0.06)
	kit._mesh_cyl(seg, 0.16, 0.05, Vector3(2, 2.1, T + 0.07), kit.brass_mat, -1.0, 10).rotation.x = PI * 0.5
	Lib.ball(kit, seg, 0.08, Vector3(2, 2.1, T + 0.74), kit.brass_mat, Vector3.ONE, 6)
	var col := kit._mesh_cyl(seg, 0.045, 2.1 - floor_y, Vector3(2, floor_y + (2.1 - floor_y) * 0.5, T + 0.76), kit.fall_mat, -1.0, 8)
	col.name = "WaterColumn"
	if trough:
		kit._mesh_box(seg, Vector3(1.1, 0.3, 0.75), Vector3(2, floor_y + 0.15, T + 0.78), kit.wall_mat)
		kit._mesh_box(seg, Vector3(0.92, 0.03, 0.57), Vector3(2, floor_y + 0.28, T + 0.78), kit.fall_mat)
		kit._mesh_box(seg, Vector3(1.2, 0.05, 0.85), Vector3(2, floor_y + 0.32, T + 0.78), kit.coping_mat)
	for k in range(3):
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var r := 0.14 + 0.13 * float(k)
		tm.inner_radius = r - 0.012
		tm.outer_radius = r + 0.012
		tm.rings = 14
		tm.ring_segments = 3
		tm.material = kit.fall_mat
		ring.mesh = tm
		ring.position = Vector3(2, (floor_y + 0.31 if trough else WATER + 0.01), T + 0.76)
		ring.name = "SplashRing"
		seg.add_child(ring)
	kit.accent_light(seg, Vector3(2, 0.4, T + 0.8), 5.0)
