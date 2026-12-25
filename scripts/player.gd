extends CharacterBody3D

## Third-person parkour controller with Xbox 360 style controls.
## Touch: on-screen buttons (touch_controls.gd). Drag anywhere else to look.
## Keyboard: WASD move, mouse look, Space A, F B, E X, R Y, C RB, Shift RT, Ctrl LT.
##
##   Left stick  move            A   jump / double jump / wall jump
##   Hold A on a wall: climb (uses stamina)
##   B   dash                    X   mantle or vault onto a ledge in front
##   Y   re-centre the camera    RB  slide (while sprinting)
##   RT  sprint                  LT  walk slowly
##   Push into a wall while airborne: wall run

const WALK_SPEED := 6.0
const SPRINT_SPEED := 9.5
const JUMP_VELOCITY := 6.5
const DOUBLE_JUMP_VELOCITY := 6.0
const WALL_JUMP_PUSH := 7.5
const GRAVITY := 20.0
const WALL_RUN_GRAVITY_SCALE := 0.25
const WALL_RUN_TIME := 1.2
const WALL_CLIMB_SPEED := 4.5
const MAX_STAMINA := 2.0
const STAMINA_REGEN := 0.8
const MANTLE_MIN := -1.0
const MANTLE_MAX := 2.4
const MANTLE_TIME := 0.35
const DASH_SPEED := 16.0
const DASH_TIME := 0.2
const DASH_COOLDOWN := 0.7
const SLIDE_TIME := 0.7
const SLIDE_START := 14.0
const STEP_DISTANCE := 2.0
const CRACK_SPEED := 7.5
const MOUSE_SENSITIVITY := 0.003
const TOUCH_LOOK_SENSITIVITY := 0.005
const RECENTRE_SPEED := 6.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var rig: CharacterRig = $Body
@onready var camera: Camera3D = $CameraPivot/SpringArm/Camera

var _yaw := 0.0
var _pitch := -0.3
var _look_touch_index := -1
var _recentring := false
var _touch_ctrl = null
var _fx = null
var _jumps_left := 1
var _stamina := MAX_STAMINA
var _wall_run_time := 0.0
var _last_wall_normal := Vector3.ZERO
var _busy := false
var _dash_timer := 0.0
var _dash_cooldown := 0.0
var _dash_dir := Vector3.ZERO
var _slide_timer := 0.0
var _slide_dir := Vector3.ZERO
var _was_on_floor := true
var _step_dist := 0.0
var _step_left := true
var _shake := 0.0
var _fov_base := 75.0


func _ready() -> void:
	InputSetup.ensure()
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_fov_base = camera.fov
	_touch_ctrl = get_tree().get_first_node_in_group("touch_controls")
	_fx = get_tree().get_first_node_in_group("effects")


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
		_look(event.relative * TOUCH_LOOK_SENSITIVITY)


func _look(delta_angles: Vector2) -> void:
	_recentring = false
	_yaw -= delta_angles.x
	_pitch = clampf(_pitch - delta_angles.y, -1.2, 0.4)
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _read_input() -> Vector2:
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_back", "move_forward")
	if _touch_ctrl and _touch_ctrl.stick != Vector2.ZERO:
		input = _touch_ctrl.stick
	return input.limit_length(1.0)


