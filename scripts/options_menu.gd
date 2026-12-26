extends CanvasLayer

## Options: audio levels, graphics detail, screen shake, frame cap, left-handed touch layout,
## and keyboard rebinding. Opened from the title screen or the pause menu. Esc or BACK closes it.

signal closed

var _tab_row: HBoxContainer
var _content: VBoxContainer
var _panel: Control
var _waiting := ""
var _rebind_buttons := {}
var _tab := "AUDIO"
var _title: Label
var _back: Button


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("options")
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -460.0
	_panel.offset_right = 460.0
	_panel.offset_top = -290.0
	_panel.offset_bottom = 290.0
	add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	_panel.add_child(v)

	var title := Label.new()
	title.text = Loc.t("options")
	title.add_theme_font_size_override("font_size", 40)
	v.add_child(title)
	_title = title

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 10)
	v.add_child(_tab_row)
	for t in ["GENERAL", "AUDIO", "GRAPHICS", "CONTROLS"]:
		var b := _button(t, 180.0)
		b.pressed.connect(_show_tab.bind(t))
		_tab_row.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, 360.0)
	v.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_content.custom_minimum_size = Vector2(820.0, 0.0)
	scroll.add_child(_content)

	var back := _button(Loc.t("back"), 200.0)
	back.pressed.connect(close)
	v.add_child(back)
	_back = back
	_show_tab("GENERAL")


func open() -> void:
	visible = true
	set_process_input(true)
	_show_tab(_tab)
	_panel.call_deferred("grab_focus")


func close() -> void:
	_waiting = ""
	visible = false
	GameSettings.save()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _waiting != "":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE:
				_finish_rebind("")
			else:
				GameSettings.set_key(_waiting, event.physical_keycode)
				GameSettings.apply()
				_finish_rebind("")
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _show_tab(t: String) -> void:
	_tab = t
	for c in _content.get_children():
		c.queue_free()
	_rebind_buttons.clear()
	_title.text = Loc.t("options")
	_back.text = Loc.t("back")
	match t:
		"GENERAL":
			_language_row()
		"AUDIO":
			_slider(Loc.t("master_volume"), "master")
			_slider(Loc.t("sfx_volume"), "sfx")
		"GRAPHICS":
			_toggle("High particle detail", "particles_high")
			_toggle("Screen shake", "shake")
			_fps_row()
		"CONTROLS":
			_toggle("Left-handed touch layout", "mirror")
			_toggle("Steering wheel driving", "drive_wheel")
			for pair in GameSettings.REMAP:
				_rebind_row(pair[0], pair[1])
	for b in _tab_row.get_children():
		b.modulate = Color(1, 0.85, 0.5) if b.text == t else Color.WHITE


func _language_row() -> void:
	var h := _row(Loc.t("language"))
	var b := _button("English" if Loc.lang() == "en" else "ไทย", 200.0)
	b.pressed.connect(func():
		GameSettings.set_val("lang", "th" if Loc.lang() == "en" else "en")
		GameSettings.save()
		_show_tab(_tab))
	h.add_child(b)


func _row(label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(340.0, 0.0)
	l.add_theme_font_size_override("font_size", 22)
	h.add_child(l)
	_content.add_child(h)
	return h


func _slider(label: String, key: String) -> void:
	var h := _row(label)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = GameSettings.get_val(key)
	s.custom_minimum_size = Vector2(380.0, 30.0)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pct := Label.new()
	pct.text = "%d%%" % roundi(s.value * 100.0)
	pct.custom_minimum_size = Vector2(70.0, 0.0)
	s.value_changed.connect(func(v: float) -> void:
		GameSettings.set_val(key, v)
		GameSettings.apply()
		pct.text = "%d%%" % roundi(v * 100.0))
	h.add_child(s)
	h.add_child(pct)


func _toggle(label: String, key: String) -> void:
	var h := _row(label)
	var c := CheckButton.new()
	c.button_pressed = GameSettings.get_val(key)
	c.toggled.connect(func(on: bool) -> void:
		GameSettings.set_val(key, on)
		GameSettings.apply())
	h.add_child(c)


func _fps_row() -> void:
	var h := _row("Frame rate cap")
	var b := _button("%d FPS" % int(GameSettings.get_val("fps")), 200.0)
	b.pressed.connect(func() -> void:
		var next: int = {30: 60, 60: 120, 120: 30}[int(GameSettings.get_val("fps"))]
		GameSettings.set_val("fps", next)
		GameSettings.apply()
		b.text = "%d FPS" % next)
	h.add_child(b)


func _rebind_row(action: String, label: String) -> void:
	var h := _row(label)
	var b := _button(OS.get_keycode_string(GameSettings.key_of(action)), 220.0)
	b.pressed.connect(func() -> void:
		_waiting = action
		b.text = "PRESS A KEY..."
		b.release_focus())
	h.add_child(b)
	_rebind_buttons[action] = b


func _finish_rebind(_unused: String) -> void:
	if _rebind_buttons.has(_waiting):
		_rebind_buttons[_waiting].text = OS.get_keycode_string(GameSettings.key_of(_waiting))
	_waiting = ""


func _button(text: String, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 52.0)
	b.add_theme_font_size_override("font_size", 22)
	return b
