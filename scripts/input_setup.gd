class_name InputSetup
extends RefCounted

## Registers Xbox 360 style actions. Touch buttons and keyboard both trigger these.
## A = jump, B = dash, X = mantle/vault, Y = re-centre camera, RB = slide,
## LT = walk slowly, RT = sprint.

static func ensure() -> void:
	_add("btn_a", KEY_SPACE)
	_add("btn_b", KEY_F)
	_add("btn_x", KEY_E)
	_add("btn_y", KEY_R)
	_add("btn_rb", KEY_C)
	_add("btn_lt", KEY_CTRL)
	_add("btn_rt", KEY_SHIFT)


static func _add(action: String, keycode: int) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)
