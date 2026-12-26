class_name InputSetup
extends RefCounted

## Registers the actions used by the game. Keyboard keys and on-screen touch buttons both trigger these.
## Movement: WASD / arrows / left stick. A = fire, X = dash, RB = slash, MENU = pause, MAP = unused.
## Xbox 360 layout: face buttons A, X, Y, B; bumpers RB; triggers RT.

static func ensure() -> void:
	_add("move_forward", KEY_W)
	_add("move_forward", KEY_UP)
	_add("move_back", KEY_S)
	_add("move_back", KEY_DOWN)
	_add("move_left", KEY_A)
	_add("move_left", KEY_LEFT)
	_add("move_right", KEY_D)
	_add("move_right", KEY_RIGHT)
	_add("btn_a", KEY_SPACE)
	_add("btn_x", KEY_E)
	_add("btn_y", KEY_R)
	_add("btn_rb", KEY_C)
	_add("btn_rt", KEY_SHIFT)
	_add("open_menu", KEY_ESCAPE)
	_add("open_map", KEY_M)
	if not InputMap.action_get_events("btn_a").any(func(e): return e is InputEventJoypadButton):
		_add_pad()


## Xbox 360 pad: A fire, X dash, Y enter/exit car, RB slash, Start pause, left stick move.
static func _add_pad() -> void:
	_add_joy("btn_a", JOY_BUTTON_A)
	_add_joy("btn_x", JOY_BUTTON_X)
	_add_joy("btn_y", JOY_BUTTON_Y)
	_add_joy("btn_rb", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy("open_menu", JOY_BUTTON_START)
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)


static func _add_joy(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


static func _add_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


static func _add(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and existing.physical_keycode == keycode:
			return
	InputMap.action_add_event(action, ev)
