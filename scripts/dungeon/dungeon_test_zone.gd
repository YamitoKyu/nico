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
const GATE_POS := Vector3(20.0, 0.0, 42.0)
# zone -> [spawn position, facing direction]
const SPAWNS := {
	"greenhouse": [Vector3(8, 0.9, 44), Vector3(0, 0, -1)],
	"foundry": [Vector3(22, 0.9, 18), Vector3(1, 0, 0)],
	"cryo": [Vector3(46, 0.9, 18), Vector3(0, 0, 1)],
	"cistern": [Vector3(42, 1.2, 42), Vector3(-1, 0, 0)],
}

var kits: Dictionary = {}
var themes: Dictionary = {}
var builders: Dictionary = {}
var cells: Dictionary = {}
var environment: Environment
var flashlight: SpotLight3D
var current_zone := "greenhouse"
var gate_open := false
var _gate: StaticBody3D
var _gate_light: OmniLight3D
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

func _cell(x: int, z: int, zone: String) -> Vector2i:
	var p := Vector2i(x, z)
	if not cells.has(p):
		cells[p] = {"zone": zone, "i": x, "j": z, "edges": [0, 0, 0, 0], "nz": ["", "", "", ""], "hall": false, "hx": 0, "hy": 0}
	return p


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
		t = 1 if (ca["zone"] != cb["zone"] or ca["hall"] != cb["hall"]) else 2
	ca["edges"][idx] = t
	cb["edges"][(idx + 2) % 4] = t


func _chain(zone: String, pts: Array) -> void:
	var prev := Vector2i(-999, -999)
	for v in pts:
		var p: Vector2i = v
		_cell(p.x, p.y, zone)
		if prev.x != -999:
			_link(prev, p)
		prev = p


func _hall(zone: String, x0: int, z0: int, w: int, d: int) -> void:
	for x in range(x0, x0 + w):
		for z in range(z0, z0 + d):
			_cell(x, z, zone)
			cells[Vector2i(x, z)]["hall"] = true
			cells[Vector2i(x, z)]["hx"] = x - x0
			cells[Vector2i(x, z)]["hy"] = z - z0
	for x in range(x0, x0 + w):
		for z in range(z0, z0 + d):
			if x + 1 < x0 + w:
				_link(Vector2i(x, z), Vector2i(x + 1, z))
			if z + 1 < z0 + d:
				_link(Vector2i(x, z), Vector2i(x, z + 1))


func _define_layout() -> void:
	# Start wing: Gewächshaus (2x2 start room, winding main path, dead-end branch, shortcut return).
	for p in [Vector2i(1, 10), Vector2i(2, 10), Vector2i(1, 11), Vector2i(2, 11)]:
		_cell(p.x, p.y, "greenhouse")
	_link(Vector2i(1, 10), Vector2i(2, 10))
	_link(Vector2i(1, 11), Vector2i(2, 11))
	_link(Vector2i(1, 10), Vector2i(1, 11))
	_link(Vector2i(2, 10), Vector2i(2, 11))
	_chain("greenhouse", [Vector2i(2, 10), Vector2i(2, 9), Vector2i(2, 8), Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7), Vector2i(4, 6), Vector2i(4, 5), Vector2i(4, 4)])
	_chain("greenhouse", [Vector2i(2, 8), Vector2i(1, 8), Vector2i(0, 8)])
	_chain("greenhouse", [Vector2i(2, 10), Vector2i(3, 10), Vector2i(4, 10)])
	# Generator wing: Gießerei (corridor, 2x2 casting hall, north dead-end loot alcove, east exit).
	_hall("foundry", 8, 3, 2, 2)
	_chain("foundry", [Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)])
	_link(Vector2i(4, 4), Vector2i(5, 4))
	_link(Vector2i(7, 4), Vector2i(8, 4))
	_chain("foundry", [Vector2i(9, 3), Vector2i(9, 2), Vector2i(9, 1)])
	_chain("foundry", [Vector2i(9, 4), Vector2i(10, 4)])
	# Mid wing: Kryo-Labor (long corridor with a branching side corridor).
	_chain("cryo", [Vector2i(11, 4), Vector2i(11, 5), Vector2i(11, 6), Vector2i(11, 7), Vector2i(11, 8), Vector2i(11, 9), Vector2i(11, 10)])
	_chain("cryo", [Vector2i(11, 7), Vector2i(12, 7), Vector2i(13, 7)])
	_link(Vector2i(10, 4), Vector2i(11, 4))
	# Monumental wing: Zisterne (entry causeway, 3x3 water hall, north dead end, west return corridor with gate).
	_hall("cistern", 7, 9, 3, 3)
	_chain("cistern", [Vector2i(10, 10)])
	_link(Vector2i(11, 10), Vector2i(10, 10))
	_link(Vector2i(10, 10), Vector2i(9, 10))
	_chain("cistern", [Vector2i(8, 8), Vector2i(8, 7)])
	_link(Vector2i(8, 9), Vector2i(8, 8))
	_chain("cistern", [Vector2i(6, 10), Vector2i(5, 10)])
	_link(Vector2i(7, 10), Vector2i(6, 10))
	_link(Vector2i(5, 10), Vector2i(4, 10), 3)
	# Neighbour zones (for ramps / transitions).
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for k in cells.keys():
		var c: Dictionary = cells[k]
		for s in range(4):
			var q: Vector2i = k + dirs[s]
			if int(c["edges"][s]) != 0 and cells.has(q):
				c["nz"][s] = cells[q]["zone"]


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


