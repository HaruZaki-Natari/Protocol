extends Control
## Load game: the ten save slots, each showing its class, seed and save time.

signal request(action: String, data: Dictionary)

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const SAVE := preload("res://scripts/save_system.gd")
const CLASSES := preload("res://scripts/classes.gd")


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
	var title := K.title_label(LOC.t("load_game"), 44)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)

	var any := false
	for i in SAVE.SLOTS:
		var d: Dictionary = SAVE.read(i)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", K.panel_box(0.9, 16))
		list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		row.add_child(h)
		var info := K.label("", 24)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(info)
		if d.is_empty():
			info.text = "%s %d  ·  %s" % [LOC.t("slot"), i + 1, LOC.t("slot_empty")]
			info.modulate = Color(1, 1, 1, 0.45)
		else:
			any = true
			var c := CLASSES.find(str(d.get("class", "soldier")))
			var when := Time.get_datetime_string_from_unix_time(int(d.get("saved_at", 0.0))).replace("T", " ").substr(0, 16)
			info.text = "%s %d  ·  %s  ·  seed %s\n%s" % [LOC.t("slot"), i + 1, LOC.pair(str(c["name"]), str(c["name_th"])), str(d.get("seed", 0)), when]
			var lb := K.button(LOC.t("load"), K.TEAL, 170.0)
			lb.pressed.connect(_emit_slot.bind("load", i))
			h.add_child(lb)
			var db := K.button(LOC.t("delete"), K.PINK, 130.0)
			db.pressed.connect(_emit_slot.bind("delete", i))
			h.add_child(db)
	if not any:
		list.add_child(K.label(LOC.t("no_save"), 26, K.MUTED))
	K.fade_in(root, 0.3)


func _emit_slot(action: String, slot: int) -> void:
	request.emit(action, {"slot": slot})
