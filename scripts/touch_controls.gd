extends Control

## On-screen controls for phones and tablets, laid out like an Xbox 360 pad.
## Left stick moves (small push walks, full push jogs). Face buttons: Y top, X left,
## A bottom, RB right. RT top-right. Bottom centre: MENU (left) and MAP (right).
## Positions and sizes come from TouchLayout, so the pause menu's Edit mode can move them.
## Buttons are hold-aware: touch down = press, lift = release.

const BTN_RADIUS := 42.0
const STICK_RADIUS := 105.0
const KNOB_RADIUS := 44.0
const PILL_SIZE := {"open_menu": Vector2(116.0, 44.0), "open_map": Vector2(116.0, 44.0), "btn_rt": Vector2(150.0, 56.0)}

const BUTTON_COLORS := {
	"btn_a": Color(0.36, 0.75, 0.2),
	"btn_x": Color(0.15, 0.45, 0.9),
	"btn_y": Color(0.95, 0.8, 0.1),
	"btn_rb": Color(0.3, 0.3, 0.33),
}
const BUTTON_LABELS := {"btn_a": "A", "btn_x": "X", "btn_y": "Y", "btn_rb": "RB"}
const PILL_LABELS := {"open_menu": "MENU", "open_map": "MAP", "btn_rt": "RT"}

var stick := Vector2.ZERO

var editing := false
var selected := ""

var _owned := {}   # touch index -> "stick" or action name
var _down := {}    # action name -> bool
var _font: Font
var _touch_capable := false
var _drag_key := ""
var _drag_index := -1


func _ready() -> void:
	add_to_group("touch_controls")
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_touch_capable = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	set_active(_touch_capable)
	resized.connect(queue_redraw)


## Turned off while menus are open so their buttons receive the touches.
func set_active(on: bool) -> void:
	on = on and _touch_capable
	if not on:
		for index in _owned.keys():
			var owned_by: String = _owned[index]
			if owned_by != "stick":
				_set_button(owned_by, false)
		_owned.clear()
		stick = Vector2.ZERO
	visible = on
	set_process_input(on)
	queue_redraw()


## Edit mode: the game is paused and touches move or select buttons instead of pressing them.
func start_edit() -> void:
	editing = true
	selected = ""
	visible = true
	set_process_input(true)
	queue_redraw()


func stop_edit() -> void:
	editing = false
	selected = ""
	_drag_key = ""
	_drag_index = -1
	set_active(_touch_capable)
	queue_redraw()


func _center(key: String) -> Vector2:
	return TouchLayout.center(key, size)


func _hit_element(pos: Vector2) -> String:
	if pos.distance_to(_center("stick")) <= STICK_RADIUS * 1.4 * TouchLayout.scale_of("stick"):
		return "stick"
	for btn in ["btn_y", "btn_x", "btn_rb", "btn_a"]:
		if pos.distance_to(_center(btn)) <= BTN_RADIUS * 1.25 * TouchLayout.scale_of(btn):
			return btn
	for key in PILL_SIZE:
		var s: float = TouchLayout.scale_of(key)
		var half: Vector2 = PILL_SIZE[key] * s * 0.5 + Vector2(8.0, 8.0)
		var c := _center(key)
		if Rect2(c - half, half * 2.0).has_point(pos):
			return key
	return ""


func _stick_value(pos: Vector2) -> Vector2:
	var d := pos - _center("stick")
	return (Vector2(d.x, -d.y) / (STICK_RADIUS * TouchLayout.scale_of("stick"))).limit_length(1.0)


