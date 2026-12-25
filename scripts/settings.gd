extends Node

## Player settings (render distance, graphics quality, shadows, touch sensitivity).
## Saved to user://settings.cfg and pushed to the world through the "world" group.

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Low", "Medium", "High"]
const QUALITY_SCALE := [0.6, 0.85, 1.0]

var render_distance := 500.0
var quality := 1
var shadows := false
var touch_sensitivity := 1.0


func _ready() -> void:
	load_settings()
	apply()


func set_render_distance(v: float) -> void:
	render_distance = v
	_changed()


func set_quality(i: int) -> void:
	quality = clampi(i, 0, 2)
	_changed()


func set_shadows(on: bool) -> void:
	shadows = on
	_changed()


func set_touch_sensitivity(v: float) -> void:
	touch_sensitivity = v
	_changed()


func apply() -> void:
	get_viewport().scaling_3d_scale = QUALITY_SCALE[quality]
	get_tree().call_group("world", "apply_settings")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	render_distance = cfg.get_value("graphics", "render_distance", render_distance)
	quality = cfg.get_value("graphics", "quality", quality)
	shadows = cfg.get_value("graphics", "shadows", shadows)
	touch_sensitivity = cfg.get_value("controls", "touch_sensitivity", touch_sensitivity)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "render_distance", render_distance)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "shadows", shadows)
	cfg.set_value("controls", "touch_sensitivity", touch_sensitivity)
	cfg.save(PATH)


func _changed() -> void:
	save_settings()
	apply()
