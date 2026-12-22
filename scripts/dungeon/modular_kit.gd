class_name ModularDungeonKit
extends RefCounted
## Modular dungeon kit: 4 m x 4 m grid, 3.6 m ceiling, 1:1 metric (1 unit = 1 m).
## Every piece is built procedurally (boxes, cylinders, one custom arch mesh) and uses
## world-space triplanar StandardMaterial3Ds, so the CC0 PBR textures tile with zero UV stretching.
## All pieces share the same materials, so a ZoneTheme re-skins the whole dungeon live.
##
## Piece origin = its minimum (north-west) corner on the floor; the piece spans +x / +z.
## Walls are addressed by side + segment index: "N0" = north wall, first 4 m segment, etc.

const ThemeScript := preload("res://scripts/dungeon/zone_theme.gd")
const ACCENT_SHADER := preload("res://assets/dungeon/shaders/zone_accent_glow.gdshader")
const WATER_SHADER := preload("res://assets/dungeon/shaders/cistern_water.gdshader")
const WATER_Y := 0.13

const CELL := 4.0
const HEIGHT := 3.6
const WALL_T := 0.4
const OPEN_W := 2.4
const SPRING_Y := 1.55
const CROWN_Y := 2.75
const TEX_DIR := "res://assets/dungeon/textures/"
const GLASS_SHADER := preload("res://assets/dungeon/shaders/greenhouse_glass.gdshader")
const GRATE_SHADER := preload("res://assets/dungeon/shaders/foundry_grate.gdshader")
const SCREEN_SHADER := preload("res://assets/dungeon/shaders/holo_screen.gdshader")

var wall_mat: StandardMaterial3D
var floor_mat: StandardMaterial3D
var trim_mat: StandardMaterial3D
var prop_mat: StandardMaterial3D
var lantern_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var vent_mat: StandardMaterial3D
var accent_mat: ShaderMaterial
var water_mat: ShaderMaterial

## Lights tinted by ZoneTheme.light_color / light_energy and ZoneTheme.accent_color.
var lantern_lights: Array[OmniLight3D] = []
var accent_lights: Array[OmniLight3D] = []

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 1337
	# Wall stone: 1 m texture tiles 0.5x per metre -> 2 m per tile.
	wall_mat = _make_pbr("wall", Vector3(0.5, 0.5, 0.5))
	# Floor cobbles are 512x1024 px: half the V scale keeps texels square.
	floor_mat = _make_pbr("floor", Vector3(0.9, 0.9, 0.45))
	trim_mat = _make_pbr("trim", Vector3(0.8, 0.8, 0.8))
	trim_mat.metallic = 0.6
	prop_mat = _make_pbr("trim", Vector3(1.1, 1.1, 1.1))
	prop_mat.albedo_color = Color(0.5, 0.38, 0.27)
	prop_mat.metallic = 0.0
	lantern_mat = StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(1.0, 0.8, 0.5)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.8, 0.5)
	lantern_mat.emission_energy_multiplier = 3.0
	glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.7, 0.9, 1.0, 0.16)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.05
	glass_mat.metallic_specular = 0.9
	vent_mat = StandardMaterial3D.new()
	vent_mat.albedo_color = Color(0.02, 0.02, 0.025)
	vent_mat.roughness = 0.9
	accent_mat = ShaderMaterial.new()
	accent_mat.shader = ACCENT_SHADER
	water_mat = ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	_make_extra_materials()
	_make_detail_materials()


# ----------------------------------------------------------------------------------------------
# Materials / themes
# ----------------------------------------------------------------------------------------------