func _set_button(btn: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = btn
	ev.pressed = down
	Input.parse_input_event(ev)
	_down[btn] = down


func _over_toolbar(pos: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("edit_toolbar"):
		if n.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if editing:
		_edit_input(event)
		return
	# While a menu is open the touch buttons step aside so the menu receives the taps.
	if get_tree().paused:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var hit := _hit_element(event.position)
			if hit != "":
				_owned[event.index] = hit
				if hit == "stick":
					stick = _stick_value(event.position)
				else:
					_set_button(hit, true)
				get_viewport().set_input_as_handled()
				queue_redraw()
		elif _owned.has(event.index):
			var owned_by: String = _owned[event.index]
			_owned.erase(event.index)
			if owned_by == "stick":
				stick = Vector2.ZERO
			else:
				_set_button(owned_by, false)
			get_viewport().set_input_as_handled()
			queue_redraw()
	elif event is InputEventScreenDrag:
		if _owned.get(event.index, "") == "stick":
			stick = _stick_value(event.position)
			get_viewport().set_input_as_handled()
			queue_redraw()


func _edit_input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var index := 0
	var pressed := false
	var moved := false
	if event is InputEventScreenTouch:
		pos = event.position
		index = event.index
		pressed = event.pressed
		moved = false
	elif event is InputEventScreenDrag:
		pos = event.position
		index = event.index
		moved = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		index = -2
		pressed = event.pressed
	elif event is InputEventMouseMotion and _drag_index == -2:
		pos = event.position
		moved = true
	else:
		return

	if pressed and _drag_index == -1:
		if _over_toolbar(pos):
			return
		var hit := _hit_element(pos)
		if hit != "":
			selected = hit
			_drag_key = hit
			_drag_index = index
			get_viewport().set_input_as_handled()
			queue_redraw()
	elif moved and _drag_index == index and _drag_key != "":
		TouchLayout.move_to(_drag_key, pos, size)
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif not pressed and not moved and _drag_index == index:
		_drag_key = ""
		_drag_index = -1
		queue_redraw()


func _draw() -> void:
	if not visible:
		return

	var c := _center("stick")
	var ss := TouchLayout.scale_of("stick")
	draw_circle(c, STICK_RADIUS * ss, Color(1, 1, 1, 0.12))
	draw_arc(c, STICK_RADIUS * ss, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	var knob_alpha := 0.35 if _owned.values().has("stick") else 0.2
	var knob_pos := c + Vector2(stick.x, -stick.y) * (STICK_RADIUS - KNOB_RADIUS) * ss
	draw_circle(knob_pos, KNOB_RADIUS * ss, Color(1, 1, 1, knob_alpha))

	for btn in BUTTON_LABELS:
		var s := TouchLayout.scale_of(btn)
		var pressed: bool = _down.get(btn, false)
		var col: Color = BUTTON_COLORS[btn]
		if pressed:
			col = col.lightened(0.35)
		var p := _center(btn)
		draw_circle(p, BTN_RADIUS * s, Color(col.r, col.g, col.b, 0.85 if pressed else 0.55))
		draw_arc(p, BTN_RADIUS * s, 0.0, TAU, 40, Color(1, 1, 1, 0.6), 2.0)
		_text_center(p, BUTTON_LABELS[btn], int(30 * s))

	for key in PILL_LABELS:
		var s := TouchLayout.scale_of(key)
		var pressed_pill: bool = _down.get(key, false)
		var half: Vector2 = PILL_SIZE[key] * s * 0.5
		var rect := Rect2(_center(key) - half, half * 2.0)
		draw_rect(rect, Color(0.2, 0.2, 0.24, 0.9 if pressed_pill else 0.6))
		draw_rect(rect, Color(1, 1, 1, 0.5), false, 2.0)
		_text_center(rect.get_center(), PILL_LABELS[key], int(22 * s))

	if editing:
		for key in TouchLayout.KEYS:
			var is_sel: bool = key == selected
			var p := _center(key)
			var r := 60.0 * TouchLayout.scale_of(key)
			draw_arc(p, r, 0.0, TAU, 40, Color(1.0, 0.8, 0.3, 1.0 if is_sel else 0.5), 4.0 if is_sel else 2.0)


func _text_center(p: Vector2, text: String, font_size: int) -> void:
	var w := 120.0
	draw_string(_font, Vector2(p.x - w * 0.5, p.y + font_size * 0.35), text,
		HORIZONTAL_ALIGNMENT_CENTER, w, font_size, Color.WHITE)
