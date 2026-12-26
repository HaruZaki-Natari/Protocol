extends Control
## Phone HUD: floating stick, ATK button, MENU button, hearts, class line and messages.

const S := preload("res://scripts/settings.gd")
const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const ITEMS := preload("res://scripts/items.gd")
const STICK_R := 90.0

var game = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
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

	# ATK
	var ac: Vector2 = game.atk_pos(s)
	var held: bool = game.btn_touch >= 0
	draw_circle(ac, 80.0, Color(0.98, 0.5, 0.2, 0.85 if held else 0.5))
	draw_arc(ac, 80.0, 0.0, TAU, 56, Color(1, 1, 1, 0.65), 4.0)
	draw_string(font, ac + Vector2(-40.0, 12.0), "ATK", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)

	# ACT: interact with what is in reach (label shows what it is)
	var ap: Vector2 = game.act_pos(s)
	var lab: String = game.act_label()
	var can_act := lab != ""
	draw_circle(ap, 60.0, Color(0.2, 0.8, 0.7, 0.8 if can_act else 0.35))
	draw_arc(ap, 60.0, 0.0, TAU, 48, Color(1, 1, 1, 0.7), 4.0)
	draw_string(font, ap + Vector2(-44.0, 10.0), LOC.t("act"), HORIZONTAL_ALIGNMENT_CENTER, 88, 28, Color.WHITE)
	if can_act:
		draw_string(font, ap + Vector2(-300.0, -74.0), lab, HORIZONTAL_ALIGNMENT_RIGHT, 280, 24, Color.WHITE)

	# BAG (opens the bag tab in the pause menu)
	var bc: Vector2 = game.bag_pos(s)
	draw_circle(bc, 40.0, Color(0.25, 0.45, 0.95, 0.75))
	draw_arc(bc, 40.0, 0.0, TAU, 40, Color(1, 1, 1, 0.6), 3.0)
	draw_string(font, bc + Vector2(-30.0, 8.0), LOC.t("bag"), HORIZONTAL_ALIGNMENT_CENTER, 60, 22, Color.WHITE)

	# Quickbar: bottom row of the bag, keys 1-5
	if game.inv.size() >= 25:
		for i in 5:
			var qc: Vector2 = game.qb_pos(i, s)
			var st = game.inv[20 + i]
			draw_circle(qc, 38.0, Color(0.05, 0.04, 0.1, 0.7))
			draw_arc(qc, 38.0, 0.0, TAU, 32, Color(1, 1, 1, 0.45), 3.0)
			if st != null:
				var d: Dictionary = ITEMS.get_item(str(st["id"]))
				draw_string(font, qc + Vector2(-34.0, 6.0), str(d.get("abbr", "?")), HORIZONTAL_ALIGNMENT_CENTER, 68, 18, Color.WHITE)
				draw_string(font, qc + Vector2(-34.0, 26.0), "x%d" % int(st["n"]), HORIZONTAL_ALIGNMENT_CENTER, 68, 16, Color(1, 1, 1, 0.8))
			draw_string(font, qc + Vector2(-38.0, -26.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.6))

	# MENU (top right, away from the other buttons)
	var mc: Vector2 = game.menu_pos(s)
	draw_circle(mc, 36.0, Color(0, 0, 0, 0.45))
	draw_arc(mc, 36.0, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
	draw_rect(Rect2(mc + Vector2(-12, -11), Vector2(8, 22)), Color.WHITE)
	draw_rect(Rect2(mc + Vector2(4, -11), Vector2(8, 22)), Color.WHITE)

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
