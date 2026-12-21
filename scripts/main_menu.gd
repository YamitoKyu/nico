extends Control
## German startup menu. Spiel starten opens the base room, or the platform scene until that room exists.

const _SILENT_DB := -80.0

@onready var _menu: VBoxContainer = %Menu
@onready var _options: PanelContainer = %Options
@onready var _start_button: Button = %StartButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit_button: Button = %QuitButton
@onready var _back_button: Button = %BackButton
@onready var _fullscreen: CheckButton = %FullscreenToggle
@onready var _volume: HSlider = %VolumeSlider
@onready var _volume_value: Label = %VolumeValue
@onready var _hint: Label = %Hint


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start_button.pressed.connect(_on_start_pressed)
	_options_button.pressed.connect(_open_options)
	_quit_button.pressed.connect(_on_quit_pressed)
	_back_button.pressed.connect(_close_options)
	_fullscreen.toggled.connect(_on_fullscreen_toggled)
	_volume.value_changed.connect(_on_volume_changed)
	_bind_focus([_start_button, _options_button, _quit_button])
	_bind_focus([_fullscreen, _volume, _back_button])
	_sync_from_engine()
	_show_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _options.visible and event.is_action_pressed("ui_cancel"):
		_close_options()
		get_viewport().set_input_as_handled()


func _on_start_pressed() -> void:
	var path := "res://scenes/main.tscn"
	if ResourceLoader.exists("res://scenes/base_room.tscn"):
		path = "res://scenes/base_room.tscn"
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Main menu failed to open %s (%s)." % [path, error_string(error)])


func _on_quit_pressed() -> void:
	get_tree().quit()


func _open_options() -> void:
	_menu.visible = false
	_options.visible = true
	_hint.text = "Pfeiltasten wählen  ·  Esc zurück"
	_fullscreen.call_deferred("grab_focus")


func _close_options() -> void:
	_options.visible = false
	_menu.visible = true
	_hint.text = "Pfeiltasten wählen  ·  Enter bestätigen"
	_options_button.call_deferred("grab_focus")


func _on_fullscreen_toggled(enabled: bool) -> void:
	var mode := DisplayServer.WINDOW_MODE_WINDOWED
	if enabled:
		mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(mode)


func _on_volume_changed(linear: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		_update_volume_label(linear)
		return
	var db := _SILENT_DB
	if linear > 0.001:
		db = linear_to_db(linear)
	AudioServer.set_bus_volume_db(bus, db)
	_update_volume_label(linear)


func _sync_from_engine() -> void:
	var bus := AudioServer.get_bus_index("Master")
	var linear := 1.0
	if bus >= 0:
		linear = clampf(db_to_linear(AudioServer.get_bus_volume_db(bus)), 0.0, 1.0)
	_volume.set_value_no_signal(linear)
	_update_volume_label(linear)
	var mode := DisplayServer.window_get_mode()
	var fullscreen := (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)
	_fullscreen.set_pressed_no_signal(fullscreen)


func _update_volume_label(linear: float) -> void:
	_volume_value.text = "%d %%" % roundi(clampf(linear, 0.0, 1.0) * 100.0)


func _show_menu() -> void:
	_options.visible = false
	_menu.visible = true
	_hint.text = "Pfeiltasten wählen  ·  Enter bestätigen"
	_start_button.call_deferred("grab_focus")


func _bind_focus(chain: Array[Control]) -> void:
	for i in chain.size():
		var current := chain[i]
		var previous: Control = chain[(i + chain.size() - 1) % chain.size()]
		var next: Control = chain[(i + 1) % chain.size()]
		current.focus_mode = Control.FOCUS_ALL
		current.focus_neighbor_top = current.get_path_to(previous)
		current.focus_neighbor_bottom = current.get_path_to(next)
		current.focus_previous = current.focus_neighbor_top
		current.focus_next = current.focus_neighbor_bottom
		if not current.mouse_entered.is_connected(current.grab_focus):
			current.mouse_entered.connect(current.grab_focus)
