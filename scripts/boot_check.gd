extends Node3D

## Start-up check, shown on screen so a broken build explains itself instead of showing a grey screen.
## 1) Compiles every script in res://scripts and lists the ones that fail.
## 2) A few seconds in, checks that the world reached the title screen.
## Errors stay on screen until you tap. A healthy start shows a short "boot OK" line and goes away.

const SCRIPT_DIR := "res://scripts"
const CHECK_AFTER := 3.0

var _layer: CanvasLayer = null
var _label: Label = null
var _elapsed := 0.0
var _checked := false
var _problems: Array = []


func _ready() -> void:
	_problems = _compile_all()
	if not _problems.is_empty():
		_show("STARTUP ERROR\nThese scripts failed to compile:\n\n" + "\n".join(PackedStringArray(_problems)) + "\n\nTap to dismiss.", Color(0.5, 0.05, 0.05, 0.95))
	print("[boot] compile problems: %d" % _problems.size())


func _compile_all() -> Array:
	var bad: Array = []
	var names := DirAccess.get_files_at(SCRIPT_DIR)
	for n in names:
		var file: String = n.trim_suffix(".remap")
		if not file.ends_with(".gd"):
			continue
		var path := "%s/%s" % [SCRIPT_DIR, file]
		var s = load(path)
		if s == null or not (s is GDScript) or not s.can_instantiate():
			bad.append(file)
	return bad


func _process(delta: float) -> void:
	_elapsed += delta
	if not _checked and _elapsed >= CHECK_AFTER:
		_checked = true
		var world := get_node_or_null("World")
		if world == null:
			_show("STARTUP ERROR\nNo World node in the main scene.", Color(0.5, 0.05, 0.05, 0.95))
		elif world.get("_title") == null:
			_show("STARTUP STOPPED\nWorld started but never built the title screen.\nSomething in world.gd's _ready() failed. Check the scripts it calls: title, loading, class select, missions, dialogue, options, pause, world map.\n\nTap to dismiss.", Color(0.5, 0.05, 0.05, 0.95))
		elif _problems.is_empty():
			_show("Protocol 0.11.2 · boot OK", Color(0, 0, 0, 0.6), true)


func _input(event: InputEvent) -> void:
	if _layer and event is InputEventScreenTouch and event.pressed:
		_dismiss()
	elif _layer and event is InputEventMouseButton and event.pressed:
		_dismiss()


func _dismiss() -> void:
	if _layer:
		_layer.queue_free()
		_layer = null


func _show(text: String, bg: Color, fade := false) -> void:
	_dismiss()
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child(_layer)
	var rect := ColorRect.new()
	rect.color = bg
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(rect)
	_label = Label.new()
	_label.text = text
	_label.position = Vector2(24.0, 24.0)
	_label.size = Vector2(1232.0, 672.0)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_layer.add_child(_label)
	if fade:
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_property(_label, "modulate:a", 0.0, 0.8)
		tw.tween_callback(_dismiss)
