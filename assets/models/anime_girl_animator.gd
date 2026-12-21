extends Node3D
## Plays idle / walk / run on the Fal-generated anime girl (Meshy rig, 24 bones).
##
## The main GLB only holds a one-frame A-pose clip. Walk and run come from
## sibling GLBs that share the exact same skeleton, so their clips are copied
## into this model's AnimationPlayer at startup. Speed is read from the
## nearest CharacterBody3D parent (same as bean_animator.gd). If anything is
## missing the model simply stays in its idle pose, with no errors.

const WALK_GLB := "res://assets/models/anime_girl_fal_walking.glb"
const RUN_GLB := "res://assets/models/anime_girl_fal_running.glb"

@export var walk_threshold := 0.3
@export var run_threshold := 4.2
@export var blend_time := 0.2

var _player: AnimationPlayer
var _current := ""


func _ready() -> void:
	_player = _find_player(self)
	if _player == null:
		return
	var library := _player.get_animation_library("")
	if library == null:
		library = AnimationLibrary.new()
		_player.add_animation_library("", library)
	var idle_name := ""
	var names := _player.get_animation_list()
	if names.size() > 0:
		idle_name = String(names[0])
	if idle_name != "":
		var idle := _player.get_animation(idle_name)
		if idle != null and not library.has_animation("idle"):
			library.add_animation("idle", idle.duplicate())
	_import_clip(library, WALK_GLB, "walk")
	_import_clip(library, RUN_GLB, "run")
	_play("idle")


func _process(_delta: float) -> void:
	if _player == null:
		return
	var speed := _horizontal_speed()
	var target := "idle"
	if speed >= run_threshold:
		target = "run"
	elif speed >= walk_threshold:
		target = "walk"
	_play(target)


func _play(clip: String) -> void:
	if clip == _current or not _player.has_animation(clip):
		return
	_current = clip
	_player.play(clip, blend_time)


func _import_clip(library: AnimationLibrary, path: String, clip: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var instance := scene.instantiate()
	var source := _find_player(instance)
	if source != null:
		var list := source.get_animation_list()
		if list.size() > 0:
			var animation := source.get_animation(String(list[0])).duplicate() as Animation
			animation.loop_mode = Animation.LOOP_LINEAR
			library.add_animation(clip, animation)
	instance.free()


func _find_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null


func _horizontal_speed() -> float:
	var node: Node = get_parent()
	while node != null:
		if node is CharacterBody3D:
			var velocity := (node as CharacterBody3D).velocity
			return Vector2(velocity.x, velocity.z).length()
		node = node.get_parent()
	return 0.0
