extends CanvasLayer
## ESC pause menu (German). Created by player.gd, so it exists in every gameplay scene and
## never in the main menu. ESC opens / closes it (Optionen: ESC goes back one step).

const GameSettings = preload("res://scripts/game_settings.gd")
const THEME := preload("res://assets/ui/main_menu_theme.tres")
const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const DUNGEON_TEST_SCENE := "res://scenes/dungeon_test_zone.tscn"

var player: Node = null

var _root: Control
var _main_box: VBoxContainer
var _options_box: VBoxContainer
var _slider: HSlider
var _value_label: Label
var _resume_button: Button
var _back_button: Button
var _open := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _open


func _build() -> void:
	_root = Control.new()
	_root.theme = THEME
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.01, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)

	var stack := VBoxContainer.new()
	margin.add_child(stack)

	# --- Hauptansicht ---
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 12)
	stack.add_child(_main_box)
	_main_box.add_child(_title("Pause", 40))
	_resume_button = _button("Fortsetzen", close)
	_main_box.add_child(_resume_button)
	_main_box.add_child(_button("Dungeon Test-Zone", _to_dungeon_test_zone))
	_main_box.add_child(_button("Optionen", _show_options))
	_main_box.add_child(_button("Hauptmenü", _to_main_menu))
	_main_box.add_child(_button("Spiel beenden", func(): get_tree().quit()))

	# --- Optionen ---
	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 14)
	stack.add_child(_options_box)
	_options_box.add_child(_title("Optionen", 32))
	var label := Label.new()
	label.text = "Mausgeschwindigkeit"
	_options_box.add_child(label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_options_box.add_child(row)
	_slider = HSlider.new()
	_slider.min_value = GameSettings.MIN_SENSITIVITY * 100.0
	_slider.max_value = GameSettings.MAX_SENSITIVITY * 100.0
	_slider.step = 5.0
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.custom_minimum_size = Vector2(230, 28)
	_slider.value_changed.connect(_on_slider_changed)
	row.add_child(_slider)
	_value_label = Label.new()
	_value_label.custom_minimum_size = Vector2(70, 0)
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_value_label)
	_back_button = _button("Zurück", _show_main)
	_options_box.add_child(_back_button)


func _title(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.97, 0.86, 0.6, 1))
	return l


func _button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.pressed.connect(callback)
	return b


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not _open:
			open()
		elif _options_box.visible:
			_show_main()
		else:
			close()


func open() -> void:
	if _open:
		return
	_open = true
	_show_main()
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	get_tree().paused = false
	if player != null and player.get("is_first_person"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_main() -> void:
	_options_box.visible = false
	_main_box.visible = true
	_resume_button.grab_focus()


func _show_options() -> void:
	_main_box.visible = false
	_options_box.visible = true
	_slider.set_value_no_signal(roundf(GameSettings.get_mouse_sensitivity() * 100.0 / 5.0) * 5.0)
	_update_value_label()
	_back_button.grab_focus()


func _on_slider_changed(value: float) -> void:
	GameSettings.set_mouse_sensitivity(value / 100.0)
	_update_value_label()


func _update_value_label() -> void:
	_value_label.text = "%d %%" % int(round(GameSettings.get_mouse_sensitivity() * 100.0))


func _to_main_menu() -> void:
	_open = false
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var err := get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	if err != OK:
		push_error("Pause menu could not open %s (%s)." % [MAIN_MENU_SCENE, error_string(err)])


func _to_dungeon_test_zone() -> void:
	_open = false
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var err := get_tree().change_scene_to_file(DUNGEON_TEST_SCENE)
	if err != OK:
		push_error("Pause menu could not open %s (%s)." % [DUNGEON_TEST_SCENE, error_string(err)])
