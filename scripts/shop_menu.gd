extends CanvasLayer

## Shop window: the shop's name and its three goods. Buy with a tap or A, close with B or BACK.
## Opened by pressing Y at a shop door. The world stays paused while it is open.

signal closed

const GOLD := Color(0.95, 0.75, 0.35)
const TEXT := Color(0.94, 0.93, 0.9)
const DIM := Color(0.6, 0.62, 0.68)

var world = null
var _title: Label
var _cash: Label
var _list: VBoxContainer
var _msg: Label
var _info: Dictionary = {}


func _ready() -> void:
	layer = 37
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -330.0
	panel.offset_right = 330.0
	panel.offset_top = -260.0
	panel.offset_bottom = 260.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.1, 0.14, 0.97)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	_title = _lbl(34, GOLD)
	v.add_child(_title)
	_cash = _lbl(20, Color(0.6, 1.0, 0.6))
	v.add_child(_cash)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	v.add_child(_list)
	_msg = _lbl(18, DIM)
	v.add_child(_msg)
	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(0.0, 56.0)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(close)
	v.add_child(back)


func _lbl(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func open(info: Dictionary) -> void:
	_info = info
	_title.text = str(info["name"])
	_msg.text = ""
	_refresh()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()


func _refresh() -> void:
	_cash.text = "$  %d" % world.money
	for c in _list.get_children():
		c.queue_free()
	var goods: Array = ShopGoods.for_type(int(_info["type"]))
	for i in goods.size():
		var g: Dictionary = goods[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_list.add_child(row)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		var name_l := _lbl(22, TEXT)
		name_l.text = str(g["name"])
		txt.add_child(name_l)
		var desc_l := _lbl(16, DIM)
		desc_l.text = str(g["desc"])
		txt.add_child(desc_l)
		var b := Button.new()
		b.text = "$%d" % int(g["price"])
		b.custom_minimum_size = Vector2(150.0, 56.0)
		b.add_theme_font_size_override("font_size", 22)
		b.disabled = world.money < int(g["price"])
		b.pressed.connect(_buy.bind(i))
		row.add_child(b)


func _buy(i: int) -> void:
	Sfx.play_ui(self, "click")
	var g: Dictionary = ShopGoods.for_type(int(_info["type"]))[i]
	if world.buy_good(_info, i):
		_msg.text = "Bought %s" % g["name"]
		_refresh()
	else:
		_msg.text = "Not enough cash"


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
