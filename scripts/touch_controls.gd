extends Control

## On-screen controls for phones and tablets. Left stick moves. The right AIM stick is drag-to-aim:
## hold and drag to set the direction (a line shows where the shot goes), release to fire. Releasing
## inside the deadzone cancels the shot without using ammo. Face buttons: Y top, X left, RB right,
## A bottom. Y is context-sensitive and only shows when something is in reach (car, quest giver, vault).
## MENU and MAP sit in the top-right corner, RT on the left edge. Positions come from TouchLayout, so
## the pause menu's Edit mode can move them. Buttons are hold-aware: touch down = press, lift = release.

const BTN_RADIUS := 42.0
const STICK_RADIUS := 105.0
const KNOB_RADIUS := 44.0
const AIM_DEADZONE := 0.22        # drag shorter than this (fraction of the stick radius) cancels the shot
const AIM_LINE_MAX := 260.0       # length of the trajectory line when the stick is fully pushed
const PILL_SIZE := {"open_menu": Vector2(116.0, 44.0), "open_map": Vector2(116.0, 44.0), "btn_rt": Vector2(150.0, 56.0)}

const BUTTON_COLORS := {
	"btn_a": Color(0.36, 0.75, 0.2),
	"btn_x": Color(0.15, 0.45, 0.9),
	"btn_y": Color(0.95, 0.8, 0.1),
	"btn_rb": Color(0.3, 0.3, 0.33),
}
const BUTTON_LABELS := {"btn_a": "A", "btn_x": "X", "btn_y": "Y", "btn_rb": "RB"}
const PILL_LABELS := {"open_menu": "MENU", "open_map": "MAP", "btn_rt": "RT"}
const CONTEXT_LABELS := {"car": "ENTER", "exit": "EXIT", "talk": "TALK", "vault": "HOLD", "doctor": "CLINIC", "shop": "SHOP", "": "Y"}

const ICONS := {
	"btn_a": "combat/fire",
	"btn_x": "combat/dash",
	"btn_rb": "combat/slash",
	"open_menu": "hud_slots/menu",
	"open_map": "hud_slots/map",
}
const CONTEXT_ICONS := {"car": "enter_car", "exit": "exit", "talk": "talk", "vault": "vault", "doctor": "clinic", "shop": "shop", "": "interact"}
const BLUEPRINT := Color(0.55, 0.85, 1.0)      # outline colour, blueprint style
const BLUEPRINT_DIM := Color(0.55, 0.85, 1.0, 0.35)


## Outline colour and its dimmed version, from the theme chosen in Edit buttons.
func _line() -> Color:
	return TouchLayout.theme_color()


func _dim() -> Color:
	var c := TouchLayout.theme_color()
	return Color(c.r, c.g, c.b, 0.35)

var stick := Vector2.ZERO
var aim := Vector2.ZERO            # right stick, x right, y up, length 0..1

var editing := false
var selected := ""

var _owned := {}   # touch index -> "stick", "aim", or action name
var _down := {}    # action name -> bool
var _font: Font
var _touch_capable := false
var _drag_key := ""
var _drag_index := -1
var _aim_shot := Vector3.ZERO      # set on release, taken once by the player
var _context := ""                 # what Y would do right now ("" = hidden)
var _world = null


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
			if owned_by != "stick" and owned_by != "aim":
				_set_button(owned_by, false)
		_owned.clear()
		stick = Vector2.ZERO
		aim = Vector2.ZERO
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


## The player calls this each frame. Returns the aim shot once (zero when there is none).
func take_aim_shot() -> Vector3:
	var s := _aim_shot
	_aim_shot = Vector3.ZERO
	return s


func aim_dragging() -> bool:
	return _owned.values().has("aim")


func _process(_delta: float) -> void:
	modulate.a = TouchLayout.opacity
	if _world == null or not is_instance_valid(_world):
		_world = get_tree().get_first_node_in_group("world")
	var ctx := ""
	if _world != null and _world.has_method("context_action") and _world.in_run():
		ctx = _world.context_action()
	if ctx != _context:
		_context = ctx
		queue_redraw()
	if aim_dragging() or _owned.values().has("stick"):
		queue_redraw()


## The car the hero is in, or null.
func _driven_car():
	if _world == null or not is_instance_valid(_world) or not _world.has_method("in_run"):
		return null
	var pl = _world.get("player")
	if pl == null:
		return null
	return pl.in_vehicle


