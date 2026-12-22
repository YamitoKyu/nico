extends RefCounted
## Zone 2 - Alte Gießerei: steel-truss factory hall (4.2 m) with an I-beam overhead crane (trolley, drum, pulley block, chain, hook,
## crucible cradle), glowing ember pits crossed by framed grating catwalks (bevelled curbs, multi-rail railings), workshop ledges and
## solid-floor workshop bays, riveted pilasters with gusset braces, copper pipe manifolds with valves and gauges, furnace vents,
## dead-end furnace alcoves and the central casting furnace.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const Lib := preload("res://scripts/dungeon/prop_lib.gd")
const C := 4.0
const T := 0.4
const H := 4.2
const PIT := -0.65


static func build_cell(kit: KitScript, root: Node3D, c: Dictionary) -> void:
	var e: Array = c["edges"]
	var i := int(c["i"])
	var j := int(c["j"])
	var kind := String(c.get("kind", ""))
	var solid := kind == "w" or kind == "a"
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 6151 + j * 98317 + 5
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	var openings := 0
	for s in range(4):
		if int(e[s]) != 0:
			openings += 1
	if solid:
		kit._mesh_box(root, Vector3(C, 0.3, C), Vector3(2, -0.15, 2), kit.floor_mat)
		kit._solid(body, Vector3(C, 0.3, C), Vector3(2, -0.15, 2))
		for k in range(1, 4):
			kit._mesh_box(root, Vector3(C, 0.008, 0.025), Vector3(2, 0.004, float(k)), kit.vent_mat)
			kit._mesh_box(root, Vector3(0.025, 0.008, C), Vector3(float(k), 0.004, 2), kit.vent_mat)
		kit.accent_light(root, Vector3(2, 1.0, 2), 5.5)
	else:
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
		_pit_props(kit, root, rng, i, j)
	kit._solid(body, Vector3(C, 0.2, C), Vector3(2, H + 1.3, 2))
	var y0 := 0.0 if solid else PIT
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		if et == 0:
			kit.wall_panel(seg, H, kit.wall_mat, y0)
			_wall_details(kit, seg, e, s, rng, i, j, solid)
		else:
			kit.door_panel(seg, H, kit.wall_mat, y0, "flat")
			# Heavy steel door frame with rivet rows and a hazard-striped sill plate.
			kit._mesh_box(seg, Vector3(kit.OPEN_W + 0.5, 0.14, 0.14), Vector3(2, 3.0, T + 0.07), kit.steel_dark_mat)
			for sx in [2.0 - kit.OPEN_W * 0.5 - 0.12, 2.0 + kit.OPEN_W * 0.5 + 0.12]:
				kit._mesh_box(seg, Vector3(0.16, 3.1, 0.14), Vector3(sx, 1.5, T + 0.07), kit.steel_dark_mat)
				for q in range(6):
					Lib.ball(kit, seg, 0.03, Vector3(sx, 0.3 + float(q) * 0.5, T + 0.15), kit.trim_mat, Vector3.ONE, 4)
			if not solid:
				var sb := StaticBody3D.new()
				seg.add_child(sb)
				var ts := Vector3(kit.OPEN_W, 0.2, T)
				kit._mesh_box(seg, ts, Vector3(2, -0.1, T * 0.5), kit.steel_dark_mat)
				kit._mesh_box(seg, Vector3(kit.OPEN_W, 0.02, 0.14), Vector3(2, 0.005, T * 0.5), kit.hazard_mat)
				kit._solid(sb, ts, Vector3(2, -0.1, T * 0.5))
	if not solid:
		var narrow := openings == 2 and not ((int(e[0]) != 0 and int(e[2]) != 0) or (int(e[1]) != 0 and int(e[3]) != 0))
		_catwalks(kit, root, body, e, narrow)
		if openings >= 3 and (i + j) % 2 == 1:
			_frame(kit, root, Vector3(0.75, PIT, 0.75), rng)
		elif (i * 3 + j) % 3 == 1:
			_frame(kit, root, Vector3(3.25, PIT, 3.25), rng)
	_roof(kit, root, e, i, j, rng)
	if kind == "a":
		_alcove(kit, root, e, rng)


# ----------------------------------------------------------------------------------------------
# Catwalks: framed grating over the pits, bevelled curbs and multi-rail railings
# ----------------------------------------------------------------------------------------------

