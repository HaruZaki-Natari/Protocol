extends Control
## New game: pick a starting class, a world size and an optional seed.

signal request(action: String, data: Dictionary)

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const CLASSES := preload("res://scripts/classes.gd")

## [label key, world size in tiles]. Sizes are multiples of 20 so every town block fits.
const SIZES := [["small", 120], ["normal", 240], ["large", 400]]

var _size_idx := 1
var _class_idx := 0
var _size_btns: Array = []
var _class_btns: Array = []
var _seed_edit: LineEdit
var _info: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.1, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		root.add_theme_constant_override(side, 36)
	add_child(root)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	root.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	v.add_child(head)
	var back := K.button(LOC.t("back"), K.MUTED, 180.0)
	back.pressed.connect(func() -> void: request.emit("back", {}))
	head.add_child(back)
	var title := K.title_label(LOC.t("new_game"), 44)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	v.add_child(body)

	# Left: classes
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", K.panel_box(0.9, 22))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 14)
	left.add_child(lv)
	lv.add_child(K.label(LOC.t("choose_class"), 28))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	lv.add_child(grid)
	for i in CLASSES.LIST.size():
		var c: Dictionary = CLASSES.LIST[i]
		var b := K.button(LOC.pair(str(c["name"]), str(c["name_th"])), Color(str(c["color"])), 300.0)
		b.pressed.connect(_pick_class.bind(i))
		grid.add_child(b)
		_class_btns.append(b)
	_info = K.label("", 21, K.MUTED)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(0, 150)
	lv.add_child(_info)

	# Right: world
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", K.panel_box(0.9, 22))
	right.custom_minimum_size = Vector2(470, 0)
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	right.add_child(rv)
	rv.add_child(K.label(LOC.t("world_size"), 28))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	rv.add_child(srow)
	for i in SIZES.size():
		var sb := K.button(LOC.t(str(SIZES[i][0])), K.BLUE, 120.0)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.pressed.connect(_pick_size.bind(i))
		srow.add_child(sb)
		_size_btns.append(sb)
	rv.add_child(K.label(LOC.t("seed"), 28))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	rv.add_child(seed_row)
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "auto"
	_seed_edit.max_length = 16
	_seed_edit.custom_minimum_size = Vector2(0, 76)
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.add_theme_font_override("font", K.font())
	_seed_edit.add_theme_font_size_override("font_size", 28)
	seed_row.add_child(_seed_edit)
	var rnd := K.button(LOC.t("random"), K.TEAL, 170.0)
	rnd.pressed.connect(_roll_seed)
	seed_row.add_child(rnd)
	var start := K.button(LOC.t("start"), K.ACCENT, 420.0)
	start.pressed.connect(_start)
	rv.add_child(start)

	_pick_size(_size_idx)
	_pick_class(_class_idx)
	K.fade_in(root, 0.3)


func _pick_size(i: int) -> void:
	_size_idx = i
	for j in _size_btns.size():
		_size_btns[j].modulate = Color.WHITE if j == i else Color(1, 1, 1, 0.45)


func _pick_class(i: int) -> void:
	_class_idx = i
	for j in _class_btns.size():
		_class_btns[j].modulate = Color.WHITE if j == i else Color(1, 1, 1, 0.5)
	var c: Dictionary = CLASSES.LIST[i]
	var l1 := LOC.pair(str(c["blurb"]), str(c["blurb_th"]))
	var l2 := "HP %d  ·  Speed %.2f  ·  Damage %d" % [int(c["hp"]), float(c["speed"]), int(c["damage"])]
	var l3 := "%s: %s" % [LOC.t("kit"), LOC.pair(str(c["kit"]), str(c["kit_th"]))]
	var l4 := "%s: %s" % [LOC.t("quest"), LOC.pair(str(c["quest"]), str(c["quest_th"]))]
	_info.text = "\n".join([l1, l2, l3, l4])


func _roll_seed() -> void:
	_seed_edit.text = str(randi() % 900000 + 100000)


func _start() -> void:
	var raw := _seed_edit.text.strip_edges()
	var seed_val := absi(raw.hash()) % 1000000007 if raw != "" else randi() % 1000000007
	var cid := str(CLASSES.LIST[_class_idx]["id"])
	request.emit("start", {"seed": seed_val, "size": int(SIZES[_size_idx][1]), "class": cid})
