class_name InputSetup
extends RefCounted

## Registers the actions used by the player. Touch buttons and keyboard both trigger these.
## A = charge jump / glide / wall jump, X = mantle, Y = re-centre camera, RB = slide,
## RT = sprint (hold; sprint into a wall to climb), open_menu / open_map = bottom buttons.

static func ensure() -> void:
	_add("btn_a", KEY_SPACE)
	_add("btn_x", KEY_E)
	_add("btn_y", KEY_R)
	_add("btn_rb", KEY_C)
	_add("btn_rt", KEY_SHIFT)
	_add("open_menu", KEY_ESCAPE)
	_add("open_map", KEY_M)


static func _add(action: String, keycode: int) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)
