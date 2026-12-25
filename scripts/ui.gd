extends CanvasLayer

## HUD: hearts, kills, a context hint for vehicles, short messages, and a pause menu (MENU button or Esc).

var _hearts: HBoxContainer
var _status: Label
var _hint: Label
var _msg: Label
var _menu: Control
var _msg_t := 0.0
var _shown_hp := -1
var _world = null
var _player = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	add_to_group("ui")

	_hearts = HBoxContainer.new()
	_hearts.position = Vector2(16.0, 14.0)
	_hearts.add_theme_constant_override("separation", 6)
	add_child(_hearts)

	_status = Label.new()
	_status.position = Vector2(16.0, 50.0)
	_status.add_theme_font_size_override("font_size", 20)
	add_child(_status)

	_hint = Label.new()
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -150.0
	_hint.offset_right = 150.0
	_hint.offset_top = -120.0
	_hint.offset_bottom = -90.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.visible = false
	add_child(_hint)

	_msg = Label.new()
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.offset_left = -320.0
	_msg.offset_right = 320.0
	_msg.offset_top = 90.0
	_msg.offset_bottom = 130.0
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_size_override("font_size", 26)
	add_child(_msg)

	_menu = _build_menu()
	add_child(_menu)
	_menu.visible = false


func show_message(text: String) -> void:
	_msg.text = text
	_msg_t = 2.5


func _process(delta: float) -> void:
	if _world == null:
		_world = get_tree().get_first_node_in_group("world")
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")

	if Input.is_action_just_pressed("open_menu"):
		_toggle_menu()

	if _player and _player.hp != _shown_hp:
		_shown_hp = _player.hp
		_rebuild_hearts()
	if _world:
		_status.text = "Kills %d" % _world.kills
		var near = null if _player == null or _player.in_vehicle != null else _world.nearest_car(_player.global_position, 2.4)
		_hint.visible = near != null
		if _player and _player.in_vehicle != null:
			_hint.text = "Y: Exit car"
			_hint.visible = true
		elif near != null:
			_hint.text = "Y: Enter car"

	_msg_t = maxf(0.0, _msg_t - delta)
	_msg.modulate.a = clampf(_msg_t, 0.0, 1.0)


func _rebuild_hearts() -> void:
	for c in _hearts.get_children():
		c.queue_free()
	var max_hp: int = _player.max_hp()
	for i in max_hp:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(22.0, 22.0)
		r.color = Color(0.9, 0.18, 0.22) if i < _shown_hp else Color(0.2, 0.12, 0.14)
		_hearts.add_child(r)


func _toggle_menu() -> void:
	_menu.visible = not _menu.visible
	get_tree().paused = _menu.visible


func _build_menu() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.position = Vector2(520.0, 230.0)
	box.custom_minimum_size = Vector2(240.0, 0.0)
	box.add_theme_constant_override("separation", 12)
	root.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)
	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(_toggle_menu)
	box.add_child(resume)
	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	return root
