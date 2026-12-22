extends Node3D
## Connected 4-zone dungeon labyrinth (4 m grid). Every zone has its own architecture builder AND its own
## material set (one ModularDungeonKit per zone):
##   Zone 1 Gewächshaus (start wing) -> Zone 2 Gießerei -> Zone 3 Kryo-Labor -> Zone 4 Zisterne -> shortcut gate [E] -> start.
## [1]-[4] / Numpad: teleport to a zone entrance   [M] map   [F] flashlight   [E] shortcut gate   [V] first person

const ThemeScript := preload("res://scripts/dungeon/zone_theme.gd")
const KitScript := preload("res://scripts/dungeon/modular_kit.gd")
const GreenhouseScript := preload("res://scripts/dungeon/zone_greenhouse.gd")
const FoundryScript := preload("res://scripts/dungeon/zone_foundry.gd")
const CryoScript := preload("res://scripts/dungeon/zone_cryo.gd")
const CisternScript := preload("res://scripts/dungeon/zone_cistern.gd")
const MinimapScript := preload("res://scripts/dungeon/dungeon_minimap.gd")

const HUD_TEXT := "[1] Gewächshaus  [2] Gießerei  [3] Kryo-Labor  [4] Zisterne  |  [F] Taschenlampe  |  [V] Ego-Sicht  |  [ESC] Menü  |  [M] Karte  |  [E] Tür"
const ZONE_IDS := ["greenhouse", "foundry", "cryo", "cistern"]
const C := 4.0
const PropLib := preload("res://scripts/dungeon/prop_lib.gd")
# zone -> [spawn position, facing direction]
const SPAWNS := {
	"greenhouse": [Vector3(8, 0.9, 66), Vector3(0, 0, -1)],
	"foundry": [Vector3(30, 0.9, 38), Vector3(0, 0, -1)],
	"cryo": [Vector3(58, 0.9, 14), Vector3(1, 0, 0)],
	"cistern": [Vector3(94, 1.2, 42), Vector3(0, 0, 1)],
}
# Foundry casting furnaces (centre of each 2x2 hall).
const FURNACES := [Vector3(40, 0, 24), Vector3(52, 0, 32)]

var kits: Dictionary = {}
var themes: Dictionary = {}
var builders: Dictionary = {}
var cells: Dictionary = {}
var environment: Environment
var flashlight: SpotLight3D
var current_zone := "greenhouse"
var gates: Array = []
var gate_open := false
var _dungeon: Node3D
var _zone_label: Label
var _prompt: Label
var _minimap: Control


func _ready() -> void:
	builders = {"greenhouse": GreenhouseScript, "foundry": FoundryScript, "cryo": CryoScript, "cistern": CisternScript}
	for z in ZONE_IDS:
		var kit := KitScript.new()
		var theme := ThemeScript.create_preset(z)
		kit.apply_theme(theme)
		kits[z] = kit
		themes[z] = theme
	_retexture()
	_dungeon = Node3D.new()
	_dungeon.name = "Dungeon"
	add_child(_dungeon)
	_define_layout()
	_build_cells()
	_build_specials()
	_optimize(_dungeon)
	_setup_environment()
	_setup_flashlight()
	_setup_hud()
	teleport_to_zone("greenhouse")


# ----------------------------------------------------------------------------------------------
# Layout (grid cells of 4 m). Edge types: 0 wall, 1 doorway, 2 open, 3 shortcut gate.
# ----------------------------------------------------------------------------------------------

func _cell(x: int, z: int, zone: String, kind: String = "") -> Vector2i:
	var p := Vector2i(x, z)
	if not cells.has(p):
		cells[p] = {"zone": zone, "kind": kind, "i": x, "j": z, "edges": [0, 0, 0, 0], "nz": ["", "", "", ""], "nk": ["", "", "", ""], "feat": [], "hx": 0, "hy": 0}
	elif kind != "":
		cells[p]["kind"] = kind
	return p


func _kind(x: int, z: int, kind: String) -> void:
	cells[Vector2i(x, z)]["kind"] = kind


func _feat(x: int, z: int, name: String) -> void:
	(cells[Vector2i(x, z)]["feat"] as Array).append(name)


