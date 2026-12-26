extends Control
## Shop window, phone style: the shop name, your money, and one BUY button per good.

signal closed

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const ITEMS := preload("res://scripts/items.gd")
const SHOPS := preload("res://scripts/shops.gd")

var game = null
var _shop := -1
var _title: Label
var _money: Label
var _rows: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", K.panel_box(0.96, 26))
	panel.custom_minimum_size = Vector2(760, 520)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	_title = K.title_label("", 52)
	v.add_child(_title)
	_money = K.label("", 26, K.TEAL)
	v.add_child(_money)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 300)
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 12)
	scroll.add_child(_rows)
	var close := K.button(LOC.t("shop_close"), K.PINK, 240.0)
	close.pressed.connect(func() -> void: closed.emit())
	v.add_child(close)
	visible = false


func open(shop: int) -> void:
	_shop = shop
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	refresh()


func refresh() -> void:
	if game == null or _shop < 0:
		return
	var sh: Dictionary = SHOPS.get_shop(_shop)
	_title.text = LOC.pair(str(sh["name"]), str(sh["name_th"]))
	_money.text = "%s: $%d" % [LOC.t("money_now"), int(game.money)]
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for g in sh["goods"]:
		var id := str(g[0])
		var price := int(g[1])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_rows.add_child(row)
		var nm := K.label("%s   $%d" % [ITEMS.name_of(id), price], 26, K.TEXT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var buy := K.button(LOC.t("buy"), K.ACCENT, 200.0)
		buy.custom_minimum_size.y = 64.0
		buy.pressed.connect(_buy.bind(id, price))
		row.add_child(buy)
	

func _buy(id: String, price: int) -> void:
	if game == null:
		return
	game.shop_buy(id, price)
	refresh()
