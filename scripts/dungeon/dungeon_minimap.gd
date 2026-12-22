extends Control
## Top-down labyrinth overview (toggle with M): colour-coded zones, passages, dead ends, shortcut gate, live player.

const ZONE_COLORS := {
	"greenhouse": Color(0.28, 0.78, 0.38),
	"foundry": Color(0.96, 0.52, 0.16),
	"cryo": Color(0.45, 0.78, 1.0),
	"cistern": Color(0.88, 0.74, 0.42),
}
const S := 12.0
const PAD := 8.0

var cells: Dictionary = {}
var player: Node3D
var gate_pos := Vector3.ZERO
var gate_open := false
var _min := Vector2i(999, 999)
var _max := Vector2i(-999, -999)


func setup(cell_data: Dictionary, p: Node3D, gate_world: Vector3) -> void:
	cells = cell_data
	player = p
	gate_pos = gate_world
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


func _cell_origin(p: Vector2i) -> Vector2:
	return Vector2(PAD, PAD) + Vector2(p - _min) * S


func _draw() -> void:
	if cells.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.78))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.75, 0.6, 0.5), false, 1.0)
	for k in cells.keys():
		var p: Vector2i = k
		var c: Dictionary = cells[k]
		var col: Color = ZONE_COLORS.get(String(c["zone"]), Color.WHITE)
		var o := _cell_origin(p)
		var r := Rect2(o + Vector2(2, 2), Vector2(S - 4, S - 4))
		draw_rect(r, col.darkened(0.15))
		var e: Array = c["edges"]
		if int(e[1]) != 0:
			draw_rect(Rect2(o + Vector2(S - 2, 4), Vector2(4, S - 8)), col)
		if int(e[2]) != 0:
			draw_rect(Rect2(o + Vector2(4, S - 2), Vector2(S - 8, 4)), col)
		var n := 0
		for s in range(4):
			if int(e[s]) != 0:
				n += 1
		if n == 1:
			draw_circle(o + Vector2(S, S) * 0.5, 2.0, Color(1, 1, 1, 0.95))
	var g := Vector2(PAD, PAD) + (Vector2(gate_pos.x, gate_pos.z) / 4.0 - Vector2(_min)) * S
	draw_rect(Rect2(g - Vector2(2, 5), Vector2(4, 10)), Color(0.3, 1.0, 0.4) if gate_open else Color(1.0, 0.25, 0.2))
	if player != null and is_instance_valid(player):
		var pp := Vector2(PAD, PAD) + (Vector2(player.global_position.x, player.global_position.z) / 4.0 - Vector2(_min)) * S
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var f := -cam.global_transform.basis.z
			var dir := Vector2(f.x, f.z)
			if dir.length() > 0.01:
				draw_line(pp, pp + dir.normalized() * 9.0, Color(1, 1, 1), 2.0)
		draw_circle(pp, 3.6, Color(0, 0, 0))
		draw_circle(pp, 2.8, Color(1, 1, 1))
	var y := size.y - 12.0
	var names := ["greenhouse", "foundry", "cryo", "cistern"]
	for k in range(4):
		var x := PAD + float(k) * 40.0
		draw_rect(Rect2(Vector2(x, y), Vector2(9, 9)), ZONE_COLORS[names[k]])
		draw_string(ThemeDB.fallback_font, Vector2(x + 12, y + 9), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.95, 0.9))
