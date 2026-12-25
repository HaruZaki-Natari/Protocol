extends CharacterBody3D

## Third-person controller, Xbox 360 style.
##   Left stick   move: a small push walks, a full push jogs
##   RT (hold)    sprint. Sprint into a wall to climb it (uses stamina)
##   A            charge jump: a quick tap is a small hop, a full charge is a high jump.
##                A held in the air = glide (arms and legs leave trails).
##                A pressed against a wall in the air = wall jump.
##   X            mantle / vault onto a ledge in front (hold in the air to keep trying)
##   Y            re-centre the camera
##   RB           slide (sprinting)
##   X (near a car)  enter the car. X in a car = get out. Driving: stick steer and
##                   throttle/reverse, RT full throttle, A handbrake.
## Keyboard: WASD move, mouse look, Space A, E X, R Y, C RB, Shift RT.

const JOG_SPEED := 6.0
const SPRINT_SPEED := 9.5
const CHARGE_MOVE_SCALE := 0.35
const CHARGE_MAX := 0.9
const JUMP_MIN := 7.4
const JUMP_MAX := 15.5
const GRAVITY := 22.0
const FALL_GRAVITY_SCALE := 1.35
const GLIDE_GRAVITY_SCALE := 0.2
const GLIDE_FALL := 2.4
const GLIDE_SPEED := 9.0
const WALL_JUMP_PUSH := 7.5
const WALL_JUMP_UP := 7.5
const WALL_RUN_GRAVITY_SCALE := 0.25
const WALL_RUN_TIME := 1.2
const CLIMB_SPEED := 5.0
const MAX_STAMINA := 4.0
const STAMINA_DRAIN := 1.0
const STAMINA_REGEN := 1.0
const MANTLE_MIN := -1.0
const MANTLE_MAX := 2.4
const MANTLE_TIME := 0.35
const SLIDE_TIME := 0.7
const SLIDE_START := 14.0
const STEP_DISTANCE := 2.0
const CRACK_SPEED := 7.5
const MOUSE_SENSITIVITY := 0.003
const TOUCH_LOOK_BASE := 0.005
const RECENTRE_SPEED := 6.0
const DEADZONE := 0.08

@onready var camera_pivot: Node3D = $CameraPivot
@onready var rig: CharacterRig = $Body
@onready var camera: Camera3D = $CameraPivot/SpringArm/Camera

var _yaw := 0.0
var _pitch := -0.3
var _look_touch_index := -1
var _recentring := false
var _touch_ctrl = null
var _fx = null
var _charging := false
var _charge_t := 0.0
var _stamina := MAX_STAMINA
var _wall_run_time := 0.0
var _last_wall_normal := Vector3.ZERO
var _busy := false
var _slide_timer := 0.0
var _slide_dir := Vector3.ZERO
var _was_on_floor := true
var _step_dist := 0.0
var _step_left := true
var _shake := 0.0
var _fov_base := 75.0
var _car = null   # the car being driven, or null on foot
var _foot_air := [true, true]
var _foot_cd := [0.0, 0.0]


func _ready() -> void:
	add_to_group("player")
	InputSetup.ensure()
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_fov_base = camera.fov
	_touch_ctrl = get_tree().get_first_node_in_group("touch_controls")
	_fx = get_tree().get_first_node_in_group("effects")


## 0..1 while A is held on the ground; used by the HUD bar.
func charge_ratio() -> float:
	if not _charging:
		return 0.0
	return _charge_t / CHARGE_MAX


func stamina_ratio() -> float:
	return _stamina / MAX_STAMINA


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * MOUSE_SENSITIVITY)
	elif event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _look_touch_index == -1:
			_look_touch_index = event.index
	elif event.index == _look_touch_index:
		_look_touch_index = -1


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _look_touch_index:
		_look(event.relative * TOUCH_LOOK_BASE * Settings.touch_sensitivity)


func _look(delta_angles: Vector2) -> void:
	_recentring = false
	_yaw -= delta_angles.x
	_pitch = clampf(_pitch - delta_angles.y, -1.2, 0.4)
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _read_input() -> Vector2:
	# Look the touch controls up each frame: they may be created after the player.
	if _touch_ctrl == null:
		_touch_ctrl = get_tree().get_first_node_in_group("touch_controls")
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_back", "move_forward")
	if _touch_ctrl and _touch_ctrl.stick != Vector2.ZERO:
		input = _touch_ctrl.stick
	if input.length() < DEADZONE:
		return Vector2.ZERO
	return input.limit_length(1.0)


