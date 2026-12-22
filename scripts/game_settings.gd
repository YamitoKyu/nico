extends RefCounted
## Tiny persistent settings store (user://settings.cfg). Use via
## const GameSettings = preload("res://scripts/game_settings.gd").
## mouse_sensitivity is a multiplier: 1.0 (= 100 %) is 0.0012 rad/px in first-person and
## 0.0045 rad/px for third-person orbit; the slider covers 10 % - 300 %.

const PATH := "user://settings.cfg"
const SECTION := "controls"
const MIN_SENSITIVITY := 0.1
const MAX_SENSITIVITY := 3.0
const DEFAULT_SENSITIVITY := 1.0

static var mouse_sensitivity := DEFAULT_SENSITIVITY
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		mouse_sensitivity = clampf(float(cfg.get_value(SECTION, "mouse_sensitivity", DEFAULT_SENSITIVITY)), MIN_SENSITIVITY, MAX_SENSITIVITY)


static func get_mouse_sensitivity() -> float:
	ensure_loaded()
	return mouse_sensitivity


static func set_mouse_sensitivity(value: float, save_now := true) -> void:
	ensure_loaded()
	mouse_sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
	if save_now:
		save()


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH) # keep other sections if the file already exists
	cfg.set_value(SECTION, "mouse_sensitivity", mouse_sensitivity)
	var err := cfg.save(PATH)
	if err != OK:
		push_warning("Could not save %s (%s)" % [PATH, error_string(err)])
