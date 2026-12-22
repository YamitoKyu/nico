extends RefCounted
## Zone 3 - Kryo-Labor: chamfered octagonal sci-fi containment corridor (45 degree bulkhead struts), steel rib rings,
## recessed bays with louvered cabinets, angled consoles with diagnostic displays, fuse boxes, stasis pods with glass
## cylinders, faceted ice clusters (with collision) and hanging icicles.

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const Lib := preload("res://scripts/dungeon/prop_lib.gd")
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
	var lab: bool = String(c.get("kind", "")) == "L"
	var interior := openings == 4 or (lab and openings >= 3)
	var bay_used := false
	for s in range(4):
		var et := int(e[s])
		if et == 2:
			continue
		var seg := kit.seg_node(root, s)
		if et == 0:
			kit.wall_panel(seg, H, kit.wall_mat)
			var bay := false
			if (s == 0 or s == 1 or lab) and not bay_used and ((i * 5 + j * 3 + s) % 2 == 0 or lab):
				bay = true
				bay_used = true
			_struts(kit, seg, e, s, bay)
			if bay:
				_bay(kit, seg, e, s, rng, i, j, lab)
			elif (i * 7 + j * 5 + s) % 4 == 0:
				var sp: Vector2 = kit.side_span(e, s)
				wall_ice(kit, seg, Vector3(clampf((sp.x + sp.y) * 0.5 + (0.9 if (i + j) % 2 == 0 else -0.9), sp.x + 0.5, sp.y - 0.5), 1.5, T), rng)
		else:
			kit.door_panel(seg, H, kit.wall_mat, 0.0, "octa")
	# Floor plate seams + frost patches.
	for k in range(1, 4):
		kit._mesh_box(root, Vector3(C, 0.008, 0.02), Vector3(2, 0.004, float(k)), kit.vent_mat)
		kit._mesh_box(root, Vector3(0.02, 0.008, C), Vector3(float(k), 0.004, 2), kit.vent_mat)
	for k in range(2):
		var fp := kit._mesh_cyl(root, rng.randf_range(0.3, 0.6), 0.012, Vector3(rng.randf_range(0.8, 3.2), 0.006, rng.randf_range(0.8, 3.2)), kit.frost_mat, -1.0, 8)
		fp.scale = Vector3(1.0, 1.0, rng.randf_range(0.6, 1.0))
	# Ceiling light panels.
	kit._mesh_box(root, Vector3(1.4, 0.04, 0.3), Vector3(2, H - 0.02, 1.0), kit.led_cyan_mat)
	kit._mesh_box(root, Vector3(1.4, 0.04, 0.3), Vector3(2, H - 0.02, 3.0), kit.led_cyan_mat)
	# Rib rings every 2 m (straight corridors only) + cryo ducts with hanging icicles.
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
			for k in range(1, ring.size() - 1):
				Lib.ball(kit, ax, 0.05, Vector3(ring[k].x, ring[k].y, v + 0.1), kit.steel_dark_mat, Vector3.ONE, 5)
		for u in [1.0, 3.0]:
			kit.pipe(ax, Vector3(u, 2.95, 0.1), Vector3(u, 2.95, 3.9), 0.15)
		if (i + j) % 2 == 0:
			icicles_hang(kit, ax, Vector3(1.0, 2.85, 0.5), rng, 5, 3.0)
		else:
			icicles_hang(kit, ax, Vector3(3.0, 2.85, 0.5), rng, 5, 3.0)
	kit.accent_light(root, Vector3(2, 2.6, 2), 6.5)
	# Frost / ice clusters bursting out of corners (with collision).
	var corners := [Vector2(0.62, 0.62), Vector2(3.38, 0.62), Vector2(0.62, 3.38), Vector2(3.38, 3.38)]
	var nclust := 2 if (i + j) % 3 != 0 else 1
	if interior and lab and openings != 1:
		nclust = 0
	for k in range(nclust):
		var cn: Vector2 = corners[(i + j * 3 + k * 2) % 4]
		ice_cluster(kit, root, Vector3(cn.x, 0.0, cn.y), rng, 0.95)
	if openings == 1:
		kit.pedestal_orb(root, Vector3(2, 0, 2))
	elif interior and lab:
		stasis_pod(kit, root, Vector3(0.95, 0, 0.95), rng, PI * 0.25)
		stasis_pod(kit, root, Vector3(3.05, 0, 3.05), rng, PI * 1.25)


