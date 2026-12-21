extends OmniLight3D
## Slow red pulse on the sealed dungeon-entrance lamp.

@export var base_energy := 0.9
@export var pulse_energy := 0.55
@export var cycles_per_second := 0.42
@export var bulb_path: NodePath = ^"../Bulb"

var _bulb: MeshInstance3D
var _mat: StandardMaterial3D
var _time := 0.0


func _ready() -> void:
	light_energy = base_energy
	_bulb = get_node_or_null(bulb_path) as MeshInstance3D
	if _bulb == null:
		return
	var active := _bulb.get_active_material(0)
	if active is StandardMaterial3D:
		_mat = (active as StandardMaterial3D).duplicate()
		_bulb.material_override = _mat


func _process(delta: float) -> void:
	_time += delta
	var wave := 0.5 + 0.5 * sin(_time * TAU * cycles_per_second)
	light_energy = base_energy + pulse_energy * wave
	if _mat != null:
		_mat.emission_energy_multiplier = 1.3 + 3.4 * wave