func _physics_process(delta: float) -> void:
	if _fx == null:
		_fx = get_tree().get_first_node_in_group("effects")

	# X is the context button: exit a car, or enter a car when one is close.
	if _car != null and not is_instance_valid(_car):
		_car = null
		collision_layer = 1
		rig.visible = true
	if _car != null:
		if Input.is_action_just_pressed("btn_x"):
			_exit_car()
			return
		var c = _car
		global_position = c.global_position + Vector3(0.0, -0.5, 0.0)
		velocity = Vector3.ZERO
		_yaw = lerp_angle(_yaw, c.rotation.y, minf(1.0, delta * 3.0))
		camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
		return
	if not _busy and Input.is_action_just_pressed("btn_x") and _try_enter():
		return

	if Input.is_action_just_pressed("btn_y"):
		_recentring = true
	if _recentring:
		_yaw = lerp_angle(_yaw, rig.rotation.y, minf(1.0, delta * RECENTRE_SPEED))
		camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
		if absf(angle_difference(_yaw, rig.rotation.y)) < 0.01:
			_recentring = false

	if _busy:
		rig.animate(delta, {"mode": "mantle", "speed": 0.0, "vy": 0.0, "wall_side": 0.0})
		return

	var input := _read_input()
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	# wish keeps the analog strength of the stick (length <= 1).
	var wish := right * input.x + fwd * input.y
	var push := wish.normalized() if wish.length() > 0.2 else Vector3.ZERO

	var on_floor := is_on_floor()
	var sprint := Input.is_action_pressed("btn_rt")
	var base_speed := SPRINT_SPEED if sprint else JOG_SPEED
	var a_pressed := Input.is_action_just_pressed("btn_a")
	var a_held := Input.is_action_pressed("btn_a")
	var a_released := Input.is_action_just_released("btn_a")

	if on_floor:
		_wall_run_time = 0.0
		_stamina = minf(_stamina + STAMINA_REGEN * delta, MAX_STAMINA)
	_update_camera_feel(delta, sprint)

	# X: mantle. Holding X in the air keeps trying to grab a ledge.
	var x_go := Input.is_action_just_pressed("btn_x") or (Input.is_action_pressed("btn_x") and not on_floor)
	if push != Vector3.ZERO and x_go and _try_mantle(push):
		rig.animate(delta, {"mode": "mantle", "speed": 0.0, "vy": 0.0, "wall_side": 0.0})
		_was_on_floor = on_floor
		return

	# RB: slide while sprinting on the ground.
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if Input.is_action_just_pressed("btn_rb") and on_floor and sprint and _slide_timer <= 0.0 and hspeed > 1.0:
		_slide_dir = Vector3(velocity.x, 0.0, velocity.z).normalized()
		_slide_timer = SLIDE_TIME

	if not on_floor and velocity.y < 0.0 and mode != "glide" and mode != "wall_run" and mode != "climb":
		velocity.y -= GRAVITY * (FALL_GRAVITY_SCALE - 1.0) * delta
	var vy_before := velocity.y
	var mode := "ground" if on_floor else "air"
	var wall_side := 0.0

	# A on the ground: hold to charge, release to jump. Height follows the charge.
	if on_floor and a_pressed:
		_charging = true
		_charge_t = 0.0
	var jumped := false
	if _charging:
		if not on_floor:
			_charging = false
		elif a_released:
			_charging = false
			velocity.y = lerpf(JUMP_MIN, JUMP_MAX, _charge_t / CHARGE_MAX)
			jumped = true
			if _fx != null:
				_fx.sfx("jump", global_position, 0.06, -6.0)
		elif a_held:
			_charge_t = minf(_charge_t + delta, CHARGE_MAX)
		if _charging:
			mode = "charge"

	# Wall probe. In the air, keep probing the last wall so wall run keeps working.
	var probe := push
	if not on_floor and _last_wall_normal != Vector3.ZERO:
		probe = -_last_wall_normal
	var touching := false
	var wall_normal := Vector3.ZERO
	if probe != Vector3.ZERO:
		var chest := global_position + Vector3(0.0, 0.8, 0.0)
		var wall := _ray(chest, chest + probe * 0.9)
		if not wall.is_empty():
			var flat := Vector3(wall.normal.x, 0.0, wall.normal.z)
			if flat.length() > 0.1:
				touching = true
				wall_normal = flat.normalized()
				wall_side = -signf(wall_normal.dot(right))
	_last_wall_normal = wall_normal if touching else Vector3.ZERO

	var move_speed := base_speed * (CHARGE_MOVE_SCALE if _charging else 1.0)
	var target := wish * move_speed

	if _slide_timer > 0.0:
		_slide_timer -= delta
		mode = "slide"
		var s := lerpf(6.0, SLIDE_START, _slide_timer / SLIDE_TIME)
		velocity.x = _slide_dir.x * s
		velocity.z = _slide_dir.z * s
		if on_floor:
			velocity.y = -1.0
		else:
			velocity.y -= GRAVITY * delta
	elif touching and not on_floor and a_pressed:
		mode = "wall_jump"
		velocity = Vector3(wall_normal.x * WALL_JUMP_PUSH, WALL_JUMP_UP, wall_normal.z * WALL_JUMP_PUSH)
		if _fx != null:
			_fx.sfx("jump", global_position, 0.06, -4.0)
		_wall_run_time = WALL_RUN_TIME
	elif touching and sprint and push != Vector3.ZERO and _stamina > 0.0:
		# Wall climb: keep going up. Mantle automatically when a ledge is in reach.
		if _try_mantle(push):
			rig.animate(delta, {"mode": "mantle", "speed": 0.0, "vy": 0.0, "wall_side": 0.0})
			_was_on_floor = on_floor
			return
		mode = "climb"
		_charging = false
		_stamina -= STAMINA_DRAIN * delta
		velocity = Vector3(-wall_normal.x, CLIMB_SPEED, -wall_normal.z)
	elif touching and not on_floor and _wall_run_time < WALL_RUN_TIME and input.y > 0.3 and not sprint:
		mode = "wall_run"
		var tangent := Vector3.UP.cross(wall_normal).normalized()
		if tangent.dot(fwd) < 0.0:
			tangent = -tangent
		_wall_run_time += delta
		velocity.x = tangent.x * SPRINT_SPEED
		velocity.z = tangent.z * SPRINT_SPEED
		velocity.y -= GRAVITY * WALL_RUN_GRAVITY_SCALE * delta
	elif on_floor:
		velocity.x = target.x
		velocity.z = target.z
	elif a_held and not jumped:
		# Glide: slow fall, steer with the stick.
		mode = "glide"
		velocity.y = maxf(velocity.y - GRAVITY * GLIDE_GRAVITY_SCALE * delta, -GLIDE_FALL)
		var glide_dir := push if push != Vector3.ZERO else fwd * 0.6
		var gt := glide_dir * GLIDE_SPEED
		velocity.x = lerpf(velocity.x, gt.x, minf(1.0, 2.0 * delta))
		velocity.z = lerpf(velocity.z, gt.z, minf(1.0, 2.0 * delta))
	else:
		velocity.y -= GRAVITY * delta
		velocity.x = lerpf(velocity.x, target.x, minf(1.0, 4.0 * delta))
		velocity.z = lerpf(velocity.z, target.z, minf(1.0, 4.0 * delta))

	move_and_slide()

	var landed := is_on_floor() and not _was_on_floor
	_was_on_floor = is_on_floor()
	if landed:
		_on_land(vy_before)

	if mode != "climb" and mode != "wall_jump":
		_face(Vector3(velocity.x, 0.0, velocity.z), delta)
	_foot_cracks(delta, on_floor, sprint)

	rig.animate(delta, {
		"mode": mode,
		"speed": Vector2(velocity.x, velocity.z).length(),
		"vy": vy_before,
		"wall_side": wall_side,
	})
	if _fx != null:
		_fx.set_whoosh(mode == "glide", velocity.length() / GLIDE_SPEED)