static func _struts(kit: KitScript, seg: Node3D, e: Array, s: int, bay: bool) -> void:
	var sp: Vector2 = kit.side_span(e, s)
	var len_s := sp.y - sp.x
	var cx := (sp.x + sp.y) * 0.5
	var sb := StaticBody3D.new()
	seg.add_child(sb)
	for spec in [[0.0, D_LOW], [H, D_UP]]:
		var y: float = spec[0]
		var d: float = spec[1]
		if bay and y < 1.0:
			continue
		var sz := d * 1.4142
		kit._mesh_box(seg, Vector3(len_s, sz, sz), Vector3(cx, y, T), kit.trim_mat, Vector3(PI * 0.25, 0, 0))
		kit._solid(sb, Vector3(len_s, sz, sz), Vector3(cx, y, T), Vector3(PI * 0.25, 0, 0))
		var face_y := y + d * 0.5 if y < 1.0 else y - d * 0.5
		kit._mesh_box(seg, Vector3(len_s - 0.1, 0.045, 0.045), Vector3(cx, face_y, T + d * 0.5), kit.accent_mat)
		for k in range(int(len_s / 0.8)):
			Lib.ball(kit, seg, 0.03, Vector3(sp.x + 0.4 + float(k) * 0.8, y + (d * 0.5 - 0.02) * (1.0 if y < 1.0 else -1.0) * 0.6, T + d * 0.3), kit.steel_dark_mat, Vector3.ONE, 4)


static func _bay(kit: KitScript, seg: Node3D, e: Array, s: int, rng: RandomNumberGenerator, i: int, j: int, lab: bool) -> void:
	var kind := (i + j * 2 + s) % 4
	if lab:
		kind = 2
	var sb := StaticBody3D.new()
	seg.add_child(sb)
	# Recessed bay frame.
	kit._mesh_box(seg, Vector3(3.3, 2.3, 0.08), Vector3(2, 1.35, T + 0.04), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(3.44, 0.1, 0.16), Vector3(2, 2.56, T + 0.08), kit.trim_mat)
	kit._mesh_box(seg, Vector3(3.44, 0.1, 0.16), Vector3(2, 0.2, T + 0.08), kit.trim_mat)
	for x in [0.3, 3.7]:
		kit._mesh_box(seg, Vector3(0.1, 2.4, 0.16), Vector3(x, 1.4, T + 0.08), kit.trim_mat)
	kit._mesh_box(seg, Vector3(3.0, 0.03, 0.03), Vector3(2, 2.35, T + 0.1), kit.accent_mat)
	if kind == 0 or kind == 3:
		var xs: Array = [0.95, 2.0, 3.05] if kind == 0 else [0.95, 2.0]
		for x in xs:
			cabinet(kit, seg, sb, Vector3(x, 0.0, T), rng)
		if kind == 3:
			fuse_box(kit, seg, sb, Vector3(3.1, 1.35, T), rng)
	elif kind == 1:
		console(kit, seg, sb, Vector3(2.0, 0.0, T), rng)
		fuse_box(kit, seg, sb, Vector3(0.62, 1.4, T), rng)
		fuse_box(kit, seg, sb, Vector3(3.38, 1.4, T), rng)
	else:
		for x in [1.15, 2.85]:
			stasis_pod(kit, seg, Vector3(x, 0.0, T + 0.72), rng, PI)


# ----------------------------------------------------------------------------------------------
# Consoles, cabinets, fuse boxes
# ----------------------------------------------------------------------------------------------