func _link(a: Vector2i, b: Vector2i, force: int = -1) -> void:
	var d := b - a
	var idx := -1
	if d == Vector2i(0, -1):
		idx = 0
	elif d == Vector2i(1, 0):
		idx = 1
	elif d == Vector2i(0, 1):
		idx = 2
	elif d == Vector2i(-1, 0):
		idx = 3
	if idx < 0 or not cells.has(a) or not cells.has(b):
		push_error("bad link %s -> %s" % [a, b])
		return
	var ca: Dictionary = cells[a]
	var cb: Dictionary = cells[b]
	var t := force
	if t < 0:
		t = 1 if (ca["zone"] != cb["zone"] or ca["kind"] != cb["kind"]) else 2
	ca["edges"][idx] = t
	cb["edges"][(idx + 2) % 4] = t


func _door(a: Vector2i, b: Vector2i) -> void:
	_link(a, b, 1)


## Corridor DSL: start cell + moves like "U2 R3 D1 L1" (U = north / -z, D = south, R = east, L = west).
func _walk(zone: String, kind: String, start: Vector2i, moves: String) -> void:
	_cell(start.x, start.y, zone, kind)
	var cur := start
	for tok in moves.split(" ", false):
		var dir := Vector2i.ZERO
		match String(tok).substr(0, 1):
			"U":
				dir = Vector2i(0, -1)
			"D":
				dir = Vector2i(0, 1)
			"R":
				dir = Vector2i(1, 0)
			"L":
				dir = Vector2i(-1, 0)
		var n := int(String(tok).substr(1))
		for k in range(n):
			var nxt := cur + dir
			_cell(nxt.x, nxt.y, zone, kind)
			_link(cur, nxt)
			cur = nxt


## Fully open rectangular room of one kind.
func _room(zone: String, kind: String, x0: int, z0: int, w: int, d: int) -> void:
	for x in range(x0, x0 + w):
		for z in range(z0, z0 + d):
			_cell(x, z, zone, kind)
	for x in range(x0, x0 + w):
		for z in range(z0, z0 + d):
			if x + 1 < x0 + w:
				_link(Vector2i(x, z), Vector2i(x + 1, z), 2)
			if z + 1 < z0 + d:
				_link(Vector2i(x, z), Vector2i(x, z + 1), 2)


func _gate(a: Vector2i, b: Vector2i, label: String) -> void:
	_link(a, b, 3)
	var pos := Vector3((float(a.x + b.x) * 0.5 + 0.5) * C, 0.0, (float(a.y + b.y) * 0.5 + 0.5) * C)
	gates.append({"a": a, "b": b, "pos": pos, "along_x": a.y == b.y, "open": false, "label": label, "node": null, "light": null})


