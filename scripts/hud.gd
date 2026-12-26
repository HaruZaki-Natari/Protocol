extends Control
## Phone HUD: floating stick (left half), ATK button (bottom right), status text.

const VERSION := "0.0.1"

var main: Node2D = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if main == null:
		return
	var s := size
	var font := get_theme_default_font()
	var active: bool = main.stick_touch >= 0
	var base: Vector2 = main.stick_center if active else Vector2(150.0, s.y - 150.0)
	draw_circle(base, 90.0, Color(1, 1, 1, 0.18 if active else 0.08))
	draw_arc(base, 90.0, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	var knob: Vector2 = base + main.stick * 60.0
	draw_circle(knob, 38.0, Color(1, 1, 1, 0.45))

	var bc := Vector2(s.x - 150.0, s.y - 150.0)
	var pressed: bool = main.btn_touch >= 0
	draw_circle(bc, 80.0, Color(0.95, 0.45, 0.2, 0.8 if pressed else 0.45))
	draw_arc(bc, 80.0, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 4.0)
	draw_string(font, bc + Vector2(-34.0, 10.0), "ATK", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)

	draw_string(font, Vector2(24.0, 40.0), "Protocol %s" % VERSION, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9))
	draw_string(font, Vector2(24.0, 70.0), "Slimes defeated: %d" % main.kills, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.8))