static func cabinet(kit: KitScript, seg: Node3D, sb: StaticBody3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var cx := pos.x
	var z0 := pos.z
	kit._mesh_box(seg, Vector3(0.92, 1.95, 0.5), Vector3(cx, 1.0, z0 + 0.27), kit.trim_mat)
	kit._mesh_box(seg, Vector3(0.98, 0.08, 0.56), Vector3(cx, 2.0, z0 + 0.27), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(0.98, 0.1, 0.56), Vector3(cx, 0.06, z0 + 0.27), kit.steel_dark_mat)
	# Door recess + louvers (upper half) + panel line (lower half).
	kit._mesh_box(seg, Vector3(0.8, 1.7, 0.03), Vector3(cx, 1.0, z0 + 0.53), kit.steel_dark_mat)
	for k in range(9):
		var sl := kit._mesh_box(seg, Vector3(0.72, 0.035, 0.07), Vector3(cx, 1.15 + float(k) * 0.1, z0 + 0.57), kit.vent_mat)
		sl.rotation.x = 0.55
		kit._mesh_box(seg, Vector3(0.74, 0.012, 0.02), Vector3(cx, 1.11 + float(k) * 0.1, z0 + 0.56), kit.trim_mat)
	kit._mesh_box(seg, Vector3(0.7, 0.02, 0.03), Vector3(cx, 0.95, z0 + 0.555), kit.vent_mat)
	kit._mesh_box(seg, Vector3(0.7, 0.55, 0.02), Vector3(cx, 0.6, z0 + 0.55), kit.trim_mat)
	# Handle with brackets, hinges, status LED, label.
	kit._mesh_cyl(seg, 0.018, 0.3, Vector3(cx + 0.33, 1.0, z0 + 0.62), kit.brass_mat, -1.0, 6)
	for y in [0.88, 1.12]:
		kit._mesh_box(seg, Vector3(0.025, 0.025, 0.07), Vector3(cx + 0.33, y, z0 + 0.585), kit.brass_mat)
	for y in [0.3, 1.0, 1.7]:
		kit._mesh_cyl(seg, 0.022, 0.12, Vector3(cx - 0.4, y, z0 + 0.54), kit.steel_dark_mat, -1.0, 6)
	kit._mesh_box(seg, Vector3(0.07, 0.07, 0.02), Vector3(cx + 0.3, 1.78, z0 + 0.555), kit.led_green_mat if rng.randf() < 0.7 else kit.led_amber_mat)
	kit._mesh_box(seg, Vector3(0.22, 0.07, 0.01), Vector3(cx - 0.15, 1.78, z0 + 0.555), kit.hazard_mat)
	kit._solid(sb, Vector3(0.95, 1.95, 0.55), Vector3(cx, 1.0, z0 + 0.3))


static func console(kit: KitScript, seg: Node3D, sb: StaticBody3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var cx := pos.x
	var z0 := pos.z
	kit._mesh_box(seg, Vector3(2.2, 0.72, 0.62), Vector3(cx, 0.36, z0 + 0.5), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(2.26, 0.07, 0.68), Vector3(cx, 0.04, z0 + 0.5), kit.trim_mat)
	# Slanted desk top with keyboard / button panel and colored status LEDs.
	var tilt := Node3D.new()
	tilt.position = Vector3(cx, 0.8, z0 + 0.55)
	tilt.rotation.x = 0.35
	seg.add_child(tilt)
	kit._mesh_box(tilt, Vector3(2.3, 0.07, 0.72), Vector3.ZERO, kit.trim_mat)
	kit._mesh_box(tilt, Vector3(2.0, 0.012, 0.42), Vector3(0, 0.04, 0.08), kit.vent_mat)
	var leds: Array = [kit.led_green_mat, kit.led_cyan_mat, kit.led_amber_mat, kit.led_red_mat]
	for row in range(3):
		for col in range(11):
			var m: Material = kit.steel_dark_mat if (row + col) % 3 != 0 else leds[(row * 3 + col) % 4]
			kit._mesh_box(tilt, Vector3(0.1, 0.025, 0.07), Vector3(-0.92 + float(col) * 0.184, 0.055, 0.0 + float(row) * 0.11), m)
	for k in range(4):
		kit._mesh_box(tilt, Vector3(0.05, 0.03, 0.05), Vector3(-0.9 + float(k) * 0.12, 0.06, -0.26), leds[k])
	for k in range(3):
		var knob := kit._mesh_cyl(tilt, 0.03, 0.05, Vector3(0.55 + float(k) * 0.2, 0.06, -0.24), kit.steel_dark_mat, -1.0, 8)
		knob.name = "Knob"
	# Main monitor: recessed bezel with a cyan diagnostic display, two side monitors, support arms.
	var mon := Node3D.new()
	mon.position = Vector3(cx, 1.55, z0 + 0.2)
	mon.rotation.x = -0.18
	seg.add_child(mon)
	kit._mesh_box(mon, Vector3(1.7, 0.95, 0.1), Vector3.ZERO, kit.steel_dark_mat)
	for bx in [[0.0, 0.5, 1.76, 0.07], [0.0, -0.5, 1.76, 0.07]]:
		kit._mesh_box(mon, Vector3(bx[2], bx[3], 0.14), Vector3(bx[0], bx[1], 0.03), kit.trim_mat)
	for sx in [-0.88, 0.88]:
		kit._mesh_box(mon, Vector3(0.07, 1.0, 0.14), Vector3(sx, 0.0, 0.03), kit.trim_mat)
	Lib.quad(kit, mon, Vector2(1.55, 0.8), Vector3(0, 0, 0.058), kit.screen_cyan_mat)
	for side in [-1.0, 1.0]:
		var sm := Node3D.new()
		sm.position = Vector3(cx + side * 1.35, 1.4, z0 + 0.22)
		sm.rotation = Vector3(-0.1, -side * 0.45, 0.0)
		seg.add_child(sm)
		kit._mesh_box(sm, Vector3(0.7, 0.5, 0.08), Vector3.ZERO, kit.steel_dark_mat)
		Lib.quad(kit, sm, Vector2(0.58, 0.38), Vector3(0, 0, 0.045), kit.screen_amber_mat if side < 0.0 else kit.screen_green_mat)
		kit._mesh_box(seg, Vector3(0.06, 0.55, 0.06), Vector3(cx + side * 1.35, 1.1, z0 + 0.2), kit.trim_mat)
	kit._mesh_box(seg, Vector3(0.1, 0.65, 0.1), Vector3(cx, 1.1, z0 + 0.22), kit.trim_mat)
	# Cable run and conduit up into the ceiling.
	for dx in [-0.6, 0.0, 0.6]:
		kit.limb(seg, Vector3(cx + dx, 2.0, z0 + 0.14), Vector3(cx + dx, H, z0 + 0.14), 0.035, kit.rubber_mat, 5)
	kit.limb(seg, Vector3(cx + 0.9, 0.82, z0 + 0.1), Vector3(cx + 0.9, 1.5, z0 + 0.1), 0.03, kit.rubber_mat, 5)
	kit._solid(sb, Vector3(2.4, 1.0, 0.8), Vector3(cx, 0.5, z0 + 0.5))
	kit._solid(sb, Vector3(1.9, 1.1, 0.35), Vector3(cx, 1.55, z0 + 0.25))


static func fuse_box(kit: KitScript, seg: Node3D, sb: StaticBody3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var cx := pos.x
	var cy := pos.y
	var z0 := pos.z
	kit._mesh_box(seg, Vector3(0.82, 1.05, 0.14), Vector3(cx, cy, z0 + 0.07), kit.steel_dark_mat)
	kit._mesh_box(seg, Vector3(0.9, 0.05, 0.2), Vector3(cx, cy + 0.55, z0 + 0.1), kit.trim_mat)
	kit._mesh_box(seg, Vector3(0.9, 0.05, 0.2), Vector3(cx, cy - 0.55, z0 + 0.1), kit.trim_mat)
	for sx in [-0.43, 0.43]:
		kit._mesh_box(seg, Vector3(0.05, 1.05, 0.2), Vector3(cx + sx, cy, z0 + 0.1), kit.trim_mat)
	# Recessed door frame and interior breaker rows with toggles.
	kit._mesh_box(seg, Vector3(0.66, 0.86, 0.03), Vector3(cx, cy, z0 + 0.155), kit.vent_mat)
	var leds: Array = [kit.led_green_mat, kit.led_amber_mat, kit.led_red_mat]
	for row in range(3):
		kit._mesh_box(seg, Vector3(0.6, 0.02, 0.03), Vector3(cx, cy + 0.2 - float(row) * 0.25, z0 + 0.17), kit.trim_mat)
		for col in range(5):
			var px := cx - 0.24 + float(col) * 0.12
			var py := cy + 0.27 - float(row) * 0.25
			kit._mesh_box(seg, Vector3(0.07, 0.09, 0.03), Vector3(px, py, z0 + 0.18), kit.trim_mat)
			var lv := kit._mesh_box(seg, Vector3(0.016, 0.07, 0.016), Vector3(px, py + 0.02, z0 + 0.21), leds[(row + col) % 3])
			lv.rotation.x = 0.4 if (row + col) % 2 == 0 else -0.4
	# Warning plate, handle, hinge pins.
	kit._mesh_box(seg, Vector3(0.3, 0.12, 0.012), Vector3(cx, cy - 0.45, z0 + 0.2), kit.hazard_mat)
	kit._mesh_box(seg, Vector3(0.05, 0.1, 0.014), Vector3(cx - 0.08, cy - 0.45, z0 + 0.207), kit.vent_mat)
	kit._mesh_box(seg, Vector3(0.05, 0.1, 0.014), Vector3(cx + 0.06, cy - 0.45, z0 + 0.207), kit.vent_mat)
	for y in [0.4, -0.4]:
		kit._mesh_cyl(seg, 0.02, 0.1, Vector3(cx - 0.4, cy + y, z0 + 0.18), kit.steel_dark_mat, -1.0, 6)
	# Conduit: up into the ceiling and sideways into the wall, with clamps and a cable loop.
	kit.limb(seg, Vector3(cx - 0.2, cy + 0.58, z0 + 0.12), Vector3(cx - 0.2, H, z0 + 0.12), 0.04, kit.trim_mat, 6)
	kit.limb(seg, Vector3(cx + 0.2, cy + 0.58, z0 + 0.12), Vector3(cx + 0.2, H, z0 + 0.12), 0.03, kit.rubber_mat, 5)
	for y in [cy + 1.0, cy + 1.5]:
		kit._mesh_box(seg, Vector3(0.12, 0.04, 0.05), Vector3(cx - 0.2, y, z0 + 0.12), kit.steel_dark_mat)
	kit.limb(seg, Vector3(cx + 0.43, cy - 0.3, z0 + 0.1), Vector3(cx + 0.7, cy - 0.3, z0 + 0.1), 0.035, kit.trim_mat, 6)
	var p0 := Vector3(cx + 0.1, cy - 0.58, z0 + 0.12)
	for q in range(4):
		var p1 := p0 + Vector3(0.0, -0.08, 0.06 * sin(float(q))) + Vector3(0.05, 0.0, 0.0)
		kit.limb(seg, p0, p1, 0.015, kit.rubber_mat, 4)
		p0 = p1
	kit._solid(sb, Vector3(0.9, 1.1, 0.22), Vector3(cx, cy, z0 + 0.11))


# ----------------------------------------------------------------------------------------------
# Stasis pod
# ----------------------------------------------------------------------------------------------

static func _dome(kit: KitScript, parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = height
	sm.is_hemisphere = true
	sm.radial_segments = 16
	sm.rings = 4
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = Vector3(1.0, 1.0, 1.0)
	parent.add_child(mi)


## Sci-fi stasis capsule: octagonal pedestal with warning rim, beveled collar and status panel; translucent glass cylinder framed by four
## ribs and bolted ring collars; glowing fluid core with bubbles, suspension rings and a specimen silhouette; capped dome with vents,
## cryo feed hoses to the ceiling and floor conduits. 'yaw' turns the pod (panel faces +z in parent space when yaw = 0).
static func stasis_pod(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = "StasisPod"
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)
	# --- pedestal
	kit._mesh_cyl(body, 0.64, 0.3, Vector3(0, 0.15, 0), kit.steel_dark_mat, 0.58, 8)
	kit._mesh_cyl(body, 0.655, 0.05, Vector3(0, 0.05, 0), kit.hazard_mat, -1.0, 8)
	kit._mesh_cyl(body, 0.5, 0.12, Vector3(0, 0.36, 0), kit.trim_mat, 0.45, 8)
	kit._mesh_cyl(body, 0.52, 0.05, Vector3(0, 0.45, 0), kit.trim_mat, -1.0, 8)
	Lib.bolts(kit, body, Vector3(0, 0.49, 0), 0.47, 8, kit.steel_dark_mat, 0.025)
	# angled status readout with LEDs
	var pn := Node3D.new()
	pn.position = Vector3(0, 0.2, 0.58)
	pn.rotation.x = -0.55
	body.add_child(pn)
	kit._mesh_box(pn, Vector3(0.38, 0.22, 0.05), Vector3.ZERO, kit.steel_dark_mat)
	Lib.quad(kit, pn, Vector2(0.3, 0.13), Vector3(0, 0.025, 0.027), kit.screen_cyan_mat)
	var leds: Array = [kit.led_green_mat, kit.led_cyan_mat, kit.led_amber_mat, kit.led_red_mat]
	for k in range(4):
		kit._mesh_box(pn, Vector3(0.04, 0.025, 0.012), Vector3(-0.12 + float(k) * 0.08, -0.085, 0.03), leds[k])
	# floor conduits feeding into the base (toward -z)
	for dx in [-0.22, 0.22]:
		kit.limb(body, Vector3(dx, 0.1, -0.4), Vector3(dx, 0.1, -0.95), 0.05, kit.trim_mat, 6)
		Lib.flange(kit, body, Vector3(dx, 0.1, -0.5), Vector3(0, 0, -1), 0.05, kit.steel_dark_mat)
	# --- glass cylinder, ribs, collars
	kit._mesh_cyl(body, 0.46, 1.95, Vector3(0, 1.5, 0), kit.pod_glass_mat, -1.0, 16)
	for k in range(4):
		var a := PI * 0.25 + float(k) * PI * 0.5
		var rib := kit._mesh_box(body, Vector3(0.055, 1.95, 0.07), Vector3(cos(a) * 0.475, 1.5, sin(a) * 0.475), kit.trim_mat)
		rib.rotation.y = -a
	for y in [0.56, 2.44]:
		kit._mesh_cyl(body, 0.52, 0.1, Vector3(0, y, 0), kit.trim_mat, -1.0, 16)
		Lib.bolts(kit, body, Vector3(0, y + 0.05, 0), 0.5, 10, kit.steel_dark_mat, 0.022)
	# --- inside: fluid, light column, bubbles, rings, silhouette
	kit._mesh_cyl(body, 0.41, 1.85, Vector3(0, 1.5, 0), kit.fluid_mat, -1.0, 12)
	kit._mesh_cyl(body, 0.045, 1.9, Vector3(0, 1.5, 0), kit.accent_mat, -1.0, 6)
	for k in range(10):
		var a2 := rng.randf_range(0.0, TAU)
		var r2 := rng.randf_range(0.08, 0.3)
		Lib.ball(kit, body, rng.randf_range(0.014, 0.03), Vector3(cos(a2) * r2, 0.7 + float(k) * 0.17, sin(a2) * r2), kit.led_cyan_mat, Vector3.ONE, 5)
	for y in [1.0, 1.55, 2.1]:
		var tr := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.285
		tm.outer_radius = 0.31
		tm.rings = 14
		tm.ring_segments = 4
		tm.material = kit.led_cyan_mat
		tr.mesh = tm
		tr.position = Vector3(0, y, 0)
		body.add_child(tr)
	var torso := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.12
	cm.height = 0.9
	cm.radial_segments = 8
	cm.rings = 3
	cm.material = kit.vent_mat
	torso.mesh = cm
	torso.position = Vector3(0, 1.5, 0)
	body.add_child(torso)
	Lib.ball(kit, body, 0.085, Vector3(0, 2.07, 0), kit.vent_mat, Vector3.ONE, 8)
	# --- cap: collar, dome with cooling vents, top nozzle, feed hoses
	kit._mesh_cyl(body, 0.5, 0.12, Vector3(0, 2.6, 0), kit.trim_mat, 0.54, 12)
	_dome(kit, body, 0.5, 0.34, Vector3(0, 2.66, 0), kit.steel_dark_mat)
	for k in range(8):
		var a3 := TAU * float(k) / 8.0
		var v := kit._mesh_box(body, Vector3(0.14, 0.03, 0.03), Vector3(cos(a3) * 0.455, 2.7, sin(a3) * 0.455), kit.vent_mat)
		v.rotation.y = -a3 + PI * 0.5
		v.rotation.x = 0.0
	kit._mesh_cyl(body, 0.1, 0.22, Vector3(0, 3.0, 0), kit.trim_mat, 0.08, 8)
	kit._mesh_cyl(body, 0.12, 0.05, Vector3(0, 3.16, 0), kit.steel_dark_mat, -1.0, 8)
	# hoses: straight feed to the ceiling plus a looped line back to the wall behind the pod
	kit.limb(body, Vector3(0, 3.1, 0), Vector3(0, H, 0), 0.05, kit.rubber_mat, 6)
	var hp: Array[Vector3] = [Vector3(0.22, 2.75, 0), Vector3(0.38, 3.0, -0.1), Vector3(0.3, 3.18, -0.45), Vector3(0.2, 3.2, -0.9)]
	for k in range(hp.size() - 1):
		kit.limb(body, hp[k], hp[k + 1], 0.04, kit.rubber_mat, 6)
	for k in range(1, hp.size() - 1):
		Lib.ball(kit, body, 0.05, hp[k], kit.steel_dark_mat, Vector3.ONE, 6)
	# --- collision
	Lib.col_cyl(body, 0.64, 3.0, Vector3(0, 1.5, 0))


# ----------------------------------------------------------------------------------------------
# Ice: faceted, multi-segment tapered crystals with frost collars, all with collision
# ----------------------------------------------------------------------------------------------

## One crystal: prism -> taper -> sharp tip (three segments), axis 'dir' from 'base'.
static func _crystal(kit: KitScript, parent: Node3D, base: Vector3, dir: Vector3, length: float, radius: float, segs: int) -> Vector3:
	var d := dir.normalized()
	var p1 := base + d * length * 0.42
	var p2 := base + d * length * 0.78
	var tip := base + d * length
	kit.limb(parent, base, p1, radius, kit.ice_mat, segs, radius * 0.92)
	kit.limb(parent, p1, p2, radius * 0.92, kit.ice_mat, segs, radius * 0.5)
	kit.limb(parent, p2, tip, radius * 0.5, kit.ice_mat, segs, 0.0)
	return tip


static func ice_cluster(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, max_h: float) -> void:
	var body := StaticBody3D.new()
	body.name = "IceCluster"
	body.position = pos
	parent.add_child(body)
	# frost collar + frozen rubble at the base
	kit._mesh_cyl(body, 0.42, 0.1, Vector3(0, 0.05, 0), kit.frost_mat, 0.3, 8)
	for k in range(4):
		var a := rng.randf_range(0.0, TAU)
		Lib.ball(kit, body, rng.randf_range(0.05, 0.1), Vector3(cos(a) * 0.38, 0.05, sin(a) * 0.38), kit.frost_mat, Vector3(1, 0.6, 1), 5)
	var count := 6
	var top := 0.0
	for k in range(count):
		var yaw := TAU * float(k) / float(count) + rng.randf_range(-0.3, 0.3)
		var tilt := rng.randf_range(0.05, 0.4) if k > 0 else 0.0
		var h := rng.randf_range(0.45, max_h) if k > 0 else max_h
		var dir := Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))
		var off := 0.0 if k == 0 else rng.randf_range(0.08, 0.22)
		var base := Vector3(cos(yaw) * off, 0.05, sin(yaw) * off)
		var rad := rng.randf_range(0.07, 0.13) if k > 0 else 0.15
		_crystal(kit, body, base, dir, h, rad, 5 + k % 2)
		top = maxf(top, h)
	Lib.col_cyl(body, 0.4, top + 0.1, Vector3(0, (top + 0.1) * 0.5, 0))


## Ice growing out of a wall face (seg frame, wall face at z = T) into the room; solid so it cannot be walked through.
static func wall_ice(kit: KitScript, seg: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var body := StaticBody3D.new()
	body.name = "WallIce"
	body.position = pos
	seg.add_child(body)
	var collar := kit._mesh_cyl(body, 0.34, 0.1, Vector3(0, 0, 0.04), kit.frost_mat, 0.24, 8)
	collar.rotation.x = PI * 0.5
	for k in range(6):
		var spread := Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.5, 0.5), 1.0)
		var base := Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14), 0.06)
		_crystal(kit, body, base, spread, rng.randf_range(0.35, 0.75), rng.randf_range(0.05, 0.1), 5 + k % 2)
	Lib.col_box_h(body, Vector3(0.75, 0.75, 0.6), Vector3(0.0, 0.0, 0.32))


## Hanging icicles along a ceiling duct (x/z in parent frame); long ones (tips below 2.4 m) get collision.
static func icicles_hang(kit: KitScript, parent: Node3D, pos: Vector3, rng: RandomNumberGenerator, count: int, span: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Icicles"
	body.position = pos
	parent.add_child(body)
	for k in range(count):
		var z := float(k) * span / float(maxi(count - 1, 1)) + rng.randf_range(-0.15, 0.15)
		var x := rng.randf_range(-0.12, 0.12)
		var length := rng.randf_range(0.3, 1.05)
		var base := Vector3(x, 0.0, z)
		kit._mesh_cyl(body, 0.1, 0.05, base + Vector3(0, 0.0, 0), kit.frost_mat, 0.07, 6)
		var dir := Vector3(rng.randf_range(-0.08, 0.08), -1.0, rng.randf_range(-0.08, 0.08))
		_crystal(kit, body, base, dir, length, rng.randf_range(0.04, 0.075), 5)
		if pos.y - length < 2.45:
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.1
			sh.height = length
			cs.shape = sh
			cs.position = base + Vector3(0, -length * 0.5, 0)
			body.add_child(cs)
