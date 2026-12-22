extends Node3D
## Dungeon test zone: ONE modular kit, three live-switchable zone looks.
## [1] Gewächshaus  [2] Gießerei  [3] Kryo-Labor  [4] Zisterne  |  [F] Taschenlampe  |  [V] Ego-Sicht  |  [ESC] Menü
## Layout (grid cells are 4 m, ~24 x 20 m): start chamber -> corridor with iron arches -> 90 degree corner
## -> T-junction -> (east: dead-end alcove) / (south: corridor -> vaulted central hall with 4 pillars).
## The hall also loops back to the start chamber and has a second alcove.

const ThemeScript := preload("res://scripts/dungeon/zone_theme.gd")
const KitScript := preload("res://scripts/dungeon/modular_kit.gd")

const HUD_TEXT := "[1] Gewächshaus  [2] Gießerei  [3] Kryo-Labor  [4] Zisterne  |  [F] Taschenlampe  |  [V] Ego-Sicht  |  [ESC] Menü"
const C := 4.0   # grid cell size in metres

var kit: KitScript
var theme: ThemeScript
var environment: Environment
var flashlight: SpotLight3D
var _zone_label: Label
var _dungeon: Node3D


func _ready() -> void:
	kit = KitScript.new()
	_dungeon = Node3D.new()
	_dungeon.name = "Dungeon"
	add_child(_dungeon)
	_build_layout()
	_setup_environment()
	_setup_flashlight()
	_setup_hud()
	apply_zone("cistern")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_KP_1:
				apply_zone("greenhouse")
			KEY_2, KEY_KP_2:
				apply_zone("foundry")
			KEY_3, KEY_KP_3:
				apply_zone("cryo")
			KEY_4, KEY_KP_4:
				apply_zone("cistern")
			KEY_F:
				if flashlight != null:
					flashlight.visible = not flashlight.visible


## Re-skins the whole dungeon: same geometry, different materials, lights, fog and prop groups.
func apply_zone(id: String) -> void:
	theme = ThemeScript.create_preset(id)
	kit.apply_theme(theme)
	get_tree().call_group("dg_moss", "set_visible", theme.show_moss)
	get_tree().call_group("dg_pipes", "set_visible", theme.show_pipes)
	get_tree().call_group("dg_tubes", "set_visible", theme.show_tubes)
	get_tree().call_group("dg_water", "set_visible", theme.show_water)
	environment.ambient_light_color = theme.ambient_color
	environment.ambient_light_energy = theme.ambient_energy
	environment.background_color = theme.fog_color
	environment.fog_light_color = theme.fog_color
	environment.fog_density = theme.fog_density
	if _zone_label != null:
		_zone_label.text = "Zone: " + theme.zone_name


# ----------------------------------------------------------------------------------------------
# Layout
# ----------------------------------------------------------------------------------------------

func _room(cell: Vector2i, cells: Vector2i, openings: Array, label: String, pillars: bool = false) -> Node3D:
	var r := kit.build_room(cells.x, cells.y, openings, label, pillars)
	r.position = Vector3(cell.x * C, 0.0, cell.y * C)
	_dungeon.add_child(r)
	return r


func _arch_ns(x: float, z: float) -> void:
	# Partition spanning x (for north-south corridors), x/z = its min corner.
	var a := kit.archway("IronArch")
	a.position = Vector3(x, 0.0, z)
	_dungeon.add_child(a)


func _arch_ew(x: float, z: float) -> void:
	# Partition spanning z (for east-west corridors), x/z = its min corner, z = far end of the span.
	var a := kit.archway("IronArch")
	a.position = Vector3(x, 0.0, z + C)
	a.rotation.y = PI * 0.5
	_dungeon.add_child(a)


func _build_layout() -> void:
	var one := Vector2i(1, 1)
	var two := Vector2i(2, 2)
	_room(Vector2i(0, 4), two, ["N1", "E0"], "StartChamber", true)
	_room(Vector2i(1, 3), one, ["N0", "S0"], "Corridor_A1")
	_room(Vector2i(1, 2), one, ["N0", "S0"], "Corridor_A2")
	_room(Vector2i(1, 1), one, ["S0", "E0"], "Corner", true)
	_room(Vector2i(2, 1), one, ["W0", "E0"], "Corridor_B")
	_room(Vector2i(3, 1), one, ["W0", "E0", "S0"], "TJunction", true)
	_room(Vector2i(4, 1), one, ["W0", "E0"], "Corridor_C")
	_room(Vector2i(5, 1), one, ["W0"], "AlcoveEast", true)
	_room(Vector2i(3, 2), one, ["N0", "S0"], "Corridor_D")
	_room(Vector2i(3, 3), two, ["N0", "W1", "E0"], "VaultedHall", false)
	_room(Vector2i(2, 4), one, ["W0", "E0"], "Corridor_Loop")
	_room(Vector2i(5, 3), one, ["W0"], "AlcoveHall", true)
	_build_props()
	_spawn_pillars()


