extends Control
## Title screen: pixel city art, a breathing logo, floating embers and phone-sized buttons.

signal request(action: String, data: Dictionary)

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const SAVE := preload("res://scripts/save_system.gd")

const VERSION := "0.0.16"

var _logo: Label
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := TextureRect.new()
	bg.texture = load("res://art/ui/title_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.08, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var embers := CPUParticles2D.new()
	embers.position = Vector2(640, 730)
	embers.amount = 36
	embers.lifetime = 9.0
	embers.preprocess = 9.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(680, 8)
	embers.direction = Vector2(0, -1)
	embers.spread = 12.0
	embers.gravity = Vector2.ZERO
	embers.initial_velocity_min = 12.0
	embers.initial_velocity_max = 34.0
	embers.scale_amount_min = 2.0
	embers.scale_amount_max = 4.0
	embers.color = Color("#ffd27a")
	add_child(embers)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 110)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	_logo = K.title_label("PROTOCOL", 110)
	v.add_child(_logo)
	v.add_child(K.label("A pixel open world  ·  v" + VERSION, 22, K.TEAL))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap)

	var latest := SAVE.latest_slot()
	var delay := 0.1
	if latest >= 0:
		_add(v, "resume", LOC.t("resume"), K.ACCENT, true, delay, {"slot": latest})
		delay += 0.08
	_add(v, "new", LOC.t("new_game"), K.ACCENT, true, delay)
	delay += 0.08
	_add(v, "load", LOC.t("load_game"), K.BLUE, true, delay)
	delay += 0.08
	_add(v, "options", LOC.t("options"), K.TEAL, true, delay)
	delay += 0.08
	_add(v, "art", "ART TEST", K.BLUE, true, delay)
	delay += 0.08
	_add(v, "", LOC.t("multiplayer"), K.MUTED, false, delay)
	delay += 0.08
	if OS.has_feature("pc"):
		_add(v, "quit", LOC.t("quit"), K.PINK, true, delay)


func _add(v: VBoxContainer, action: String, text: String, col: Color, enabled: bool, delay: float, data: Dictionary = {}) -> void:
	var icon := action if action in ["resume", "new", "load", "options", "art", "quit"] else ""
	if action == "resume":
		icon = "play"
	var b := K.button(text, col, 420.0, icon)
	b.disabled = not enabled
	if enabled:
		b.pressed.connect(func() -> void: request.emit(action, data))
	v.add_child(b)
	K.fade_in(b, 0.35, delay)


func _process(delta: float) -> void:
	_t += delta
	_logo.scale = Vector2.ONE * (1.0 + sin(_t * 2.2) * 0.015)