func _update_camera_feel(delta: float, sprint: bool) -> void:
	var sprint_amt := 0.0
	if sprint:
		sprint_amt = clampf(Vector2(velocity.x, velocity.z).length() / SPRINT_SPEED, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, _fov_base + 12.0 * sprint_amt, minf(1.0, delta * 4.0))
	_shake = lerpf(_shake, 0.0, minf(1.0, delta * 6.0))
	camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.02
	camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.02


## Looks for a ledge in front (along dir) and smoothly moves the player onto it.
func _try_mantle(dir: Vector3) -> bool:
	var chest := global_position + Vector3(0.0, 0.8, 0.0)
	var wall := _ray(chest, chest + dir * 1.0)
	if wall.is_empty():
		return false

	var probe: Vector3 = wall.position + dir * 0.5
	var top := _ray(
		Vector3(probe.x, global_position.y + 3.0, probe.z),
		Vector3(probe.x, global_position.y - 1.0, probe.z))
	if top.is_empty():
		return false

	var gain: float = top.position.y - global_position.y
	if gain < MANTLE_MIN or gain > MANTLE_MAX:
		return false

	var target := Vector3(probe.x, top.position.y + 0.05, probe.z)
	_busy = true
	velocity = Vector3.ZERO
	_charging = false
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, MANTLE_TIME)
	tween.tween_callback(func() -> void: _busy = false)
	return true


