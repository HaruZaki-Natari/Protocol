extends Control

## Xbox 360 style on-screen controls for phones and tablets.
## Left stick moves the character. Buttons are hold-aware: touch down = button down,
## lift = button up. Layout follows the controller: Y top, X left, B right, A bottom,
## with LT/RT across the top and RB above the face buttons.

const BTN_RADIUS := 42.0
const BTN_OFFSET := 92.0
const STICK_RADIUS := 105.0
const KNOB_RADIUS := 44.0

const BUTTON_COLORS := {
	"btn_a": Color(0.36, 0.75, 0.2),
	"btn_b": Color(0.85, 0.15, 0.15),
	"btn_x": Color(0.15, 0.45, 0.9),
	"btn_y": Color(0.95, 0.8, 0.1),
	"btn_rb": Color(0.3, 0.3, 0.33),
}
const BUTTON_LABELS := {
	"btn_a": "A", "btn_b": "B", "btn_x": "X", "btn_y": "Y", "btn_rb": "RB",
}

var stick := Vector2.ZERO

var _owned := {}   # touch index -> "stick" or action name
var _down := {}    # action name -> bool
var _font: Font


func _ready() -> void:
	add_to_group("touch_controls")
	InputSetup.ensure()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	set_process_input(visible)
	resized.connect(queue_redraw)
	queue_redraw()


func _stick_center() -> Vector2:
	return Vector2(170.0, size.y - 190.0)


func _face_buttons() -> Dictionary:
	var cx := size.x - 170.0
	var cy := size.y - 200.0
	return {
		"btn_y": Vector2(cx, cy - BTN_OFFSET),
		"btn_x": Vector2(cx - BTN_OFFSET, cy),
		"btn_b": Vector2(cx + BTN_OFFSET, cy),
		"btn_a": Vector2(cx, cy + BTN_OFFSET),
		"btn_rb": Vector2(size.x - 110.0, size.y - 420.0),
	}


func _pills() -> Dictionary:
	return {
		"btn_lt": Rect2(24.0, 84.0, 150.0, 56.0),
		"btn_rt": Rect2(size.x - 174.0, 84.0, 150.0, 56.0),
	}


func _hit(pos: Vector2) -> String:
	if pos.distance_to(_stick_center()) <= STICK_RADIUS * 1.4:
		return "stick"
	var faces := _face_buttons()
	for btn in faces:
		if pos.distance_to(faces[btn]) <= BTN_RADIUS * 1.25:
			return btn
	var pills := _pills()
	for btn in pills:
		if pills[btn].has_point(pos):
			return btn
	return ""


func _stick_value(pos: Vector2) -> Vector2:
	var d := pos - _stick_center()
	return (Vector2(d.x, -d.y) / STICK_RADIUS).limit_length(1.0)


func _set_button(btn: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = btn
	ev.pressed = down
	Input.parse_input_event(ev)
	_down[btn] = down


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var hit := _hit(event.position)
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


func _draw() -> void:
	if not visible:
		return

	# Left stick.
	var c := _stick_center()
	draw_circle(c, STICK_RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(c, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	var knob_alpha := 0.35 if _owned.values().has("stick") else 0.2
	var knob_pos := c + Vector2(stick.x, -stick.y) * (STICK_RADIUS - KNOB_RADIUS)
	draw_circle(knob_pos, KNOB_RADIUS, Color(1, 1, 1, knob_alpha))

	# Face and shoulder buttons.
	var faces := _face_buttons()
	for btn in faces:
		var pressed: bool = _down.get(btn, false)
		var col: Color = BUTTON_COLORS[btn]
		if pressed:
			col = col.lightened(0.35)
		draw_circle(faces[btn], BTN_RADIUS, Color(col.r, col.g, col.b, 0.85 if pressed else 0.55))
		draw_arc(faces[btn], BTN_RADIUS, 0.0, TAU, 40, Color(1, 1, 1, 0.6), 2.0)
		_text_center(faces[btn], BUTTON_LABELS[btn], 30)

	# Triggers.
	var pills := _pills()
	for btn in pills:
		var pressed_pill: bool = _down.get(btn, false)
		var rect: Rect2 = pills[btn]
		draw_rect(rect, Color(0.2, 0.2, 0.24, 0.9 if pressed_pill else 0.6))
		draw_rect(rect, Color(1, 1, 1, 0.5), false, 2.0)
		var label := "LT" if btn == "btn_lt" else "RT"
		_text_center(rect.get_center(), label, 24)


func _text_center(p: Vector2, text: String, font_size: int) -> void:
	var w := 120.0
	draw_string(_font, Vector2(p.x - w * 0.5, p.y + font_size * 0.35), text,
		HORIZONTAL_ALIGNMENT_CENTER, w, font_size, Color.WHITE)