func _define_layout() -> void:
	# ---- Zone 1: Gewächshaus-Trakt (start wing, south-west): start room, winding main path, a loop, dead-end alcoves.
	_room("greenhouse", "", 1, 16, 2, 2)
	_walk("greenhouse", "", Vector2i(2, 16), "U2 R2 U1 R2 U2 R1 U1")
	_walk("greenhouse", "", Vector2i(4, 14), "D2")
	_walk("greenhouse", "", Vector2i(2, 14), "L2 U2 R3 D1 R1")
	_walk("greenhouse", "", Vector2i(2, 12), "U2")
	_walk("greenhouse", "", Vector2i(3, 12), "U1")
	_walk("greenhouse", "", Vector2i(6, 13), "D3 R2")
	_walk("greenhouse", "", Vector2i(6, 16), "D1")
	_door(Vector2i(4, 14), Vector2i(4, 13))
	_door(Vector2i(6, 12), Vector2i(6, 11))
	_door(Vector2i(6, 14), Vector2i(6, 15))
	_door(Vector2i(2, 14), Vector2i(2, 15))
	# ---- Zone 2: Alte Gießerei (north-west/centre): entry corridor, two casting halls (furnace in the middle), workshop bays,
	# dead-end furnace alcoves, a loop around the west side.
	_walk("foundry", "", Vector2i(7, 9), "U1 R1 U1 R1")
	_link(Vector2i(7, 10), Vector2i(7, 9))
	_room("foundry", "H", 9, 5, 2, 2)
	_link(Vector2i(9, 7), Vector2i(9, 6))
	_walk("foundry", "", Vector2i(8, 7), "L1 U2 R1")
	_link(Vector2i(8, 5), Vector2i(9, 5))
	_walk("foundry", "w", Vector2i(7, 5), "U2")
	_kind(7, 3, "a")
	_walk("foundry", "", Vector2i(10, 5), "U2 R3")
	_walk("foundry", "w", Vector2i(10, 3), "U2")
	_kind(10, 1, "a")
	_walk("foundry", "w", Vector2i(12, 3), "U1")
	_kind(12, 2, "a")
	_room("foundry", "H", 12, 7, 2, 2)
	_walk("foundry", "", Vector2i(10, 6), "R2 D1")
	_walk("foundry", "w", Vector2i(13, 8), "D1")
	_walk("foundry", "a", Vector2i(13, 7), "R1")
	# ---- Zone 3: Kryo-Labor (north-east): winding corridor, lab hall with stasis pods, loop, dead-end cabinets.
	_walk("cryo", "", Vector2i(14, 3), "R2 D2 R2 U2 R3")
	_link(Vector2i(13, 3), Vector2i(14, 3), 1)
	_room("cryo", "L", 22, 2, 3, 2)
	_link(Vector2i(21, 3), Vector2i(22, 3))
	_walk("cryo", "", Vector2i(24, 3), "R1 D3 L2 D3")
	_walk("cryo", "", Vector2i(18, 5), "D3 R3 U2 R2")
	_walk("cryo", "", Vector2i(16, 5), "D2")
	_walk("cryo", "", Vector2i(20, 3), "U2")
	_walk("cryo", "", Vector2i(25, 3), "U2")
	# ---- Zone 4: Versunkene Zisterne (south-east): entry causeway, plaza, great basin hall with cross-shaped footbridges and a
	# stepped island, colonnade corridors, a second basin hall with island bridge, south gallery loop, alcoves, shortcut corridors.
	_room("cistern", "T", 16, 10, 7, 7)
	for x in range(17, 22):
		for z in range(11, 16):
			_kind(x, z, "S")
	for x in [17, 18, 20, 21]:
		_kind(x, 13, "E")
	_kind(19, 13, "I")
	for z in [11, 12, 14, 15]:
		_kind(19, z, "N")
	_feat(18, 12, "nw")
	_feat(20, 12, "nw")
	_feat(18, 14, "nw")
	_feat(20, 14, "nw")
	_cell(23, 10, "cistern", "s")
	_link(Vector2i(23, 9), Vector2i(23, 10))
	_room("cistern", "T", 23, 11, 1, 5)
	_link(Vector2i(23, 10), Vector2i(23, 11), 1)
	_link(Vector2i(22, 10), Vector2i(23, 10), 1)
	for z in range(11, 16):
		_link(Vector2i(22, z), Vector2i(23, z), 2)
	_walk("cistern", "T", Vector2i(16, 13), "L3")
	_room("cistern", "T", 9, 13, 5, 5)
	for x in range(10, 13):
		for z in range(14, 17):
			_kind(x, z, "S")
	_kind(11, 14, "N")
	_kind(11, 15, "I")
	_kind(11, 16, "N")
	_walk("cistern", "s", Vector2i(13, 13), "U3")
	_walk("cistern", "T", Vector2i(13, 17), "D1 R10 U3")
	_walk("cistern", "T", Vector2i(17, 18), "U1")
	_walk("cistern", "T", Vector2i(20, 18), "U1")
	_walk("cistern", "T", Vector2i(21, 18), "D1")
	_walk("cistern", "T", Vector2i(16, 16), "D2")
	_walk("cistern", "T", Vector2i(17, 10), "U1")
	_walk("cistern", "T", Vector2i(21, 10), "U1")
	_walk("cistern", "T", Vector2i(11, 13), "U2")
	# ---- Shortcut gates [E]: cistern -> start wing (A) and cistern -> foundry stub (B).
	_gate(Vector2i(8, 16), Vector2i(9, 16), "A")
	_gate(Vector2i(13, 9), Vector2i(13, 10), "B")
	# Neighbour info (zones + kinds) for stairs, ramps and transitions.
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for k in cells.keys():
		var c: Dictionary = cells[k]
		for s in range(4):
			var q: Vector2i = k + dirs[s]
			if int(c["edges"][s]) != 0 and cells.has(q):
				c["nz"][s] = cells[q]["zone"]
				c["nk"][s] = cells[q]["kind"]


