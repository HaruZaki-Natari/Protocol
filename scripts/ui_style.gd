class_name UIStyle
extends RefCounted

## Shared look for menus and buttons: rounded, lit panels with a soft shadow, and buttons that
## lift on hover and press down with a short tween. Used by the pause, character and option menus.

const GOLD := Color(0.98, 0.78, 0.38)
const INK := Color(0.95, 0.94, 0.92)
const PANEL := Color(0.08, 0.09, 0.14, 0.97)
const FILL := Color(0.19, 0.22, 0.32)
const FILL_HOVER := Color(0.25, 0.29, 0.42)
const EDGE := Color(0.36, 0.4, 0.52)


static func panel_box(radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0.0, 6.0)
	sb.set_content_margin_all(24)
	return sb


static func _box(fill: Color, edge: Color, radius: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.border_width_bottom = 4
	sb.content_margin_left = 22.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


## A button with the shared look and a lift/press animation. Set the text and connect pressed as usual.
static func button(text: String, font_size: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.44, 0.5))
	b.add_theme_stylebox_override("normal", _box(FILL, EDGE))
	b.add_theme_stylebox_override("hover", _box(FILL_HOVER, GOLD))
	b.add_theme_stylebox_override("focus", _box(FILL_HOVER, GOLD))
	b.add_theme_stylebox_override("pressed", _box(FILL_HOVER.darkened(0.12), GOLD))
	b.add_theme_stylebox_override("disabled", _box(Color(0.12, 0.13, 0.18), Color(0.2, 0.21, 0.26)))
	b.pivot_offset = min_size * 0.5
	b.mouse_entered.connect(func() -> void: _tween_scale(b, 1.025))
	b.mouse_exited.connect(func() -> void: _tween_scale(b, 1.0))
	b.button_down.connect(func() -> void: _tween_scale(b, 0.97))
	b.button_up.connect(func() -> void: _tween_scale(b, 1.025 if b.is_hovered() else 1.0))
	return b


static func _tween_scale(b: Control, s: float) -> void:
	if not is_instance_valid(b):
		return
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(s, s), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Slide and fade in a control, with a delay so a column of buttons arrives one after another.
static func intro(c: Control, delay: float) -> void:
	c.modulate.a = 0.0
	c.position.x += 24.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.28).set_delay(delay)
	tw.tween_property(c, "position:x", c.position.x - 24.0, 0.32).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
