extends CanvasLayer

## Class picker shown at the start of every run and after a knockout.
## Emits chosen(class_id) when a card is tapped or clicked.

signal chosen(class_id: String)

const CARD_SIZE := Vector2(210.0, 330.0)


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.08, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	center.add_child(col)

	var title := Label.new()
	title.text = "CHOOSE YOUR CLASS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	col.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)

	for def in Classes.LIST:
		row.add_child(_card(def))


func _card(def: Dictionary) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = CARD_SIZE
	btn.focus_mode = Control.FOCUS_ALL
	btn.pressed.connect(func() -> void: chosen.emit(def["id"]))

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10.0
	v.offset_top = 10.0
	v.offset_right = -10.0
	v.offset_bottom = -10.0
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	btn.add_child(v)

	var pic := TextureRect.new()
	pic.texture = load(def["sprite"]) as Texture2D
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.custom_minimum_size = Vector2(0.0, 130.0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)

	var name_l := Label.new()
	name_l.text = def["name"]
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 22)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)

	var desc := Label.new()
	desc.text = def["desc"]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc.custom_minimum_size = Vector2(190.0, 60.0)
	desc.add_theme_font_size_override("font_size", 14)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(desc)

	var stats := Label.new()
	stats.text = "HP %d   SPEED %.2f\nMELEE %d   BOLT %d" % [def["hp"], def["speed"], def["melee"], def["fire_dmg"]]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 14)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stats)
	return btn
