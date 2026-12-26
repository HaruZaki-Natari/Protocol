extends CanvasLayer

## Class picker shown at the start of every run and after a knockout.
## Emits chosen(class_id) when a card is tapped or clicked.
## Each card has its own accent colour, a glowing pedestal behind the hero, and stat bars
## that are scaled against the strongest class, so the four classes compare at a glance.

signal chosen(class_id: String)

const CARD_SIZE := Vector2(232.0, 392.0)
const ACCENT := {
	"drifter": Color(0.95, 0.5, 0.32),
	"thief": Color(0.45, 0.62, 1.0),
	"gorilla": Color(0.85, 0.62, 0.36),
	"cultist": Color(0.78, 0.45, 0.95),
}
const BAR_KEYS := [["HP", "hp"], ["SPEED", "speed"], ["MELEE", "melee"], ["BOLT", "fire_dmg"]]


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS

	var bg := TextureRect.new()
	bg.texture = load("res://art/game/title_bg.png") as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	center.add_child(col)

	var kicker := Label.new()
	kicker.text = "SELECT YOUR HERO"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 16)
	kicker.add_theme_color_override("font_color", UIStyle.GOLD)
	col.add_child(kicker)

	var title := Label.new()
	title.text = "CHOOSE YOUR CLASS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 4)
	col.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)

	var i := 0
	for def in Classes.LIST:
		var card := _card(def)
		row.add_child(card)
		card.modulate.a = 0.0
		card.create_tween().tween_property(card, "modulate:a", 1.0, 0.35).set_delay(0.08 * i)
		i += 1

	var hint := Label.new()
	hint.text = "Tap a class to start the run.  Your choice sets your stats, starting items and side quest."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.7, 0.72, 0.78))
	col.add_child(hint)


func _card(def: Dictionary) -> Control:
	var accent: Color = ACCENT.get(def["id"], UIStyle.GOLD)
	var btn := Button.new()
	btn.custom_minimum_size = CARD_SIZE
	btn.focus_mode = Control.FOCUS_ALL
	btn.pivot_offset = CARD_SIZE * 0.5
	btn.add_theme_stylebox_override("normal", _card_box(accent, 0.35, 2))
	btn.add_theme_stylebox_override("hover", _card_box(accent, 0.6, 3))
	btn.add_theme_stylebox_override("focus", _card_box(accent, 0.6, 3))
	btn.add_theme_stylebox_override("pressed", _card_box(accent, 0.8, 3))
	btn.mouse_entered.connect(func() -> void: _lift(btn, 1.04))
	btn.mouse_exited.connect(func() -> void: _lift(btn, 1.0))
	btn.button_down.connect(func() -> void: _lift(btn, 0.97))
	btn.button_up.connect(func() -> void: _lift(btn, 1.04 if btn.is_hovered() else 1.0))
	btn.pressed.connect(func() -> void:
		Sfx.play_ui(self, "click")
		chosen.emit(def["id"]))

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14.0
	v.offset_top = 14.0
	v.offset_right = -14.0
	v.offset_bottom = -14.0
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	btn.add_child(v)

	# Pedestal: a dim disc in the class colour behind the portrait.
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0.0, 150.0)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stage)
	var disc := Panel.new()
	disc.add_theme_stylebox_override("panel", _disc_box(accent))
	disc.set_anchors_preset(Control.PRESET_CENTER)
	disc.offset_left = -62.0
	disc.offset_right = 62.0
	disc.offset_top = -62.0
	disc.offset_bottom = 62.0
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(disc)

	var pic := TextureRect.new()
	pic.texture = load(def["sprite"]) as Texture2D
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(pic)

	var name_l := Label.new()
	name_l.text = str(def["name"]).to_upper()
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 24)
	name_l.add_theme_color_override("font_color", accent.lightened(0.35))
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)

	var desc := Label.new()
	desc.text = str(def["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.custom_minimum_size = Vector2(190.0, 52.0)
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.84, 0.85, 0.9))
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(desc)

	for pair in BAR_KEYS:
		v.add_child(_bar(str(pair[0]), float(def[pair[1]]), _max_of(pair[1]), accent))
	return btn


## One stat line: a label and a bar scaled to the strongest class.
func _bar(label: String, value: float, top: float, accent: Color) -> Control:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(62.0, 0.0)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.7, 0.72, 0.78))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	var track := ColorRect.new()
	track.color = Color(0.1, 0.11, 0.15)
	track.custom_minimum_size = Vector2(130.0, 10.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(track)
	var fill := ColorRect.new()
	fill.color = accent
	fill.position = Vector2.ZERO
	fill.size = Vector2(130.0 * clampf(value / maxf(top, 0.001), 0.0, 1.0), 10.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	return h


func _max_of(key: String) -> float:
	var m := 0.0
	for def in Classes.LIST:
		m = maxf(m, float(def[key]))
	return m


func _card_box(accent: Color, edge_alpha: float, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.14, 0.96)
	sb.border_color = Color(accent.r, accent.g, accent.b, edge_alpha + 0.4)
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.25)
	sb.shadow_size = 14
	return sb


func _disc_box(accent: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, 0.22)
	sb.set_corner_radius_all(64)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.5)
	sb.set_border_width_all(2)
	return sb


func _lift(b: Control, s: float) -> void:
	if not is_instance_valid(b):
		return
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(s, s), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
