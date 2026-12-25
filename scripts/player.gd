extends CharacterBody3D

## Third-person base controller.
## Desktop: WASD to move, Space to jump, mouse to look (captured while playing).
## Touch: drag on the left half to move, drag on the right half to look.

const SPEED := 6.0
const JUMP_VELOCITY := 6.0
const GRAVITY := 18.0
const MOUSE_SENSITIVITY := 0.003
const TOUCH_LOOK_SENSITIVITY := 0.005
const STICK_RADIUS := 120.0

@onready var camera_pivot: Node3D = $CameraPivot

var _yaw := 0.0
var _pitch := -0.3
var _move_touch_index := -1
var _look_touch_index := -1
var _move_origin := Vector2.ZERO
var _stick_vector := Vector2.ZERO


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
	else:
		if event.index == _move_touch_index:
			_move_touch_index = -1
			_stick_vector = Vector2.ZERO
		elif event.index == _look_touch_index:
			_look_touch_index = -1


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _move_touch_index:
		var offset: Vector2 = event.position - _move_origin
		_stick_vector = Vector2(offset.x, -offset.y) / STICK_RADIUS
		_stick_vector = _stick_vector.limit_length(1.0)
	elif event.index == _look_touch_index:
		_look(event.relative * TOUCH_LOOK_SENSITIVITY)


func _look(delta_angles: Vector2) -> void:
	_yaw -= delta_angles.x
	_pitch = clampf(_pitch - delta_angles.y, -1.2, 0.4)
	camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _physics_process(delta: float) -> void:
	# Keyboard input combined with the touch stick.
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_back", "move_forward")
	if _stick_vector != Vector2.ZERO:
		input = _stick_vector
	input = input.limit_length(1.0)

	# Move relative to the camera's yaw.
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var direction := (right * input.x + forward * input.y)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	move_and_slide()

	if direction.length() > 0.01:
		rotation.y = atan2(-direction.x, -direction.z)
