extends Control
## Top-down labyrinth overview (toggle with M): colour-coded zones, walls, doorways, dead ends, water basins, footbridges,
## islands, shortcut gates (red = locked, green = open) and the live player with facing.

const ZONE_COLORS := {
	"greenhouse": Color(0.28, 0.78, 0.38),
	"foundry": Color(0.96, 0.52, 0.16),
	"cryo": Color(0.45, 0.78, 1.0),
	"cistern": Color(0.88, 0.74, 0.42),
}
const WATER := Color(0.1, 0.52, 0.62)
const SAND := Color(0.93, 0.85, 0.6)
const WALL := Color(0.03, 0.03, 0.035)
const S := 10.0
const PAD := 8.0

var cells: Dictionary = {}
var player: Node3D
var gates: Array = []
var _min := Vector2i(999, 999)
var _max := Vector2i(-999, -999)


func setup(cell_data: Dictionary, p: Node3D, gate_list: Array) -> void:
	cells = cell_data
	player = p
	gates = gate_list
	for k in cells.keys():
		var v: Vector2i = k
		_min = Vector2i(mini(_min.x, v.x), mini(_min.y, v.y))
		_max = Vector2i(maxi(_max.x, v.x), maxi(_max.y, v.y))
	var sz := Vector2(float(_max.x - _min.x + 1) * S + PAD * 2.0, float(_max.y - _min.y + 1) * S + PAD * 2.0 + 20.0)
	custom_minimum_size = sz
	size = sz
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _origin(p: Vector2i) -> Vector2:
	return Vector2(PAD, PAD) + Vector2(p - _min) * S


func _world_to_map(w: Vector3) -> Vector2:
	return Vector2(PAD, PAD) + (Vector2(w.x, w.z) / 4.0 - Vector2(_min)) * S


func _cell_color(c: Dictionary) -> Color:
	var zone := String(c["zone"])
	var kind := String(c.get("kind", ""))
	var base: Color = ZONE_COLORS.get(zone, Color.WHITE)
	if zone == "cistern":
		match kind:
			"S", "N", "E", "I":
				return WATER
			"T":
				return Color(0.76, 0.64, 0.4)
			_:
				return Color(0.66, 0.54, 0.32)
	if kind == "H" or kind == "L":
		return base.lightened(0.1)
	if kind == "a":
		return base.darkened(0.3)
	return base.darkened(0.18)


func _draw() -> void:
	if cells.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.8))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.75, 0.6, 0.5), false, 1.0)
	for k in cells.keys():
		var p: Vector2i = k
		var c: Dictionary = cells[k]
		var o := _origin(p)
		draw_rect(Rect2(o, Vector2(S, S)), _cell_color(c))
		var kind := String(c.get("kind", ""))
		if String(c["zone"]) == "cistern":
			if kind == "N":
				draw_rect(Rect2(o + Vector2(S * 0.33, 0), Vector2(S * 0.34, S)), SAND)
			elif kind == "E":
				draw_rect(Rect2(o + Vector2(0, S * 0.33), Vector2(S, S * 0.34)), SAND)
			elif kind == "I":
				draw_rect(Rect2(o + Vector2(S * 0.2, S * 0.2), Vector2(S * 0.6, S * 0.6)), SAND)
		var e: Array = c["edges"]
		var n := 0
		for s in range(4):
			if int(e[s]) != 0:
				n += 1
		if n == 1:
			draw_circle(o + Vector2(S, S) * 0.5, 1.7, Color(1, 1, 1, 0.95))
	# walls and doorways
	for k in cells.keys():
		var p: Vector2i = k
		var e: Array = cells[k]["edges"]
		var o := _origin(p)
		var corners: Array = [o, o + Vector2(S, 0), o + Vector2(S, S), o + Vector2(0, S)]
		for s in range(4):
			var a: Vector2 = corners[s]
			var b: Vector2 = corners[(s + 1) % 4]
			var et := int(e[s])
			if et == 2:
				continue
			if et == 0:
				draw_line(a, b, WALL, 1.6)
			else:
				var m1 := a.lerp(b, 0.3)
				var m2 := a.lerp(b, 0.7)
				draw_line(a, m1, WALL, 1.6)
				draw_line(m2, b, WALL, 1.6)
				if et == 1:
					draw_line(m1, m2, Color(1.0, 0.95, 0.75, 0.9), 1.0)
	for g in gates:
		var gp := _world_to_map(g["pos"])
		var col := Color(0.3, 1.0, 0.4) if bool(g["open"]) else Color(1.0, 0.25, 0.2)
		if bool(g["along_x"]):
			draw_rect(Rect2(gp - Vector2(1.5, S * 0.4), Vector2(3, S * 0.8)), col)
		else:
			draw_rect(Rect2(gp - Vector2(S * 0.4, 1.5), Vector2(S * 0.8, 3)), col)
	if player != null and is_instance_valid(player):
		var pp := _world_to_map(player.global_position)
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var f := -cam.global_transform.basis.z
			var dir := Vector2(f.x, f.z)
			if dir.length() > 0.01:
				draw_line(pp, pp + dir.normalized() * 9.0, Color(1, 1, 1), 2.0)
		draw_circle(pp, 3.4, Color(0, 0, 0))
		draw_circle(pp, 2.6, Color(1, 1, 1))
	var y := size.y - 12.0
	var names := ["greenhouse", "foundry", "cryo", "cistern"]
	for k in range(4):
		var x := PAD + float(k) * 38.0
		draw_rect(Rect2(Vector2(x, y), Vector2(9, 9)), ZONE_COLORS[names[k]])
		draw_string(ThemeDB.fallback_font, Vector2(x + 12, y + 9), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.95, 0.9))
	draw_rect(Rect2(Vector2(PAD + 4.0 * 38.0, y), Vector2(9, 9)), WATER)
	draw_rect(Rect2(Vector2(PAD + 4.0 * 38.0 + 11.0, y + 3.0), Vector2(7, 3)), Color(1.0, 0.25, 0.2))
