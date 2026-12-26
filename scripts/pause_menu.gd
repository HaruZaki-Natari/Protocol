extends CanvasLayer

## Pause menu: a dark veil and a panel that slides in from the right. The buttons sit low on
## the panel so they can be reached with a thumb on a phone. Open it with Esc or the MENU button.

var world = null

var _open := false
var _panel: Control
var _info: Label
var _first: Button


func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -540.0
	_panel.offset_right = 0.0
	add_child(_panel)

	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.12, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(bg)

	var accent := ColorRect.new()
	accent.color = Color(0.95, 0.75, 0.35)
	accent.position = Vector2(0.0, 0.0)
	accent.size = Vector2(6.0, 720.0)
	accent.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	accent.offset_right = 6.0
	_panel.add_child(accent)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 56.0
	col.offset_right = -48.0
	col.offset_top = 56.0
	col.offset_bottom = -40.0
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)

	var kicker := Label.new()
	kicker.text = "PROTOCOL"
	kicker.add_theme_font_size_override("font_size", 16)
	kicker.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	col.add_child(kicker)

	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override("font_size", 56)
	col.add_child(title)

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 18)
	_info.add_theme_color_override("font_color", Color(0.7, 0.72, 0.78))
	col.add_child(_info)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	_first = _menu_button("RESUME", _close)
	col.add_child(_first)
	col.add_child(_menu_button("CHARACTER", _on_character))
	col.add_child(_menu_button("OPTIONS", _on_options))
	col.add_child(_menu_button("EDIT BUTTONS", _on_edit))
	col.add_child(_menu_button("BACK TO TITLE", _on_title))
	col.add_child(_menu_button("QUIT GAME", func() -> void: get_tree().quit()))

	var hint := Label.new()
	hint.text = "Esc or MENU to resume"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.5, 0.52, 0.58))
	col.add_child(hint)


func _process(_delta: float) -> void:
	if world == null:
		return
	if world.options_open() or world.dialogue.visible or world.character_open():
		return
	if Input.is_action_just_pressed("open_menu") and not world.editing_layout:
		if _open:
			_close()
		elif world.in_run():
			_show()
	elif _open and Input.is_action_just_pressed("ui_cancel"):
		_close()


func _show() -> void:
	var p = world.player
	_info.text = "HP %d / %d     KILLS %d" % [p.hp, p.max_hp(), world.kills]
	visible = true
	_open = true
	get_tree().paused = true
	_panel.modulate.a = 0.0
	_panel.position.x = 60.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.2)
	_first.call_deferred("grab_focus")


func _close() -> void:
	_open = false
	visible = false
	get_tree().paused = false


func _on_character() -> void:
	_close()
	world.open_character()


## Called when the character menu closes.
func reopen() -> void:
	_show()


func _on_options() -> void:
	world.open_options()


func _on_edit() -> void:
	_open = false
	visible = false
	world.start_edit_mode()


func _on_title() -> void:
	_close()
	world.return_to_title()


func _menu_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440.0, 80.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(0.94, 0.93, 0.9))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.9, 0.6))
	b.add_theme_stylebox_override("normal", _style(Color(0.13, 0.14, 0.19), Color(0.25, 0.27, 0.34)))
	b.add_theme_stylebox_override("hover", _style(Color(0.18, 0.2, 0.27), Color(0.95, 0.75, 0.35)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.24, 0.2, 0.12), Color(0.95, 0.75, 0.35)))
	b.add_theme_stylebox_override("focus", _style(Color(0.18, 0.2, 0.27), Color(0.95, 0.75, 0.35)))
	b.pressed.connect(on_press)
	return b


func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22.0
	return sb
