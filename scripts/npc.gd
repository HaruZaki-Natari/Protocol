extends CharacterBody3D

## Pedestrian. Civilians wander, run from a feared hero, and greet a respected one.
## Hitting a civilian costs reputation; hostile goons chase and punch, and beating them earns some.

const SPEED_WANDER := 1.0
const SPEED_RUN := 3.6
const SPEED_CHASE := 2.6
const SIGHT := 8.0
const FEAR_DIST := 7.0
const GREET_DIST := 4.0
const ATTACK_RANGE := 1.4
const ATTACK_COOLDOWN := 1.0

var hostile := false
var idle := false          # quest givers stand still and face the hero
var sprite_path := ""
var target = null
var hp := 2

var _sprite: Sprite3D
var _world = null
var _wander_dir := Vector3.ZERO
var _wander_t := 0.0
var _flee_t := 0.0
var _flee_dir := Vector3.ZERO
var _cd := 0.0
var _greet_cd := 0.0
var _anim := 0.0
var _dead := false


func _ready() -> void:
	if hostile:
		add_to_group("enemy")
	if not idle:
		add_to_group("hittable")
	_world = get_tree().get_first_node_in_group("world")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 0.9
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.45
	add_child(col)

	_sprite = Sprite3D.new()
	var path := sprite_path if sprite_path != "" else ("res://art/game/enemy.png" if hostile else "res://art/game/npc.png")
	_sprite.texture = load(path) as Texture2D
	_sprite.pixel_size = 0.017
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	_sprite.position.y = 0.8
	add_child(_sprite)
	_wander_t = randf_range(0.5, 2.0)
	_greet_cd = randf_range(2.0, 6.0)


func _rep() -> float:
	return _world.rep.value if _world and _world.get("rep") else 0.0


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if idle:
		velocity = Vector3.ZERO
		move_and_slide()
		if target and is_instance_valid(target):
			_sprite.flip_h = target.global_position.x < global_position.x
		return
	_cd = maxf(0.0, _cd - delta)
	_greet_cd = maxf(0.0, _greet_cd - delta)
	_anim += delta
	var to := Vector3.ZERO
	if target and is_instance_valid(target):
		to = target.global_position - global_position
		to.y = 0.0
	var dist := to.length()

	var want := Vector3.ZERO
	if _flee_t > 0.0:
		_flee_t -= delta
		want = _flee_dir * SPEED_RUN
	elif hostile and dist < SIGHT and dist > 0.01:
		want = to.normalized() * SPEED_CHASE
		if dist < ATTACK_RANGE and _cd <= 0.0:
			_cd = ATTACK_COOLDOWN
			target.hurt(1, global_position)
	elif not hostile and dist < FEAR_DIST and dist > 0.01 and _rep() <= -30.0:
		_flee_dir = -to.normalized()
		_flee_t = 1.0
		want = _flee_dir * SPEED_RUN
	else:
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = randf_range(1.0, 3.0)
			var a := randf() * TAU
			_wander_dir = Vector3(cos(a), 0.0, sin(a)) if randf() < 0.5 else Vector3.ZERO
		want = _wander_dir * SPEED_WANDER

	# A respected hero gets a friendly greeting now and then.
	if not hostile and dist < GREET_DIST and _greet_cd <= 0.0 and _rep() >= 40.0:
		_greet_cd = randf_range(10.0, 16.0)
		Vfx.floating_text(get_parent(), global_position + Vector3(0, 2.0, 0), "Hi!", Color(0.6, 1.0, 0.7))

	velocity = want
	move_and_slide()
	if absf(velocity.x) > 0.1:
		_sprite.flip_h = velocity.x < 0.0
	var moving := Vector2(velocity.x, velocity.z).length() > 0.3
	_sprite.position.y = 0.8 + (absf(sin(_anim * 10.0)) * 0.05 if moving else 0.0)


func take_damage(amount: int, from: Vector3) -> void:
	if _dead or idle:
		return
	hp -= amount
	Vfx.blood(get_parent(), global_position + Vector3(0.0, 0.9, 0.0))
	_sprite.modulate = Color(1.0, 0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	Sfx.play_at(get_tree().root, "hit", global_position, 0.12, -6.0)
	if not hostile:
		var away := global_position - from
		away.y = 0.0
		_flee_dir = away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)
		_flee_t = 3.0
		_reputation(-6.0)
	else:
		_reputation(2.0)
	if hp <= 0:
		_die()


func _reputation(amount: float) -> void:
	if _world:
		_world.add_rep(amount, global_position + Vector3(0.0, 2.0, 0.0))


func _die() -> void:
	_dead = true
	remove_from_group("hittable")
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	if _world:
		_world.on_kill()
		_reputation(4.0 if hostile else -15.0)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)