## Pixel-art icon for a control, or "" to fall back to the text label.
func _icon_path(btn: String) -> String:
	if btn == "btn_y":
		return "world_interact/" + str(CONTEXT_ICONS.get(_context, "interact"))
	if _driven_car() != null:
		if btn == "btn_a":
			return "vehicle/gas"
		if btn == "btn_x":
			return "vehicle/drift"
		if btn == "btn_rb":
			return "combat/ram"
	return str(ICONS.get(btn, ""))


static var _icon_cache := {}


func _draw_icon(path: String, at: Vector2, radius: float, pressed: bool) -> void:
	if not _icon_cache.has(path):
		_icon_cache[path] = load("res://art/ui/icons/%s.png" % path) as Texture2D
	var tex: Texture2D = _icon_cache[path]
	if tex == null:
		return
	var c := _line()
	var a := 1.0 if pressed else 0.9
	draw_texture_rect(tex, Rect2(at - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)), false, Color(c.r, c.g, c.b, a))


func _center(key: String) -> Vector2:
	return TouchLayout.center(key, size)


func _hit_element(pos: Vector2) -> String:
	if pos.distance_to(_center("aim")) <= STICK_RADIUS * 1.3 * TouchLayout.scale_of("aim"):
		return "aim"
	if pos.distance_to(_center("stick")) <= STICK_RADIUS * 1.4 * TouchLayout.scale_of("stick"):
		return "stick"
	for btn in ["btn_y", "btn_x", "btn_rb", "btn_a"]:
		if btn == "btn_y" and _context == "" and not editing:
			continue
		if pos.distance_to(_center(btn)) <= BTN_RADIUS * 1.25 * TouchLayout.scale_of(btn):
			return btn
	for key in PILL_SIZE:
		var s: float = TouchLayout.scale_of(key)
		var half: Vector2 = PILL_SIZE[key] * s * 0.5 + Vector2(8.0, 8.0)
		var c := _center(key)
		if Rect2(c - half, half * 2.0).has_point(pos):
			return key
	return ""


## Stick value for a pos on a stick: x right, y up, length 0..1.
func _stick_value(key: String, pos: Vector2) -> Vector2:
	var d := pos - _center(key)
	return (Vector2(d.x, -d.y) / (STICK_RADIUS * TouchLayout.scale_of(key))).limit_length(1.0)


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


