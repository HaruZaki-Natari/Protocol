extends CanvasLayer

## Quest dialogue box at the bottom of the screen. The text types out letter by letter; A or Enter
## finishes the line early. The game pauses while it is open. Two choices: take the job or not now.

var _panel: PanelContainer
var _name: Label
var _portrait: TextureRect
var _text: Label
var _accept_btn: Button
var _decline_btn: Button
var _on_accept: Callable
var _on_decline: Callable
var _tween: Tween
var _typing := false


func _ready() -> void:
	layer = 44
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 60.0
	_panel.offset_right = -60.0
	_panel.offset_top = -230.0
	_panel.offset_bottom = -24.0
	add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_panel.add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(150.0, 150.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_portrait)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 22)
	_name.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	col.add_child(_name)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.custom_minimum_size = Vector2(760.0, 90.0)
	_text.add_theme_font_size_override("font_size", 20)
	col.add_child(_text)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	col.add_child(btns)
	_accept_btn = _btn("TAKE JOB")
	_accept_btn.pressed.connect(_accepted)
	btns.add_child(_accept_btn)
	_decline_btn = _btn("NOT NOW")
	_decline_btn.pressed.connect(_declined)
	btns.add_child(_decline_btn)


func open(giver_name: String, sprite_path: String, text: String, on_accept: Callable, on_decline: Callable) -> void:
	_name.text = giver_name
	_portrait.texture = load(sprite_path) as Texture2D
	_text.text = text
	_on_accept = on_accept
	_on_decline = on_decline
	_text.visible_ratio = 0.0
	_typing = true
	visible = true
	get_tree().paused = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_text, "visible_ratio", 1.0, maxf(0.6, text.length() * 0.03))
	_tween.tween_callback(func() -> void: _typing = false)
	_accept_btn.call_deferred("grab_focus")


func _process(_delta: float) -> void:
	if visible and _typing and Input.is_action_just_pressed("btn_a"):
		if _tween:
			_tween.kill()
		_text.visible_ratio = 1.0
		_typing = false


func _accepted() -> void:
	var cb := _on_accept
	_close()
	if cb.is_valid():
		cb.call()


func _declined() -> void:
	var cb := _on_decline
	_close()
	if cb.is_valid():
		cb.call()


func _close() -> void:
	visible = false
	_typing = false
	if _tween:
		_tween.kill()
	get_tree().paused = false


func _btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200.0, 50.0)
	b.add_theme_font_size_override("font_size", 20)
	return b
