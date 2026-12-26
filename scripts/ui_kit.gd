extends RefCounted
## Shared look for every screen: colours, panels, key-style buttons, font and small tweens.

const TEXT := Color("#f4f0ff")
const MUTED := Color("#a59dc7")
const ACCENT := Color("#ff9a3c")
const TEAL := Color("#38e1c1")
const PINK := Color("#ff4f9a")
const BLUE := Color("#4f8dff")

static var _font: Font = null


static func font() -> Font:
	if _font == null:
		_font = load("res://art/fonts/NotoSansThai-Thai.woff") as Font
	return _font


static func panel_box(alpha := 0.9, radius := 22) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.13, alpha)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 16
	sb.set_content_margin_all(24)
	return sb


static func key_box(col: Color, state := "normal") -> StyleBoxFlat:
	var base := col
	if state == "hover":
		base = col.lightened(0.12)
	elif state == "pressed":
		base = col.darkened(0.2)
	var sb := StyleBoxFlat.new()
	sb.bg_color = base.darkened(0.3)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = base
	sb.border_width_bottom = 3 if state == "pressed" else 9
	sb.set_content_margin_all(12)
	return sb


static func button(text: String, col := ACCENT, width := 380.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 88.0)
	b.focus_mode = Control.FOCUS_NONE
	b.pivot_offset = Vector2(width * 0.5, 44.0)
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("normal", key_box(col))
	b.add_theme_stylebox_override("hover", key_box(col, "hover"))
	b.add_theme_stylebox_override("pressed", key_box(col, "pressed"))
	b.add_theme_stylebox_override("focus", key_box(col))
	b.add_theme_stylebox_override("disabled", key_box(MUTED.darkened(0.45)))
	b.button_down.connect(_press.bind(b, 0.94))
	b.button_up.connect(_press.bind(b, 1.0))
	return b


static func _press(c: Control, s: float) -> void:
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * s, 0.09).set_trans(Tween.TRANS_BACK)


static func label(text: String, size := 26, col := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func title_label(text: String, size := 96) -> Label:
	var l := label(text, size, Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("#1b0f2e"))
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 8)
	return l


static func fade_in(c: CanvasItem, t := 0.4, delay := 0.0) -> void:
	c.modulate.a = 0.0
	var tw: Tween = c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "modulate:a", 1.0, t)
