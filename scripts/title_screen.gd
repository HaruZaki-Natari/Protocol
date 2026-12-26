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

	_play = UIStyle.button("PLAY", 30, Vector2(320.0, 66.0))
	_play.pressed.connect(func() -> void: play_requested.emit())
	left.add_child(_play)
	var opts_row := HBoxContainer.new()
	opts_row.add_theme_constant_override("separation", 12)
	left.add_child(opts_row)
	var opts := UIStyle.button("OPTIONS", 22, Vector2(230.0, 54.0))
	opts.pressed.connect(func() -> void: options_requested.emit())
	opts_row.add_child(opts)
	var quit_btn := UIStyle.button("QUIT", 22, Vector2(160.0, 54.0))
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	opts_row.add_child(quit_btn)

	_prompt = Label.new()
	_prompt.text = "PRESS A OR ENTER TO START"
	_prompt.add_theme_font_size_override("font_size", 16)
	left.add_child(_prompt)

	_play.call_deferred("grab_focus")

	_add_motes()

	var ver := Label.new()
	ver.text = "v%s" % preload("res://scripts/boot_check.gd").VERSION
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75, 0.7))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -160.0
	ver.offset_top = -36.0
	ver.offset_right = -20.0
	ver.offset_bottom = -12.0
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)

	# Thin gold rule above the prompt, like a title card.
	var rule := ColorRect.new()
	rule.color = UIStyle.GOLD.darkened(0.2)
	rule.custom_minimum_size = Vector2(320.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(rule)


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


## Slow gold motes drifting up over the key art. Few particles, so it costs little.
func _add_motes() -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(640.0, 740.0)
	p.amount = 28
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(760.0, 40.0)
	p.direction = Vector2(0.2, -1.0)
	p.spread = 12.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 34.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = Color(1.0, 0.82, 0.45, 0.55)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	move_child(p, 1)


# Additive blend for glows: CanvasItem has no blend_mode constant; it goes through a CanvasItemMaterial.
func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m
