extends CharacterBody3D

## Third-person parkour controller.
## Keyboard: WASD move, Shift sprint, Space jump.
##   - Space again in the air: double jump
##   - Push into a wall while airborne: wall run (short, along the wall)
##   - Space while touching a wall: wall jump
##   - Hold Space against a wall: climb (uses stamina)
##   - Push into a ledge and press Space: mantle up onto it
## Touch: drag left half to move (full push = sprint), drag right half to look,
## tap right half to jump.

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
const MOUSE_SENSITIVITY := 0.003
const TOUCH_LOOK_SENSITIVITY := 0.005
const STICK_RADIUS := 120.0
const TAP_MAX_MS := 200
const TAP_MAX_DIST := 15.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var body_mesh: Node3D = $Body

var _yaw := 0.0
var _pitch := -0.3
var _move_touch_index := -1
var _look_touch_index := -1
var _move_origin := Vector2.ZERO
var _stick_vector := Vector2.ZERO
var _look_press_ms := 0
var _look_moved := 0.0
var _touch_jump := false

var _jumps_left := 1
var _stamina := MAX_STAMINA
var _wall_run_time := 0.0
var _last_wall_normal := Vector3.ZERO
var _busy := false  # true while a scripted mantle is playing


func _ready() -> void:
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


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
	var half := get_viewport().get_visible_rect().size.x * 0.5
	if event.pressed:
		if event.position.x < half and _move_touch_index == -1:
			_move_touch_index = event.index
			_move_origin = event.position
		elif event.position.x >= half and _look_touch_index == -1:
			_look_touch_index = event.index
			_look_press_ms = Time.get_ticks_msec()
			_look_moved = 0.0
	else:
		if event.index == _move_touch_index:
			_move_touch_index = -1
			_stick_vector = Vector2.ZERO
		elif event.index == _look_touch_index:
			if Time.get_ticks_msec() - _look_press_ms < TAP_MAX_MS and _look_moved < TAP_MAX_DIST:
				_touch_jump = true
			_look_touch_index = -1


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _move_touch_index:
		var offset: Vector2 = event.position - _move_origin
		_stick_vector = Vector2(offset.x, -offset.y) / STICK_RADIUS
		_stick_vector = _stick_vector.limit_length(1.0)
	elif event.index == _look_touch_index:
		_look_moved += event.relative.length()
		_look(event.relative * TOUCH_LOOK_SENSITIVITY)


func _look(delta_angles: Vector2) -> void:
	_yaw -= delta_angles.x
	_pitch = clampf(_pitch - delta_angles.y, -1.2, 0.4)
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _read_input() -> Vector2:
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_back", "move_forward")
	if _stick_vector != Vector2.ZERO:
		input = _stick_vector
	return input.limit_length(1.0)


func _physics_process(delta: float) -> void:
	if _busy:
		return

	var input := _read_input()
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var wish := right * input.x + fwd * input.y
	var push := wish.normalized() if wish.length() > 0.2 else Vector3.ZERO
	var sprinting := Input.is_action_pressed("sprint") or _stick_vector.length() > 0.95
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	var jump_pressed := Input.is_action_just_pressed("jump") or _touch_jump
	var jump_held := Input.is_action_pressed("jump")
	_touch_jump = false

	if is_on_floor():
		_jumps_left = 1
		_wall_run_time = 0.0
		_last_wall_normal = Vector3.ZERO
		_stamina = minf(_stamina + STAMINA_REGEN * delta, MAX_STAMINA)

	# Mantle up onto a ledge in front of us.
	if jump_pressed and push != Vector3.ZERO and _try_mantle(push):
		return

	# Probe for a wall: in the air, keep probing the last wall so wall run keeps working.
	var probe := push
	if not is_on_floor() and _last_wall_normal != Vector3.ZERO:
		probe = -_last_wall_normal
	var wall := {}
	if probe != Vector3.ZERO and not is_on_floor():
		var chest := global_position + Vector3(0.0, 0.8, 0.0)
		wall = _ray(chest, chest + probe * 0.9)
	var touching := not wall.is_empty()
	var wall_normal := Vector3.ZERO
	if touching:
		wall_normal = Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
		_last_wall_normal = wall_normal
	else:
		_last_wall_normal = Vector3.ZERO

	if touching and jump_pressed:
		# Wall jump: push off the wall and up.
		velocity = Vector3(wall_normal.x * WALL_JUMP_PUSH, JUMP_VELOCITY, wall_normal.z * WALL_JUMP_PUSH)
		_wall_run_time = WALL_RUN_TIME
		_jumps_left = 1
		move_and_slide()
		return

	if touching and jump_held and _stamina > 0.0:
		# Wall climb: hold jump to climb, drains stamina.
		_stamina -= delta
		velocity = Vector3(-wall_normal.x * 0.5, WALL_CLIMB_SPEED, -wall_normal.z * 0.5)
		move_and_slide()
		return

	if touching and _wall_run_time < WALL_RUN_TIME and input.y > 0.3:
		# Wall run: follow the wall in the direction we are facing.
		var tangent := Vector3.UP.cross(wall_normal).normalized()
		if tangent.dot(fwd) < 0.0:
			tangent = -tangent
		_wall_run_time += delta
		velocity.x = tangent.x * SPRINT_SPEED
		velocity.z = tangent.z * SPRINT_SPEED
		velocity.y -= GRAVITY * WALL_RUN_GRAVITY_SCALE * delta
		move_and_slide()
		_face(Vector3(velocity.x, 0.0, velocity.z))
		return

	var target := wish.limit_length(1.0) * speed
	if is_on_floor():
		velocity.x = target.x
		velocity.z = target.z
		if jump_pressed:
			velocity.y = JUMP_VELOCITY
	else:
		velocity.y -= GRAVITY * delta
		velocity.x = lerpf(velocity.x, target.x, 4.0 * delta)
		velocity.z = lerpf(velocity.z, target.z, 4.0 * delta)
		if jump_pressed and _jumps_left > 0:
			velocity.y = DOUBLE_JUMP_VELOCITY
			_jumps_left -= 1

	move_and_slide()
	_face(Vector3(velocity.x, 0.0, velocity.z))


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
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, MANTLE_TIME)
	tween.tween_callback(func() -> void: _busy = false)
	return true


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query)


func _face(dir: Vector3) -> void:
	if dir.length() > 0.5:
		body_mesh.rotation.y = atan2(-dir.x, -dir.z)
