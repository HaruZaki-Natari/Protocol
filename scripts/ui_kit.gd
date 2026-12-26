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


static func button(text: String, col := ACCENT, width := 380.0, icon := "") -> Button:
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
	var left := 84.0 if icon != "" else 16.0
	b.add_theme_stylebox_override("normal", frame_box(col, "normal", left))
	b.add_theme_stylebox_override("hover", frame_box(col, "hover", left))
	b.add_theme_stylebox_override("pressed", frame_box(col, "pressed", left))
	b.add_theme_stylebox_override("focus", frame_box(col, "normal", left))
	b.add_theme_stylebox_override("disabled", frame_box(MUTED.darkened(0.45), "disabled", left))
	# Gold corner brackets and a pixel icon, drawn on top of the panel.
	b.draw.connect(_frame_draw.bind(b, icon, col))
	b.button_down.connect(_press.bind(b, 0.94))
	b.button_up.connect(_press.bind(b, 1.0))
	return b


## Dark slate panel with a coloured rim and a heavier bottom edge (pressed buttons sink).
static func frame_box(col: Color, state := "normal", left := 84.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var fill := Color(0.085, 0.13, 0.19, 0.94)
	if state == "hover":
		fill = Color(0.11, 0.18, 0.26, 0.96)
	elif state == "pressed":
		fill = Color(0.06, 0.1, 0.15, 0.98)
	elif state == "disabled":
		fill = Color(0.1, 0.1, 0.13, 0.8)
	sb.bg_color = fill
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(3)
	sb.border_color = col.lightened(0.25) if state != "pressed" else col
	sb.border_width_bottom = 3 if state == "pressed" else 7
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = left
	sb.content_margin_right = 20.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 10.0
	return sb


static func _frame_draw(b: Button, icon: String, col: Color) -> void:
	var w := b.size.x
	var h := b.size.y
	var gold := Color("#e8b96a")
	var L := 14.0
	var m := 5.0
	var corners := [[Vector2(m, m), 1, 1], [Vector2(w - m, m), -1, 1], [Vector2(m, h - m), 1, -1], [Vector2(w - m, h - m), -1, -1]]
	for c in corners:
		var p: Vector2 = c[0]
		var sx: float = c[1]
		var sy: float = c[2]
		b.draw_line(p, p + Vector2(sx * L, 0), gold, 4.0)
		b.draw_line(p, p + Vector2(0, sy * L), gold, 4.0)
	if icon == "":
		return
	var ctr := Vector2(44.0, h * 0.5)
	var ic := Color.WHITE
	match icon:
		"play", "resume":
			b.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-8, -11), ctr + Vector2(-8, 11), ctr + Vector2(11, 0)]), ic)
		"new":
			b.draw_rect(Rect2(ctr + Vector2(-3, -12), Vector2(6, 24)), ic)
			b.draw_rect(Rect2(ctr + Vector2(-12, -3), Vector2(24, 6)), ic)
		"load":
			b.draw_rect(Rect2(ctr + Vector2(-14, -6), Vector2(28, 19)), ic)
			b.draw_rect(Rect2(ctr + Vector2(-14, -11), Vector2(12, 6)), ic)
		"options":
			b.draw_arc(ctr, 9.0, 0.0, TAU, 24, ic, 6.0)
			for k in 4:
				var a := k * TAU / 4.0
				b.draw_rect(Rect2(ctr + Vector2(cos(a) * 11.0, sin(a) * 11.0) - Vector2(3, 3), Vector2(6, 6)), ic)
		"art":
			b.draw_arc(ctr, 12.0, 0.0, TAU, 28, ic, 4.0)
			b.draw_circle(ctr + Vector2(-4, -3), 2.5, col)
			b.draw_circle(ctr + Vector2(4, -4), 2.5, col)
			b.draw_circle(ctr + Vector2(3, 4), 2.5, col)
		"quit":
			b.draw_rect(Rect2(ctr + Vector2(-11, -13), Vector2(16, 26)), ic, false, 4.0)
			b.draw_circle(ctr + Vector2(5, 0), 2.5, ic)
		_:
			b.draw_colored_polygon(PackedVector2Array([ctr + Vector2(0, -10), ctr + Vector2(10, 0), ctr + Vector2(0, 10), ctr + Vector2(-10, 0)]), ic)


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
