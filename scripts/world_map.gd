extends CanvasLayer

## Full city map (MAP button / M). Shows districts, shops, the active job, and the hero.
## The map image is built once from the same layout the world uses, so it always matches.

const CELLS_W := 4500
const CELLS_H := 6000
const BLOCK := 8
const MAP_W := 9000.0
const MAP_H := 12000.0
const K_ROAD := 0
const K_SIDEWALK := 1
const K_PARK := 2
const K_BUILDING := 3
const K_WATER := 4
const SCREEN_W := 1280.0
const MAP_RECT := Rect2(407.0, 26.0, 466.0, 620.0)
const ZONE_COLORS := [
	Color(0.36, 0.44, 0.62),   # downtown
	Color(0.7, 0.58, 0.44),    # residential
	Color(0.44, 0.44, 0.42),   # industrial
	Color(0.3, 0.6, 0.32),     # park
	Color(0.7, 0.42, 0.56),    # strip
]
const ZONE_NAMES := ["DOWNTOWN", "RESIDENTIAL", "INDUSTRIAL", "PARKS", "SHOPPING STRIP"]

var world = null
var _view: Control
var _open := false


func setup(w) -> void:
	world = w
	layer = 42
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# Gold frame around the map, like a printed city plan.
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", _frame_box())
	frame.position = MAP_RECT.position - Vector2(8.0, 8.0)
	frame.size = MAP_RECT.size + Vector2(16.0, 16.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	var tex := TextureRect.new()
	tex.texture = ImageTexture.create_from_image(_build_image())
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.position = MAP_RECT.position
	tex.size = MAP_RECT.size
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex)

	_view = Control.new()
	_view.position = MAP_RECT.position
	_view.size = MAP_RECT.size
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_dots)
	add_child(_view)

	var kicker := Label.new()
	kicker.text = "CITY PLAN"
	kicker.position = Vector2(407.0, 0.0)
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", UIStyle.GOLD)
	add_child(kicker)
	var title := Label.new()
	title.text = "CITY MAP"
	title.position = Vector2(407.0, 14.0)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	add_child(title)

	# Legend card: each district with its colour chip, then the marker key.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.panel_box(14))
	card.position = Vector2(892.0, 120.0)
	add_child(card)
	var legend := VBoxContainer.new()
	legend.add_theme_constant_override("separation", 10)
	card.add_child(legend)
	var head := Label.new()
	head.text = "DISTRICTS"
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", UIStyle.GOLD)
	legend.add_child(head)
	for i in ZONE_NAMES.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		legend.add_child(row)
		var chip := ColorRect.new()
		chip.color = ZONE_COLORS[i]
		chip.custom_minimum_size = Vector2(14.0, 14.0)
		row.add_child(chip)
		var l := Label.new()
		l.text = ZONE_NAMES[i]
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", ZONE_COLORS[i].lightened(0.25))
		row.add_child(l)
	var key := Label.new()
	key.text = "◆ shops in their colour\n● you    ◻ bank\n○ job marker"
	key.add_theme_font_size_override("font_size", 14)
	key.add_theme_color_override("font_color", Color(0.8, 0.8, 0.84))
	legend.add_child(key)

	var close := UIStyle.button("CLOSE", 22, Vector2(220.0, 56.0))
	close.position = Vector2(SCREEN_W * 0.5 - 110.0, 652.0)
	close.pressed.connect(_close)
	add_child(close)


func _build_image() -> Image:
	var bw := ceili(float(CELLS_W) / BLOCK)
	var bh := ceili(float(CELLS_H) / BLOCK)
	var img := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	for by in bh:
		for bx in bw:
			var gx: int = bx * BLOCK + 4
			var gy: int = by * BLOCK + 4
			var k: int = world.kind_at(gx, gy)
			var col := Color(0.24, 0.25, 0.28)
			match k:
				K_SIDEWALK:
					col = Color(0.5, 0.5, 0.52)
				K_PARK:
					col = ZONE_COLORS[3]
				K_WATER:
					col = Color(0.3, 0.6, 0.9)
				K_BUILDING:
					var z: int = world.zone_at(gx, gy)
					col = ZONE_COLORS[z].darkened(0.1)
			img.set_pixel(bx, by, col)
	return img


func _draw_dots() -> void:
	if world == null or world.player == null:
		return
	var sz := _view.size
	var to_view := func(p: Vector3) -> Vector2:
		return Vector2(p.x / MAP_W * sz.x, p.z / MAP_H * sz.y)
	for s in world.shops:
		var q: Vector2 = to_view.call(s["pos"])
		_view.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), s["color"])
	for b in world.banks:
		if is_instance_valid(b):
			var bq: Vector2 = to_view.call(b.global_position)
			_view.draw_rect(Rect2(bq - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.82, 0.3))
	if world.missions and not world.missions.current.is_empty():
		var mq: Vector2 = to_view.call(world.missions.current["pos"])
		_view.draw_arc(mq, 6.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.3), 2.0)
	var pq: Vector2 = to_view.call(world.player.global_position)
	# The hero's marker pulses so it is easy to find on the plan.
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	_view.draw_circle(pq, 5.0, Color.WHITE)
	_view.draw_arc(pq, 9.0 + pulse * 6.0, 0.0, TAU, 24, Color(1, 1, 1, 0.75 - pulse * 0.5), 2.0)


func _process(_delta: float) -> void:
	if world == null:
		return
	if _open:
		_view.queue_redraw()
		if Input.is_action_just_pressed("open_map") or Input.is_action_just_pressed("ui_cancel"):
			_close()
	elif Input.is_action_just_pressed("open_map") and world.in_run() and not get_tree().paused:
		_open = true
		visible = true
		get_tree().paused = true


func _close() -> void:
	_open = false
	visible = false
	get_tree().paused = false


func _frame_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.1, 0.96)
	sb.border_color = UIStyle.GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
	sb.shadow_size = 16
	return sb
