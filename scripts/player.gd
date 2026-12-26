extends CharacterBody3D

## The hero, on foot or in a car. Left stick / WASD move, A or mouse fire, RB slash,
## X dash, Y get in or out of a nearby car. Walking leaves dust puffs.
## Stats come from the class picked at the start of the run (see classes.gd).

const BASE_WALK := 3.0
const BASE_RUN := 6.0
const BASE_DASH := 14.0
const DASH_TIME := 0.2
const FIRE_MIN_CD := 0.1
const MELEE_COOLDOWN := 0.42
const INVULN_TIME := 0.8
const DEADZONE := 0.12
const ENTER_DIST := 2.4
const PROJECTILE_SCRIPT := preload("res://scripts/projectile.gd")

var hp := 5
var max_hp_v := 5
var active := false
var facing := Vector3(0.0, 0.0, -1.0)
var in_vehicle = null

var _speed_mult := 1.0
var _fire_cd_base := 0.26
var _fire_dmg := 1
var _melee_dmg := 2
var _dash_cd_base := 0.7
var _dash_t := 0.0
var _dash_cd := 0.0
var _fire_cd := 0.0
var _melee_cd := 0.0
var _inv_t := 0.0
var _knock := Vector3.ZERO
var _dust_t := 0.0
var _sprite: Sprite3D
var _world = null
var _touch = null
var _anim := 0.0
var _base := {}
var _swim_t := 0.0
var _buffs := {}   # kind -> {"mult": float, "t": seconds left}, from shop goods


func _ready() -> void:
	InputSetup.ensure()
	add_to_group("player")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.0
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.5
	add_child(col)

	_sprite = Sprite3D.new()
	_sprite.pixel_size = 0.017
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	_sprite.position.y = 0.8
	add_child(_sprite)
	_world = get_tree().get_first_node_in_group("world")
	setup(Classes.LIST[0])


## Applies a class from classes.gd and enables control.
func setup(def: Dictionary) -> void:
	_sprite.texture = load(def["sprite"]) as Texture2D
	max_hp_v = def["hp"]
	hp = max_hp_v
	_speed_mult = def["speed"]
	_fire_cd_base = def["fire_cd"]
	_fire_dmg = def["fire_dmg"]
	_melee_dmg = def["melee"]
	_dash_cd_base = def["dash_cd"]
	_base = {"hp": max_hp_v, "speed": _speed_mult, "fire_cd": _fire_cd_base, "fire_dmg": _fire_dmg, "melee": _melee_dmg, "dash_cd": _dash_cd_base}
	_inv_t = 0.0
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	active = true


func place_at(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	_dash_t = 0.0


func max_hp() -> int:
	return max_hp_v


## Look from mutations: tint and body size.
func set_look(tint: Color, body_scale: float) -> void:
	_sprite.modulate = tint
	_sprite.pixel_size = 0.017 * body_scale


## Applies skill-tree changes on top of the class base stats. Called after setup and after each purchase.
func apply_mods(m: Dictionary) -> void:
	if _base.is_empty():
		return
	var old_max := max_hp_v
	max_hp_v = int(_base["hp"]) + int(m["hp"])
	hp = clampi(hp + (max_hp_v - old_max), 1, max_hp_v)
	_speed_mult = float(_base["speed"]) * (1.0 + float(m["speed"])) * _buff_mult("speed")
	_fire_cd_base = float(_base["fire_cd"]) * (1.0 - float(m["fire_cd"])) * _buff_mult("fire")
	_fire_dmg = int(_base["fire_dmg"]) + int(m["fire_dmg"])
	_melee_dmg = int(_base["melee"]) + int(m["melee"])
	_dash_cd_base = float(_base["dash_cd"]) * (1.0 - float(m["dash"]))


## Shop goods: a timed multiplier on speed or fire rate. A new buy of the same kind replaces the old one.
func add_buff(kind: String, mult: float, secs: float) -> void:
	_buffs[kind] = {"mult": mult, "t": secs}
	if _world != null:
		_world._apply_mods()


func _buff_mult(kind: String) -> float:
	return float(_buffs[kind]["mult"]) if _buffs.has(kind) else 1.0


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	var ended := false
	for kind in _buffs.keys():
		_buffs[kind]["t"] = float(_buffs[kind]["t"]) - delta
		if float(_buffs[kind]["t"]) <= 0.0:
			_buffs.erase(kind)
			ended = true
	if ended and _world != null:
		_world._apply_mods()


func reset_for_new_run() -> void:
	_buffs.clear()
	hp = max_hp_v
	_inv_t = 0.0
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	active = false


## Called by enemies and hazards.
func hurt(amount: int, from: Vector3) -> void:
	if not active or _inv_t > 0.0 or hp <= 0:
		return
	hp -= amount
	_inv_t = INVULN_TIME
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * 6.0
	Vfx.blood(get_parent(), global_position + Vector3(0, 0.9, 0))
	Sfx.play_at(get_tree().root, "hurt", global_position, 0.05, -2.0)
	if _world:
		_world.shake(0.4)
	if hp <= 0 and _world:
		_world.on_player_dead()


func _physics_process(delta: float) -> void:
	if not active:
		return
	_tick_buffs(delta)
	_tick(delta)
	if Input.is_action_just_pressed("btn_y"):
		_toggle_vehicle()
	if in_vehicle != null:
		global_position = in_vehicle.global_position
		_sprite.visible = false
		return
	_sprite.visible = true

	var inp := _input_vec()
	var mag := clampf(inp.length(), 0.0, 1.0)
	var dir := Vector3(inp.x, 0.0, -inp.y)
	if mag > 0.01:
		facing = dir.normalized()

	# Swimming: slower, no dash, the body sits lower in the water.
	var swimming: bool = _world != null and _world.water_at(global_position)
	var swim_k := 0.55 if swimming else 1.0
	_sprite.position.y = 0.55 if swimming else 0.8
	if Input.is_action_just_pressed("btn_x") and _dash_cd <= 0.0 and not swimming:
		_dash_t = DASH_TIME
		_dash_cd = _dash_cd_base
		_inv_t = maxf(_inv_t, DASH_TIME + 0.1)

	var walk := BASE_WALK * _speed_mult * swim_k
	var run := BASE_RUN * _speed_mult * swim_k
	var want := Vector3.ZERO
	if _dash_t > 0.0:
		want = facing * BASE_DASH * _speed_mult
	elif mag > 0.01:
		want = dir.normalized() * lerpf(walk, run, mag)
	var blend := 30.0 if _dash_t > 0.0 else 12.0
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, delta * blend))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, delta * blend))
	velocity += _knock
	_knock = _knock.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
	move_and_slide()

	var moving := Vector2(velocity.x, velocity.z).length() > 2.0
	_dust_t -= delta
	_swim_t -= delta
	if moving and swimming and _swim_t <= 0.0:
		_swim_t = 0.3
		Vfx.swim_ripple(self)
	elif moving and not swimming and _dust_t <= 0.0:
		_dust_t = 0.2
		Vfx.footstep(self)

	# The mouse only fires on desktop. On a touch screen the OS turns every tap into a mouse click,
	# which used to fire a shot on every touch of the controls.
	var mouse_fire := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not DisplayServer.is_touchscreen_available()
	if (Input.is_action_pressed("btn_a") or mouse_fire) and _fire_cd <= 0.0:
		_fire()
	if _touch == null:
		_touch = get_tree().get_first_node_in_group("touch_controls")
	if _touch:
		var aim_shot: Vector3 = _touch.take_aim_shot()
		if aim_shot.length() > 0.01:
			_fire(aim_shot)
	if Input.is_action_just_pressed("btn_rb") and _melee_cd <= 0.0:
		_melee()
	_update_sprite()


