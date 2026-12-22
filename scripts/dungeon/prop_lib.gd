extends RefCounted
## Shared low-poly prop helpers + static cell mesh merging (keeps draw calls low with the richer detail pass).

const KitScript := preload("res://scripts/dungeon/modular_kit.gd")


static func quad(kit: KitScript, parent: Node3D, size: Vector2, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	qm.material = mat
	mi.mesh = qm
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## Cylinder lying along local x (axis 0) or z (axis 2).
static func hcyl(kit: KitScript, parent: Node3D, radius: float, length: float, pos: Vector3, mat: Material, axis: int = 0, segs: int = 12) -> MeshInstance3D:
	var mi := kit._mesh_cyl(parent, radius, length, pos, mat, -1.0, segs)
	if axis == 0:
		mi.rotation.z = PI * 0.5
	else:
		mi.rotation.x = PI * 0.5
	return mi


## Small sphere (low poly) - pebbles, buds, bolts heads.
static func ball(kit: KitScript, parent: Node3D, radius: float, pos: Vector3, mat: Material, squash: Vector3 = Vector3.ONE, segs: int = 6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(segs / 2, 3)
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = squash
	parent.add_child(mi)
	return mi


static func col_box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "Solid"
	b.position = pos
	b.rotation = rot
	parent.add_child(b)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	return b


static func col_cyl(body: Node3D, radius: float, height: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)


## Box collision shape on an existing body.
static func col_box_h(body: Node3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)


## Ring of small bolt heads around a vertical cylinder.
static func bolts(kit: KitScript, parent: Node3D, center: Vector3, radius: float, count: int, mat: Material, size: float = 0.03) -> void:
	for k in range(count):
		var a := TAU * float(k) / float(count)
		kit._mesh_cyl(parent, size, size * 1.2, center + Vector3(cos(a) * radius, 0, sin(a) * radius), mat, -1.0, 5)


## Gauge (dial) on a wall facing +z in 'parent': brass ring, dark face, accent needle.
static func gauge(kit: KitScript, parent: Node3D, pos: Vector3, radius: float, needle_angle: float) -> void:
	var ring := kit._mesh_cyl(parent, radius, 0.05, pos, kit.brass_mat, -1.0, 14)
	ring.rotation.x = PI * 0.5
	var face := kit._mesh_cyl(parent, radius * 0.82, 0.055, pos + Vector3(0, 0, 0.004), kit.vent_mat, -1.0, 14)
	face.rotation.x = PI * 0.5
	var needle := kit._mesh_box(parent, Vector3(0.012, radius * 0.7, 0.012), pos + Vector3(0, 0, 0.04), kit.led_red_mat)
	needle.rotation.z = needle_angle
	needle.position += Vector3(-sin(needle_angle), cos(needle_angle), 0) * radius * 0.3


## Valve wheel on a pipe stub (axis along z), with spokes.
static func valve(kit: KitScript, parent: Node3D, pos: Vector3, radius: float, mat: Material) -> void:
	var hub := kit._mesh_cyl(parent, radius * 0.18, radius * 0.5, pos, mat, -1.0, 8)
	hub.rotation.x = PI * 0.5
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.86
	tm.outer_radius = radius
	tm.rings = 10
	tm.ring_segments = 5
	tm.material = mat
	rim.mesh = tm
	rim.position = pos + Vector3(0, 0, radius * 0.22)
	rim.rotation.x = PI * 0.5
	parent.add_child(rim)
	for k in range(3):
		var sp := kit._mesh_box(parent, Vector3(radius * 1.9, radius * 0.1, radius * 0.1), pos + Vector3(0, 0, radius * 0.22), mat)
		sp.rotation.z = float(k) * PI / 3.0


## Pipe flange (disc with bolts) around a pipe running along 'dir' at point p.
static func flange(kit: KitScript, parent: Node3D, p: Vector3, dir: Vector3, radius: float, mat: Material) -> void:
	var fl := kit._mesh_cyl(parent, radius * 1.45, 0.06, p, mat, -1.0, 12)
	fl.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
	for k in range(6):
		var a := TAU * float(k) / 6.0
		var off := Basis(Quaternion(Vector3.UP, dir.normalized())) * Vector3(cos(a) * radius * 1.2, 0.0, sin(a) * radius * 1.2)
		var bolt := kit._mesh_cyl(parent, radius * 0.16, 0.09, p + off, mat, -1.0, 5)
		bolt.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))


# ----------------------------------------------------------------------------------------------
# Static mesh merging: all visible MeshInstance3D under 'root' are baked into one mesh per material.
# ----------------------------------------------------------------------------------------------

static func _rel_xform(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func merge_cell(root: Node3D) -> int:
	var victims: Array[MeshInstance3D] = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D and n != root:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.visible and mi.get_surface_override_material_count() >= 0:
				victims.append(mi)
	var groups: Dictionary = {}
	for mi in victims:
		var xf := _rel_xform(mi, root)
		var mesh: Mesh = mi.mesh
		var shadow := int(mi.cast_shadow)
		for s in range(mesh.get_surface_count()):
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.material_override
			if mat == null:
				mat = mesh.surface_get_material(s)
			if not groups.has(mat):
				groups[mat] = {}
			var by_shadow: Dictionary = groups[mat]
			if not by_shadow.has(shadow):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_shadow[shadow] = st
			(by_shadow[shadow] as SurfaceTool).append_from(mesh, s, xf)
	for mi in victims:
		mi.get_parent().remove_child(mi)
		mi.free()
	var made := 0
	for mat in groups.keys():
		var by_shadow: Dictionary = groups[mat]
		for shadow in by_shadow.keys():
			var st: SurfaceTool = by_shadow[shadow]
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).normal_enabled:
				st.generate_tangents()
			var am := st.commit()
			if am == null or am.get_surface_count() == 0:
				continue
			am.surface_set_material(0, mat)
			var out := MeshInstance3D.new()
			out.name = "Merged"
			out.mesh = am
			out.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
			root.add_child(out)
			made += 1
	return made
