extends CharacterBody3D

## Drivable car. Parked cars sit on roads; press Y near one to get in, Y again to get out.
## Left stick / WASD: throttle and steering. Hitting people hurts them; hard crashes spark.

const MAX_SPEED := 12.0
const REVERSE_SPEED := 5.0
const ACCEL := 9.0
const BRAKE := 14.0
const FRICTION := 4.0
const STEER_RATE := 2.4
const DEADZONE := 0.12

var occupied := false
var speed := 0.0
var yaw := 0.0

var _sprite: Sprite3D
var _smoke_t := 0.0
var _exhaust_t := 0.0


func _ready() -> void:
	add_to_group("car")
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.1, 0.8, 0.6)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.4
	add_child(col)

	_sprite = Sprite3D.new()
	_sprite.texture = load("res://art/game/car.png") as Texture2D
	_sprite.pixel_size = 0.025
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = false
	_sprite.position.y = 0.6
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if not occupied:
		velocity = Vector3.ZERO
		speed = 0.0
		return
	var inp := _input_vec()
	if inp.y > 0.1:
		speed += ACCEL * delta * inp.y
	elif inp.y < -0.1:
		speed -= BRAKE * delta * -inp.y
	else:
		speed = move_toward(speed, 0.0, FRICTION * delta)
	speed = clampf(speed, -REVERSE_SPEED, MAX_SPEED)

	var speed_factor := clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
	yaw -= inp.x * STEER_RATE * speed_factor * delta * signf(speed)
	rotation.y = yaw

	var forward := -transform.basis.z
	velocity = forward * speed
	move_and_slide()

	var hard := absf(speed) > 5.0
	for i in get_slide_collision_count():
		var c = get_slide_collision(i).get_collider()
		if c and c.is_in_group("hittable") and hard:
			c.take_damage(3, global_position)
			speed *= 0.4
			Vfx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0))
			Sfx.play_at(get_tree().root, "hurt", global_position, 0.1, -4.0)
		elif hard and c and not c.is_in_group("car"):
			Vfx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0))
			speed *= -0.2
			if get_parent().has_method("shake"):
				get_parent().shake(0.3)

	_smoke_t -= delta
	if absf(inp.x) > 0.6 and absf(speed) > 6.0 and _smoke_t <= 0.0:
		_smoke_t = 0.12
		Vfx.dust(get_parent(), global_position)
	_exhaust_t -= delta
	if absf(speed) > 1.0 and _exhaust_t <= 0.0:
		_exhaust_t = 0.18
		Vfx.smoke(get_parent(), global_position - forward * 0.6 + Vector3(0, 0.2, 0))

	_sprite.flip_h = speed < -0.5


func _input_vec() -> Vector2:
	var touch = get_tree().get_first_node_in_group("touch_controls")
	var v := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
	if touch and touch.stick != Vector2.ZERO:
		v = touch.stick
	if v.length() < DEADZONE:
		return Vector2.ZERO
	return v.limit_length(1.0)