static func _grating(kit: KitScript, root: Node3D, center: Vector3, size_x: float, size_z: float) -> void:
	var th := 0.12
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_x - 0.1, size_z - 0.1)
	pm.material = kit.grate_mat
	mi.mesh = pm
	mi.position = Vector3(center.x, center.y + 0.003, center.z)
	root.add_child(mi)
	# Frame channels (bevelled steel) + stringers underneath.
	for sx in [-1.0, 1.0]:
		kit._mesh_box(root, Vector3(0.07, th, size_z), center + Vector3(sx * (size_x * 0.5 - 0.035), -th * 0.5, 0), kit.steel_dark_mat)
		kit._mesh_box(root, Vector3(0.04, 0.16, size_z), center + Vector3(sx * size_x * 0.22, -0.18, 0), kit.steel_dark_mat)
	for sz in [-1.0, 1.0]:
		kit._mesh_box(root, Vector3(size_x, th, 0.07), center + Vector3(0, -th * 0.5, sz * (size_z * 0.5 - 0.035)), kit.steel_dark_mat)
	kit._mesh_box(root, Vector3(size_x - 0.1, 0.04, 0.04), center + Vector3(0, -0.14, 0), kit.steel_dark_mat)


static func _catwalks(kit: KitScript, root: Node3D, body: StaticBody3D, e: Array, narrow: bool) -> void:
	var W := 1.2 if narrow else 1.6
	var hw := W * 0.5
	var th := 0.12
	kit._solid(body, Vector3(W, th, W), Vector3(2, -th * 0.5, 2))
	_grating(kit, root, Vector3(2, 0.0, 2), W, W)
	var dirs: Array = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for s in range(4):
		var d: Vector2 = dirs[s]
		var along_z := absf(d.y) > 0.5
		if int(e[s]) != 0:
			var mid := Vector3(2 + d.x * (hw + 0.5 * (2.0 - hw)), -th * 0.5, 2 + d.y * (hw + 0.5 * (2.0 - hw)))
			var len_s := 2.0 - hw
			var size := Vector3(W, th, len_s) if along_z else Vector3(len_s, th, W)
			kit._solid(body, size, mid)
			_grating(kit, root, Vector3(mid.x, 0.0, mid.z), size.x, size.z)
			# cross girders under the strip
			for k in range(3):
				var off := hw + 0.35 + float(k) * 0.5
				var gp := Vector3(2 + d.x * off, -0.2, 2 + d.y * off)
				kit._mesh_box(root, Vector3(W, 0.1, 0.06) if along_z else Vector3(0.06, 0.1, W), gp, kit.steel_dark_mat)
			for side in [-hw, hw]:
				var a := Vector3(2 + d.x * hw + (side if along_z else 0.0), 0, 2 + d.y * hw + (0.0 if along_z else side))
				var b := Vector3(2 + d.x * 2.0 + (side if along_z else 0.0), 0, 2 + d.y * 2.0 + (0.0 if along_z else side))
				_edge_run(kit, root, body, a, b)
		else:
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			if along_z:
				a = Vector3(2 - hw, 0, 2 + d.y * hw)
				b = Vector3(2 + hw, 0, 2 + d.y * hw)
			else:
				a = Vector3(2 + d.x * hw, 0, 2 - hw)
				b = Vector3(2 + d.x * hw, 0, 2 + hw)
			_edge_run(kit, root, body, a, b)


## Bevelled curb + rail along an edge, with collision.
static func _edge_run(kit: KitScript, root: Node3D, body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.05:
		return
	var dir := d / length
	var mid := (a + b) * 0.5
	var yaw := atan2(d.x, d.z)
	kit._mesh_box(root, Vector3(0.1, 0.1, length), mid + Vector3(0, 0.05, 0), kit.steel_dark_mat, Vector3(0, yaw, 0))
	var bev := kit._mesh_box(root, Vector3(0.07, 0.07, length), mid + Vector3(0, 0.1, 0), kit.steel_dark_mat)
	bev.basis = Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), PI * 0.25)
	kit._mesh_box(root, Vector3(0.05, 0.012, length), mid + Vector3(0, 0.137, 0), kit.hazard_mat, Vector3(0, yaw, 0))
	# toe plate, knee rail, top handrail
	kit._mesh_box(root, Vector3(0.02, 0.1, length), mid + Vector3(0, 0.2, 0), kit.hazard_mat, Vector3(0, yaw, 0))
	kit.limb(root, a + Vector3(0, 0.58, 0), b + Vector3(0, 0.58, 0), 0.016, kit.steel_dark_mat, 5)
	kit.limb(root, a + Vector3(0, 1.05, 0), b + Vector3(0, 1.05, 0), 0.028, kit.trim_mat, 6)
	var n := maxi(int(ceil(length / 0.8)), 1)
	for k in range(n + 1):
		var p := a + dir * length * float(k) / float(n)
		kit._mesh_box(root, Vector3(0.05, 1.02, 0.05), p + Vector3(0, 0.55, 0), kit.steel_dark_mat)
		kit._mesh_box(root, Vector3(0.14, 0.02, 0.14), p + Vector3(0, 0.16, 0), kit.steel_dark_mat)
		Lib.ball(kit, root, 0.032, p + Vector3(0, 1.06, 0), kit.trim_mat, Vector3.ONE, 5)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.1, 0.95, length)
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0, 0.475, 0))
	body.add_child(cs)


