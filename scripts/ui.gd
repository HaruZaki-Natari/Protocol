extends CanvasLayer

## HUD: hearts, kills and cash, the reputation bar, the active mission panel, a vehicle hint,
## and short messages. The pause menu lives in pause_menu.gd.

var _hearts: HBoxContainer
var _kills: Label
var _skills: Label
var _car_panel: PanelContainer
var _car_label: Label
var _car_fill: ColorRect
var _car_hint: Label
var _money: Label
var _rep_name: Label
var _rep_track: ColorRect
var _rep_fill: ColorRect
var _mission: PanelContainer
var _m_title: Label
var _m_obj: Label
var _m_time: Label
var _hint: Label
var _msg: Label
var _msg_t := 0.0
var _shown_hp := -1
var _world = null
var _player = null

const REP_W := 220.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	add_to_group("ui")

	_hearts = HBoxContainer.new()
	_hearts.position = Vector2(16.0, 14.0)
	_hearts.add_theme_constant_override("separation", 6)
	add_child(_hearts)

	var hud_box := StyleBoxFlat.new()
	hud_box.bg_color = Color(0.04, 0.05, 0.08, 0.5)
	hud_box.set_corner_radius_all(12)
	hud_box.set_content_margin_all(12)
	var hud_panel := PanelContainer.new()
	hud_panel.position = Vector2(10.0, 44.0)
	hud_panel.add_theme_stylebox_override("panel", hud_box)
	add_child(hud_panel)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 4)
	hud_panel.add_child(stats)
	_kills = _label(20, Color.WHITE)
	stats.add_child(_kills)
	_money = _label(20, Color(0.6, 1.0, 0.6))
	stats.add_child(_money)
	_skills = _label(18, Color(0.7, 0.85, 1.0))
	stats.add_child(_skills)
	_rep_name = _label(16, Color.WHITE)
	stats.add_child(_rep_name)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(REP_W, 10.0)
	stats.add_child(bar)
	_rep_track = ColorRect.new()
	_rep_track.color = Color(0.1, 0.1, 0.13, 0.9)
	_rep_track.size = Vector2(REP_W, 10.0)
	bar.add_child(_rep_track)
	_rep_fill = ColorRect.new()
	_rep_fill.size = Vector2(REP_W * 0.5, 10.0)
	bar.add_child(_rep_fill)

	_mission = PanelContainer.new()
	_mission.add_theme_stylebox_override("panel", UIStyle.panel_box(12))
	_mission.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mission.offset_left = -360.0
	_mission.offset_right = -16.0
	_mission.offset_top = 14.0
	_mission.visible = false
	add_child(_mission)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 2)
	_mission.add_child(mv)
	var kicker := _label(13, Color(0.95, 0.75, 0.35))
	kicker.text = Loc.t("mission")
	mv.add_child(kicker)
	_m_title = _label(22, Color.WHITE)
	mv.add_child(_m_title)
	_m_obj = _label(15, Color(0.82, 0.84, 0.9))
	mv.add_child(_m_obj)
	_m_time = _label(18, Color(1.0, 0.8, 0.4))
	mv.add_child(_m_time)

	_hint = Label.new()
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -150.0
	_hint.offset_right = 150.0
	_hint.offset_top = -120.0
	_hint.offset_bottom = -90.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.visible = false
	add_child(_hint)

	# Car status while driving: condition bar, and how to repair when stopped.
	_car_panel = PanelContainer.new()
	_car_panel.add_theme_stylebox_override("panel", UIStyle.panel_box(12))
	_car_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_car_panel.offset_left = -170.0
	_car_panel.offset_right = 170.0
	_car_panel.offset_top = 12.0
	_car_panel.visible = false
	add_child(_car_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	_car_panel.add_child(cv)
	_car_label = _label(16, Color(0.9, 0.93, 0.98))
	cv.add_child(_car_label)
	var track := ColorRect.new()
	track.color = Color(0.12, 0.13, 0.17)
	track.custom_minimum_size = Vector2(300.0, 12.0)
	cv.add_child(track)
	_car_fill = ColorRect.new()
	_car_fill.size = Vector2(300.0, 12.0)
	track.add_child(_car_fill)
	_car_hint = _label(14, Color(0.98, 0.78, 0.38))
	cv.add_child(_car_hint)

	_msg = Label.new()
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.offset_left = -360.0
	_msg.offset_right = 360.0
	_msg.offset_top = 90.0
	_msg.offset_bottom = 130.0
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_size_override("font_size", 26)
	add_child(_msg)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func show_message(text: String) -> void:
	_msg.text = text
	_msg_t = 2.5


func _process(delta: float) -> void:
	if _world == null:
		_world = get_tree().get_first_node_in_group("world")
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player and _player.hp != _shown_hp:
		_shown_hp = _player.hp
		_rebuild_hearts()

	if _world:
		_kills.text = "%s  %d" % [Loc.t("kills"), _world.kills]
		_skills.text = "%s  %d" % [Loc.t("skill_points"), _world.skill_points]
		_skills.modulate.a = 1.0 if _world.skill_points > 0 else 0.55
		_money.text = "$  %d" % _world.money
		var rep: Reputation = _world.rep
		_rep_name.text = rep.tier_name()
		_rep_name.add_theme_color_override("font_color", rep.tier_color())
		_rep_fill.size.x = REP_W * rep.fraction()
		_rep_fill.color = rep.tier_color()

		var m: Dictionary = _world.missions.current if _world.missions else {}
		_mission.visible = not m.is_empty()
		if not m.is_empty():
			_m_title.text = m["title"]
			var obj: String = m["objective"]
			if m["type"] == "clean":
				obj += "   (%d / %d)" % [m["progress"], m["total"]]
			_m_obj.text = obj
			_m_time.text = "TIME  %02d" % ceili(maxf(0.0, m["time"])) if m["time"] >= 0.0 else ""

		_hint.visible = false
		if _player and _player.in_vehicle != null:
			_hint.text = Loc.t("exit_car")
			_hint.visible = true
		elif _player and _world.missions and _world.missions.near_giver().size() > 0 and m.is_empty():
			_hint.text = Loc.t("talk")
			_hint.visible = true
		elif _player and _world.nearest_car(_player.global_position, 2.4) != null:
			_hint.text = Loc.t("enter_car")
			_hint.visible = true

	_car_panel.visible = _player != null and _player.in_vehicle != null
	if _car_panel.visible:
		var car = _player.in_vehicle
		var ratio := clampf(float(car.car_hp) / float(car.CAR_HP_MAX), 0.0, 1.0)
		_car_label.text = "CAR  %d / %d" % [car.car_hp, car.CAR_HP_MAX]
		_car_fill.size.x = 300.0 * ratio
		_car_fill.color = Color(0.9, 0.3, 0.25).lerp(Color(0.4, 0.9, 0.45), ratio)
		if car.car_hp <= 0:
			_car_hint.text = "BROKEN: stop and hold RB to repair"
		elif car.car_hp < car.CAR_HP_MAX and absf(car.speed) < 1.0:
			_car_hint.text = "Hold RB to repair"
		else:
			_car_hint.text = "A gas   X drift   RB ram"

	_msg_t = maxf(0.0, _msg_t - delta)
	_msg.modulate.a = clampf(_msg_t, 0.0, 1.0)


func _rebuild_hearts() -> void:
	for c in _hearts.get_children():
		c.queue_free()
	var max_hp: int = _player.max_hp()
	for i in max_hp:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(22.0, 22.0)
		r.color = Color(0.9, 0.18, 0.22) if i < _shown_hp else Color(0.2, 0.12, 0.14)
		_hearts.add_child(r)