func _make_pbr(base: String, uv_scale: Vector3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = uv_scale
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var color_tex := _load_tex(TEX_DIR + base + "_color.jpg", "color")
	m.albedo_texture = color_tex
	var normal_tex := _load_tex(TEX_DIR + base + "_normal.jpg", "normal")
	m.normal_enabled = true
	m.normal_texture = normal_tex
	m.normal_scale = 1.0
	m.roughness_texture = _load_tex(TEX_DIR + base + "_rough.jpg", "rough")
	return m


## Loads a CC0 texture; falls back to procedural noise so the kit never fails to build.
func _load_tex(path: String, kind: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	push_warning("ModularDungeonKit: %s missing, using procedural noise fallback." % path)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if kind != "color" else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	var nt := NoiseTexture2D.new()
	nt.noise = noise
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.as_normal_map = (kind == "normal")
	nt.bump_strength = 4.0
	return nt


func apply_theme(t: ThemeScript) -> void:
	wall_mat.albedo_color = t.wall_albedo_tint
	wall_mat.roughness = t.wall_roughness
	floor_mat.albedo_color = t.floor_albedo_tint
	floor_mat.roughness = t.floor_roughness
	trim_mat.albedo_color = t.trim_albedo_tint
	trim_mat.metallic = t.trim_metallic
	trim_mat.roughness = t.trim_roughness
	accent_mat.set_shader_parameter("accent_color", t.accent_color)
	accent_mat.set_shader_parameter("accent_energy", t.accent_energy)
	water_mat.set_shader_parameter("caustic_color", t.accent_color)
	lantern_mat.albedo_color = t.light_color
	lantern_mat.emission = t.light_color
	lantern_mat.emission_energy_multiplier = 1.2 + t.light_energy * 1.2
	glass_mat.albedo_color = Color(t.accent_color.r * 0.5 + 0.4, t.accent_color.g * 0.5 + 0.4, t.accent_color.b * 0.5 + 0.4, 0.16)
	for l in lantern_lights:
		if is_instance_valid(l):
			l.light_color = t.light_color
			l.light_energy = t.light_energy
	for l in accent_lights:
		if is_instance_valid(l):
			l.light_color = t.accent_color
			l.light_energy = clampf(t.accent_energy * 0.7, 0.4, 3.0)


# ----------------------------------------------------------------------------------------------
# Low level helpers
# ----------------------------------------------------------------------------------------------

func _mesh_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _mesh_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, top_radius: float = -1.0, segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _solid(body: StaticBody3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation = rot
	body.add_child(cs)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, want: Vector3) -> void:
	# Godot front faces are clockwise: flip when the geometric normal disagrees with 'want'.
	if (b - a).cross(c - a).dot(want) > 0.0:
		var tmp := b
		b = c
		c = tmp
	for p in [a, b, c]:
		st.set_normal(want)
		st.set_uv(_proj_uv(p, want))
		st.add_vertex(p)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, want: Vector3) -> void:
	_tri(st, a, b, c, want)
	_tri(st, a, c, d, want)


func _proj_uv(p: Vector3, n: Vector3) -> Vector2:
	if absf(n.z) > 0.5:
		return Vector2(p.x, -p.y) * 0.5
	if absf(n.y) > 0.5:
		return Vector2(p.x, p.z) * 0.5
	return Vector2(p.z, -p.y) * 0.5


func _arch_points(x0: float, x1: float, segs: int) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var xc := (x0 + x1) * 0.5
	var hw := (x1 - x0) * 0.5
	for k in range(segs + 1):
		var u := (float(k) / float(segs)) * 2.0 - 1.0
		pts.append(Vector2(xc + u * hw, SPRING_Y + sqrt(maxf(0.0, 1.0 - u * u)) * (CROWN_Y - SPRING_Y)))
	return pts


## Stone above a round arch opening (segment-local frame: x along the wall, z = thickness).
func _arch_lintel(parent: Node3D, x0: float, x1: float, t: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := _arch_points(x0, x1, 16)
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		_quad(st, Vector3(a.x, a.y, t), Vector3(b.x, b.y, t), Vector3(b.x, HEIGHT, t), Vector3(a.x, HEIGHT, t), Vector3(0, 0, 1))
		var tg := b - a
		var nrm := Vector3(tg.y, -tg.x, 0.0).normalized()
		_quad(st, Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), Vector3(b.x, b.y, t), Vector3(a.x, a.y, t), nrm)
	st.generate_tangents()
	st.set_material(wall_mat)
	var mi := MeshInstance3D.new()
	mi.name = "ArchLintel"
	mi.mesh = st.commit()
	parent.add_child(mi)


func _iron_arch(parent: Node3D, x0: float, x1: float, t: float) -> void:
	var pts := _arch_points(x0, x1, 14)
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var mid := (a + b) * 0.5
		var tg := b - a
		var nrm := Vector2(tg.y, -tg.x).normalized()
		_mesh_box(parent, Vector3(tg.length() + 0.05, 0.16, t + 0.1), Vector3(mid.x + nrm.x * 0.06, mid.y + nrm.y * 0.06, t * 0.5), trim_mat, Vector3(0, 0, atan2(tg.y, tg.x)))
	_mesh_box(parent, Vector3(0.18, SPRING_Y + 0.05, t + 0.1), Vector3(x0 + 0.04, (SPRING_Y + 0.05) * 0.5, t * 0.5), trim_mat)
	_mesh_box(parent, Vector3(0.18, SPRING_Y + 0.05, t + 0.1), Vector3(x1 - 0.04, (SPRING_Y + 0.05) * 0.5, t * 0.5), trim_mat)


# ----------------------------------------------------------------------------------------------
# Rooms (corridors, corners, T-junctions, chambers, alcoves are all build_room variants)
# ----------------------------------------------------------------------------------------------

## cells_x * cells_z cells; 'openings' = wall segments with an arched doorway, e.g. ["N0", "S0"].
func build_room(cells_x: int, cells_z: int, openings: Array, label: String = "Room", corner_pillars: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = label
	var w := cells_x * CELL
	var d := cells_z * CELL
	var body := StaticBody3D.new()
	body.name = "FloorCeilingBody"
	root.add_child(body)
	_mesh_box(root, Vector3(w, 0.4, d), Vector3(w * 0.5, -0.2, d * 0.5), floor_mat)
	_solid(body, Vector3(w, 0.4, d), Vector3(w * 0.5, -0.2, d * 0.5))
	_mesh_box(root, Vector3(w, 0.4, d), Vector3(w * 0.5, HEIGHT + 0.2, d * 0.5), wall_mat)
	_solid(body, Vector3(w, 0.4, d), Vector3(w * 0.5, HEIGHT + 0.2, d * 0.5))
	for i in range(cells_x):
		_wall_segment(root, "N", i, w, d, openings.has("N%d" % i))
		_wall_segment(root, "S", i, w, d, openings.has("S%d" % i))
	for i in range(cells_z):
		_wall_segment(root, "W", i, w, d, openings.has("W%d" % i))
		_wall_segment(root, "E", i, w, d, openings.has("E%d" % i))
	# Vaulted ceiling ribs.
	var span_x := w - 2.0 * WALL_T
	var span_z := d - 2.0 * WALL_T
	if cells_x == 1 and cells_z == 1:
		if openings.has("N0") or openings.has("S0"):
			_rib(root, Vector3(w * 0.5, 0.0, d * 0.5), span_x, 0.0)
		if openings.has("E0") or openings.has("W0"):
			_rib(root, Vector3(w * 0.5, 0.0, d * 0.5), span_z, PI * 0.5)
	else:
		for i in range(cells_z):
			_rib(root, Vector3(w * 0.5, 0.0, (i + 0.5) * CELL), span_x, 0.0)
		for i in range(cells_x):
			_rib(root, Vector3((i + 0.5) * CELL, 0.0, d * 0.5), span_z, PI * 0.5)
		# Ceiling vent slits (glow faintly in the zone accent colour).
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_mesh_box(root, Vector3(1.6, 0.05, 0.22), Vector3(w * 0.5 + sx * 1.2, HEIGHT - 0.03, d * 0.5 + sz * 1.2), accent_mat)
	if corner_pillars:
		for cx in [WALL_T, w - WALL_T]:
			for cz in [WALL_T, d - WALL_T]:
				_mesh_box(root, Vector3(0.55, HEIGHT, 0.55), Vector3(cx, HEIGHT * 0.5, cz), wall_mat, Vector3(0, PI * 0.25, 0))
	_add_water(root, w, d)
	return root


## Shallow water (group dg_water, NO collision: the player wades through) + turquoise caustic bounce light.
func _add_water(room: Node3D, w: float, d: float) -> void:
	var water := Node3D.new()
	water.name = "Water"
	water.add_to_group("dg_water")
	water.visible = false
	room.add_child(water)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, d)
	pm.material = water_mat
	mi.mesh = pm
	mi.position = Vector3(w * 0.5, WATER_Y, d * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.add_child(mi)
	var cells_x := int(round(w / CELL))
	var cells_z := int(round(d / CELL))
	for ix in range(cells_x):
		for iz in range(cells_z):
			if cells_x * cells_z > 1 and (ix + iz) % 2 == 1:
				continue
			var light := OmniLight3D.new()
			light.position = Vector3((ix + 0.5) * CELL, 0.55, (iz + 0.5) * CELL)
			light.omni_range = 6.5
			light.omni_attenuation = 1.4
			light.light_energy = 1.0
			light.shadow_enabled = false
			accent_lights.append(light)
			water.add_child(light)


func _wall_segment(room: Node3D, side: String, index: int, w: float, d: float, open: bool) -> void:
	var seg := Node3D.new()
	seg.name = "Wall_%s%d%s" % [side, index, "_open" if open else ""]
	match side:
		"N":
			seg.position = Vector3(index * CELL, 0.0, 0.0)
		"S":
			seg.position = Vector3(index * CELL + CELL, 0.0, d)
			seg.rotation.y = PI
		"W":
			seg.position = Vector3(0.0, 0.0, index * CELL + CELL)
			seg.rotation.y = PI * 0.5
		"E":
			seg.position = Vector3(w, 0.0, index * CELL)
			seg.rotation.y = -PI * 0.5
	room.add_child(seg)
	_fill_segment(seg, open)


## Segment-local frame: x runs 0..4 along the wall, z 0..0.4 is the wall thickness (+z = room side).
func _fill_segment(seg: Node3D, open: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	seg.add_child(body)
	var t := WALL_T
	if not open:
		_mesh_box(seg, Vector3(CELL, HEIGHT, t), Vector3(CELL * 0.5, HEIGHT * 0.5, t * 0.5), wall_mat)
		_solid(body, Vector3(CELL, HEIGHT, t), Vector3(CELL * 0.5, HEIGHT * 0.5, t * 0.5))
		# Plinth (baseboard) and chamfered ceiling coving.
		_mesh_box(seg, Vector3(CELL, 0.3, 0.1), Vector3(CELL * 0.5, 0.15, t + 0.05), floor_mat)
		_mesh_box(seg, Vector3(CELL, 0.4, 0.4), Vector3(CELL * 0.5, HEIGHT - 0.03, t), wall_mat, Vector3(PI * 0.25, 0, 0))
	else:
		var jw := (CELL - OPEN_W) * 0.5
		for xc in [jw * 0.5, CELL - jw * 0.5]:
			_mesh_box(seg, Vector3(jw, HEIGHT, t), Vector3(xc, HEIGHT * 0.5, t * 0.5), wall_mat)
			_solid(body, Vector3(jw, HEIGHT, t), Vector3(xc, HEIGHT * 0.5, t * 0.5))
			_mesh_box(seg, Vector3(jw, 0.3, 0.1), Vector3(xc, 0.15, t + 0.05), floor_mat)
		_arch_lintel(seg, jw, CELL - jw, t)
		_solid(body, Vector3(OPEN_W, HEIGHT - CROWN_Y, t), Vector3(CELL * 0.5, (HEIGHT + CROWN_Y) * 0.5, t * 0.5))
		_iron_arch(seg, jw, CELL - jw, t)
	# Upper wall trim band (iron/copper/steel depending on the zone).
	_mesh_box(seg, Vector3(CELL, 0.14, 0.1), Vector3(CELL * 0.5, 3.2, t + 0.05), trim_mat)


func _rib(room: Node3D, center: Vector3, span: float, yaw: float) -> void:
	var rib := Node3D.new()
	rib.name = "CeilingRib"
	rib.position = center
	rib.rotation.y = yaw
	room.add_child(rib)
	_mesh_box(rib, Vector3(span, 0.4, 0.4), Vector3(0, HEIGHT - 0.2, 0), wall_mat)
	_mesh_box(rib, Vector3(span, 0.06, 0.46), Vector3(0, HEIGHT - 0.43, 0), trim_mat)
	var half := span * 0.5 - 0.3
	_mesh_box(rib, Vector3(0.85, 0.28, 0.4), Vector3(-half, HEIGHT - 0.6, 0), wall_mat, Vector3(0, 0, PI * 0.25))
	_mesh_box(rib, Vector3(0.85, 0.28, 0.4), Vector3(half, HEIGHT - 0.6, 0), wall_mat, Vector3(0, 0, -PI * 0.25))


## Free-standing iron-framed stone arch (a 4 m bulkhead with a round doorway) for corridors.
func archway(label: String = "Archway") -> Node3D:
	var root := Node3D.new()
	root.name = label
	_fill_segment(root, true)
	return root


## Stone pillar: beveled base, shaft, capital. Placed by its floor centre.
func pillar(height: float = HEIGHT) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Pillar"
	_mesh_box(body, Vector3(0.9, 0.3, 0.9), Vector3(0, 0.15, 0), wall_mat)
	_mesh_box(body, Vector3(0.75, 0.3, 0.75), Vector3(0, 0.4, 0), wall_mat, Vector3(0, PI * 0.25, 0))
	_mesh_cyl(body, 0.33, height - 1.0, Vector3(0, 0.55 + (height - 1.0) * 0.5, 0), wall_mat, 0.3, 12)
	_mesh_box(body, Vector3(0.7, 0.25, 0.7), Vector3(0, height - 0.45, 0), wall_mat, Vector3(0, PI * 0.25, 0))
	_mesh_box(body, Vector3(0.95, 0.3, 0.95), Vector3(0, height - 0.15, 0), wall_mat)
	_mesh_box(body, Vector3(0.7, 0.07, 0.7), Vector3(0, 0.5, 0), trim_mat, Vector3(0, PI * 0.25, 0))
	# Cistern details (group dg_water): low mossy curb ring + drain grate at the pillar base.
	var curb := Node3D.new()
	curb.name = "CisternCurb"
	curb.add_to_group("dg_water")
	curb.visible = false
	body.add_child(curb)
	_mesh_box(curb, Vector3(1.35, 0.2, 1.35), Vector3(0, 0.1, 0), floor_mat)
	_mesh_box(curb, Vector3(1.15, 0.24, 1.15), Vector3(0, 0.12, 0), wall_mat, Vector3(0, PI * 0.25, 0))
	for i in range(3):
		var blob := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = accent_mat
		blob.mesh = sm
		blob.position = Vector3(_rng.randf_range(-0.55, 0.55), 0.22, _rng.randf_range(-0.55, 0.55))
		blob.scale = Vector3(1.0, 0.25, 0.8)
		curb.add_child(blob)
	for i in range(4):
		_mesh_box(curb, Vector3(0.04, 0.05, 0.5), Vector3(-0.75 + i * 0.1, 0.06, 0.95), trim_mat)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = height
	cs.shape = shape
	cs.position = Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	return body


# ----------------------------------------------------------------------------------------------
# Props (all procedural, all using the shared zone materials)
# ----------------------------------------------------------------------------------------------

## Wall sconce lantern. 'facing' = horizontal direction pointing into the room.
func lantern(parent: Node3D, pos: Vector3, facing: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Lantern"
	n.position = pos
	n.rotation.y = atan2(facing.x, facing.z)
	parent.add_child(n)
	_mesh_box(n, Vector3(0.06, 0.06, 0.3), Vector3(0, 0.13, 0.15), trim_mat)
	_mesh_box(n, Vector3(0.07, 0.4, 0.04), Vector3(0, 0.0, 0.02), trim_mat)
	_mesh_box(n, Vector3(0.17, 0.26, 0.17), Vector3(0, 0.0, 0.3), lantern_mat)
	_mesh_box(n, Vector3(0.25, 0.05, 0.25), Vector3(0, 0.15, 0.3), trim_mat)
	_mesh_box(n, Vector3(0.25, 0.05, 0.25), Vector3(0, -0.15, 0.3), trim_mat)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.0, 0.5)
	light.omni_range = 8.5
	light.omni_attenuation = 1.3
	light.light_energy = 1.5
	lantern_lights.append(light)
	n.add_child(light)
	return n


## Ceiling-hung lantern on a chain (casts real shadows when 'shadows' is true).
func hanging_lantern(parent: Node3D, pos: Vector3, shadows: bool = false) -> Node3D:
	var n := Node3D.new()
	n.name = "HangingLantern"
	n.position = pos
	parent.add_child(n)
	_mesh_cyl(n, 0.015, 0.8, Vector3(0, -0.4, 0), trim_mat, -1.0, 6)
	_mesh_box(n, Vector3(0.3, 0.06, 0.3), Vector3(0, -0.82, 0), trim_mat)
	_mesh_box(n, Vector3(0.22, 0.32, 0.22), Vector3(0, -1.0, 0), lantern_mat)
	_mesh_box(n, Vector3(0.3, 0.06, 0.3), Vector3(0, -1.19, 0), trim_mat)
	var light := OmniLight3D.new()
	light.position = Vector3(0, -1.0, 0)
	light.omni_range = 11.0
	light.omni_attenuation = 1.2
	light.light_energy = 1.5
	light.shadow_enabled = shadows
	lantern_lights.append(light)
	n.add_child(light)
	return n


## Glowing accent orb on a short pedestal.
func pedestal_orb(parent: Node3D, pos: Vector3) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "PedestalOrb"
	body.position = pos
	parent.add_child(body)
	_mesh_box(body, Vector3(0.8, 0.25, 0.8), Vector3(0, 0.125, 0), wall_mat)
	_mesh_box(body, Vector3(0.5, 0.7, 0.5), Vector3(0, 0.6, 0), wall_mat, Vector3(0, PI * 0.25, 0))
	_mesh_box(body, Vector3(0.7, 0.1, 0.7), Vector3(0, 1.0, 0), trim_mat, Vector3(0, PI * 0.25, 0))
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	sm.material = accent_mat
	orb.mesh = sm
	orb.position = Vector3(0, 1.3, 0)
	body.add_child(orb)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.4, 0)
	light.omni_range = 9.0
	light.light_energy = 1.2
	accent_lights.append(light)
	body.add_child(light)
	_solid(body, Vector3(0.8, 1.1, 0.8), Vector3(0, 0.55, 0))
	return body


## Flattened glowing moss cluster lying on a surface with the given normal (not straight down).
func moss_patch(parent: Node3D, pos: Vector3, normal: Vector3, radius: float = 0.6) -> Node3D:
	var n := Node3D.new()
	n.name = "MossPatch"
	n.position = pos
	n.basis = Basis(Quaternion(Vector3.UP, normal.normalized()))
	n.add_to_group("dg_moss")
	parent.add_child(n)
	for i in range(6):
		var r := radius * _rng.randf_range(0.3, 0.65)
		var blob := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		sm.material = accent_mat
		blob.mesh = sm
		blob.position = Vector3(_rng.randf_range(-radius, radius) * 0.7, 0.0, _rng.randf_range(-radius, radius) * 0.7)
		blob.scale = Vector3(1.0, 0.16, _rng.randf_range(0.7, 1.0))
		n.add_child(blob)
	for i in range(4):
		var bulb := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.04
		bm.height = 0.08
		bm.radial_segments = 8
		bm.rings = 4
		bm.material = accent_mat
		bulb.mesh = bm
		bulb.position = Vector3(_rng.randf_range(-radius, radius) * 0.6, 0.06, _rng.randf_range(-radius, radius) * 0.6)
		n.add_child(bulb)
	if radius >= 0.5:
		var light := OmniLight3D.new()
		light.position = Vector3(0, 0.35, 0)
		light.omni_range = 4.5
		light.light_energy = 0.9
		accent_lights.append(light)
		n.add_child(light)
	return n


func hanging_vines(parent: Node3D, pos: Vector3, count: int = 6, spread: float = 0.5) -> Node3D:
	var n := Node3D.new()
	n.name = "HangingVines"
	n.position = pos
	n.add_to_group("dg_moss")
	parent.add_child(n)
	for i in range(count):
		var length := _rng.randf_range(0.6, 1.6)
		var x := _rng.randf_range(-spread, spread)
		var z := _rng.randf_range(-spread, spread)
		_mesh_cyl(n, 0.02, length, Vector3(x, -length * 0.5, z), accent_mat, 0.012, 6)
		var tip := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = accent_mat
		tip.mesh = sm
		tip.position = Vector3(x, -length, z)
		n.add_child(tip)
	return n


## Overhead pipe with flanges and glowing ember bands (foundry) between points a and b.
func pipe(parent: Node3D, a: Vector3, b: Vector3, radius: float = 0.13) -> Node3D:
	var n := Node3D.new()
	n.name = "Pipe"
	n.add_to_group("dg_pipes")
	parent.add_child(n)
	var dir := (b - a)
	var length := dir.length()
	var dn := dir.normalized()
	var basis := Basis(Quaternion(Vector3.UP, dn))
	var main := _mesh_cyl(n, radius, length, (a + b) * 0.5, trim_mat, -1.0, 14)
	main.basis = basis
	var s := 0.5
	while s < length - 0.3:
		var fl := _mesh_cyl(n, radius * 1.4, 0.1, a + dn * s, trim_mat, -1.0, 14)
		fl.basis = basis
		var band := _mesh_cyl(n, radius * 1.1, 0.07, a + dn * (s + 0.5), accent_mat, -1.0, 14)
		band.basis = basis
		s += 1.0
	return n


## Vertical cryo containment tube: steel caps, glass, glowing coolant core.
func cryo_tube(parent: Node3D, pos: Vector3) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "CryoTube"
	body.position = pos
	body.add_to_group("dg_tubes")
	parent.add_child(body)
	_mesh_cyl(body, 0.46, 0.2, Vector3(0, 0.1, 0), trim_mat)
	_mesh_cyl(body, 0.46, 0.2, Vector3(0, 2.7, 0), trim_mat)
	_mesh_cyl(body, 0.36, 2.5, Vector3(0, 1.45, 0), glass_mat)
	_mesh_cyl(body, 0.17, 2.3, Vector3(0, 1.45, 0), accent_mat, -1.0, 12)
	for y in [0.6, 1.45, 2.3]:
		_mesh_cyl(body, 0.4, 0.05, Vector3(0, y, 0), trim_mat)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.6, 0.0)
	light.omni_range = 5.0
	light.light_energy = 1.0
	accent_lights.append(light)
	body.add_child(light)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.46
	shape.height = 2.8
	cs.shape = shape
	cs.position = Vector3(0, 1.4, 0)
	body.add_child(cs)
	return body


func crate(parent: Node3D, pos: Vector3, size: float = 0.8, yaw: float = 0.0) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "Crate"
	body.position = pos + Vector3(0, size * 0.5, 0)
	body.rotation.y = yaw
	parent.add_child(body)
	_mesh_box(body, Vector3(size, size, size), Vector3.ZERO, prop_mat)
	for y in [-0.3, 0.3]:
		_mesh_box(body, Vector3(size + 0.03, 0.07 * size / 0.8, size + 0.03), Vector3(0, y * size / 0.8, 0), trim_mat)
	_solid(body, Vector3(size, size, size), Vector3.ZERO)
	return body


func floor_grate(parent: Node3D, pos: Vector3, size: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "FloorGrate"
	n.position = pos
	parent.add_child(n)
	_mesh_box(n, Vector3(size, 0.03, size), Vector3(0, 0.012, 0), vent_mat)
	for i in range(7):
		var x := (float(i) / 6.0 - 0.5) * (size - 0.1)
		_mesh_box(n, Vector3(0.04, 0.05, size), Vector3(x, 0.03, 0), trim_mat)
	_mesh_box(n, Vector3(size + 0.1, 0.05, 0.06), Vector3(0, 0.03, size * 0.5), trim_mat)
	_mesh_box(n, Vector3(size + 0.1, 0.05, 0.06), Vector3(0, 0.03, -size * 0.5), trim_mat)
	return n



# ==============================================================================================
# Zone architecture helpers (used by zone_greenhouse / zone_foundry / zone_cryo / zone_cistern)
# Each zone owns ONE kit instance, so every zone has its own independent material set.
# Cell frame: x 0..4 east, z 0..4 south, y up. Side index: 0 = N, 1 = E, 2 = S, 3 = W.
# Edge types: 0 wall, 1 doorway, 2 fully open, 3 doorway with the shortcut gate.
# ==============================================================================================

var vine_mat: StandardMaterial3D
var leaf_mat: StandardMaterial3D
var soil_mat: StandardMaterial3D
var ice_mat: Material
var hazard_mat: StandardMaterial3D
var steel_dark_mat: StandardMaterial3D
var fall_mat: StandardMaterial3D


func _make_extra_materials() -> void:
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vine_mat = StandardMaterial3D.new()
	vine_mat.albedo_color = Color(0.1, 0.2, 0.07)
	vine_mat.roughness = 0.9
	leaf_mat = StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.1, 0.3, 0.09)
	leaf_mat.roughness = 0.85
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	soil_mat = StandardMaterial3D.new()
	soil_mat.albedo_color = Color(0.1, 0.065, 0.04)
	soil_mat.roughness = 1.0
	hazard_mat = StandardMaterial3D.new()
	hazard_mat.albedo_color = Color(0.88, 0.66, 0.05)
	hazard_mat.roughness = 0.7
	steel_dark_mat = StandardMaterial3D.new()
	steel_dark_mat.albedo_color = Color(0.2, 0.2, 0.22)
	steel_dark_mat.metallic = 0.3
	steel_dark_mat.roughness = 0.6
	fall_mat = StandardMaterial3D.new()
	fall_mat.albedo_color = Color(0.35, 0.9, 0.9, 0.5)
	fall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fall_mat.emission_enabled = true
	fall_mat.emission = Color(0.1, 0.75, 0.75)
	fall_mat.emission_energy_multiplier = 1.2
	fall_mat.roughness = 0.1


## Copies the PBR texture set of another material (used to give a zone a different wall/floor stone).
func retexture(target: StandardMaterial3D, source: StandardMaterial3D, uv_scale: Vector3) -> void:
	target.albedo_texture = source.albedo_texture
	target.normal_texture = source.normal_texture
	target.roughness_texture = source.roughness_texture
	target.uv1_scale = uv_scale


func seg_node(parent: Node3D, side: int) -> Node3D:
	var seg := Node3D.new()
	seg.name = "Side%d" % side
	match side:
		1:
			seg.position = Vector3(CELL, 0.0, 0.0)
			seg.rotation.y = -PI * 0.5
		2:
			seg.position = Vector3(CELL, 0.0, CELL)
			seg.rotation.y = PI
		3:
			seg.position = Vector3(0.0, 0.0, CELL)
			seg.rotation.y = PI * 0.5
	parent.add_child(seg)
	return seg


## Frame whose local x runs across the corridor and local z along it (axis along world z or x).
func axis_frame(parent: Node3D, along_z: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "AxisFrame"
	if not along_z:
		n.position = Vector3(0, 0, CELL)
		n.rotation.y = PI * 0.5
	parent.add_child(n)
	return n


## x range of a wall-side decoration so it does not block a doorway of the perpendicular neighbour side.
func side_span(e: Array, s: int) -> Vector2:
	var x0 := 0.9 if int(e[(s + 3) % 4]) != 0 else 0.0
	var x1 := CELL - 0.9 if int(e[(s + 1) % 4]) != 0 else CELL
	return Vector2(x0, x1)


func wall_panel(seg: Node3D, h: float, mat: Material, y0: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	seg.add_child(body)
	var size := Vector3(CELL, h - y0, WALL_T)
	var pos := Vector3(CELL * 0.5, (h + y0) * 0.5, WALL_T * 0.5)
	_mesh_box(seg, size, pos, mat)
	_solid(body, size, pos)


## Doorway wall segment. style: "round" (stone arch), "flat" (heavy rectangular steel frame), "octa" (chamfered sci-fi frame).
func door_panel(seg: Node3D, h: float, mat: Material, y0: float = 0.0, style: String = "round") -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	seg.add_child(body)
	var t := WALL_T
	var jw := (CELL - OPEN_W) * 0.5
	for xc in [jw * 0.5, CELL - jw * 0.5]:
		var size := Vector3(jw, h - y0, t)
		var pos := Vector3(xc, (h + y0) * 0.5, t * 0.5)
		_mesh_box(seg, size, pos, mat)
		_solid(body, size, pos)
	match style:
		"flat":
			var top := 3.0
			var ls := Vector3(OPEN_W, h - top, t)
			var lp := Vector3(CELL * 0.5, (h + top) * 0.5, t * 0.5)
			_mesh_box(seg, ls, lp, mat)
			_solid(body, ls, lp)
			_mesh_box(seg, Vector3(OPEN_W + 0.3, 0.22, t + 0.14), Vector3(CELL * 0.5, top - 0.05, t * 0.5), steel_dark_mat)
			for x in [jw - 0.06, CELL - jw + 0.06]:
				_mesh_box(seg, Vector3(0.2, top, t + 0.14), Vector3(x, top * 0.5, t * 0.5), steel_dark_mat)
		"octa":
			var top := 2.6
			var ls := Vector3(OPEN_W, h - top, t)
			var lp := Vector3(CELL * 0.5, (h + top) * 0.5, t * 0.5)
			_mesh_box(seg, ls, lp, mat)
			_solid(body, ls, lp)
			for x in [jw + 0.05, CELL - jw - 0.05]:
				_mesh_box(seg, Vector3(0.62, 0.62, t), Vector3(x, top - 0.05, t * 0.5), mat, Vector3(0, 0, PI * 0.25))
				_mesh_box(seg, Vector3(0.7, 0.1, t + 0.1), Vector3(x, top - 0.12, t * 0.5), trim_mat, Vector3(0, 0, PI * 0.25))
			_mesh_box(seg, Vector3(OPEN_W - 0.5, 0.1, t + 0.1), Vector3(CELL * 0.5, top + 0.02, t * 0.5), trim_mat)
			for x in [jw - 0.04, CELL - jw + 0.04]:
				_mesh_box(seg, Vector3(0.1, top - 0.35, t + 0.1), Vector3(x, (top - 0.35) * 0.5, t * 0.5), trim_mat)
			_mesh_box(seg, Vector3(OPEN_W - 0.7, 0.05, 0.06), Vector3(CELL * 0.5, top - 0.1, t * 0.5), accent_mat)
		_:
			arch_lintel(seg, jw, CELL - jw, t, h, mat)
			_solid(body, Vector3(OPEN_W, h - CROWN_Y, t), Vector3(CELL * 0.5, (h + CROWN_Y) * 0.5, t * 0.5))
			_iron_arch(seg, jw, CELL - jw, t)


func arch_lintel(parent: Node3D, x0: float, x1: float, t: float, top: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := _arch_points(x0, x1, 16)
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		_quad(st, Vector3(a.x, a.y, t), Vector3(b.x, b.y, t), Vector3(b.x, top, t), Vector3(a.x, top, t), Vector3(0, 0, 1))
		var tg := b - a
		var nrm := Vector3(tg.y, -tg.x, 0.0).normalized()
		_quad(st, Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), Vector3(b.x, b.y, t), Vector3(a.x, a.y, t), nrm)
	st.generate_tangents()
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.name = "ArchLintel"
	mi.mesh = st.commit()
	parent.add_child(mi)


## Extrudes a cross-section polyline (x = across, y = height) along local z.
func vault_surface(parent: Node3D, pts: Array[Vector2], length: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var tg := b - a
		var nrm := Vector3(tg.y, -tg.x, 0.0).normalized()
		_quad(st, Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), Vector3(b.x, b.y, length), Vector3(a.x, a.y, length), nrm)
	st.generate_tangents()
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.name = "VaultSurface"
	mi.mesh = st.commit()
	parent.add_child(mi)
	return mi


## Fills the end of a vault (between base_y and the arch polyline) at local z = v.
func gable(parent: Node3D, pts: Array[Vector2], v: float, face_z: float, base_y: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		_quad(st, Vector3(a.x, base_y, v), Vector3(b.x, base_y, v), Vector3(b.x, b.y, v), Vector3(a.x, a.y, v), Vector3(0, 0, face_z))
	st.generate_tangents()
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.name = "Gable"
	mi.mesh = st.commit()
	parent.add_child(mi)


## Square beam from a to b.
func beam(parent: Node3D, a: Vector3, b: Vector3, th: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return null
	var mi := _mesh_box(parent, Vector3(th, th, length), (a + b) * 0.5, mat)
	var up := Vector3.UP
	if absf(d.normalized().y) > 0.99:
		up = Vector3.RIGHT
	mi.basis = Basis.looking_at(d.normalized(), up)
	return mi


## Round limb / cone from a (radius) to b (top_radius).
func limb(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material, segs: int = 6, top_radius: float = -1.0) -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return null
	var mi := _mesh_cyl(parent, radius, length, (a + b) * 0.5, mat, top_radius, segs)
	var dn := d / length
	if dn.y > 0.999:
		mi.basis = Basis()
	elif dn.y < -0.999:
		mi.basis = Basis(Vector3.RIGHT, PI)
	else:
		mi.basis = Basis(Quaternion(Vector3.UP, dn))
	return mi


## Walkable ramp collision from a to b (parent frame), 'width' across.
func ramp(body: StaticBody3D, a: Vector3, b: Vector3, width: float, thick: float = 0.2) -> void:
	var d := b - a
	var length := d.length()
	var zdir := d / length
	var xdir := Vector3.UP.cross(zdir).normalized()
	var ydir := zdir.cross(xdir).normalized()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, thick, length)
	cs.shape = bs
	cs.transform = Transform3D(Basis(xdir, ydir, zdir), (a + b) * 0.5 - ydir * thick * 0.5)
	body.add_child(cs)


func mound(parent: Node3D, pos: Vector3, r: float, mat: Material, flat: float = 0.55) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = Vector3(1.0, flat, 1.0)
	parent.add_child(mi)
	return mi


func accent_light(parent: Node3D, pos: Vector3, range_m: float = 6.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.omni_range = range_m
	light.omni_attenuation = 1.3
	light.light_energy = 1.0
	accent_lights.append(light)
	parent.add_child(light)
	return light


# ----------------------------------------------------------------------------------------------
# Detail-pass materials (glass, ice, grating, displays, LEDs, plants). Every kit (= every zone) owns its own copies.
# ----------------------------------------------------------------------------------------------

var gh_glass_mat: ShaderMaterial
var pod_glass_mat: ShaderMaterial
var frost_mat: StandardMaterial3D
var grate_mat: ShaderMaterial
var screen_cyan_mat: ShaderMaterial
var screen_amber_mat: ShaderMaterial
var screen_green_mat: ShaderMaterial
var led_green_mat: StandardMaterial3D
var led_cyan_mat: StandardMaterial3D
var led_amber_mat: StandardMaterial3D
var led_red_mat: StandardMaterial3D
var copper_mat: StandardMaterial3D
var brass_mat: StandardMaterial3D
var humus_mat: StandardMaterial3D
var pebble_mat: StandardMaterial3D
var root_mat: StandardMaterial3D
var pot_mat: StandardMaterial3D
var leaf_mats: Array[StandardMaterial3D] = []
var blossom_mats: Array[StandardMaterial3D] = []
var moss_soft_mat: StandardMaterial3D
var coping_mat: StandardMaterial3D
var fluid_mat: StandardMaterial3D
var rubber_mat: StandardMaterial3D


func _glass(tint: Color, base_a: float, edge_a: float, power: float, rough: float, wear: float, wear_scale: float, em: float, inner: Color = Color(0.2, 0.6, 1.0), inner_glow: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS_SHADER
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("base_alpha", base_a)
	m.set_shader_parameter("edge_alpha", edge_a)
	m.set_shader_parameter("fresnel_power", power)
	m.set_shader_parameter("roughness_base", rough)
	m.set_shader_parameter("wear_amount", wear)
	m.set_shader_parameter("wear_scale", wear_scale)
	m.set_shader_parameter("emission_edge", em)
	m.set_shader_parameter("inner_tint", inner)
	m.set_shader_parameter("inner_glow", inner_glow)
	return m


func _screen(col: Color, seed_v: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SCREEN_SHADER
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("energy", 1.6)
	return m


func _led(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	m.roughness = 0.4
	return m


func _flat(col: Color, rough: float = 0.9, metal: float = 0.0, two_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_detail_materials() -> void:
	gh_glass_mat = _glass(Color(0.4, 0.86, 0.58), 0.3, 0.74, 2.6, 0.06, 0.55, 1.6, 0.22)
	pod_glass_mat = _glass(Color(0.62, 0.9, 1.0), 0.3, 0.7, 2.3, 0.05, 0.08, 2.0, 0.4)
	ice_mat = _glass(Color(0.6, 0.86, 1.0), 0.62, 0.93, 2.0, 0.05, 0.3, 3.0, 0.5, Color(0.15, 0.62, 1.0), 0.6)
	frost_mat = _flat(Color(0.86, 0.94, 1.0), 0.8)
	grate_mat = ShaderMaterial.new()
	grate_mat.shader = GRATE_SHADER
	screen_cyan_mat = _screen(Color(0.2, 0.9, 1.0), 0.1)
	screen_amber_mat = _screen(Color(1.0, 0.65, 0.18), 0.45)
	screen_green_mat = _screen(Color(0.3, 1.0, 0.5), 0.8)
	led_green_mat = _led(Color(0.2, 1.0, 0.35))
	led_cyan_mat = _led(Color(0.2, 0.9, 1.0))
	led_amber_mat = _led(Color(1.0, 0.65, 0.12))
	led_red_mat = _led(Color(1.0, 0.15, 0.1))
	copper_mat = _flat(Color(0.72, 0.4, 0.22), 0.45, 0.5)
	brass_mat = _flat(Color(0.75, 0.6, 0.25), 0.4, 0.5)
	humus_mat = _flat(Color(0.05, 0.035, 0.025), 1.0)
	pebble_mat = _flat(Color(0.42, 0.42, 0.38), 0.85)
	root_mat = _flat(Color(0.22, 0.14, 0.08), 0.95)
	pot_mat = _flat(Color(0.55, 0.28, 0.17), 0.9)
	moss_soft_mat = _flat(Color(0.12, 0.32, 0.1), 1.0)
	coping_mat = _flat(Color(0.5, 0.52, 0.48), 0.8)
	rubber_mat = _flat(Color(0.05, 0.05, 0.055), 0.8)
	fluid_mat = StandardMaterial3D.new()
	fluid_mat.albedo_color = Color(0.25, 0.7, 1.0, 0.2)
	fluid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fluid_mat.emission_enabled = true
	fluid_mat.emission = Color(0.1, 0.5, 0.95)
	fluid_mat.emission_energy_multiplier = 0.9
	fluid_mat.roughness = 0.2
	fluid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	leaf_mats.clear()
	for c in [Color(0.08, 0.36, 0.14), Color(0.16, 0.42, 0.1), Color(0.2, 0.3, 0.07)]:
		leaf_mats.append(_flat(c, 0.7, 0.0, true))
	blossom_mats.clear()
	for c in [Color(1.0, 0.55, 0.75), Color(1.0, 0.95, 0.7), Color(0.95, 0.5, 0.2)]:
		var bm := _flat(c, 0.5)
		bm.emission_enabled = true
		bm.emission = c
		bm.emission_energy_multiplier = 0.6
		blossom_mats.append(bm)