func _on_land(impact_vy: float) -> void:
	var impact := -impact_vy
	if impact < 4.0:
		return
	rig.land(clampf(impact / 14.0, 0.2, 1.0))
	if _fx != null:
		_fx.sfx("land", global_position, 0.05, clampf(-12.0 + impact * 0.8, -12.0, 0.0))
	_shake = maxf(_shake, clampf(impact / 16.0, 0.1, 0.9))
	if _fx == null:
		return
	var hit := _ray(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 1.0)
	if hit.is_empty():
		return
	_fx.dust(hit.position, 10 + int(impact), clampf(impact / 10.0, 0.5, 2.0))
	if impact > 8.0:
		_fx.crack(hit.position, hit.normal, 1.2 + impact * 0.06, true)


## Cracks come from the real foot that touches the ground, so left and right match the feet.
## A foot counts as landing when it goes from in the air to within a few cm of the ground.
func _foot_cracks(delta: float, on_floor: bool, sprint: bool) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var feet := [rig.foot_left, rig.foot_right]
	for i in 2:
		_foot_cd[i] = maxf(0.0, _foot_cd[i] - delta)
		var foot: Node3D = feet[i]
		var p := foot.global_position
		var hit := _ray(p + Vector3.UP * 0.6, p + Vector3.DOWN * 2.0)
		var height := 99.0
		if not hit.is_empty():
			height = p.y - hit.position.y
		var contact := height < 0.13
		if contact and _foot_air[i] and on_floor and hv > 1.0 and _foot_cd[i] <= 0.0 and _fx != null and not hit.is_empty():
			_foot_cd[i] = 0.18
			_fx.sfx("step", hit.position, 0.12, -10.0 if sprint else -16.0)
			if sprint and hv > CRACK_SPEED:
				_fx.crack(hit.position, hit.normal, randf_range(0.7, 1.0), false)
				_fx.dust(hit.position, 3, 0.3)
		_foot_air[i] = not contact


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() > 0.5:
		var target := atan2(-dir.x, -dir.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target, minf(1.0, delta * 12.0))


func _nearest_car(max_dist: float):
	var best = null
	var best_d := max_dist
	for c in get_tree().get_nodes_in_group("car"):
		var d: float = global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


func _try_enter() -> bool:
	var c = _nearest_car(4.0)
	if c == null:
		return false
	_car = c
	c.set_driven(true)
	if _fx != null:
		_fx.set_whoosh(false, 0.0)
	velocity = Vector3.ZERO
	_charging = false
	collision_layer = 0
	rig.visible = false
	return true


func _exit_car() -> void:
	var c = _car
	_car = null
	c.set_driven(false)
	global_position = c.global_position + c.global_basis.x * 1.6 + Vector3(0.0, -0.5, 0.0)
	velocity = Vector3.ZERO
	_was_on_floor = false
	collision_layer = 1
	rig.visible = true


## Short hint for the HUD: what X does right now.
func prompt_text() -> String:
	if _car != null:
		return "X: Get out   %d km/h" % int(_car.speed_kmh())
	var c = _nearest_car(4.0)
	if c != null:
		return "X: Drive " + c.kind_name()
	return ""
