extends CanvasLayer

## Menus, settings, map and HUD bars.
## MENU (bottom centre, left button, Esc): settings for render distance, graphics quality,
##   shadows and touch sensitivity, plus Resume and Quit.
## MAP (bottom centre, right button, M): the city seen from above.
## HUD: jump charge bar (while holding A on the ground) and stamina bar (when it is not full).

var _bars: Control
var _menu_ov: Control
var _settings_ov: Control
var _mini: Control
var _mini_t := 0.0
const MINI_SIZE := 170.0
const MINI_RANGE := 110.0   # world units shown from the centre to the edge
var _map_ov: Control
var _map_view: Control
var _distance_slider: HSlider
var _distance_label: Label
var _quality: OptionButton
var _shadows: CheckBox
var _sens_slider: HSlider
var _open := ""
var _player = null
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_font = ThemeDB.fallback_font

	_bars = Control.new()
	_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bars)
	_bars.draw.connect(_draw_bars.bind(_bars))

	_mini = Control.new()
	_mini.position = Vector2(16.0, 120.0)
	_mini.custom_minimum_size = Vector2(MINI_SIZE, MINI_SIZE)
	_mini.size = Vector2(MINI_SIZE, MINI_SIZE)
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.draw.connect(_draw_mini.bind(_mini))
	add_child(_mini)

	_menu_ov = _overlay()
	_add_title(_menu_ov, "PROTOCOL")
	_add_button(_menu_ov, "Resume", _close)
	_add_button(_menu_ov, "Settings", _show.bind("settings"))
	_add_button(_menu_ov, "Quit", get_tree().quit)

	_settings_ov = _overlay()
	_add_title(_settings_ov, "Settings")
	_distance_slider = _slider_row(_settings_ov, "Render distance", 150.0, 1500.0, 50.0)
	_distance_label = _distance_slider.get_meta("value_label")
	_distance_slider.value_changed.connect(_on_distance)
	var q_row := _row(_settings_ov, "Graphics")
	_quality = OptionButton.new()
	for quality_name in Settings.QUALITY_NAMES:
		_quality.add_item(quality_name)
	_quality.item_selected.connect(func(i: int) -> void: Settings.set_quality(i))
	q_row.add_child(_quality)
	var s_row := _row(_settings_ov, "Shadows")
	_shadows = CheckBox.new()
	_shadows.toggled.connect(func(on: bool) -> void: Settings.set_shadows(on))
	s_row.add_child(_shadows)
	_sens_slider = _slider_row(_settings_ov, "Touch look", 0.5, 2.0, 0.1)
	_sens_slider.value_changed.connect(func(v: float) -> void: Settings.set_touch_sensitivity(v))
	_add_button(_settings_ov, "Back", _show.bind("menu"))

	_map_ov = _overlay()
	_add_title(_map_ov, "MAP")
	_map_view = Control.new()
	_map_view.custom_minimum_size = Vector2(760, 500)
	_map_view.draw.connect(_draw_map.bind(_map_view))
	_map_ov.get_meta("box").add_child(_map_view)
	_add_button(_map_ov, "Close", _close)


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")

	if Input.is_action_just_pressed("open_menu"):
		if _open == "":
			_show("menu")
		else:
			_close()
	elif Input.is_action_just_pressed("open_map"):
		if _open == "map":
			_close()
		elif _open == "":
			_show("map")

	_bars.queue_redraw()
	_mini.visible = _open == "" and _player != null
	_mini_t -= delta
	if _mini_t <= 0.0:
		_mini_t = 0.1
		_mini.queue_redraw()
	if _open == "map":
		_map_view.queue_redraw()


func _show(which: String) -> void:
	_open = which
	get_tree().paused = true
	_menu_ov.visible = which == "menu"
	_settings_ov.visible = which == "settings"
	_map_ov.visible = which == "map"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_group("touch_controls", "set_active", false)
	if which == "settings":
		_sync_settings()


func _close() -> void:
	_open = ""
	get_tree().paused = false
	_menu_ov.visible = false
	_settings_ov.visible = false
	_map_ov.visible = false
	get_tree().call_group("touch_controls", "set_active", true)


func _sync_settings() -> void:
	_distance_slider.set_value_no_signal(Settings.render_distance)
	_distance_label.text = "%d m" % int(Settings.render_distance)
	_quality.select(Settings.quality)
	_shadows.set_pressed_no_signal(Settings.shadows)
	_sens_slider.set_value_no_signal(Settings.touch_sensitivity)


