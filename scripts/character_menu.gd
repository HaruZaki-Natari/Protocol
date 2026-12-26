extends CanvasLayer

## Character menu: three tabs in a bag-style window. STATUS shows the hero's numbers,
## SKILLS is the skill tree (spend points from kills), BAG holds cash and item slots.
## Opened from the pause menu. B, Esc or CLOSE goes back to the pause menu.

const SKILLS := preload("res://scripts/skills.gd")
const MUTATIONS := preload("res://scripts/mutations.gd")

var world = null

const GOLD := Color(0.95, 0.75, 0.35)
const TEXT := Color(0.94, 0.93, 0.9)
const DIM := Color(0.6, 0.62, 0.68)

var _open := false
var _tab := "STATUS"
var _body: VBoxContainer
var _tabs: HBoxContainer
var _panel: Control


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -520.0
	_panel.offset_right = 520.0
	_panel.offset_top = -330.0
	_panel.offset_bottom = 330.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.12, 0.98)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(24)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_panel.add_child(col)

	var head := Label.new()
	head.text = "CHARACTER"
	head.add_theme_font_size_override("font_size", 40)
	head.add_theme_color_override("font_color", TEXT)
	col.add_child(head)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	col.add_child(_tabs)
	for t in ["STATUS", "SKILLS", "BAG", "CLINIC"]:
		var b := _button(t, 22, Vector2(200.0, 60.0))
		b.pressed.connect(_set_tab.bind(t))
		b.set_meta("tab", t)
		_tabs.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, 380.0)
	col.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_body)

	var close := _button("CLOSE", 24, Vector2(300.0, 64.0))
	close.pressed.connect(_close)
	col.add_child(close)


func open(tab: String = "") -> void:
	_open = true
	visible = true
	get_tree().paused = true
	if tab != "":
		_tab = tab
	_rebuild()


func _process(_delta: float) -> void:
	if not _open:
		return
	if Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("open_menu"):
		_close()


func _close() -> void:
	_open = false
	visible = false
	if world:
		world.close_character()


func _set_tab(t: String) -> void:
	_tab = t
	_rebuild()


func _rebuild() -> void:
	for b in _tabs.get_children():
		var on: bool = b.get_meta("tab") == _tab
		b.add_theme_color_override("font_color", GOLD if on else TEXT)
	for c in _body.get_children():
		c.queue_free()
	match _tab:
		"STATUS":
			_build_status()
		"SKILLS":
			_build_skills()
		"BAG":
			_build_bag()
		"CLINIC":
			_build_clinic()


func _build_status() -> void:
	var p = world.player
	var rows := [
		["HP", "%d / %d" % [p.hp, p.max_hp()]],
		["Melee damage", str(p.get("_melee_dmg"))],
		["Shot damage", str(p.get("_fire_dmg"))],
		["Move speed", "%d%%" % int(round(p.get("_speed_mult") * 100.0))],
		["Kills", str(world.kills)],
		["Cash", "$%d" % world.money],
		["Reputation", world.rep.tier_name()],
		["Skill points", str(world.skill_points)],
	]
	for r in rows:
		_body.add_child(_row(r[0], r[1]))


func _build_skills() -> void:
	var hint := Label.new()
	hint.text = "Skill points: %d   (1 point per 6 kills)" % world.skill_points
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", GOLD)
	_body.add_child(hint)
	for branch in SKILLS.TREE:
		var head := Label.new()
		head.text = branch["branch"]
		head.add_theme_font_size_override("font_size", 22)
		head.add_theme_color_override("font_color", branch["color"])
		_body.add_child(head)
		for n in branch["nodes"]:
			var lv := int(world.skill_levels.get(n["id"], 0))
			var mx := int(n["max"])
			var b := _button("%s   %d/%d   %s" % [n["name"], lv, mx, n["desc"]], 20, Vector2(0.0, 58.0))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.disabled = lv >= mx or world.skill_points <= 0
			b.pressed.connect(_buy.bind(n["id"]))
			_body.add_child(b)


func _buy(id: String) -> void:
	world.buy_skill(id)
	_rebuild()


func _build_bag() -> void:
	var cash := Label.new()
	cash.text = "CASH   $%d" % world.money
	cash.add_theme_font_size_override("font_size", 26)
	cash.add_theme_color_override("font_color", GOLD)
	_body.add_child(cash)
	var note := Label.new()
	note.text = "Items you find will go in these slots. Cash shows above."
	note.add_theme_font_size_override("font_size", 16)
	note.add_theme_color_override("font_color", DIM)
	_body.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_body.add_child(grid)
	for i in 18:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(120.0, 90.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.11, 0.15)
		sb.border_color = Color(0.25, 0.27, 0.34)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		slot.add_theme_stylebox_override("panel", sb)
		grid.add_child(slot)


func _build_clinic() -> void:
	var cash := Label.new()
	cash.text = "CASH   $%d" % world.money
	cash.add_theme_font_size_override("font_size", 26)
	cash.add_theme_color_override("font_color", GOLD)
	_body.add_child(cash)
	var note := Label.new()
	note.text = "The doctor asks no questions. One mutation per run. Evolve it once more for a bigger body."
	note.add_theme_font_size_override("font_size", 16)
	note.add_theme_color_override("font_color", DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	_body.add_child(note)
	for m in MUTATIONS.LIST:
		var taken: bool = world.mutation_id == m["id"]
		var label := "%s%s   $%d   %s" % [m["name"], "  (TAKEN)" if taken else "", m["cost"], m["desc"]]
		var b := _button(label, 20, Vector2(0.0, 58.0))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = world.mutation_id != "" or world.money < int(m["cost"])
		b.pressed.connect(_clinic_buy.bind(m["id"]))
		_body.add_child(b)
	var ev := MUTATIONS.EVOLVE
	var done: bool = world.evolved
	var ev_label := "%s%s   $%d   %s" % [ev["name"], "  (DONE)" if done else "", ev["cost"], ev["desc"]]
	var eb := _button(ev_label, 20, Vector2(0.0, 58.0))
	eb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	eb.disabled = done or world.mutation_id == "" or world.money < int(ev["cost"])
	eb.pressed.connect(_clinic_evolve)
	_body.add_child(eb)


func _clinic_buy(id: String) -> void:
	world.buy_mutation(id)
	_rebuild()


func _clinic_evolve() -> void:
	world.buy_evolve()
	_rebuild()


func _row(k: String, v: String) -> Control:
	var h := HBoxContainer.new()
	var kl := Label.new()
	kl.text = k
	kl.custom_minimum_size = Vector2(260.0, 0.0)
	kl.add_theme_font_size_override("font_size", 22)
	kl.add_theme_color_override("font_color", DIM)
	h.add_child(kl)
	var vl := Label.new()
	vl.text = v
	vl.add_theme_font_size_override("font_size", 22)
	vl.add_theme_color_override("font_color", TEXT)
	h.add_child(vl)
	return h


func _button(text: String, size: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.42, 0.48))
	b.add_theme_color_override("font_focus_color", GOLD)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.13, 0.14, 0.19)
	n.border_color = Color(0.25, 0.27, 0.34)
	n.set_border_width_all(2)
	n.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", n)
	var h := n.duplicate() as StyleBoxFlat
	h.border_color = GOLD
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	return b