func _retexture() -> void:
	# Cryo: brushed steel walls instead of stone. Cistern: warm sandstone walls (tinted Bricks108A) with paving floor.
	var cryo: KitScript = kits["cryo"]
	cryo.retexture(cryo.wall_mat, cryo.trim_mat, Vector3(0.6, 0.6, 0.6))
	cryo.trim_mat.albedo_texture = null
	cryo.wall_mat.albedo_texture = null
	cryo.wall_mat.metallic = 0.45
	cryo.wall_mat.roughness = 0.5
	cryo.retexture(cryo.floor_mat, cryo.trim_mat, Vector3(0.7, 0.7, 0.7))
	cryo.floor_mat.albedo_texture = null
	cryo.floor_mat.metallic = 0.5
	cryo.floor_mat.roughness = 0.45
	var cistern: KitScript = kits["cistern"]
	cistern.retexture(cistern.trim_mat, cistern.floor_mat, Vector3(0.9, 0.9, 0.45))
	cistern.trim_mat.albedo_color = Color(0.85, 0.74, 0.52)
	cistern.trim_mat.metallic = 0.0
	cistern.trim_mat.roughness = 0.75
	cistern.coping_mat.albedo_color = Color(0.8, 0.68, 0.46)
	var foundry: KitScript = kits["foundry"]
	foundry.retexture(foundry.floor_mat, foundry.trim_mat, Vector3(0.8, 0.8, 0.8))
	foundry.floor_mat.albedo_texture = null


func _build_cells() -> void:
	for k in cells.keys():
		var c: Dictionary = cells[k]
		var r := Node3D.new()
		r.name = "Cell_%d_%d_%s" % [c["i"], c["j"], c["zone"]]
		r.position = Vector3(float(c["i"]) * C, 0.0, float(c["j"]) * C)
		_dungeon.add_child(r)
		(builders[c["zone"]] as GDScript).call("build_cell", kits[c["zone"]], r, c)
		PropLib.merge_cell(r)


func _build_specials() -> void:
	for fp in FURNACES:
		FoundryScript.machine(kits["foundry"], _dungeon, fp)
	# Shortcut gates between zones.
	var kit: KitScript = kits["foundry"]
	for g in gates:
		var gb := StaticBody3D.new()
		gb.name = "ShortcutGate" + String(g["label"])
		var pos: Vector3 = g["pos"]
		gb.position = pos
		if not bool(g["along_x"]):
			gb.rotation.y = PI * 0.5
		_dungeon.add_child(gb)
		kit._mesh_box(gb, Vector3(0.3, 2.9, 2.4), Vector3(0, 1.45, 0), kit.steel_dark_mat)
		for y in [0.45, 1.45, 2.45]:
			kit._mesh_box(gb, Vector3(0.34, 0.16, 2.3), Vector3(0, y, 0), kit.hazard_mat)
		kit._mesh_box(gb, Vector3(0.34, 0.08, 1.4), Vector3(0, 1.95, 0), kit.accent_mat)
		var wheel := kit._mesh_cyl(gb, 0.3, 0.06, Vector3(0.22, 1.2, 0), kit.trim_mat, -1.0, 16)
		wheel.rotation.z = PI * 0.5
		kit._solid(gb, Vector3(0.3, 2.9, 2.4), Vector3(0, 1.45, 0))
		var gl := OmniLight3D.new()
		gl.position = Vector3(0, 2.4, 0)
		gl.omni_range = 5.0
		gl.light_color = Color(1.0, 0.25, 0.15)
		gl.light_energy = 1.2
		gb.add_child(gl)
		g["node"] = gb
		g["light"] = gl


func open_gate(g: Dictionary = {}) -> void:
	if g.is_empty():
		for q in gates:
			if not bool(q["open"]):
				g = q
				break
	if g.is_empty() or bool(g["open"]):
		return
	g["open"] = true
	gate_open = true
	(g["light"] as OmniLight3D).light_color = Color(0.3, 1.0, 0.4)
	var gb: Node3D = g["node"]
	var tw := create_tween()
	tw.tween_property(gb, "position:y", 3.3, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _optimize(node: Node) -> void:
	for ch in node.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).visibility_range_end = 44.0
		elif ch is OmniLight3D:
			var l := ch as OmniLight3D
			l.distance_fade_enabled = true
			l.distance_fade_begin = 20.0
			l.distance_fade_length = 10.0
		_optimize(ch)


