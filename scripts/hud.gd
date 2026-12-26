extends Control
## Phone HUD. Every touch button is DRAWN here from the live viewport size every frame,
## so it always shows. A transparent Button sits on top of each one only to receive the touch.
## Buttons: ATK (hold), ACT, BAG, MENU and quickbar 1-5. The stick and status card are drawn here too.

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const ITEMS := preload("res://scripts/items.gd")
const STICK_R := 90.0

var game = null
## Each slot: key, text, col, fs, r (radius), c (centre, screen px), btn (Button), dim (bool)
var _slots: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_slots.append(_slot("atk", "ATK", K.ACCENT, 85.0, 30))
	_slots.append(_slot("act", "ACT", K.TEAL, 60.0, 24))
	_slots.append(_slot("bag", "BAG", K.BLUE, 42.0, 18))
	_slots.append(_slot("menu", "MENU", K.MUTED, 42.0, 16))
	for i in 5:
		_slots.append(_slot("qb%d" % i, str(i + 1), K.PINK, 35.0, 15))

	# ATK is held: pressed while the finger is down (game attacks while btn_touch >= 0).
	var atk: Button = _slots[0]["btn"]
	atk.button_down.connect(func() -> void:
		if game != null:
			game.btn_touch = 999)
	atk.button_up.connect(func() -> void:
		if game != null:
			game.btn_touch = -1)
	(_slots[1]["btn"] as Button).pressed.connect(func() -> void:
		if game != null:
			game.act())
	(_slots[2]["btn"] as Button).pressed.connect(func() -> void:
		if game != null:
			game._open_pause(2))
	(_slots[3]["btn"] as Button).pressed.connect(func() -> void:
		if game != null:
			game._open_pause(0))
	for i in 5:
		var idx := i
		(_slots[4 + i]["btn"] as Button).pressed.connect(func() -> void:
			if game != null:
				game.bag_use(20 + idx))
	_refresh()


func _slot(key: String, text: String, col: Color, r: float, fs: int) -> Dictionary:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = ""
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, empty)
	b.size = Vector2(r * 2.0, r * 2.0)
	add_child(b)
	return {"key": key, "text": text, "col": col, "r": r, "fs": fs, "c": Vector2.ZERO, "btn": b, "show": true}


## Recompute every button position from the viewport. Runs every frame, so nothing depends on resize signals.
func _refresh() -> void:
	var vp := get_viewport_rect().size
	if size != vp:
		size = vp
	if game == null:
		return
	var centres: Array = [game.atk_pos(vp), game.act_pos(vp), game.bag_pos(vp), game.menu_pos(vp)]
	for i in 5:
		centres.append(game.qb_pos(i, vp))
	for i in _slots.size():
		var s: Dictionary = _slots[i]
		s["c"] = centres[i]
		var b: Button = s["btn"]
		var r := float(s["r"])
		b.position = (s["c"] as Vector2) - Vector2(r, r)
		b.size = Vector2(r * 2.0, r * 2.0)
	# Quickbar labels show the item abbreviation and count.
	if game.inv.size() >= 25:
		for i in 5:
			var st = game.inv[20 + i]
			var label := str(i + 1)
			if st != null:
				var d: Dictionary = ITEMS.get_item(str(st["id"]))
				label = "%s\n%d" % [str(d.get("abbr", "?")), int(st["n"])]
			_slots[4 + i]["text"] = label
	# Context button: only shown when something can be done here.
	_slots[1]["show"] = game.act_label() != ""
	(_slots[1]["btn"] as Button).visible = bool(_slots[1]["show"])


func _process(_delta: float) -> void:
	_refresh()
	queue_redraw()


## True when a touch at p lands on one of the buttons (so the stick must ignore it).
func hit(p: Vector2) -> bool:
	for s in _slots:
		if not bool(s["show"]):
			continue
		var c: Vector2 = s["c"]
		if p.distance_to(c) <= float(s["r"]) + 10.0:
			return true
	return false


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
	# Direction marks on the ring, as on the reference layout.
	for d in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		var tip: Vector2 = base + d * (STICK_R - 12.0)
		var side := Vector2(-d.y, d.x) * 9.0
		draw_colored_polygon(PackedVector2Array([tip + d * 8.0, tip - side, tip + side]), Color(1, 1, 1, 0.4))

	# Touch buttons: solid discs with a white rim and a label.
	for sl in _slots:
		if not bool(sl["show"]):
			continue
		var c: Vector2 = sl["c"]
		var r := float(sl["r"])
		var col: Color = sl["col"]
		var a := 0.82
		draw_circle(c + Vector2(0, 5), r, Color(0, 0, 0, 0.4))
		draw_circle(c, r, Color(0.09, 0.14, 0.2, a))
		draw_arc(c, r - 6.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, a), 5.0)
		draw_arc(c, r, 0.0, TAU, 40, Color(0.75, 0.9, 1.0, 0.85), 3.0)
		var lines: PackedStringArray = str(sl["text"]).split("\n")
		var fs := int(sl["fs"])
		var y0 := c.y + fs * 0.35 - (lines.size() - 1) * fs * 0.6
		for li in lines.size():
			draw_string(font, Vector2(c.x - r, y0 + li * fs * 1.2), lines[li], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color.WHITE)

	# Right aim stick: ring at the touch point, knob where the finger is.
	if game.aim_touch >= 0:
		var ac: Vector2 = game.aim_center
		var av: Vector2 = game.aim_vec
		var ready: bool = av.length() >= 0.25
		draw_circle(ac, 90.0, Color(1, 1, 1, 0.08))
		draw_arc(ac, 90.0, 0.0, TAU, 56, Color(1, 1, 1, 0.3), 3.0)
		var ring_col := Color(1.0, 0.85, 0.4, 0.9) if ready else Color(1, 1, 1, 0.35)
		draw_arc(ac, 25.0, 0.0, TAU, 32, ring_col, 4.0)
		draw_circle(ac + av * 90.0, 26.0, Color(1, 1, 1, 0.45))

	# Status card
	draw_rect(Rect2(16, 16, 340, 104), Color(0, 0, 0, 0.42))
	var hp_max := int(game.hp_max)
	for i in mini(hp_max, 12):
		var hc := Color("#ff4d6d") if i < int(game.hp) else Color(1, 1, 1, 0.18)
		draw_rect(Rect2(32 + i * 24, 30, 18, 18), hc)
	var cls: Dictionary = game.cls
	var nm := LOC.pair(str(cls["name"]), str(cls["name_th"]))
	draw_string(font, Vector2(32, 84), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	draw_string(font, Vector2(32, 108), "%s  %d" % [LOC.t("kills"), int(game.kills)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.8))

	# Message
	var msg_t := float(game.msg_t)
	if msg_t > 0.0:
		draw_string(font, Vector2(s.x * 0.5 - 300.0, 120.0), str(game.msg), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1, 1, 1, clampf(msg_t, 0.0, 1.0)))