func _spawn_pillars() -> void:
	for p in [Vector3(16, 0, 14.2), Vector3(16, 0, 17.8), Vector3(14.2, 0, 16), Vector3(17.8, 0, 16)]:
		var pil := kit.pillar()
		pil.position = p
		_dungeon.add_child(pil)


func _build_props() -> void:
	var d := _dungeon
	var px := Vector3.RIGHT
	var nx := Vector3.LEFT
	var pz := Vector3.BACK
	var nz := Vector3.FORWARD
	# --- Start chamber (0..8 x 16..24) ---
	kit.lantern(d, Vector3(0.4, 2.2, 19.0), px)
	kit.lantern(d, Vector3(7.6, 2.2, 22.0), nx)
	kit.lantern(d, Vector3(4.0, 2.2, 23.6), nz)
	kit.crate(d, Vector3(1.2, 0, 23.0), 0.9)
	kit.crate(d, Vector3(1.2, 0, 22.0), 0.7, 0.3)
	kit.crate(d, Vector3(2.15, 0, 23.15), 0.6, 0.1)
	kit.floor_grate(d, Vector3(5.5, 0, 18.5))
	kit.pipe(d, Vector3(0.65, 3.1, 16.6), Vector3(0.65, 3.1, 23.4))
	kit.cryo_tube(d, Vector3(6.9, 0, 23.0))
	kit.cryo_tube(d, Vector3(5.8, 0, 23.0))
	kit.moss_patch(d, Vector3(0.45, 1.0, 22.0), px, 0.8)
	kit.moss_patch(d, Vector3(3.0, 0.03, 23.0), Vector3.UP, 0.7)
	kit.hanging_vines(d, Vector3(6.5, 3.58, 17.5))
	# --- Corridor A1 (4..8 x 12..16), A2 (4..8 x 8..12) ---
	_arch_ns(4.0, 13.8)
	_arch_ns(4.0, 9.8)
	kit.lantern(d, Vector3(7.6, 2.2, 15.0), nx)
	kit.moss_patch(d, Vector3(4.43, 1.2, 12.8), px, 0.7)
	kit.moss_patch(d, Vector3(6.0, 0.03, 15.0), Vector3.UP, 0.6)
	kit.hanging_vines(d, Vector3(5.5, 3.58, 12.8))
	kit.pipe(d, Vector3(4.65, 3.05, 12.2), Vector3(4.65, 3.05, 15.8))
	kit.lantern(d, Vector3(4.4, 2.2, 10.5), px)
	kit.moss_patch(d, Vector3(7.57, 1.0, 9.0), nx, 0.7)
	kit.pipe(d, Vector3(7.35, 3.05, 8.2), Vector3(7.35, 3.05, 11.8))
	kit.cryo_tube(d, Vector3(7.0, 0, 11.0))
	# --- Corner (4..8 x 4..8) ---
	kit.lantern(d, Vector3(4.4, 2.2, 5.0), px)
	kit.moss_patch(d, Vector3(6.0, 1.1, 4.43), pz, 0.8)
	kit.hanging_vines(d, Vector3(6.5, 3.58, 5.5))
	kit.crate(d, Vector3(4.95, 0, 4.95), 0.7, 0.4)
	kit.pipe(d, Vector3(4.6, 3.1, 4.7), Vector3(7.4, 3.1, 4.7))
	# --- Corridor B (8..12 x 4..8) ---
	_arch_ew(9.8, 4.0)
	kit.lantern(d, Vector3(10.0, 2.2, 4.4), pz)
	kit.pipe(d, Vector3(8.2, 3.05, 4.7), Vector3(11.8, 3.05, 4.7))
	kit.floor_grate(d, Vector3(10.0, 0, 6.0))
	kit.moss_patch(d, Vector3(10.0, 0.03, 7.0), Vector3.UP, 0.6)
	kit.cryo_tube(d, Vector3(8.9, 0, 7.0))
	# --- T-junction (12..16 x 4..8) ---
	kit.lantern(d, Vector3(14.0, 2.2, 4.4), pz)
	kit.hanging_lantern(d, Vector3(14.0, 3.6, 6.0))
	kit.cryo_tube(d, Vector3(13.2, 0, 5.0))
	kit.cryo_tube(d, Vector3(14.8, 0, 5.0))
	kit.pipe(d, Vector3(12.2, 3.1, 4.7), Vector3(15.8, 3.1, 4.7))
	kit.moss_patch(d, Vector3(14.0, 1.2, 4.43), pz, 0.7)
	# --- Corridor C (16..20 x 4..8) ---
	_arch_ew(17.8, 4.0)
	kit.lantern(d, Vector3(18.0, 2.2, 7.6), nz)
	kit.moss_patch(d, Vector3(18.0, 1.0, 4.43), pz, 0.8)
	kit.crate(d, Vector3(19.0, 0, 4.95), 0.8, 0.2)
	kit.pipe(d, Vector3(16.2, 3.05, 4.7), Vector3(19.8, 3.05, 4.7))
	kit.hanging_vines(d, Vector3(18.0, 3.58, 6.0))
	# --- Alcove east, dead end (20..24 x 4..8) ---
	kit.lantern(d, Vector3(23.6, 2.2, 5.5), nx)
	kit.crate(d, Vector3(23.0, 0, 4.95), 0.8)
	kit.crate(d, Vector3(23.0, 0, 5.95), 0.7, 0.35)
	kit.moss_patch(d, Vector3(23.57, 1.0, 6.8), nx, 0.9)
	kit.floor_grate(d, Vector3(21.5, 0, 6.0))
	kit.cryo_tube(d, Vector3(23.0, 0, 7.0))
	kit.pipe(d, Vector3(20.5, 3.1, 4.7), Vector3(23.5, 3.1, 4.7))
	kit.hanging_vines(d, Vector3(22.0, 3.58, 6.0))
	# --- Corridor D (12..16 x 8..12) ---
	_arch_ns(12.0, 9.8)
	kit.lantern(d, Vector3(12.4, 2.2, 11.0), px)
	kit.moss_patch(d, Vector3(15.57, 1.1, 9.2), nx, 0.8)
	kit.pipe(d, Vector3(12.7, 3.05, 8.2), Vector3(12.7, 3.05, 11.8))
	kit.hanging_vines(d, Vector3(14.0, 3.58, 10.5))
	kit.cryo_tube(d, Vector3(15.0, 0, 11.0))
	# --- Vaulted hall (12..20 x 12..20) ---
	kit.pedestal_orb(d, Vector3(16, 0, 16))
	kit.hanging_lantern(d, Vector3(16.0, 3.6, 16.0), true)
	kit.lantern(d, Vector3(12.4, 2.2, 13.8), px)
	kit.lantern(d, Vector3(19.6, 2.2, 18.0), nx)
	kit.lantern(d, Vector3(14.0, 2.2, 19.6), nz)
	kit.lantern(d, Vector3(18.0, 2.2, 19.6), nz)
	kit.pipe(d, Vector3(12.6, 3.1, 19.3), Vector3(19.4, 3.1, 19.3))
	kit.cryo_tube(d, Vector3(15.0, 0, 19.1))
	kit.cryo_tube(d, Vector3(17.0, 0, 19.1))
	kit.moss_patch(d, Vector3(17.5, 1.2, 12.43), pz, 0.9)
	kit.moss_patch(d, Vector3(19.57, 0.9, 17.0), nx, 0.9)
	kit.moss_patch(d, Vector3(13.2, 0.03, 18.2), Vector3.UP, 0.7)
	kit.hanging_vines(d, Vector3(14.0, 3.58, 17.5))
	kit.hanging_vines(d, Vector3(18.0, 3.58, 14.0))
	kit.crate(d, Vector3(19.1, 0, 19.1), 0.8, 0.2)
	kit.crate(d, Vector3(19.15, 0, 18.1), 0.6, 0.5)
	kit.floor_grate(d, Vector3(16.0, 0, 12.9))
	# --- Alcove hall (20..24 x 12..16) ---
	kit.lantern(d, Vector3(23.6, 2.2, 14.0), nx)
	kit.crate(d, Vector3(23.0, 0, 12.95), 0.8)
	kit.moss_patch(d, Vector3(22.0, 1.2, 12.43), pz, 0.8)
	kit.hanging_vines(d, Vector3(22.0, 3.58, 14.0))
	kit.cryo_tube(d, Vector3(23.0, 0, 15.0))
	kit.pipe(d, Vector3(20.5, 3.1, 15.3), Vector3(23.5, 3.1, 15.3))
	# --- Loop corridor (8..12 x 16..20) ---
	_arch_ew(9.8, 16.0)
	kit.lantern(d, Vector3(10.0, 2.2, 16.4), pz)
	kit.moss_patch(d, Vector3(10.0, 1.0, 19.57), nz, 0.8)
	kit.pipe(d, Vector3(8.2, 3.05, 19.3), Vector3(11.8, 3.05, 19.3))
	kit.cryo_tube(d, Vector3(8.9, 0, 17.0))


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
	var existing := player.find_child("SpotLight3D", true, false)
	if existing != null:
		flashlight = existing as SpotLight3D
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
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
	box.add_child(hint)
	_zone_label = Label.new()
	_zone_label.add_theme_font_size_override("font_size", 16)
	_zone_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75))
	box.add_child(_zone_label)