func _on_distance(v: float) -> void:
	_distance_label.text = "%d m" % int(v)
	Settings.set_render_distance(v)


func _overlay() -> Control:
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	ov.set_meta("box", box)
	add_child(ov)
	return ov


func _add_title(ov: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.get_meta("box").add_child(label)


func _add_button(ov: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.pressed.connect(action)
	ov.get_meta("box").add_child(b)


func _row(ov: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(160, 0)
	row.add_child(label)
	ov.get_meta("box").add_child(row)
	return row


func _slider_row(ov: Control, text: String, lo: float, hi: float, step: float) -> HSlider:
	var row := _row(ov, text)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(180, 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(80, 0)
	row.add_child(value_label)
	slider.set_meta("value_label", value_label)
	return slider


func _draw_bars(ctrl: Control) -> void:
	if _player == null:
		return
	var cx := ctrl.size.x * 0.5
	var y := ctrl.size.y - 138.0
	var charge: float = _player.charge_ratio()
	if charge > 0.0:
		ctrl.draw_rect(Rect2(cx - 150.0, y, 300.0, 14.0), Color(0, 0, 0, 0.5))
		var col := Color(1.0, 0.85, 0.2) if charge >= 1.0 else Color(0.36, 0.85, 0.3)
		ctrl.draw_rect(Rect2(cx - 150.0, y, 300.0 * charge, 14.0), col)
		ctrl.draw_string(_font, Vector2(cx - 150.0, y - 6.0), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	var stamina: float = _player.stamina_ratio()
	if stamina < 0.999:
		ctrl.draw_rect(Rect2(cx - 150.0, y + 22.0, 300.0, 8.0), Color(0, 0, 0, 0.5))
		ctrl.draw_rect(Rect2(cx - 150.0, y + 22.0, 300.0 * stamina, 8.0), Color(0.3, 0.75, 1.0))
	var hint: String = _player.prompt_text()
	if hint != "":
		ctrl.draw_string(_font, Vector2(cx - 150.0, y - 36.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


func _draw_map(ctrl: Control) -> void:
	ctrl.draw_rect(Rect2(Vector2.ZERO, ctrl.size), Color(0.07, 0.09, 0.11))
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	var ws: Vector2 = world.get_world_size()
	var sc := minf(ctrl.size.x / ws.x, ctrl.size.y / ws.y)
	var off := (ctrl.size - ws * sc) * 0.5
	ctrl.draw_rect(Rect2(off, ws * sc), Color(0.2, 0.22, 0.25))
	# Parks first, so buildings draw over them if they ever overlap.
	for park in world.get_parks():
		ctrl.draw_rect(Rect2(off + (park.position + ws * 0.5) * sc, park.size * sc), Color(0.3, 0.55, 0.3))
	var zone_colors := [
		Color(0.9, 0.93, 0.98),   # downtown
		Color(0.66, 0.72, 0.8),   # midtown
		Color(0.8, 0.72, 0.58),   # residential
		Color(0.42, 0.43, 0.46),  # industrial
	]
	for b in world.get_footprints():
		var r: Rect2 = b["rect"]
		var zone: int = b["zone"]
		var h: float = b["h"]
		var col: Color = zone_colors[zone].lerp(Color.WHITE, clampf(h / 160.0, 0.0, 0.5))
		ctrl.draw_rect(Rect2(off + (r.position + ws * 0.5) * sc, r.size * sc), col)
	# Landmark tower.
	var lm: Vector3 = world.get_landmark()
	var lpos := off + (Vector2(lm.x, lm.z) + ws * 0.5) * sc
	ctrl.draw_circle(lpos, 5.0, Color(1.0, 0.25, 0.25))
	ctrl.draw_string(_font, lpos + Vector2(8.0, -6.0), "Landmark", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	# Circuit checkpoints, in order. The next one is highlighted.
	var cps: Array[Vector3] = world.get_checkpoints()
	var next: int = world.get_next_checkpoint()
	for i in cps.size():
		var cp := off + (Vector2(cps[i].x, cps[i].z) + ws * 0.5) * sc
		var c := Color(1.0, 0.85, 0.2) if i == next else Color(0.2, 0.9, 1.0)
		ctrl.draw_arc(cp, 7.0, 0.0, TAU, 16, c, 2.0)
		ctrl.draw_string(_font, cp + Vector2(9.0, 4.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
	# Cars, coloured by model.
	for car in world.get_cars():
		var cpos := off + (Vector2(car.global_position.x, car.global_position.z) + ws * 0.5) * sc
		ctrl.draw_circle(cpos, 3.0, car.kind_color())
	# Legend.
	var y := 24.0
	for line in ["Yellow dot: you   Red: landmark", "Numbered rings: street circuit", "Dots: cars   Green: parks"]:
		ctrl.draw_string(_font, Vector2(12.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		y += 18.0
	if _player:
		var p: Vector3 = _player.global_position
		var pos := off + (Vector2(p.x, p.z) + ws * 0.5) * sc
		var yellow := Color(1.0, 0.85, 0.2)
		ctrl.draw_circle(pos, 6.0, yellow)
		var yaw: float = _player.rig.rotation.y
		var dir := Vector2(-sin(yaw), -cos(yaw))
		ctrl.draw_line(pos, pos + dir * 16.0, yellow, 3.0)


## Minimap: rotates so the way the player faces is always up. Shows buildings,
## parks, circuit rings, cars and the player.
func _draw_mini(ctrl: Control) -> void:
	ctrl.draw_rect(Rect2(Vector2.ZERO, ctrl.size), Color(0.05, 0.07, 0.09, 0.7))
	ctrl.draw_rect(Rect2(Vector2.ZERO, ctrl.size), Color(1, 1, 1, 0.35), false, 2.0)
	var world := get_tree().get_first_node_in_group("world")
	if world == null or _player == null:
		return
	var centre: Vector3 = _player.global_position
	var yaw: float = _player.rig.rotation.y
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var half := ctrl.size * 0.5
	var sc := half.x / MINI_RANGE

	# Maps a world (x, z) point to minimap pixels.
	var to_mini := func(wx: float, wz: float) -> Vector2:
		var d := Vector2(wx - centre.x, wz - centre.z)
		return half + Vector2(d.dot(right), -d.dot(fwd)) * sc

	var park_col := Color(0.3, 0.55, 0.3)
	for park in world.get_parks():
		var r: Rect2 = park
		if _near_rect(r, centre, MINI_RANGE):
			ctrl.draw_colored_polygon(_rect_poly(r, to_mini), park_col)

	var zone_colors := [Color(0.85, 0.88, 0.95), Color(0.6, 0.66, 0.74), Color(0.7, 0.62, 0.5), Color(0.4, 0.41, 0.44)]
	for b in world.get_footprints():
		var r: Rect2 = b["rect"]
		if not _near_rect(r, centre, MINI_RANGE):
			continue
		var zone: int = b["zone"]
		ctrl.draw_colored_polygon(_rect_poly(r, to_mini), zone_colors[zone])

	var cps: Array[Vector3] = world.get_checkpoints()
	var next: int = world.get_next_checkpoint()
	for i in cps.size():
		var cp: Vector3 = cps[i]
		if Vector2(cp.x - centre.x, cp.z - centre.z).length() > MINI_RANGE:
			continue
		var c := Color(1.0, 0.85, 0.2) if i == next else Color(0.2, 0.9, 1.0)
		ctrl.draw_arc(to_mini.call(cp.x, cp.z), 5.0, 0.0, TAU, 12, c, 2.0)

	for car in world.get_cars():
		var cp3: Vector3 = car.global_position
		if Vector2(cp3.x - centre.x, cp3.z - centre.z).length() > MINI_RANGE:
			continue
		ctrl.draw_circle(to_mini.call(cp3.x, cp3.z), 2.5, car.kind_color())

	var lm: Vector3 = world.get_landmark()
	if Vector2(lm.x - centre.x, lm.z - centre.z).length() < MINI_RANGE:
		ctrl.draw_circle(to_mini.call(lm.x, lm.z), 3.5, Color(1.0, 0.25, 0.25))

	# Player arrow sits at the centre, pointing up (the map turns around it).
	var yellow := Color(1.0, 0.85, 0.2)
	ctrl.draw_colored_polygon(PackedVector2Array([half + Vector2(0, -9), half + Vector2(6, 6), half + Vector2(-6, 6)]), yellow)


func _near_rect(r: Rect2, c: Vector3, range_: float) -> bool:
	var nearest := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.z, r.position.y, r.end.y))
	return nearest.distance_to(Vector2(c.x, c.z)) <= range_


func _rect_poly(r: Rect2, to_mini: Callable) -> PackedVector2Array:
	return PackedVector2Array([
		to_mini.call(r.position.x, r.position.y),
		to_mini.call(r.end.x, r.position.y),
		to_mini.call(r.end.x, r.end.y),
		to_mini.call(r.position.x, r.end.y)])