# ----------------------------------------------------------------------------------------------
# Pit props, machine frames
# ----------------------------------------------------------------------------------------------

static func _pit_props(kit: KitScript, root: Node3D, rng: RandomNumberGenerator, i: int, j: int) -> void:
	var pick := (i * 2 + j * 3) % 4
	if pick == 0 or pick == 2:
		# Poured ingot molds in a row with a molten glow.
		for k in range(4):
			var mp := Vector3(0.7 + float(k) * 0.55, PIT, 3.35)
			kit._mesh_box(root, Vector3(0.46, 0.16, 0.26), mp + Vector3(0, 0.08, 0), kit.steel_dark_mat)
			kit._mesh_box(root, Vector3(0.38, 0.02, 0.18), mp + Vector3(0, 0.17, 0), kit.accent_mat)
			kit._mesh_box(root, Vector3(0.5, 0.05, 0.3), mp + Vector3(0, 0.025, 0), kit.trim_mat)
	if pick == 1 or pick == 2:
		# Slag crucible on a stand with a glowing rim.
		var cp := Vector3(3.3, PIT, 0.75)
		kit._mesh_cyl(root, 0.26, 0.5, cp + Vector3(0, 0.25, 0), kit.steel_dark_mat, 0.34, 10)
		kit._mesh_cyl(root, 0.36, 0.05, cp + Vector3(0, 0.52, 0), kit.trim_mat, -1.0, 10)
		kit._mesh_cyl(root, 0.3, 0.02, cp + Vector3(0, 0.52, 0), kit.accent_mat, -1.0, 10)
		for k in range(3):
			var a := float(k) * TAU / 3.0
			kit.limb(root, cp + Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), cp + Vector3(cos(a) * 0.22, 0.45, sin(a) * 0.22), 0.03, kit.steel_dark_mat, 5)
	if pick == 3:
		for k in range(5):
			var sp := Vector3(rng.randf_range(0.6, 3.4), PIT + 0.08, rng.randf_range(0.6, 3.4))
			var sc := kit._mesh_box(root, Vector3(rng.randf_range(0.2, 0.5), 0.12, rng.randf_range(0.2, 0.4)), sp, kit.steel_dark_mat, Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, PI), rng.randf_range(-0.3, 0.3)))
			sc.name = "Scrap"


