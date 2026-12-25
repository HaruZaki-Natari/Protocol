extends CharacterBody3D

## Pedestrian. Civilians wander and run from the hero after being hit.
## Hostile ones (goons) chase and punch when the hero is close.

const SPEED_WANDER := 1.0
const SPEED_RUN := 3.6
const SPEED_CHASE := 2.6
const SIGHT := 8.0
const ATTACK_RANGE := 1.4
const ATTACK_COOLDOWN := 1.0

var hostile := false
var target = null
var hp := 2

var _sprite: Sprite3D
var _wander_dir := Vector3.ZERO
var _wander_t := 0.0
var _flee_t := 0.0
var _flee_dir := Vector3.ZERO
var _cd := 0.0
var _anim := 0.0
var _dead := false


func _ready() -> void:
	add_to_group("hittable")
	if hostile:
		add_to_group("enemy")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 0.9
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.45
	add_child(col)

	_sprite = Sprite3D.new()
	_sprite.texture = load("res://art/game/enemy.png" if hostile else "res://art/game/npc.png") as Texture2D
	_sprite.pixel_size = 0.025
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	_sprite.position.y = 0.7
	add_child(_sprite)
	_wander_t = randf_range(0.5, 2.0)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_cd = maxf(0.0, _cd - delta)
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
	else:
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = randf_range(1.0, 3.0)
			var a := randf() * TAU
			_wander_dir = Vector3(cos(a), 0.0, sin(a)) if randf() < 0.5 else Vector3.ZERO
		want = _wander_dir * SPEED_WANDER

	velocity = want
	move_and_slide()
	if absf(velocity.x) > 0.1:
		_sprite.flip_h = velocity.x < 0.0
	# Little hop while walking.
	var moving := Vector2(velocity.x, velocity.z).length() > 0.3
	_sprite.position.y = 0.7 + (absf(sin(_anim * 10.0)) * 0.05 if moving else 0.0)


func take_damage(amount: int, from: Vector3) -> void:
	if _dead:
		return
	hp -= amount
	var up := global_position + Vector3(0.0, 0.9, 0.0)
	Vfx.blood(get_parent(), up)
	_sprite.modulate = Color(1.0, 0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	Sfx.play_at(get_tree().root, "hit", global_position, 0.12, -6.0)
	if not hostile:
		var away := global_position - from
		away.y = 0.0
		_flee_dir = away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)
		_flee_t = 3.0
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	remove_from_group("hittable")
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	var world = get_tree().get_first_node_in_group("world")
	if world:
		world.on_kill()
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)
