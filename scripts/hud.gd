extends Control
## Phone HUD. Touch buttons are real Button controls (always drawn, always tappable):
## ATK (hold), ACT, BAG, MENU and quickbar 1-5. The stick and the status card are drawn here.

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const ITEMS := preload("res://scripts/items.gd")
const STICK_R := 90.0

var game = null
var _atk: Button
var _act: Button
var _bag: Button
var _menu: Button
var _qb: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)

	_atk = _round("ATK", K.ACCENT, 170.0, 30)
	_act = _round(LOC.t("act"), K.TEAL, 120.0, 24)
	_bag = _round(LOC.t("bag"), K.BLUE, 84.0, 18)
	_menu = _round("MENU", K.MUTED, 84.0, 16)
	for i in 5:
		_qb.append(_round(str(i + 1), K.PINK, 70.0, 15))

	# ATK is held: pressed while the finger is down (game attacks while btn_touch >= 0).
	_atk.button_down.connect(func() -> void:
		if game != null:
			game.btn_touch = 999)
	_atk.button_up.connect(func() -> void:
		if game != null:
			game.btn_touch = -1)
	_act.pressed.connect(func() -> void:
		if game != null:
			game.act())
	_bag.pressed.connect(func() -> void:
		if game != null:
			game._open_pause(2))
	_menu.pressed.connect(func() -> void:
		if game != null:
			game._open_pause(0))
	for i in 5:
		var idx := i
		_qb[i].pressed.connect(func() -> void:
			if game != null:
				game.bag_use(20 + idx))
	_layout()


func _round(text: String, col: Color, d: float, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	b.add_theme_font_override("font", K.font())
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _round_box(col, 0.6))
	b.add_theme_stylebox_override("hover", _round_box(col, 0.7))
	b.add_theme_stylebox_override("pressed", _round_box(col.lightened(0.25), 0.95))
	b.add_theme_stylebox_override("focus", _round_box(col, 0.6))
	add_child(b)
	return b


func _round_box(col: Color, alpha: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, alpha)
	sb.set_corner_radius_all(200)
	sb.set_border_width_all(4)
	sb.border_color = Color(1, 1, 1, 0.75)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	return sb


func _layout() -> void:
	if game == null:
		return
	var s := size
	_place(_atk, game.atk_pos(s))
	_place(_act, game.act_pos(s))
	_place(_bag, game.bag_pos(s))
	_place(_menu, game.menu_pos(s))
	for i in 5:
		_place(_qb[i], game.qb_pos(i, s))


func _place(b: Button, centre: Vector2) -> void:
	b.position = centre - b.size * 0.5


## True when a touch at p lands on one of the buttons (so the stick must ignore it).
func hit(p: Vector2) -> bool:
	var all: Array = [_atk, _act, _bag, _menu]
	all.append_array(_qb)
	for b in all:
		if b != null and b.get_global_rect().has_point(p):
			return true
	return false


func _process(_delta: float) -> void:
	if game != null:
		_act.modulate.a = 1.0 if game.act_label() != "" else 0.45
		if game.inv.size() >= 25:
			for i in 5:
				var st = game.inv[20 + i]
				if st == null:
					_qb[i].text = str(i + 1)
				else:
					var d: Dictionary = ITEMS.get_item(str(st["id"]))
					_qb[i].text = "%s\n%d" % [str(d.get("abbr", "?")), int(st["n"])]
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	var s := size
	var font := K.font()

	# Stick
	var active: bool = game.stick_touch >= 0
	var base: Vector2 = game.stick_center if active else game.stick_default(s)
	draw_circle(base, STICK_R, Color(1, 1, 1, 0.16 if active else 0.07))
	draw_arc(base, STICK_R, 0.0, TAU, 56, Color(1, 1, 1, 0.3), 3.0)
	draw_circle(base + game.stick * 60.0, 38.0, Color(1, 1, 1, 0.42))

	# Status card
	draw_rect(Rect2(16, 16, 340, 104), Color(0, 0, 0, 0.42))
	var hp_max := int(game.hp_max)
	for i in mini(hp_max, 12):
		var col := Color("#ff4d6d") if i < int(game.hp) else Color(1, 1, 1, 0.18)
		draw_rect(Rect2(32 + i * 24, 30, 18, 18), col)
	var cls: Dictionary = game.cls
	var nm := LOC.pair(str(cls["name"]), str(cls["name_th"]))
	draw_string(font, Vector2(32, 84), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	draw_string(font, Vector2(32, 108), "%s  %d" % [LOC.t("kills"), int(game.kills)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.8))

	# Message
	var msg_t := float(game.msg_t)
	if msg_t > 0.0:
		draw_string(font, Vector2(s.x * 0.5 - 300.0, 120.0), str(game.msg), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1, 1, 1, clampf(msg_t, 0.0, 1.0)))