# ----------------------------------------------------------------------------------------------
# Input / zone tracking
# ----------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_KP_1:
				teleport_to_zone("greenhouse")
			KEY_2, KEY_KP_2:
				teleport_to_zone("foundry")
			KEY_3, KEY_KP_3:
				teleport_to_zone("cryo")
			KEY_4, KEY_KP_4:
				teleport_to_zone("cistern")
			KEY_F:
				if flashlight != null:
					flashlight.visible = not flashlight.visible
			KEY_M:
				if _minimap != null:
					_minimap.visible = not _minimap.visible
			KEY_E:
				var ng := _nearest_gate()
				if not ng.is_empty():
					open_gate(ng)


func _nearest_gate() -> Dictionary:
	var p: Vector3 = $Player.global_position
	var best := {}
	var bd := 3.6
	for g in gates:
		if bool(g["open"]):
			continue
		var gp: Vector3 = g["pos"]
		var d := Vector2(p.x - gp.x, p.z - gp.z).length()
		if d < bd:
			bd = d
			best = g
	return best


func teleport_to_zone(zone: String) -> void:
	var sp: Array = SPAWNS[zone]
	var pos: Vector3 = sp[0]
	var dir: Vector3 = sp[1]
	var player := $Player
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.set("_spawn", pos)
	player.set("_cam_yaw", atan2(-dir.x, -dir.z))
	current_zone = zone
	_apply_env(zone, 1.0)


func _zone_at(p: Vector3) -> String:
	var k := Vector2i(floori(p.x / C), floori(p.z / C))
	if cells.has(k):
		return String(cells[k]["zone"])
	return current_zone


func _process(delta: float) -> void:
	var z := _zone_at($Player.global_position)
	if z != current_zone:
		current_zone = z
	_apply_env(current_zone, 1.0 - exp(-delta * 3.0))
	if _zone_label != null:
		_zone_label.text = "Zone: " + (themes[current_zone] as ThemeScript).zone_name
	if _prompt != null:
		_prompt.visible = not _nearest_gate().is_empty()


func _apply_env(zone: String, k: float) -> void:
	var t: ThemeScript = themes[zone]
	environment.ambient_light_color = environment.ambient_light_color.lerp(t.ambient_color, k)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, t.ambient_energy, k)
	environment.background_color = environment.background_color.lerp(t.fog_color, k)
	environment.fog_light_color = environment.fog_light_color.lerp(t.fog_color, k)
	environment.fog_density = lerpf(environment.fog_density, t.fog_density, k)


# ----------------------------------------------------------------------------------------------
# Atmosphere, flashlight, HUD
# ----------------------------------------------------------------------------------------------

func _setup_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_sky_affect = 1.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.7
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.1
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.ssao_enabled = true
	environment.ssao_intensity = 2.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = environment
	add_child(we)


func _setup_flashlight() -> void:
	var player := get_node_or_null("Player")
	if player == null:
		return
	var cam := player.get_node_or_null("Camera3D") as Node3D
	if cam == null:
		return
	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.light_color = Color(1.0, 0.92, 0.75)
	flashlight.light_energy = 5.0
	flashlight.spot_range = 20.0
	flashlight.spot_angle = 32.0
	flashlight.spot_angle_attenuation = 1.3
	flashlight.shadow_enabled = true
	flashlight.position = Vector3(0.12, 0.2, -0.1)
	cam.add_child(flashlight)


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	layer.layer = 10
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.03, 0.62)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var hint := Label.new()
	hint.text = HUD_TEXT
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
	box.add_child(hint)
	_zone_label = Label.new()
	_zone_label.add_theme_font_size_override("font_size", 16)
	_zone_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
	box.add_child(_zone_label)
	_prompt = Label.new()
	_prompt.text = "[E] Abkürzungs-Tor öffnen"
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -200
	_prompt.offset_right = 200
	_prompt.offset_top = -140
	_prompt.offset_bottom = -100
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.visible = false
	layer.add_child(_prompt)
	_minimap = MinimapScript.new()
	_minimap.name = "Minimap"
	layer.add_child(_minimap)
	_minimap.call("setup", cells, $Player, gates)
	var ms: Vector2 = _minimap.size
	_minimap.anchor_left = 1.0
	_minimap.anchor_right = 1.0
	_minimap.offset_left = -ms.x - 14.0
	_minimap.offset_right = -14.0
	_minimap.offset_top = 12.0
	_minimap.offset_bottom = 12.0 + ms.y
	_minimap.visible = true