## Tall riveted machine frame (sightline blocker) standing in the pit with a hanging hopper.
static func _frame(kit: KitScript, root: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var top := H - 0.25
	var half := 0.38
	kit._mesh_box(root, Vector3(1.0, 0.1, 1.0), Vector3(pos.x, pos.y + 0.05, pos.z), kit.trim_mat)
	for sx in [-half, half]:
		for sz in [-half, half]:
			kit._mesh_box(root, Vector3(0.13, top - pos.y, 0.13), Vector3(pos.x + sx, (top + pos.y) * 0.5, pos.z + sz), kit.steel_dark_mat)
			kit._mesh_box(root, Vector3(0.2, 0.08, 0.2), Vector3(pos.x + sx, pos.y + 0.14, pos.z + sz), kit.trim_mat)
	for y in [pos.y + 1.2, pos.y + 2.6, top]:
		for sx in [-half, half]:
			kit._mesh_box(root, Vector3(0.08, 0.08, half * 2.0), Vector3(pos.x + sx, y, pos.z), kit.steel_dark_mat)
		for sz in [-half, half]:
			kit._mesh_box(root, Vector3(half * 2.0, 0.08, 0.08), Vector3(pos.x, y, pos.z + sz), kit.steel_dark_mat)
	for sx in [-half, half]:
		kit.beam(root, Vector3(pos.x + sx, pos.y + 0.2, pos.z - half), Vector3(pos.x + sx, pos.y + 1.2, pos.z + half), 0.06, kit.steel_dark_mat)
		kit.beam(root, Vector3(pos.x + sx, pos.y + 1.2, pos.z - half), Vector3(pos.x + sx, pos.y + 2.6, pos.z + half), 0.06, kit.steel_dark_mat)
	kit._mesh_cyl(root, 0.3, 0.6, Vector3(pos.x, pos.y + 1.9, pos.z), kit.trim_mat, 0.14, 8)
	kit._mesh_cyl(root, 0.26, 0.03, Vector3(pos.x, pos.y + 2.2, pos.z), kit.accent_mat, -1.0, 8)


# ----------------------------------------------------------------------------------------------
# Walls: pilasters with gussets, pipe manifold, vents, workshop ledge
# ----------------------------------------------------------------------------------------------

static func _wall_details(kit: KitScript, seg: Node3D, e: Array, s: int, rng: RandomNumberGenerator, i: int, j: int, solid: bool) -> void:
	var sp: Vector2 = kit.side_span(e, s)
	var y_base := 0.0 if solid else PIT
	# Riveted steel pilasters with banding, base plinth and diagonal gusset braces.
	for xi in range(2):
		var x: float = sp.x + 0.28 if xi == 0 else sp.y - 0.28
		var inward := 1.0 if xi == 0 else -1.0
		kit._mesh_box(seg, Vector3(0.5, H - y_base, 0.5), Vector3(x, (H + y_base) * 0.5, T + 0.2), kit.steel_dark_mat)
		kit._mesh_box(seg, Vector3(0.62, 0.18, 0.62), Vector3(x, y_base + 0.1, T + 0.2), kit.trim_mat)
		kit._mesh_box(seg, Vector3(0.62, 0.22, 0.62), Vector3(x, H - 0.11, T + 0.2), kit.trim_mat)
		for yb in [1.3, 2.5, 3.5]:
			kit._mesh_box(seg, Vector3(0.58, 0.07, 0.56), Vector3(x, yb, T + 0.2), kit.trim_mat)
		for row in range(5):
			for dx in [-0.15, 0.15]:
				var riv := kit._mesh_cyl(seg, 0.035, 0.03, Vector3(x + dx, 0.4 + row * 0.7, T + 0.46), kit.trim_mat, -1.0, 8)
				riv.rotation.x = PI * 0.5
		for yb in [0.2, H - 0.3]:
			var dirv := 1.0 if yb < 1.0 else -1.0
			kit.beam(seg, Vector3(x + inward * 0.28, yb, T + 0.45), Vector3(x + inward * 0.62, yb + dirv * 0.55, T + 0.0), 0.07, kit.steel_dark_mat)
			kit._mesh_box(seg, Vector3(0.04, 0.5, 0.4), Vector3(x + inward * 0.3, yb + dirv * 0.28, T + 0.22), kit.trim_mat)
	var pick := (i * 3 + j * 5 + s) % 4
	if pick == 0:
		# Copper pipe manifold: vertical runs, diagonal feeding an overhead header; valves, flanges, gauges.
		var y0 := y_base + 0.1
		kit.pipe(seg, Vector3(1.2, y0, T + 0.22), Vector3(1.2, H - 0.5, T + 0.22), 0.14)
		kit.pipe(seg, Vector3(1.55, y0, T + 0.22), Vector3(1.55, 3.2, T + 0.22), 0.1)
		kit.pipe(seg, Vector3(1.55, 3.2, T + 0.22), Vector3(2.9, H - 0.5, T + 0.22), 0.1)
		kit.pipe(seg, Vector3(0.9, H - 0.5, T + 0.22), Vector3(3.1, H - 0.5, T + 0.22), 0.16)
		for k in range(3):
			Lib.flange(kit, seg, Vector3(1.2, 1.0 + float(k) * 1.0, T + 0.22), Vector3(0, 1, 0), 0.14, kit.copper_mat)
		kit.limb(seg, Vector3(1.55, 1.5, T + 0.22), Vector3(1.55, 1.5, T + 0.55), 0.045, kit.copper_mat, 6)
		Lib.valve(kit, seg, Vector3(1.55, 1.5, T + 0.6), 0.14, kit.copper_mat)
		Lib.gauge(kit, seg, Vector3(1.2, 2.3, T + 0.38), 0.11, rng.randf_range(-1.0, 1.0))
		Lib.gauge(kit, seg, Vector3(1.55, 2.6, T + 0.34), 0.08, rng.randf_range(-1.0, 1.0))
		Lib.valve(kit, seg, Vector3(2.4, H - 0.5, T + 0.46), 0.16, kit.copper_mat)
	elif pick == 1:
		# Furnace vent with slatted grate over an ember backlight.
		kit._mesh_box(seg, Vector3(1.7, 1.5, 0.16), Vector3(2, 1.5, T + 0.08), kit.steel_dark_mat)
		Lib.quad(kit, seg, Vector2(1.4, 1.2), Vector3(2, 1.5, T + 0.17), kit.accent_mat)
		for k in range(7):
			var sl := kit._mesh_box(seg, Vector3(1.4, 0.05, 0.09), Vector3(2, 0.98 + float(k) * 0.17, T + 0.24), kit.vent_mat)
			sl.rotation.x = 0.7
		for sx in [-0.78, 0.78]:
			kit._mesh_box(seg, Vector3(0.1, 1.55, 0.2), Vector3(2 + sx, 1.5, T + 0.12), kit.trim_mat)
		kit._mesh_box(seg, Vector3(1.85, 0.12, 0.26), Vector3(2, 2.3, T + 0.13), kit.trim_mat)
		kit._mesh_box(seg, Vector3(1.85, 0.12, 0.26), Vector3(2, 0.7, T + 0.13), kit.trim_mat)
		for q in range(4):
			Lib.ball(kit, seg, 0.03, Vector3(1.25 + float(q) * 0.5, 2.3, T + 0.27), kit.steel_dark_mat, Vector3.ONE, 4)
		kit.accent_light(seg, Vector3(2, 1.5, T + 0.9), 5.0)
	elif pick == 2:
		kit.lantern(seg, Vector3(2.0, 2.4, T), Vector3(0, 0, 1))
		kit.pipe(seg, Vector3(0.7, 3.4, T + 0.2), Vector3(3.3, 3.4, T + 0.2), 0.12)
		Lib.gauge(kit, seg, Vector3(1.0, 2.2, T + 0.1), 0.12, rng.randf_range(-1.0, 1.0))
		Lib.gauge(kit, seg, Vector3(3.0, 2.2, T + 0.1), 0.12, rng.randf_range(-1.0, 1.0))
		Lib.valve(kit, seg, Vector3(3.0, 1.6, T + 0.1), 0.18, kit.copper_mat)
	else:
		_ledge(kit, seg, sp, solid, rng)


## Workshop ledge along a closed wall: bench with vise, anvil on a stump, tongs and hammer, tool rack, barrels.
static func _ledge(kit: KitScript, seg: Node3D, sp: Vector2, solid: bool, rng: RandomNumberGenerator) -> void:
	var cx := (sp.x + sp.y) * 0.5
	var ledge_w := 0.72
	var lb := StaticBody3D.new()
	seg.add_child(lb)
	if not solid:
		kit._mesh_box(seg, Vector3(sp.y - sp.x - 0.3, 0.7, ledge_w), Vector3(cx, -0.3, T + ledge_w * 0.5), kit.steel_dark_mat)
		kit._mesh_box(seg, Vector3(sp.y - sp.x - 0.3, 0.04, ledge_w + 0.04), Vector3(cx, 0.02, T + ledge_w * 0.5), kit.trim_mat)
		kit._solid(lb, Vector3(sp.y - sp.x - 0.3, 0.7, ledge_w), Vector3(cx, -0.3, T + ledge_w * 0.5))
	var bz := T + 0.3
	# workbench
	kit._mesh_box(seg, Vector3(1.5, 0.08, 0.5), Vector3(cx - 0.35, 0.88, bz), kit.prop_mat)
	kit._mesh_box(seg, Vector3(1.4, 0.04, 0.44), Vector3(cx - 0.35, 0.3, bz), kit.prop_mat)
	for sx in [-0.68, 0.68]:
		for sz in [-0.2, 0.2]:
			kit._mesh_box(seg, Vector3(0.07, 0.88, 0.07), Vector3(cx - 0.35 + sx, 0.44, bz + sz), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(0.16, 0.14, 0.14), Vector3(cx - 0.9, 1.0, bz + 0.12), kit.steel_dark_mat)
	kit._mesh_cyl(seg, 0.025, 0.22, Vector3(cx - 0.9, 1.0, bz + 0.26), kit.trim_mat, -1.0, 6).rotation.x = PI * 0.5
	kit._mesh_box(seg, Vector3(0.28, 0.025, 0.025), Vector3(cx - 0.9, 1.0, bz + 0.37), kit.trim_mat)
	# tongs (two crossing limbs) + hammer on the bench
	kit.limb(seg, Vector3(cx - 0.4, 0.93, bz - 0.15), Vector3(cx + 0.1, 0.93, bz + 0.08), 0.012, kit.steel_dark_mat, 4)
	kit.limb(seg, Vector3(cx - 0.4, 0.93, bz + 0.08), Vector3(cx + 0.1, 0.93, bz - 0.15), 0.012, kit.steel_dark_mat, 4)
	kit.limb(seg, Vector3(cx + 0.2, 0.93, bz + 0.1), Vector3(cx + 0.55, 0.93, bz + 0.1), 0.015, kit.prop_mat, 5)
	kit._mesh_box(seg, Vector3(0.1, 0.07, 0.07), Vector3(cx + 0.18, 0.95, bz + 0.1), kit.steel_dark_mat)
	# anvil on a stump
	var ax := cx + 0.85
	kit._mesh_cyl(seg, 0.2, 0.5, Vector3(ax, 0.25, bz + 0.02), kit.prop_mat, -1.0, 8)
	kit._mesh_box(seg, Vector3(0.34, 0.14, 0.2), Vector3(ax, 0.57, bz + 0.02), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(0.14, 0.14, 0.14), Vector3(ax, 0.69, bz + 0.02), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(0.5, 0.08, 0.17), Vector3(ax, 0.79, bz + 0.02), kit.trim_mat)
	kit._mesh_cyl(seg, 0.07, 0.24, Vector3(ax + 0.34, 0.79, bz + 0.02), kit.trim_mat, 0.01, 6).rotation.z = -PI * 0.5
	# tool rack on the wall
	kit._mesh_box(seg, Vector3(1.5, 0.7, 0.04), Vector3(cx - 0.35, 1.7, T + 0.04), kit.prop_mat)
	for k in range(6):
		var tx := cx - 0.95 + float(k) * 0.24
		kit.limb(seg, Vector3(tx, 1.95, T + 0.1), Vector3(tx, 1.45 + rng.randf_range(0.0, 0.1), T + 0.1), 0.014, kit.steel_dark_mat if k % 2 == 0 else kit.prop_mat, 4)
		kit._mesh_box(seg, Vector3(0.06, 0.08, 0.03), Vector3(tx, 1.43, T + 0.1), kit.trim_mat)
	# slag bucket + glowing ingot stack
	kit._mesh_cyl(seg, 0.17, 0.32, Vector3(cx + 0.2, 0.16, bz + 0.3) if false else Vector3(cx - 1.25, 0.16, bz), kit.steel_dark_mat, 0.2, 8)
	kit._mesh_cyl(seg, 0.17, 0.02, Vector3(cx - 1.25, 0.32, bz), kit.accent_mat, -1.0, 8)
	kit._solid(lb, Vector3(1.5, 1.0, 0.55), Vector3(cx - 0.35, 0.5, bz))
	kit._solid(lb, Vector3(0.5, 0.9, 0.5), Vector3(ax, 0.45, bz))


# ----------------------------------------------------------------------------------------------
# Dead-end furnace alcove
# ----------------------------------------------------------------------------------------------

static func _alcove(kit: KitScript, root: Node3D, e: Array, rng: RandomNumberGenerator) -> void:
	var back := 0
	for s in range(4):
		if int(e[s]) == 0:
			back = s
			break
	# find the wall opposite the single opening
	for s in range(4):
		if int(e[s]) != 0:
			back = (s + 2) % 4
			break
	var seg := kit.seg_node(root, back)
	var sb := StaticBody3D.new()
	seg.add_child(sb)
	kit._mesh_box(seg, Vector3(2.4, 1.2, 1.0), Vector3(2, 0.6, T + 0.5), kit.wall_mat)
	kit._mesh_box(seg, Vector3(2.6, 0.12, 1.1), Vector3(2, 1.24, T + 0.55), kit.trim_mat)
	kit._mesh_box(seg, Vector3(1.7, 1.0, 0.8), Vector3(2, 1.8, T + 0.4), kit.wall_mat)
	kit._mesh_box(seg, Vector3(1.0, 0.7, 0.1), Vector3(2, 0.65, T + 1.02), kit.vent_mat)
	kit._mesh_box(seg, Vector3(0.84, 0.54, 0.04), Vector3(2, 0.65, T + 1.04), kit.accent_mat)
	for sx in [-0.55, 0.55]:
		kit._mesh_box(seg, Vector3(0.12, 0.8, 0.14), Vector3(2 + sx, 0.65, T + 1.04), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(1.2, 0.12, 0.14), Vector3(2, 1.08, T + 1.04), kit.steel_dark_mat)
	var door := kit._mesh_box(seg, Vector3(0.5, 0.5, 0.05), Vector3(2.7, 0.65, T + 1.1), kit.steel_dark_mat, Vector3(0, -0.9, 0))
	door.name = "OvenDoor"
	kit._mesh_cyl(seg, 0.34, 1.7, Vector3(2, 3.2, T + 0.35), kit.steel_dark_mat, 0.26, 10)
	Lib.flange(kit, seg, Vector3(2, 2.6, T + 0.35), Vector3(0, 1, 0), 0.3, kit.trim_mat)
	kit.accent_light(seg, Vector3(2, 0.8, T + 1.4), 6.0)
	kit._solid(sb, Vector3(2.5, 1.3, 1.1), Vector3(2, 0.65, T + 0.55))
	kit.crate(seg, Vector3(0.9, 0.0, 3.2), 0.7, 0.3)
	kit.crate(seg, Vector3(1.0, 0.7, 3.2), 0.5, 0.6)
	kit.pedestal_orb(seg, Vector3(3.0, 0.0, 3.1))


# ----------------------------------------------------------------------------------------------
# Roof: trusses, I-beam crane runway, trolley, hoist, chain, hook / crucible
# ----------------------------------------------------------------------------------------------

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
			kit._mesh_box(ax, Vector3(0.2, 0.2, 0.05), Vector3(x, H, v + 0.1), kit.trim_mat)
		for p in [Vector3(0.4, H, v), Vector3(3.6, H, v), Vector3(2, H + 0.9, v)]:
			Lib.ball(kit, ax, 0.07, p + Vector3(0, 0, 0.1), kit.trim_mat, Vector3.ONE, 5)
	for x in [0.9, 3.1]:
		kit._mesh_box(ax, Vector3(0.12, 0.12, C), Vector3(x, H + 0.45, 2), kit.steel_dark_mat)
	# Crane runway: proper I-beam girder (flanges, web, stiffeners) hung from the trusses.
	var ry := 3.45
	kit._mesh_box(ax, Vector3(0.52, 0.07, C), Vector3(2, ry + 0.2, 2), kit.trim_mat)
	kit._mesh_box(ax, Vector3(0.52, 0.07, C), Vector3(2, ry - 0.2, 2), kit.trim_mat)
	kit._mesh_box(ax, Vector3(0.07, 0.4, C), Vector3(2, ry, 2), kit.trim_mat)
	for v in [0.5, 1.5, 2.5, 3.5]:
		kit._mesh_box(ax, Vector3(0.46, 0.4, 0.03), Vector3(2, ry, v), kit.steel_dark_mat)
	for v in [1.0, 3.0]:
		kit._mesh_box(ax, Vector3(0.06, H - ry - 0.15, 0.06), Vector3(2, (H + ry + 0.2) * 0.5, v), kit.steel_dark_mat)
		kit._mesh_box(ax, Vector3(0.4, 0.05, 0.1), Vector3(2, ry + 0.24, v), kit.steel_dark_mat)
	if (i * 7 + j * 3) % 3 == 0:
		_trolley(kit, ax, ry, 2.0 + rng.randf_range(-0.5, 0.5), (i + j) % 2 == 0)
	else:
		for k in range(2):
			var cx := 1.05 if k == 0 else 2.95
			var cz := rng.randf_range(0.6, 3.4)
			var length := rng.randf_range(0.8, 1.6)
			kit._mesh_box(ax, Vector3(0.12, 0.06, 0.14), Vector3(cx, H - 0.03, cz), kit.steel_dark_mat)
			_chain(kit, ax, Vector3(cx, H - 0.06, cz), length)


static func _chain(kit: KitScript, parent: Node3D, top: Vector3, length: float) -> float:
	var n := int(length / 0.095)
	for k in range(n):
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.02
		tm.outer_radius = 0.048
		tm.rings = 8
		tm.ring_segments = 4
		tm.material = kit.steel_dark_mat
		mi.mesh = tm
		var yaw := 0.0 if k % 2 == 0 else PI * 0.5
		mi.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 1.6))
		mi.position = top + Vector3(0, -0.05 - float(k) * 0.095, 0)
		mi.name = "ChainLink"
		parent.add_child(mi)
	return top.y - 0.05 - float(n) * 0.095


