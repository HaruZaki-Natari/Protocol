extends Control
## Pause menu, phone style: STATUS, MAP and SETTINGS tabs, with CONTINUE / SAVE / TITLE.

signal resume_requested
signal save_requested
signal title_requested

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const OPT := preload("res://scripts/options_menu.gd")

var game = null
var _tabs: Array = []
var _pages: Array = []
var _stats: Label
var _map_view: Control
var _settings: VBoxContainer
var _tab := 0
var _panel: Control


func _ready() -> void:
	_build()


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", K.panel_box(0.96, 26))
	_panel.custom_minimum_size = Vector2(1000, 560)
	_panel.pivot_offset = Vector2(500, 280)
	center.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	_panel.add_child(v)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	v.add_child(tabs)
	var names: Array = [LOC.t("status"), LOC.t("map"), LOC.t("settings")]
	for i in 3:
		var b := K.button(str(names[i]), K.MUTED, 300.0)
		b.custom_minimum_size.y = 70.0
		b.pressed.connect(_select_tab.bind(i))
		tabs.add_child(b)
		_tabs.append(b)

	var stack := Control.new()
	stack.custom_minimum_size = Vector2(940, 300)
	v.add_child(stack)

	var p0 := MarginContainer.new()
	p0.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(p0)
	_stats = K.label("", 26, K.TEXT)
	p0.add_child(_stats)
	_pages.append(p0)

	_map_view = Control.new()
	_map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_view.draw.connect(_draw_map)
	stack.add_child(_map_view)
	_pages.append(_map_view)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(scroll)
	_settings = VBoxContainer.new()
	_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings.add_theme_constant_override("separation", 14)
	scroll.add_child(_settings)
	_pages.append(scroll)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 14)
	v.add_child(bar)
	var cont := K.button(LOC.t("continue"), K.ACCENT, 320.0)
	cont.pressed.connect(func() -> void: resume_requested.emit())
	bar.add_child(cont)
	var sv := K.button(LOC.t("save"), K.TEAL, 240.0)
	sv.pressed.connect(func() -> void: save_requested.emit())
	bar.add_child(sv)
	var tt := K.button(LOC.t("title"), K.PINK, 240.0)
	tt.pressed.connect(func() -> void: title_requested.emit())
	bar.add_child(tt)

	_select_tab(_tab)


func open(tab := 0) -> void:
	visible = true
	_select_tab(tab)
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	_panel.scale = Vector2(0.92, 0.92)
	var tw2: Tween = create_tween()
	tw2.tween_property(_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _select_tab(i: int) -> void:
	_tab = i
	for j in _pages.size():
		_pages[j].visible = j == i
	for j in _tabs.size():
		_tabs[j].modulate = Color.WHITE if j == i else Color(0.72, 0.7, 0.85, 1.0)
	if i == 0:
		_refresh_stats()
	elif i == 1:
		_map_view.queue_redraw()
	else:
		_rebuild_settings()


func _rebuild_settings() -> void:
	for c in _settings.get_children():
		_settings.remove_child(c)
		c.queue_free()
	OPT.build_rows(_settings, _on_settings_changed)


func _on_settings_changed() -> void:
	# Language affects every label here, so rebuild the whole menu and stay on Settings.
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_tabs.clear()
	_pages.clear()
	_build()
	_select_tab(2)


func _refresh_stats() -> void:
	if game == null:
		return
	var c: Dictionary = game.cls
	var nm := LOC.pair(str(c["name"]), str(c["name_th"]))
	_stats.text = "%s\n\n%s  %d / %d\n%s  %.2f\n%s  %d\n%s  %d\n\nseed  %d\nworld  %d × %d %s\nhero  (%d, %d)" % [
		nm,
		LOC.t("hp"), int(game.hp), int(game.hp_max),
		LOC.t("speed"), float(c["speed"]),
		LOC.t("damage"), int(c["damage"]),
		LOC.t("kills"), int(game.kills),
		int(game.world_seed),
		int(game.map_tiles), int(game.map_tiles), LOC.t("tiles"),
		int(game.hero.x / 32.0), int(game.hero.y / 32.0),
	]


func _draw_map() -> void:
	if game == null or game.map_tex == null:
		return
	var sz := _map_view.size
	_map_view.draw_texture_rect(game.map_tex, Rect2(Vector2.ZERO, sz), false)
	var p: Vector2 = game.hero / (float(game.map_tiles) * 32.0) * sz
	_map_view.draw_circle(p, 9.0, Color.WHITE)
	_map_view.draw_arc(p, 15.0, 0.0, TAU, 24, K.ACCENT, 3.0)


func _process(_delta: float) -> void:
	if not visible:
		return
	if _tab == 0:
		_refresh_stats()
	elif _tab == 1:
		_map_view.queue_redraw()
