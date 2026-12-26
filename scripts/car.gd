extends CharacterBody3D

## Drivable car. Parked cars sit on roads; press Y near one to get in, Y again to get out.
## Left stick / WASD: throttle and steering. A (hold): gas. X (hold): drift, which swings the nose
## round and bleeds a little speed. The setting "Steering wheel driving" makes the stick turn a
## wheel that eases back to centre. Hitting people hurts them; hard crashes spark.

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
var wheel_angle := 0.0   # -1..1, what the steering wheel shows
var _ram_t := 0.0        # RB in the car: a short ram burst
var _ram_cd := 0.0
var car_hp := 10         # hard crashes wear the car down; at 0 it is broken until repaired
var _rb_hold := 0.0      # holding RB while stopped repairs the car
const CAR_HP_MAX := 10
const REPAIR_TIME := 1.2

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
	var gas := Input.is_action_pressed("btn_a")
	var drift := Input.is_action_pressed("btn_x") and absf(speed) > 3.0
	# RB: tap while moving to ram; hold while stopped to repair.
	if Input.is_action_just_pressed("btn_rb") and _ram_cd <= 0.0 and absf(speed) >= 2.0 and car_hp > 0:
		_ram_t = 0.6
		_ram_cd = 2.0
		Sfx.play_at(get_parent(), "ram", global_position, 0.05, -4.0)
	if Input.is_action_pressed("btn_rb") and absf(speed) < 1.0 and car_hp < CAR_HP_MAX:
		_rb_hold += delta
		if _rb_hold >= REPAIR_TIME:
			_rb_hold = 0.0
			car_hp = CAR_HP_MAX
			Sfx.play_at(get_parent(), "repair", global_position, 0.05, -4.0)
	else:
		_rb_hold = 0.0
	_ram_t = maxf(0.0, _ram_t - delta)
	_ram_cd = maxf(0.0, _ram_cd - delta)
	var ramming := _ram_t > 0.0
	var throttle := maxf(inp.y, 1.0 if gas or ramming else 0.0)
	if throttle > 0.1:
		speed += ACCEL * delta * throttle
	elif inp.y < -0.1:
		speed -= BRAKE * delta * -inp.y
	else:
		speed = move_toward(speed, 0.0, FRICTION * delta)
	if drift:
		speed = move_toward(speed, 0.0, 3.0 * delta)
	speed = clampf(speed, -REVERSE_SPEED, MAX_SPEED * (1.5 if ramming else 1.0))
	if car_hp <= 0:
		speed = move_toward(speed, 0.0, BRAKE * delta)

	# Steering: straight from the stick, or through a wheel that turns with the stick and eases back.
	var steer := inp.x
	if GameSettings.get_val("drive_wheel"):
		wheel_angle = move_toward(wheel_angle, inp.x, delta * 3.0)
		steer = wheel_angle
	else:
		wheel_angle = inp.x
	var speed_factor := clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
	yaw -= steer * STEER_RATE * speed_factor * delta * signf(speed) * (1.6 if drift else 1.0)
	rotation.y = yaw

	var forward := -transform.basis.z
	velocity = forward * speed
	move_and_slide()

	var hard := absf(speed) > 5.0
	for i in get_slide_collision_count():
		var c = get_slide_collision(i).get_collider()
		if c and c.is_in_group("hittable") and hard:
			c.take_damage(6 if ramming else 3, global_position)
			speed *= 0.4
			Vfx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0))
			Sfx.play_at(get_tree().root, "hurt", global_position, 0.1, -4.0)
		elif hard and c and not c.is_in_group("car"):
			Vfx.sparks(get_parent(), global_position + Vector3(0, 0.6, 0))
			car_hp = maxi(0, car_hp - 1)
			speed *= -0.2
			if get_parent().has_method("shake"):
				get_parent().shake(0.3)

	_smoke_t -= delta
	if (absf(inp.x) > 0.6 and absf(speed) > 6.0 or drift) and _smoke_t <= 0.0:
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