static func _hook(kit: KitScript, parent: Node3D, top: Vector3) -> void:
	kit._mesh_cyl(parent, 0.05, 0.1, top + Vector3(0, -0.05, 0), kit.trim_mat, -1.0, 8)
	kit.limb(parent, top + Vector3(0, -0.1, 0), top + Vector3(0, -0.3, 0), 0.04, kit.steel_dark_mat, 6)
	var prev := top + Vector3(0, -0.3, 0)
	for k in range(1, 9):
		var a := PI * float(k) / 8.0
		var cur := top + Vector3(0.0, -0.3 - 0.0, 0.0) + Vector3(0.0, 0.0, 0.0)
		cur = Vector3(top.x, top.y - 0.3 - sin(a) * 0.15, top.z + (1.0 - cos(a)) * 0.13)
		kit.limb(parent, prev, cur, 0.036 - 0.0015 * float(k), kit.steel_dark_mat, 6)
		prev = cur
	kit.limb(parent, prev, prev + Vector3(0, 0.1, 0.01), 0.018, kit.steel_dark_mat, 5, 0.0)
	kit._mesh_box(parent, Vector3(0.015, 0.1, 0.04), top + Vector3(0, -0.36, 0.1), kit.hazard_mat)


static func _trolley(kit: KitScript, ax: Node3D, ry: float, cz: float, crucible: bool) -> void:
	# frame plates, axles, wheels on the lower flange
	for sx in [-0.34, 0.34]:
		kit._mesh_box(ax, Vector3(0.05, 0.36, 0.95), Vector3(2 + sx, ry - 0.3, cz), kit.steel_dark_mat)
	for dz in [-0.32, 0.32]:
		Lib.hcyl(kit, ax, 0.03, 0.9, Vector3(2, ry - 0.2, cz + dz), kit.trim_mat, 0, 8)
		for sx in [-0.28, 0.28]:
			Lib.hcyl(kit, ax, 0.11, 0.06, Vector3(2 + sx, ry - 0.2, cz + dz), kit.trim_mat, 0, 12)
			Lib.hcyl(kit, ax, 0.05, 0.075, Vector3(2 + sx, ry - 0.2, cz + dz), kit.steel_dark_mat, 0, 8)
	kit._mesh_box(ax, Vector3(0.8, 0.07, 0.9), Vector3(2, ry - 0.46, cz), kit.steel_dark_mat)
	# hoist motor + drum with grooves
	kit._mesh_box(ax, Vector3(0.4, 0.3, 0.34), Vector3(2, ry - 0.64, cz - 0.28), kit.hazard_mat)
	Lib.hcyl(kit, ax, 0.17, 0.5, Vector3(2, ry - 0.7, cz + 0.12), kit.trim_mat, 0, 12)
	for k in range(5):
		Lib.hcyl(kit, ax, 0.18, 0.025, Vector3(2 - 0.2 + float(k) * 0.1, ry - 0.7, cz + 0.12), kit.steel_dark_mat, 0, 12)
	Lib.hcyl(kit, ax, 0.05, 0.1, Vector3(2 + 0.3, ry - 0.7, cz + 0.12), kit.steel_dark_mat, 0, 8)
	# cables down to the pulley block
	var blk_y := ry - 1.35
	for dx in [-0.07, 0.07]:
		kit.limb(ax, Vector3(2 + dx, ry - 0.84, cz + 0.12), Vector3(2 + dx, blk_y + 0.14, cz + 0.12), 0.012, kit.rubber_mat, 4)
	for sx in [-0.09, 0.09]:
		kit._mesh_box(ax, Vector3(0.03, 0.3, 0.2), Vector3(2 + sx, blk_y, cz + 0.12), kit.hazard_mat)
	Lib.hcyl(kit, ax, 0.1, 0.1, Vector3(2, blk_y + 0.03, cz + 0.12), kit.trim_mat, 0, 12)
	var cb := _chain(kit, ax, Vector3(2, blk_y - 0.14, cz + 0.12), 0.55)
	var top := Vector3(2, cb, cz + 0.12)
	if crucible:
		_hook(kit, ax, top)
		var cy := top.y - 0.55
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.26
		tm.outer_radius = 0.3
		tm.rings = 12
		tm.ring_segments = 5
		tm.material = kit.steel_dark_mat
		ring.mesh = tm
		ring.position = Vector3(2, cy + 0.08, cz + 0.12)
		ax.add_child(ring)
		for k in range(3):
			var a := float(k) * TAU / 3.0
			kit.limb(ax, top + Vector3(0, -0.3, 0.1), Vector3(2 + cos(a) * 0.28, cy + 0.08, cz + 0.12 + sin(a) * 0.28), 0.012, kit.steel_dark_mat, 4)
		kit._mesh_cyl(ax, 0.17, 0.36, Vector3(2, cy - 0.1, cz + 0.12), kit.steel_dark_mat, 0.25, 10)
		kit._mesh_cyl(ax, 0.23, 0.03, Vector3(2, cy + 0.09, cz + 0.12), kit.accent_mat, -1.0, 10)
		kit._mesh_cyl(ax, 0.265, 0.05, Vector3(2, cy + 0.075, cz + 0.12), kit.trim_mat, -1.0, 10)
	else:
		_hook(kit, ax, top)


