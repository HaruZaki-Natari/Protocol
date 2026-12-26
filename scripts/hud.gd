extends Control
## Phone HUD: floating stick, ATK button, MENU button, hearts, class line and messages.

const S := preload("res://scripts/settings.gd")
const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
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
