extends RefCounted
## Player settings, saved to user://settings.cfg.

const PATH := "user://settings.cfg"

static var lang := "en"          # "en" (default) or "th"
static var left_handed := false  # swaps stick and ATK sides
static var show_hints := true


static func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	lang = str(cf.get_value("general", "lang", "en"))
	show_hints = bool(cf.get_value("general", "hints", true))
	left_handed = bool(cf.get_value("touch", "left_handed", false))


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("general", "lang", lang)
	cf.set_value("general", "hints", show_hints)
	cf.set_value("touch", "left_handed", left_handed)
	cf.save(PATH)