# ----------------------------------------------------------------------------------------------
# The central casting furnace (kept from the first pass: oven body, stack pipes, gauges) + extra valves/flanges
# ----------------------------------------------------------------------------------------------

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
		kit._mesh_box(n, Vector3(0.1, 1.0, 0.1), Vector3(dir.x * 0.85, 0.9, dir.z * 0.85), kit.trim_mat)
	kit.pipe(n, Vector3(-0.6, 1.4, -0.6), Vector3(-0.6, 4.1, -0.6), 0.16)
	# polish: hazard band on the base, gauges and valves on the front, flanges on the stack
	kit._mesh_box(n, Vector3(2.04, 0.06, 2.04), Vector3(0, -0.1, 0), kit.hazard_mat)
	Lib.gauge(kit, n, Vector3(0.45, 0.55, 0.82), 0.1, 0.6)
	Lib.gauge(kit, n, Vector3(-0.45, 0.55, 0.82), 0.1, -0.5)
	kit.limb(n, Vector3(0.7, 1.2, 0.82), Vector3(0.7, 1.2, 1.1), 0.04, kit.copper_mat, 6)
	Lib.valve(kit, n, Vector3(0.7, 1.2, 1.15), 0.15, kit.copper_mat)
	for y in [2.2, 3.0, 3.8]:
		Lib.flange(kit, n, Vector3(-0.6, y, -0.6), Vector3(0, 1, 0), 0.16, kit.copper_mat)
	kit._mesh_box(n, Vector3(0.5, 0.45, 0.05), Vector3(0, 0.45, 0.82), kit.vent_mat)
	kit._mesh_box(n, Vector3(0.38, 0.33, 0.03), Vector3(0, 0.45, 0.84), kit.accent_mat)
	kit.accent_light(n, Vector3(0, 1.0, 1.2), 7.0)
	kit._solid(n, Vector3(2.0, 0.65, 2.0), Vector3(0, PIT * 0.5, 0))
	kit._solid(n, Vector3(1.6, 2.3, 1.6), Vector3(0, 1.15, 0))
