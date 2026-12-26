extends CanvasLayer

## Title screen: dark key art, a light sweep across the logo, and a blinking prompt.
## Emits play_requested when the player presses Play (or A / Enter).

signal play_requested
signal options_requested

var _t := 0.0
var _prompt: Label
var _play: Button


func _ready() -> void:
	GameSettings.setup_fonts()
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	var bg := TextureRect.new()
	bg.texture = load("res://art/game/title_bg.png") as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Darken the left side so the title reads clearly, like a cinematic menu.
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.02, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.offset_left = 80.0
	left.offset_top = 90.0
	left.offset_right = -600.0
	left.offset_bottom = -60.0
	left.add_theme_constant_override("separation", 14)
	add_child(left)

	var logo := _logo()
	left.add_child(logo)

	var sub := Label.new()
	sub.text = "A TOP-DOWN CITY ROGUE"
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.85, 0.7, 0.45))
	left.add_child(sub)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)

	_play = _menu_button("PLAY")
	_play.pressed.connect(func() -> void: play_requested.emit())
	left.add_child(_play)
	var quit_btn := _menu_button("QUIT")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	left.add_child(quit_btn)

	_prompt = Label.new()
	_prompt.text = "PRESS A OR ENTER TO START"
	_prompt.add_theme_font_size_override("font_size", 16)
	left.add_child(_prompt)

	var opts := _menu_button("OPTIONS")
	opts.pressed.connect(func() -> void: options_requested.emit())
	left.add_child(opts)

	_play.call_deferred("grab_focus")


var _arm := 0.0
var _was_visible := false


func _process(delta: float) -> void:
	_t += delta
	for o in get_tree().get_nodes_in_group("options"):
		if o.visible:
			return
	_prompt.modulate.a = 0.45 + 0.55 * absf(sin(_t * 2.2))
	# Ignore A for a moment after the title appears, so the A press that opened the pause menu
	# (or the touch A button) does not also start a new run.
	if not _was_visible and visible:
		_arm = 0.8
	_was_visible = visible
	_arm = maxf(0.0, _arm - delta)
	if _arm <= 0.0 and Input.is_action_just_pressed("btn_a") and _play.visible:
		play_requested.emit()


func _logo() -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(700.0, 130.0)
	box.clip_contents = true

	var title := Label.new()
	title.text = "PROTOCOL"
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	title.add_theme_color_override("font_shadow_color", Color(0.6, 0.1, 0.1))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 5)
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(title)

	# A soft white band that sweeps across the logo, then pauses.
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var sweep := TextureRect.new()
	sweep.texture = gt
	sweep.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sweep.stretch_mode = TextureRect.STRETCH_SCALE
	sweep.size = Vector2(220.0, 130.0)
	sweep.position = Vector2(-240.0, 0.0)
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sweep.material = _additive()
	box.add_child(sweep)

	var tw := create_tween().set_loops()
	tw.tween_property(sweep, "position:x", 720.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(2.6)
	tw.tween_callback(_reset_sweep.bind(sweep))
	return box


func _reset_sweep(sweep: TextureRect) -> void:
	sweep.position.x = -240.0


func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280.0, 54.0)
	b.add_theme_font_size_override("font_size", 24)
	return b


# Additive blend for glows: CanvasItem has no blend_mode constant; it goes through a CanvasItemMaterial.
func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m
