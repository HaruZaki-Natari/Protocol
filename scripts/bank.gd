extends Node3D

## First City Bank. Hold Y at the gold vault on the street front to crack it, then hold the street
## for 45 seconds while five cops close in. Survive and the cash is yours. Each bank pays out once.

const NPC_SCRIPT := preload("res://scripts/npc.gd")
const CELL := 2.0
const BUILDING := 3
const CRACK_TIME := 3.0
const HEIST_TIME := 45.0
const COPS := 5
const REWARD_MIN := 1200
const REWARD_MAX := 2400
const GOLD := Color(1.0, 0.82, 0.3)
const GOLD_DARK := Color(0.7, 0.5, 0.15)
const STEEL := Color(0.45, 0.47, 0.52)

var world = null
var key := Vector2i.ZERO
var _state := 0          # 0 locked, 1 heist running, 2 emptied
var _hold := 0.0
var _time := 0.0
var _tick := 0.0
var _reward := 0
var _last_sec := -1
var _cops: Array = []
var _label: Label3D = null


## center is the cell centre; the street front is at +z (the sidewalk cell).
func setup(cell: Vector2i, center: Vector3, bank_h: float, w) -> void:
	key = cell
	world = w
	position = center
	_build_front(bank_h)
	if world.bank_done.has(key):
		_state = 2
	world.banks.append(self)
	tree_exiting.connect(func() -> void: world.banks.erase(self))
	_update_label()


func _build_front(bank_h: float) -> void:
	_box(Vector3(1.0, 0.8, 0.3), Vector3(0.0, 0.5, 1.12), GOLD_DARK)
	_box(Vector3(0.8, 1.05, 0.12), Vector3(0.0, 0.55, 1.07), STEEL)
	_box(Vector3(1.9, 0.1, 0.5), Vector3(0.0, 1.25, 1.25), GOLD)
	_box(Vector3(0.14, 1.6, 0.14), Vector3(-0.95, 0.8, 1.25), STEEL)
	_box(Vector3(0.14, 1.6, 0.14), Vector3(0.95, 0.8, 1.25), STEEL)
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 0.05
	pad.mesh = cyl
	pad.material_override = _mat(GOLD)
	pad.position = Vector3(0.0, 0.03, 1.8)
	add_child(pad)
	var sign := Label3D.new()
	sign.text = "FIRST CITY BANK"
	sign.font_size = 34
	sign.pixel_size = 0.011
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.outline_size = 8
	sign.modulate = GOLD
	sign.position = Vector3(0.0, minf(bank_h, 3.2) - 0.3, 1.1)
	add_child(sign)
	_label = Label3D.new()
	_label.font_size = 26
	_label.pixel_size = 0.011
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.outline_size = 6
	_label.position = Vector3(0.0, 1.2, 1.8)
	add_child(_label)


func _box(size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col)
	mi.position = pos
	add_child(mi)


func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	return m


func _vault() -> Vector3:
	return global_position + Vector3(0.0, 0.0, 1.8)


func _process(delta: float) -> void:
	if world == null or not world.in_run() or world.player == null:
		return
	var p = world.player
	var here: Vector3 = p.global_position
	match _state:
		0:
			if here.distance_to(_vault()) < 2.4 and p.in_vehicle == null and Input.is_action_pressed("btn_y"):
				_hold += delta
				_tick -= delta
				if _tick <= 0.0:
					_tick = 0.5
					world.show_message("CRACKING THE VAULT  %d%%" % int(minf(1.0, _hold / CRACK_TIME) * 100.0))
				if _hold >= CRACK_TIME:
					_start()
			else:
				_hold = maxf(0.0, _hold - delta * 2.0)
		1:
			_time -= delta
			if p.hp <= 0:
				_finish(false)
			elif _time <= 0.0:
				_finish(true)
			else:
				var sec := ceili(_time)
				if sec != _last_sec:
					_last_sec = sec
					_update_label()


func _start() -> void:
	_state = 1
	_time = HEIST_TIME
	_hold = 0.0
	_reward = randi_range(REWARD_MIN, REWARD_MAX)
	world.shake(0.6)
	Vfx.burst(self, _vault() + Vector3(0.0, 1.0, 0.0), GOLD, 40, 6.0, -7.0, 0.8, 0.15)
	world.show_message("VAULT OPEN! HOLD THE STREET FOR 45 SECONDS!")
	var placed := 0
	for i in 16:
		if placed >= COPS:
			break
		var a := TAU * float(i) / 16.0
		var spot := _vault() + Vector3(cos(a) * 5.0, 0.0, sin(a) * 5.0)
		if world.kind_at(floori(spot.x / CELL), floori(spot.z / CELL)) == BUILDING:
			continue
		var cop = NPC_SCRIPT.new()
		cop.hostile = true
		cop.target = world.player
		add_child(cop)
		cop.global_position = spot
		_cops.append(cop)
		placed += 1
	_update_label()


func _finish(won: bool) -> void:
	for c in _cops:
		if is_instance_valid(c):
			c.queue_free()
	_cops.clear()
	if not won:
		_state = 0
		_update_label()
		return
	_state = 2
	world.bank_done[key] = true
	world.money += _reward
	world.add_rep(-10.0, _vault() + Vector3(0.0, 2.0, 0.0))
	world.shake(0.4)
	Vfx.floating_text(self, _vault() + Vector3(0.0, 2.0, 0.0), "+$%d" % _reward, GOLD)
	world.show_message("BANK JOB DONE!  +$%d" % _reward)
	_update_label()


func _update_label() -> void:
	if _label == null:
		return
	match _state:
		0:
			_label.text = "VAULT · HOLD Y"
			_label.modulate = GOLD
		1:
			_label.text = "VAULT OPEN · %ds" % maxi(0, ceili(_time))
			_label.modulate = Color(1.0, 0.45, 0.4)
		2:
			_label.text = "VAULT EMPTY"
			_label.modulate = Color(0.6, 0.6, 0.6)