func _toggle_vehicle() -> void:
	if _world == null:
		return
	if in_vehicle != null:
		_world.exit_car()
		return
	var car = _world.nearest_car(global_position, ENTER_DIST)
	if car != null:
		_world.enter_car(car)


func _tick(delta: float) -> void:
	_dash_t = maxf(0.0, _dash_t - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_inv_t = maxf(0.0, _inv_t - delta)
	_anim += delta


func _input_vec() -> Vector2:
	if _touch == null:
		_touch = get_tree().get_first_node_in_group("touch_controls")
	var v := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
	if _touch and _touch.stick != Vector2.ZERO:
		v = _touch.stick
	if v.length() < DEADZONE:
		return Vector2.ZERO
	return v.limit_length(1.0)


## Fires one shot. dir is the aim direction from the right stick; without it the hero shoots where it faces.
func _fire(dir := Vector3.ZERO) -> void:
	_fire_cd = maxf(FIRE_MIN_CD, _fire_cd_base)
	if _world == null:
		return
	var shot := dir if dir.length() > 0.01 else facing
	var p = PROJECTILE_SCRIPT.new()
	p.dir = shot
	p.world = _world
	p.damage = _fire_dmg
	_world.add_to_level(p)
	p.global_position = global_position + Vector3(0.0, 0.9, 0.0) + shot * 0.8
	Sfx.play_at(get_tree().root, "shot", global_position, 0.1, -6.0)


func _melee() -> void:
	_melee_cd = MELEE_COOLDOWN
	for e in get_tree().get_nodes_in_group("hittable"):
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 0.01 and dist < 2.1 and facing.dot(to.normalized()) > 0.4:
			e.take_damage(_melee_dmg, global_position)

	Sfx.play_at(get_tree().root, "slash", global_position, 0.1, -4.0)
	if _world == null:
		return
	# A quick white arc in front of the hero, grows and fades.
	var s := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 0.1, 2.0)
	s.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.material_override = m
	_world.add_to_level(s)
	s.global_position = global_position + Vector3(0.0, 0.8, 0.0) + facing * 1.3
	s.rotation.y = atan2(facing.x, facing.z)
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector3(1.6, 1.0, 1.6), 0.15)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.15)
	tw.tween_callback(s.queue_free)


func _update_sprite() -> void:
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	var bob := absf(sin(_anim * 12.0)) * 0.06 if moving else sin(_anim * 2.0) * 0.02
	# Squash on each step gives a cheap walk animation.
	var squash := 1.0 + (absf(sin(_anim * 12.0)) * 0.06 if moving else 0.0)
	_sprite.position.y = 0.8 + bob
	_sprite.scale = Vector3(1.0 / squash, squash, 1.0)
	_sprite.flip_h = facing.x < 0.0
	_sprite.visible = _inv_t <= 0.0 or int(_inv_t * 12.0) % 2 == 0
