extends Control
## Art test: the three isometric house sprites (small, medium, large) in a gallery.
## Opened from the title screen with ART TEST. Back returns to the title.

signal back_requested

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")

const HOUSES := [
	["res://art/test/house_iso_cutaway.png", "Small house", "บ้านเล็ก", "Bedroom, kitchen, living room"],
	["res://art/test/house_iso_medium.png", "Medium house", "บ้านกลาง", "Bedroom, bathroom, living room, kitchen"],
	["res://art/test/house_iso_large.png", "Large house", "บ้านใหญ่", "Two bedrooms, bathroom, kitchen, dining, living room"],
]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color("#0b0a18")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 40
	v.offset_right = -40
	v.offset_top = 30
	v.offset_bottom = -30
	v.add_theme_constant_override("separation", 20)
	add_child(v)

	v.add_child(K.title_label("ISO ART TEST", 64))
	v.add_child(K.label("Isometric house sprites  ·  AI-generated, same style", 22, K.TEAL))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	v.add_child(row)

	for h in HOUSES:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", K.panel_box(0.9, 20))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 10)
		card.add_child(c)
		var tr := TextureRect.new()
		tr.texture = load(str(h[0])) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tr.custom_minimum_size = Vector2(0, 300)
		c.add_child(tr)
		c.add_child(K.label(LOC.pair(str(h[1]), str(h[2])), 28, K.ACCENT))
		c.add_child(K.label(str(h[3]), 18, K.MUTED))

	var back := K.button(LOC.t("back"), K.PINK, 280.0)
	back.pressed.connect(func() -> void: back_requested.emit())
	v.add_child(back)
