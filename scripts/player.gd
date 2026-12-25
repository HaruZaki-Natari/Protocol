extends CharacterBody3D

## The hero, on foot or in a car. Left stick / WASD move, A or mouse fire, RB slash,
## X dash, Y get in or out of a nearby car. Walking leaves dust puffs.

const SPEED_WALK := 3.0
const SPEED_RUN := 6.0
const DASH_SPEED := 14.0
const DASH_TIME := 0.2
const DASH_COOLDOWN := 0.7
const FIRE_COOLDOWN := 0.26
const MELEE_COOLDOWN := 0.42
const MAX_HP := 5
const INVULN_TIME := 0.8
const DEADZONE := 0.12
const ENTER_DIST := 2.4
const PROJECTILE_SCRIPT := preload("res://scripts/projectile.gd")

var hp := MAX_HP
var facing := Vector3(0.0, 0.0, -1.0)
var in_vehicle = null

var _dash_t := 0.0
var _dash_cd := 0.0
var _fire_cd := 0.0
var _melee_cd := 0.0
var _inv_t := 0.0
var _knock := Vector3.ZERO
var _dust_t := 0.0
var _sprite: Sprite3D
var _col: CollisionShape3D
var _world = null
var _touch = null
var _anim := 0.0


func _ready() -> void:
	InputSetup.ensure()
	add_to_group("player")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.0
	_col = CollisionShape3D.new()
	_col.shape = shape
	_col.position.y = 0.5
	add_child(_col)

	_sprite = Sprite3D.new()
	_sprite.texture = load("res://art/game/hero.png") as Texture2D
	_sprite.pixel_size = 0.025
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	_sprite.position.y = 0.8
	add_child(_sprite)
	_world = get_tree().get_first_node_in_group("world")


func place_at(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	_dash_t = 0.0


func max_hp() -> int:
	return MAX_HP


func reset_for_new_run() -> void:
	hp = MAX_HP
	_inv_t = 0.0
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO


## Called by enemies and hazards.
func hurt(amount: int, from: Vector3) -> void:
	if _inv_t > 0.0 or hp <= 0:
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

	if Input.is_action_just_pressed("btn_x") and _dash_cd <= 0.0:
		_dash_t = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		_inv_t = maxf(_inv_t, DASH_TIME + 0.1)

	var want := Vector3.ZERO
	if _dash_t > 0.0:
		want = facing * DASH_SPEED
	elif mag > 0.01:
		want = dir.normalized() * lerpf(SPEED_WALK, SPEED_RUN, mag)
	var blend := 30.0 if _dash_t > 0.0 else 12.0
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, delta * blend))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, delta * blend))
	velocity += _knock
	_knock = _knock.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
	move_and_slide()

	var moving := Vector2(velocity.x, velocity.z).length() > 2.0
	_dust_t -= delta
	if moving and _dust_t <= 0.0:
		_dust_t = 0.2
		Vfx.dust(get_parent(), global_position)

	if (Input.is_action_pressed("btn_a") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and _fire_cd <= 0.0:
		_fire()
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


func _fire() -> void:
	_fire_cd = FIRE_COOLDOWN
	if _world == null:
		return
	var p = PROJECTILE_SCRIPT.new()
	p.dir = facing
	p.world = _world
	_world.add_to_level(p)
	p.global_position = global_position + Vector3(0.0, 0.9, 0.0) + facing * 0.8
	Sfx.play_at(get_tree().root, "shot", global_position, 0.1, -6.0)


func _melee() -> void:
	_melee_cd = MELEE_COOLDOWN
	for e in get_tree().get_nodes_in_group("hittable"):
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 0.01 and dist < 2.1 and facing.dot(to.normalized()) > 0.4:
			e.take_damage(2, global_position)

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
