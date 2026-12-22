class_name ZoneTheme
extends Resource
## Look profile for one dungeon zone. ONE modular kit (ModularDungeonKit) + one ZoneTheme = one zone.
## Switching the theme only changes tints, light, fog and which prop groups are visible; the
## geometry stays exactly the same.

const PRESET_IDS := ["greenhouse", "foundry", "cryo", "cistern"]

@export var id := ""
@export var zone_name := ""

@export_group("Surfaces")
@export var wall_albedo_tint := Color.WHITE
@export var floor_albedo_tint := Color.WHITE
@export var trim_albedo_tint := Color.WHITE
@export var wall_roughness := 1.0
@export var floor_roughness := 1.0
@export var trim_metallic := 0.6
@export var trim_roughness := 0.7

@export_group("Accent glow (moss / ember pipes / coolant)")
@export var accent_color := Color(0.2, 1.0, 0.45)
@export var accent_energy := 3.0

@export_group("Lights and atmosphere")
@export var light_color := Color(1.0, 0.8, 0.5)
@export var light_energy := 1.5
@export var ambient_color := Color(0.1, 0.1, 0.1)
@export var ambient_energy := 0.6
@export var fog_color := Color(0.03, 0.05, 0.05)
@export var fog_density := 0.14   # exponential: ~12 m of sight

@export_group("Zone props")
@export var show_moss := false
@export var show_pipes := false
@export var show_tubes := false
@export var show_water := false   # shallow water + wet cistern details (group dg_water)


static func create_preset(preset_id: String) -> ZoneTheme:
	var t := ZoneTheme.new()
	t.id = preset_id
	match preset_id:
		"foundry":
			# Zone 3: Alte Giesserei - dark brick, oxidised copper, amber ember glow, smoky warm fog.
			t.zone_name = "Alte Gießerei"
			t.wall_albedo_tint = Color(0.88, 0.68, 0.56)
			t.floor_albedo_tint = Color(0.66, 0.58, 0.52)
			t.trim_albedo_tint = Color(0.95, 0.55, 0.32)
			t.wall_roughness = 1.0
			t.floor_roughness = 0.95
			t.trim_metallic = 0.85
			t.trim_roughness = 0.55
			t.accent_color = Color(1.0, 0.42, 0.07)
			t.accent_energy = 2.8
			t.light_color = Color(1.0, 0.64, 0.3)
			t.light_energy = 2.2
			t.ambient_color = Color(0.26, 0.17, 0.11)
			t.ambient_energy = 0.7
			t.fog_color = Color(0.11, 0.055, 0.03)
			t.fog_density = 0.15
			t.show_pipes = true
		"cistern":
			# Zone 4: Versunkene Sandstein-Zisterne - warm sandstone, dark wet floor, bronze trim,
			# turquoise water glow, damp teal-slate fog.
			t.zone_name = "Versunkene Zisterne"
			t.wall_albedo_tint = Color(1.0, 0.84, 0.6)
			t.floor_albedo_tint = Color(0.62, 0.52, 0.42)
			t.trim_albedo_tint = Color(0.72, 0.62, 0.38)
			t.wall_roughness = 0.95
			t.floor_roughness = 0.4
			t.trim_metallic = 0.75
			t.trim_roughness = 0.55
			t.accent_color = Color(0.15, 0.9, 0.85)
			t.accent_energy = 2.4
			t.light_color = Color(1.0, 0.8, 0.5)
			t.light_energy = 1.7
			t.ambient_color = Color(0.14, 0.2, 0.21)
			t.ambient_energy = 0.7
			t.fog_color = Color(0.03, 0.08, 0.09)
			t.fog_density = 0.14
			t.show_water = true
		"cryo":
			# Zone 5: Kryo-Labor - frost-coated brushed steel, icy blue coolant tubes, crisp cold fog.
			t.zone_name = "Kryo-Labor"
			t.wall_albedo_tint = Color(0.78, 0.88, 1.0)
			t.floor_albedo_tint = Color(0.8, 0.88, 0.97)
			t.trim_albedo_tint = Color(0.82, 0.92, 1.0)
			t.wall_roughness = 0.75
			t.floor_roughness = 0.5
			t.trim_metallic = 0.92
			t.trim_roughness = 0.3
			t.accent_color = Color(0.25, 0.8, 1.0)
			t.accent_energy = 3.0
			t.light_color = Color(0.6, 0.85, 1.0)
			t.light_energy = 1.8
			t.ambient_color = Color(0.16, 0.24, 0.36)
			t.ambient_energy = 0.8
			t.fog_color = Color(0.05, 0.12, 0.21)
			t.fog_density = 0.12
			t.show_tubes = true
		_:
			# Zone 1: Gewaechshaus-Trakt - weathered stone, rusted iron, emerald moss, damp green fog.
			t.id = "greenhouse"
			t.zone_name = "Gewächshaus-Trakt"
			t.wall_albedo_tint = Color(0.74, 0.86, 0.72)
			t.floor_albedo_tint = Color(0.72, 0.82, 0.68)
			t.trim_albedo_tint = Color(0.85, 0.58, 0.42)
			t.wall_roughness = 1.0
			t.floor_roughness = 0.9
			t.trim_metallic = 0.55
			t.trim_roughness = 0.8
			t.accent_color = Color(0.2, 1.0, 0.45)
			t.accent_energy = 2.2
			t.light_color = Color(0.92, 1.0, 0.72)
			t.light_energy = 1.3
			t.ambient_color = Color(0.14, 0.24, 0.16)
			t.ambient_energy = 0.7
			t.fog_color = Color(0.03, 0.09, 0.06)
			t.fog_density = 0.14
			t.show_moss = true
	return t
