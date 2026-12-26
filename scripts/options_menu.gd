extends Control
## Options: language, left-handed touch layout and hints. Used full screen and inside the pause menu.

signal request(action: String, data: Dictionary)

const K := preload("res://scripts/ui_kit.gd")
const LOC := preload("res://scripts/loc.gd")
const S := preload("res://scripts/settings.gd")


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
	v.add_theme_constant_override("separation", 20)
	root.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	v.add_child(head)
	var back := K.button(LOC.t("back"), K.MUTED, 180.0)
	back.pressed.connect(func() -> void: request.emit("back", {}))
	head.add_child(back)
	var title := K.title_label(LOC.t("options"), 44)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", K.panel_box(0.9, 22))
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	build_rows(box, func() -> void: request.emit("refresh", {}))
	K.fade_in(root, 0.3)


## Shared rows. `refresh` is called after any change so the owner can redraw its text.
static func build_rows(box: VBoxContainer, refresh: Callable) -> void:
	var lang_btn := K.button("ENGLISH" if S.lang == "en" else "ไทย", K.BLUE, 260.0)
	lang_btn.pressed.connect(_toggle_lang.bind(refresh))
	box.add_child(_row(LOC.t("language"), lang_btn))

	var hand_btn := K.button(LOC.t("on") if S.left_handed else LOC.t("off"), K.TEAL if S.left_handed else K.MUTED, 260.0)
	hand_btn.pressed.connect(_toggle_hand.bind(refresh))
	box.add_child(_row(LOC.t("left_hand"), hand_btn))

	var hint_btn := K.button(LOC.t("on") if S.show_hints else LOC.t("off"), K.TEAL if S.show_hints else K.MUTED, 260.0)
	hint_btn.pressed.connect(_toggle_hints.bind(refresh))
	box.add_child(_row(LOC.t("hints"), hint_btn))

	var note := K.label(LOC.t("touch_note"), 20, K.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)


static func _row(text: String, right: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var l := K.label(text, 28)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(right)
	return h


static func _toggle_lang(refresh: Callable) -> void:
	S.lang = "th" if S.lang == "en" else "en"
	S.save_settings()
	refresh.call()


static func _toggle_hand(refresh: Callable) -> void:
	S.left_handed = not S.left_handed
	S.save_settings()
	refresh.call()


static func _toggle_hints(refresh: Callable) -> void:
	S.show_hints = not S.show_hints
	S.save_settings()
	refresh.call()