func _release_aim() -> void:
	if aim.length() >= AIM_DEADZONE:
		_aim_shot = Vector3(aim.x, 0.0, -aim.y).normalized()
	aim = Vector2.ZERO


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
					stick = _stick_value("stick", event.position)
				elif hit == "aim":
					aim = _stick_value("aim", event.position)
				else:
					_set_button(hit, true)
				get_viewport().set_input_as_handled()
				queue_redraw()
		elif _owned.has(event.index):
			var owned_by: String = _owned[event.index]
			_owned.erase(event.index)
			if owned_by == "stick":
				stick = Vector2.ZERO
			elif owned_by == "aim":
				_release_aim()
			else:
				_set_button(owned_by, false)
			get_viewport().set_input_as_handled()
			queue_redraw()
	elif event is InputEventScreenDrag:
		var who: String = _owned.get(event.index, "")
		if who == "stick":
			stick = _stick_value("stick", event.position)
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif who == "aim":
			aim = _stick_value("aim", event.position)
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

	# Left stick: thin blueprint ring with a knob.
	var c := _center("stick")
	var ss := TouchLayout.scale_of("stick")
	draw_arc(c, STICK_RADIUS * ss, 0.0, TAU, 48, _dim(), 2.0)
	var knob_alpha := 0.5 if _owned.values().has("stick") else 0.3
	var car = _driven_car()
	if car != null and GameSettings.get_val("drive_wheel"):
		# In a car with wheel steering: the ring becomes a steering wheel that turns with the stick.
		var ang: float = car.wheel_angle * 0.9
		draw_arc(c, STICK_RADIUS * ss * 0.92, 0.0, TAU, 48, _line(), 6.0)
		for i in 3:
			var sp := -ang + TAU * float(i) / 3.0 + PI * 0.5
			draw_line(c, c + Vector2(cos(sp), -sin(sp)) * STICK_RADIUS * ss * 0.9, _line(), 4.0)
		draw_circle(c, STICK_RADIUS * ss * 0.16, _line())
		knob_alpha = 0.0
	var knob_pos := c + Vector2(stick.x, -stick.y) * (STICK_RADIUS - KNOB_RADIUS) * ss
	draw_circle(knob_pos, KNOB_RADIUS * ss, Color(_line().r, _line().g, _line().b, knob_alpha))

	# Right aim stick, with the trajectory line while it is being dragged.
	var a := _center("aim")
	var as_ := TouchLayout.scale_of("aim")
	draw_arc(a, STICK_RADIUS * as_, 0.0, TAU, 48, _line(), 2.5)
	draw_arc(a, STICK_RADIUS * as_ * 0.5, 0.0, TAU, 32, _dim(), 1.5)
	if aim_dragging() and aim.length() > 0.02:
		# The trajectory starts at the hero on screen, so it reads as "this is where the shot goes".
		var origin := _player_screen_pos()
		if origin.x >= 0.0:
			var dir := Vector2(aim.x, -aim.y).normalized()
			var live := aim.length() >= AIM_DEADZONE
			var col := Color(1.0, 0.85, 0.35, 0.95) if live else Color(1.0, 1.0, 1.0, 0.35)
			var len := AIM_LINE_MAX * aim.length()
			var steps := 10
			for i in steps:
				if i % 2 == 1:
					continue
				var p0 := origin + dir * len * float(i) / float(steps)
				var p1 := origin + dir * len * float(i + 1) / float(steps)
				draw_line(p0, p1, col, 5.0)
			draw_circle(origin + dir * len, 9.0, col)
			draw_arc(origin + dir * len, 18.0, 0.0, TAU, 24, col, 2.5)
	var aim_knob := a + Vector2(aim.x, -aim.y) * (STICK_RADIUS - KNOB_RADIUS) * as_
	draw_circle(aim_knob, KNOB_RADIUS * as_, Color(_line().r, _line().g, _line().b, 0.45 if aim_dragging() else 0.25))
	_text_center(a + Vector2(0.0, -STICK_RADIUS * as_ - 16.0), "AIM", 18)

	# Face buttons: blueprint circles with a label. Y is hidden unless there is something to do.
	for btn in BUTTON_LABELS:
		if btn == "btn_y" and _context == "" and not editing:
			continue
		var s := TouchLayout.scale_of(btn)
		var pressed: bool = _down.get(btn, false)
		var p := _center(btn)
		var fill: Color = BUTTON_COLORS[btn]
		fill = fill.lightened(0.3) if pressed else fill
		draw_circle(p, BTN_RADIUS * s, Color(fill.r, fill.g, fill.b, 0.7 if pressed else 0.35))
		draw_arc(p, BTN_RADIUS * s, 0.0, TAU, 40, _line(), 2.0)
		var label: String = BUTTON_LABELS[btn]
		if btn == "btn_y":
			label = CONTEXT_LABELS[_context]
		elif _driven_car() != null and btn == "btn_a":
			label = "GAS"
		elif _driven_car() != null and btn == "btn_x":
			label = "DRIFT"
		var icon := _icon_path(btn)
		if icon != "":
			_draw_icon(icon, p, BTN_RADIUS * s * 0.74, pressed)
		else:
			_text_center(p, label, int(22 * s) if label.length() > 1 else int(28 * s))

	for key in PILL_LABELS:
		var s := TouchLayout.scale_of(key)
		var pressed_pill: bool = _down.get(key, false)
		var half: Vector2 = PILL_SIZE[key] * s * 0.5
		var rect := Rect2(_center(key) - half, half * 2.0)
		draw_rect(rect, Color(0.05, 0.1, 0.14, 0.75 if pressed_pill else 0.5))
		draw_rect(rect, _line(), false, 2.0)
		if ICONS.has(key):
			_draw_icon(str(ICONS[key]), rect.get_center(), half.y * 0.72, pressed_pill)
		else:
			_text_center(rect.get_center(), PILL_LABELS[key], int(20 * s))

	if editing:
		for key in TouchLayout.KEYS:
			var is_sel: bool = key == selected
			var p := _center(key)
			var r := 60.0 * TouchLayout.scale_of(key)
			draw_arc(p, r, 0.0, TAU, 40, Color(1.0, 0.8, 0.3, 1.0 if is_sel else 0.5), 4.0 if is_sel else 2.0)


## Screen position of the hero (chest height), or (-1, -1) when it cannot be shown.
func _player_screen_pos() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	var pl = _world.player if _world != null else null
	if cam == null or pl == null or cam.is_position_behind(pl.global_position):
		return Vector2(-1.0, -1.0)
	return cam.unproject_position(pl.global_position + Vector3(0.0, 0.9, 0.0))


func _text_center(p: Vector2, text: String, font_size: int) -> void:
	var w := 120.0
	draw_string(_font, Vector2(p.x - w * 0.5, p.y + font_size * 0.35), text,
		HORIZONTAL_ALIGNMENT_CENTER, w, font_size, Color.WHITE)
