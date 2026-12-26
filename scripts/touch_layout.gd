class_name TouchLayout
extends RefCounted

## Saved positions and sizes of the on-screen touch controls. Each element is anchored to a
## screen corner or edge and stores an offset (in design pixels) and a scale. The layout is
## saved to user://touch_layout.cfg so the player's edits survive restarts.

const FILE := "user://touch_layout.cfg"
const VERSION := 2   # bump when the default positions change, so old saved layouts are dropped

const KEYS := ["stick", "aim", "btn_y", "btn_x", "btn_rb", "btn_a", "open_menu", "open_map", "btn_rt"]

## anchor: (0,0) top-left, (1,1) bottom-right, (0.5,1) bottom centre.
## Right side: the aim stick sits low on the right, the four face buttons stack above and beside
## it, and MENU / MAP sit in the top-right corner so nothing overlaps.
const DEFAULTS := {
	"stick": {"anchor": Vector2(0.0, 1.0), "off": Vector2(170.0, -190.0), "s": 1.0},
	"aim": {"anchor": Vector2(1.0, 1.0), "off": Vector2(-230.0, -200.0), "s": 1.0},
	"btn_y": {"anchor": Vector2(1.0, 1.0), "off": Vector2(-60.0, -430.0), "s": 1.0},
	"btn_x": {"anchor": Vector2(1.0, 1.0), "off": Vector2(-150.0, -360.0), "s": 1.0},
	"btn_rb": {"anchor": Vector2(1.0, 1.0), "off": Vector2(-60.0, -300.0), "s": 1.0},
	"btn_a": {"anchor": Vector2(1.0, 1.0), "off": Vector2(-60.0, -170.0), "s": 1.0},
	"open_menu": {"anchor": Vector2(1.0, 0.0), "off": Vector2(-70.0, 40.0), "s": 1.0},
	"open_map": {"anchor": Vector2(1.0, 0.0), "off": Vector2(-70.0, 110.0), "s": 1.0},
	"btn_rt": {"anchor": Vector2(0.0, 0.5), "off": Vector2(70.0, 0.0), "s": 1.0},
}
static var mirror := false

## Colour themes for the outline of every on-screen control.
const THEMES := {
	"blueprint": Color(0.55, 0.85, 1.0),
	"mint": Color(0.5, 1.0, 0.75),
	"sunset": Color(1.0, 0.7, 0.35),
	"neon": Color(1.0, 0.4, 0.9),
	"mono": Color(0.95, 0.95, 0.95),
}
const OPACITIES := [1.0, 0.8, 0.6, 0.4]

## One-tap looks: size, opacity and theme together. Positions stay where the player put them.
const PRESETS := {
	"classic": {"scale": 1.0, "opacity": 1.0, "theme": "blueprint"},
	"compact": {"scale": 0.8, "opacity": 0.8, "theme": "mint"},
	"big": {"scale": 1.25, "opacity": 1.0, "theme": "sunset"},
	"ghost": {"scale": 1.0, "opacity": 0.4, "theme": "mono"},
}

static var theme := "blueprint"
static var opacity := 1.0


const MIN_SCALE := 0.6
const MAX_SCALE := 1.6

static var _data := {}
static var _loaded := false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_data = {}
	for k in KEYS:
		_data[k] = DEFAULTS[k].duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	theme = str(cfg.get_value("meta", "theme", theme))
	opacity = float(cfg.get_value("meta", "opacity", opacity))
	if int(cfg.get_value("meta", "version", 0)) != VERSION:
		return
	for k in KEYS:
		if cfg.has_section_key(k, "off"):
			_data[k]["off"] = cfg.get_value(k, "off")
		if cfg.has_section_key(k, "s"):
			_data[k]["s"] = cfg.get_value(k, "s")


static func _anchor(d: Dictionary) -> Vector2:
	var a: Vector2 = d["anchor"]
	return Vector2(1.0 - a.x, a.y) if mirror else a


static func center(key: String, view: Vector2) -> Vector2:
	_ensure()
	var d: Dictionary = _data[key]
	var off: Vector2 = d["off"]
	if mirror:
		off.x = -off.x
	return _anchor(d) * view + off * float(d["s"])


static func scale_of(key: String) -> float:
	_ensure()
	return float(_data[key]["s"])


## Moves an element so its centre sits at pos (clamped to the screen).
static func move_to(key: String, pos: Vector2, view: Vector2) -> void:
	_ensure()
	var d: Dictionary = _data[key]
	var clamped := Vector2(clampf(pos.x, 0.0, view.x), clampf(pos.y, 0.0, view.y))
	var off := (clamped - _anchor(d) * view) / float(d["s"])
	if mirror:
		off.x = -off.x
	d["off"] = off


static func set_scale(key: String, s: float) -> void:
	_ensure()
	_data[key]["s"] = clampf(s, MIN_SCALE, MAX_SCALE)


static func reset() -> void:
	_loaded = false
	_ensure()
	_data = {}
	for k in KEYS:
		_data[k] = DEFAULTS[k].duplicate(true)
	theme = "blueprint"
	opacity = 1.0


static func theme_color() -> Color:
	return THEMES.get(theme, THEMES["blueprint"])


static func cycle_theme() -> String:
	var keys := THEMES.keys()
	theme = str(keys[(keys.find(theme) + 1) % keys.size()])
	return theme


static func cycle_opacity() -> float:
	var i := OPACITIES.find(opacity)
	opacity = OPACITIES[(i + 1) % OPACITIES.size()]
	return opacity


## Applies a preset: size of every control, opacity and theme. Positions are kept.
static func apply_preset(name: String) -> void:
	_ensure()
	var p: Dictionary = PRESETS.get(name, PRESETS["classic"])
	for k in KEYS:
		_data[k]["s"] = clampf(float(p["scale"]), MIN_SCALE, MAX_SCALE)
	opacity = float(p["opacity"])
	theme = str(p["theme"])


static func preset_names() -> Array:
	return PRESETS.keys()


static func save() -> void:
	_ensure()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("meta", "theme", theme)
	cfg.set_value("meta", "opacity", opacity)
	for k in KEYS:
		cfg.set_value(k, "off", _data[k]["off"])
		cfg.set_value(k, "s", _data[k]["s"])
	cfg.save(FILE)