func _physics_process(delta: float) -> void:
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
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
	var wish := (right * input.x + fwd * input.y).limit_length(1.0)
	var push := wish.normalized() if wish.length() > 0.2 else Vector3.ZERO

	var on_floor := is_on_floor()
	var sprint := Input.is_action_pressed("btn_rt")
	var speed := SPRINT_SPEED if sprint else WALK_SPEED
	if Input.is_action_pressed("btn_lt"):
		speed = WALK_SPEED * 0.5
	var jump_pressed := Input.is_action_just_pressed("btn_a")
	var jump_held := Input.is_action_pressed("btn_a")

	if on_floor:
		_jumps_left = 1
		_wall_run_time = 0.0
		_last_wall_normal = Vector3.ZERO
		_stamina = minf(_stamina + STAMINA_REGEN * delta, MAX_STAMINA)

	# Camera feel: wider FOV when sprinting, shake from landings.
	var sprint_amt := 0.0
	if sprint:
		sprint_amt = clampf(Vector2(velocity.x, velocity.z).length() / SPRINT_SPEED, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, _fov_base + 12.0 * sprint_amt, minf(1.0, delta * 4.0))
	_shake = lerpf(_shake, 0.0, minf(1.0, delta * 6.0))
	camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.02
	camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.02

	# X: mantle or vault toward a ledge in front. Holding X in the air keeps trying.
	var x_pressed := Input.is_action_just_pressed("btn_x") or (Input.is_action_pressed("btn_x") and not on_floor)
	if push != Vector3.ZERO and x_pressed and _try_mantle(push):
		_busy = true
		rig.animate(delta, {"mode": "mantle", "speed": 0.0, "vy": 0.0, "wall_side": 0.0})
		_was_on_floor = on_floor
		return

	# B: dash. RB: slide while sprinting.
	if Input.is_action_just_pressed("btn_b") and _dash_cooldown <= 0.0 and _dash_timer <= 0.0:
		_dash_dir = push if push != Vector3.ZERO else fwd
		_dash_timer = DASH_TIME
		_dash_cooldown = DASH_COOLDOWN
	var horizontal := Vector2(velocity.x, velocity.z)
	if Input.is_action_just_pressed("btn_rb") and on_floor and sprint and _slide_timer <= 0.0:
		_slide_dir = Vector3(velocity.x, 0.0, velocity.z).normalized() if horizontal.length() > 1.0 else fwd
		_slide_timer = SLIDE_TIME

	var vy_before := velocity.y
	var mode := "ground" if on_floor else "air"
	var wall_side := 0.0

	if _dash_timer > 0.0:
		_dash_timer -= delta
		mode = "dash"
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
		if not on_floor:
			velocity.y -= GRAVITY * delta
	elif _slide_timer > 0.0:
		_slide_timer -= delta
		mode = "slide"
		var s := lerpf(6.0, SLIDE_START, _slide_timer / SLIDE_TIME)
		velocity.x = _slide_dir.x * s
		velocity.z = _slide_dir.z * s
		if on_floor:
			velocity.y = -1.0
		else:
			velocity.y -= GRAVITY * delta
	else:
		# Wall probe. In the air keep probing the last wall so wall run keeps working.
		var touching := false
		var wall_normal := Vector3.ZERO
		var probe := push
		if not on_floor and _last_wall_normal != Vector3.ZERO:
			probe = -_last_wall_normal
		if probe != Vector3.ZERO and not on_floor:
			var chest := global_position + Vector3(0.0, 0.8, 0.0)
			var wall := _ray(chest, chest + probe * 0.9)
			if not wall.is_empty():
				var flat := Vector3(wall.normal.x, 0.0, wall.normal.z)
				if flat.length() > 0.1:
					touching = true
					wall_normal = flat.normalized()
					wall_side = -signf(wall_normal.dot(right))
		_last_wall_normal = wall_normal if touching else Vector3.ZERO

		if touching and jump_pressed:
			mode = "wall_jump"
			velocity = Vector3(wall_normal.x * WALL_JUMP_PUSH, JUMP_VELOCITY, wall_normal.z * WALL_JUMP_PUSH)
			_wall_run_time = WALL_RUN_TIME
			_jumps_left = 1
		elif touching and jump_held and _stamina > 0.0:
			mode = "climb"
			_stamina -= delta
			velocity = Vector3(-wall_normal.x * 0.5, WALL_CLIMB_SPEED, -wall_normal.z * 0.5)
		elif touching and _wall_run_time < WALL_RUN_TIME and input.y > 0.3:
			mode = "wall_run"
			var tangent := Vector3.UP.cross(wall_normal).normalized()
			if tangent.dot(fwd) < 0.0:
				tangent = -tangent
			_wall_run_time += delta
			velocity.x = tangent.x * SPRINT_SPEED
			velocity.z = tangent.z * SPRINT_SPEED
			velocity.y -= GRAVITY * WALL_RUN_GRAVITY_SCALE * delta
		else:
			var target := wish * speed
			if on_floor:
				velocity.x = target.x
				velocity.z = target.z
				if jump_pressed:
					velocity.y = JUMP_VELOCITY
			else:
				velocity.y -= GRAVITY * delta
				velocity.x = lerpf(velocity.x, target.x, minf(1.0, 4.0 * delta))
				velocity.z = lerpf(velocity.z, target.z, minf(1.0, 4.0 * delta))
				if jump_pressed and _jumps_left > 0:
					velocity.y = DOUBLE_JUMP_VELOCITY
					_jumps_left -= 1

	move_and_slide()

	var landed := is_on_floor() and not _was_on_floor
	_was_on_floor = is_on_floor()
	if landed:
		_on_land(vy_before)

	if mode != "climb" and mode != "wall_jump":
		_face(Vector3(velocity.x, 0.0, velocity.z), delta)
	_footsteps(on_floor, sprint)

	rig.animate(delta, {
		"mode": mode,
		"speed": Vector2(velocity.x, velocity.z).length(),
		"vy": vy_before,
		"wall_side": wall_side,
	})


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
	velocity = Vector3.ZERO
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, MANTLE_TIME)
	tween.tween_callback(func() -> void: _busy = false)
	return true


func _on_land(impact_vy: float) -> void:
	var impact := -impact_vy
	if impact < 4.0:
		return
	rig.land(clampf(impact / 14.0, 0.2, 1.0))
	_shake = maxf(_shake, clampf(impact / 16.0, 0.1, 0.9))
	if _fx == null:
		return
	var hit := _ray(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 1.0)
	if hit.is_empty():
		return
	_fx.dust(hit.position, 10 + int(impact), clampf(impact / 10.0, 0.5, 2.0))
	if impact > 8.0:
		_fx.crack(hit.position, hit.normal, 1.2 + impact * 0.06, true)


## Sprinting on the ground leaves cracks under the feet.
func _footsteps(on_floor: bool, sprint: bool) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	if on_floor and sprint and hv > CRACK_SPEED:
		_step_dist += hv * get_physics_process_delta_time()
		if _step_dist >= STEP_DISTANCE:
			_step_dist = 0.0
			_spawn_crack(_step_left)
			_step_left = not _step_left
	else:
		_step_dist = 0.0


func _spawn_crack(left: bool) -> void:
	if _fx == null:
		return
	var foot: Node3D = rig.foot_left if left else rig.foot_right
	var p := foot.global_position
	var hit := _ray(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.8)
	if hit.is_empty():
		return
	_fx.crack(hit.position, hit.normal, randf_range(0.8, 1.2), false)
	_fx.dust(hit.position, 4, 0.4)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() > 0.5:
		var target := atan2(-dir.x, -dir.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target, minf(1.0, delta * 12.0))
