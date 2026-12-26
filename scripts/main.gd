extends Node2D
## App controller: title screen, new game, load game, options, and the open world.

const K := preload("res://scripts/ui_kit.gd")
const S := preload("res://scripts/settings.gd")
const SAVE := preload("res://scripts/save_system.gd")
const TITLE := preload("res://scripts/title_menu.gd")
const NEW_GAME := preload("res://scripts/new_game_menu.gd")
const LOAD_MENU := preload("res://scripts/load_menu.gd")
const OPTIONS := preload("res://scripts/options_menu.gd")
const GAME := preload("res://scripts/game.gd")
const ISO_TEST := preload("res://scripts/iso_test.gd")

var ui: CanvasLayer
var fade: ColorRect
var screen = null
var game = null


func _ready() -> void:
	S.load_settings()
	var th := Theme.new()
	th.default_font = K.font()
	th.default_font_size = 24
	get_window().theme = th

	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)

	show_title()
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 0.0, 0.7)


func _clear() -> void:
	if game != null:
		game.queue_free()
		game = null
	if screen != null:
		screen.queue_free()
		screen = null


func _set_screen(c: Control) -> void:
	screen = c
	ui.add_child(c)
	K.fade_in(c, 0.3)


func show_title() -> void:
	_clear()
	var t = TITLE.new()
	t.request.connect(_on_title)
	_set_screen(t)


func _on_title(action: String, data: Dictionary) -> void:
	match action:
		"new":
			show_new()
		"load":
			show_load()
		"resume":
			var slot := int(data.get("slot", 0))
			start_game({}, SAVE.read(slot), slot)
		"options":
			show_options()
		"art":
			show_art()
		"quit":
			get_tree().quit()


func show_art() -> void:
	_clear()
	var a = ISO_TEST.new()
	a.back_requested.connect(show_title)
	_set_screen(a)


func show_new() -> void:
	_clear()
	var n = NEW_GAME.new()
	n.request.connect(_on_new)
	_set_screen(n)


func _on_new(action: String, data: Dictionary) -> void:
	if action == "start":
		start_game(data, {}, SAVE.free_slot())
	else:
		show_title()


func show_load() -> void:
	_clear()
	var l = LOAD_MENU.new()
	l.request.connect(_on_load)
	_set_screen(l)


func _on_load(action: String, data: Dictionary) -> void:
	var slot := int(data.get("slot", 0))
	match action:
		"load":
			start_game({}, SAVE.read(slot), slot)
		"delete":
			SAVE.delete(slot)
			show_load()
		_:
			show_title()


func show_options() -> void:
	_clear()
	var o = OPTIONS.new()
	o.request.connect(_on_options)
	_set_screen(o)


func _on_options(action: String, _data: Dictionary) -> void:
	if action == "refresh":
		show_options()
	else:
		show_title()


func start_game(params: Dictionary, save: Dictionary, slot: int) -> void:
	_clear()
	game = GAME.new()
	add_child(game)
	game.to_title.connect(show_title)
	game.setup(params, save, slot)
	fade.modulate.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 0.0, 0.5)