func _build_specials() -> void:
	# Casting machinery in the middle of the foundry hall (cells 8..9 x 3..4 -> centre 36, 16).
	FoundryScript.machine(kits["foundry"], _dungeon, Vector3(36, 0, 16))
	# Shortcut gate between the cistern return corridor and the start wing.
	var kit: KitScript = kits["foundry"]
	_gate = StaticBody3D.new()
	_gate.name = "ShortcutGate"
	_gate.position = GATE_POS
	_dungeon.add_child(_gate)
	kit._mesh_box(_gate, Vector3(0.3, 2.9, 2.4), Vector3(0, 1.45, 0), kit.steel_dark_mat)
	for y in [0.45, 1.45, 2.45]:
		kit._mesh_box(_gate, Vector3(0.34, 0.16, 2.3), Vector3(0, y, 0), kit.hazard_mat)
	kit._mesh_box(_gate, Vector3(0.34, 0.08, 1.4), Vector3(0, 1.95, 0), kit.accent_mat)
	var wheel := kit._mesh_cyl(_gate, 0.3, 0.06, Vector3(0.22, 1.2, 0), kit.trim_mat, -1.0, 16)
	wheel.rotation.z = PI * 0.5
	kit._solid(_gate, Vector3(0.3, 2.9, 2.4), Vector3(0, 1.45, 0))
	_gate_light = OmniLight3D.new()
	_gate_light.position = Vector3(0, 2.4, 0)
	_gate_light.omni_range = 5.0
	_gate_light.light_color = Color(1.0, 0.25, 0.15)
	_gate_light.light_energy = 1.2
	_gate.add_child(_gate_light)


func open_gate() -> void:
	if gate_open:
		return
	gate_open = true
	_gate_light.light_color = Color(0.3, 1.0, 0.4)
	var tw := create_tween()
	tw.tween_property(_gate, "position:y", GATE_POS.y + 3.3, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _minimap != null:
		_minimap.set("gate_open", true)


func _optimize(node: Node) -> void:
	for ch in node.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).visibility_range_end = 38.0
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
				if _near_gate():
					open_gate()


func _near_gate() -> bool:
	var p: Vector3 = $Player.global_position
	return Vector2(p.x - GATE_POS.x, p.z - GATE_POS.z).length() < 3.6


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
		_prompt.visible = (not gate_open) and _near_gate()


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
	_minimap.call("setup", cells, $Player, GATE_POS)
	var ms: Vector2 = _minimap.size
	_minimap.anchor_left = 1.0
	_minimap.anchor_right = 1.0
	_minimap.offset_left = -ms.x - 14.0
	_minimap.offset_right = -14.0
	_minimap.offset_top = 12.0
	_minimap.offset_bottom = 12.0 + ms.y
	_minimap.visible = true
