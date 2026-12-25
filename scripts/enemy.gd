extends CharacterBody3D

## Goblin grunt. Wanders until the hero comes within sight, then chases and attacks.

const SPEED_WANDER := 1.2
const SPEED_CHASE := 2.8
const SIGHT := 9.0
const ATTACK_RANGE := 1.5
const ATTACK_COOLDOWN := 1.1

var hp := 3
var target = null

var _sprite: Sprite3D
var _wander_dir := Vector3.ZERO
var _wander_t := 0.0
var _cd := 0.0
var _knock := Vector3.ZERO
var _dead := false


func _ready() -> void:
	add_to_group("enemy")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 0.9
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.45
	add_child(col)

	_sprite = Sprite3D.new()
	_sprite.texture = load("res://art/game/enemy.png") as Texture2D
	_sprite.pixel_size = 0.025
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	_sprite.position.y = 0.7
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_cd = maxf(0.0, _cd - delta)
	var to := Vector3.ZERO
	if target and is_instance_valid(target):
		to = target.global_position - global_position
		to.y = 0.0
	var dist := to.length()

	var want := Vector3.ZERO
	if dist < SIGHT and dist > 0.01:
		want = to.normalized() * SPEED_CHASE
		if dist < ATTACK_RANGE and _cd <= 0.0:
			_cd = ATTACK_COOLDOWN
			target.hurt(1, global_position)
	else:
		_wander_t -= delta
		if _wander_t <= 0.0:
			_wander_t = randf_range(1.0, 2.5)
			var a := randf() * TAU
			_wander_dir = Vector3(cos(a), 0.0, sin(a)) if randf() < 0.6 else Vector3.ZERO
		want = _wander_dir * SPEED_WANDER

	velocity.x = lerpf(velocity.x, want.x + _knock.x, minf(1.0, delta * 10.0))
	velocity.z = lerpf(velocity.z, want.z + _knock.z, minf(1.0, delta * 10.0))
	_knock = _knock.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
	move_and_slide()
	if absf(velocity.x) > 0.1:
		_sprite.flip_h = velocity.x < 0.0


func take_damage(amount: int, from: Vector3) -> void:
	if _dead:
		return
	hp -= amount
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * 5.0
	_sprite.modulate = Color(1.0, 0.35, 0.35)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.15)
	Sfx.play_at(get_tree().root, "hit", global_position, 0.12, -6.0)
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	var world = get_tree().get_first_node_in_group("world")
	if world:
		world.on_kill()
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
