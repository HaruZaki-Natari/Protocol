class_name GameSettings
extends RefCounted

## Player settings saved to user://settings.cfg: audio levels, graphics detail, screen shake,
## frame cap, left-handed touch layout, and keyboard bindings. apply() pushes them to the engine.

const FILE := "user://settings.cfg"

## Actions the player can rebind on the keyboard, with labels for the menu.
const REMAP := [
	["btn_a", "Fire"],
	["btn_x", "Dash"],
	["btn_rb", "Slash"],
	["btn_y", "Enter / exit car"],
	["open_menu", "Pause"],
	["move_forward", "Move up"],
	["move_back", "Move down"],
	["move_left", "Move left"],
	["move_right", "Move right"],
]

const DEFAULTS := {
	"master": 0.8,
	"sfx": 0.8,
	"particles_high": true,
	"shake": true,
	"fps": 60,
	"mirror": false,
	"lang": "en",
	"drive_wheel": false,
	"keys": {},
}

static var _d := {}
static var _loaded := false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_d = DEFAULTS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	for k in DEFAULTS.keys():
		if cfg.has_section_key("settings", k):
			_d[k] = cfg.get_value("settings", k)


static func get_val(k: String):
	_ensure()
	return _d[k]


static func set_val(k: String, v) -> void:
	_ensure()
	_d[k] = v


static func default_key(action: String) -> int:
	for pair in [["btn_a", KEY_SPACE], ["btn_x", KEY_E], ["btn_y", KEY_R], ["btn_rb", KEY_C],
			["open_menu", KEY_ESCAPE], ["move_forward", KEY_W], ["move_back", KEY_S],
			["move_left", KEY_A], ["move_right", KEY_D]]:
		if pair[0] == action:
			return pair[1]
	return KEY_UNKNOWN


static func key_of(action: String) -> int:
	_ensure()
	var keys: Dictionary = _d["keys"]
	return int(keys[action]) if keys.has(action) else default_key(action)


static func set_key(action: String, code: int) -> void:
	_ensure()
	_d["keys"][action] = code


static func save() -> void:
	_ensure()
	var cfg := ConfigFile.new()
	for k in DEFAULTS.keys():
		cfg.set_value("settings", k, _d[k])
	cfg.save(FILE)


## Thai glyphs are not in the default font, so the Thai subset is added as a fallback once.
static var _fonts_ready := false


static func setup_fonts() -> void:
	if _fonts_ready:
		return
	_fonts_ready = true
	var thai = load("res://art/fonts/NotoSansThai-Thai.woff")
	var base := ThemeDB.fallback_font
	if thai != null and base != null:
		base.fallbacks = [thai]


## Pushes the current settings to the audio server, frame cap, effects, touch layout, and keys.
static func apply() -> void:
	_ensure()
	setup_fonts()
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(_d["master"]))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.001, float(_d["sfx"]))))
	Engine.max_fps = int(_d["fps"])
	Vfx.particle_scale = 1.0 if _d["particles_high"] else 0.4
	TouchLayout.mirror = bool(_d["mirror"])
	for pair in REMAP:
		var action: String = pair[0]
		if not InputMap.has_action(action):
			continue
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		var k := InputEventKey.new()
		k.physical_keycode = key_of(action)
		InputMap.action_add_event(action, k)
