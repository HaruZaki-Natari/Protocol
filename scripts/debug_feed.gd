extends CanvasLayer
class_name DebugFeed

## Chat-style notice feed for testing. Bubbles pop up top-left, like a chat:
##   DebugFeed.say("text")   normal event, fades after a few seconds
##   DebugFeed.warn("text")  something odd, fades after a few seconds
##   DebugFeed.error("text") problem, stays until you tap it
## Tap a bubble to dismiss it. Every message is also printed to the log.

const LIFE := 7.0
const MAX_BUBBLES := 6
const WIDTH := 600.0

const BG_SAY := Color(0.12, 0.16, 0.24, 0.92)
const BG_WARN := Color(0.45, 0.32, 0.08, 0.94)
const BG_ERROR := Color(0.5, 0.06, 0.06, 0.96)

static var inst: DebugFeed = null

var _box: VBoxContainer


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	inst = self
	_box = VBoxContainer.new()
	_box.position = Vector2(14.0, 14.0)
	_box.custom_minimum_size = Vector2(WIDTH, 0.0)
	_box.add_theme_constant_override("separation", 6)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)


func _exit_tree() -> void:
	if inst == self:
		inst = null


static func say(text: String) -> void:
	print("[feed] ", text)
	_push(text, BG_SAY, true)


static func warn(text: String) -> void:
	print("[feed:warn] ", text)
	_push(text, BG_WARN, true)


static func error(text: String) -> void:
	print("[feed:error] ", text)
	_push(text, BG_ERROR, false)


static func _push(text: String, bg: Color, fade: bool) -> void:
	if inst == null or not is_instance_valid(inst):
		return
	inst._add(text, bg, fade)


func _add(text: String, bg: Color, fade: bool) -> void:
	while _box.get_child_count() >= MAX_BUBBLES:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.add_child(panel)

	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(WIDTH - 24.0, 0.0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)

	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed):
			panel.queue_free())

	if fade:
		var tw := create_tween()
		tw.tween_interval(LIFE)
		tw.tween_property(panel, "modulate:a", 0.0, 0.6)
		tw.tween_callback(panel.queue_free)
