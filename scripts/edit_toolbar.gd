extends CanvasLayer

## Toolbar shown while editing the touch layout. Tap a button on screen to select it,
## drag to move it, then resize with SMALLER / BIGGER. DONE saves the layout.

var world = null
var touch = null

var _msg: Label
var _theme_btn: Button
var _opacity_btn: Button
var _preset_i := 0


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var panel := PanelContainer.new()
	panel.add_to_group("edit_toolbar")
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_top = 12.0
	panel.offset_left = -330.0
	panel.offset_right = 330.0
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	_msg = Label.new()
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_size_override("font_size", 16)
	v.add_child(_msg)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(_btn("SMALLER", func() -> void: _resize(-0.1)))
	row.add_child(_btn("BIGGER", func() -> void: _resize(0.1)))
	row.add_child(_btn("RESET", _reset))
	row.add_child(_btn("DONE", _done))

	var look := HBoxContainer.new()
	look.add_theme_constant_override("separation", 10)
	v.add_child(look)
	_theme_btn = _btn("", _cycle_theme)
	look.add_child(_theme_btn)
	_opacity_btn = _btn("", _cycle_opacity)
	look.add_child(_opacity_btn)
	look.add_child(_btn("PRESET", _next_preset))
	_refresh_look()


func _cycle_theme() -> void:
	TouchLayout.cycle_theme()
	_refresh_look()


func _cycle_opacity() -> void:
	TouchLayout.cycle_opacity()
	_refresh_look()


func _next_preset() -> void:
	var names := TouchLayout.preset_names()
	_preset_i = (_preset_i + 1) % names.size()
	TouchLayout.apply_preset(str(names[_preset_i]))
	_msg.text = "Preset: %s" % str(names[_preset_i]).capitalize()
	_refresh_look()


func _refresh_look() -> void:
	_theme_btn.text = "COLOUR: %s" % TouchLayout.theme.capitalize()
	_opacity_btn.text = "OPACITY %d%%" % roundi(TouchLayout.opacity * 100.0)
	if touch:
		touch.queue_redraw()


func show_for(t: Node) -> void:
	touch = t
	visible = true
	_msg.text = "Tap a button, then drag it. Use SMALLER / BIGGER to resize."


func _resize(delta: float) -> void:
	if touch == null or touch.selected == "":
		_msg.text = "Tap a button first to select it."
		return
	TouchLayout.set_scale(touch.selected, TouchLayout.scale_of(touch.selected) + delta)
	touch.queue_redraw()


func _reset() -> void:
	TouchLayout.reset()
	_refresh_look()
	_msg.text = "Layout reset to default."


func _done() -> void:
	TouchLayout.save()
	visible = false
	if touch:
		touch.stop_edit()
	if world:
		world.end_edit()


func _btn(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120.0, 48.0)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(on_press)
	return b
