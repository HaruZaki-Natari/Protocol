extends VehicleBody3D

## Drivable car built in code. Pick a kind before add_child().
## Stick: steer and throttle/reverse. RT: full throttle. A: handbrake.
## Forward is -Z. Undriven cars sit with the brake on.

const KINDS := [
	{"name": "Hatchback", "mass": 900.0, "size": Vector3(1.8, 0.8, 3.8), "cabin": Vector3(1.6, 0.6, 2.0),
		"engine": 42.0, "brake": 30.0, "steer": 0.5, "max_speed": 22.0, "radius": 0.35,
		"color": Color(0.2, 0.55, 0.85)},
	{"name": "Sports Coupe", "mass": 1000.0, "size": Vector3(1.9, 0.6, 4.2), "cabin": Vector3(1.5, 0.5, 1.8),
		"engine": 62.0, "brake": 36.0, "steer": 0.42, "max_speed": 34.0, "radius": 0.34,
		"color": Color(0.9, 0.15, 0.15)},
	{"name": "Pickup", "mass": 1500.0, "size": Vector3(2.0, 0.9, 4.6), "cabin": Vector3(1.9, 0.7, 1.8),
		"engine": 46.0, "brake": 32.0, "steer": 0.42, "max_speed": 24.0, "radius": 0.38,
		"color": Color(0.85, 0.85, 0.87)},
	{"name": "Van", "mass": 1800.0, "size": Vector3(2.0, 1.5, 4.6), "cabin": Vector3(1.9, 0.9, 4.0),
		"engine": 50.0, "brake": 32.0, "steer": 0.36, "max_speed": 21.0, "radius": 0.4,
		"color": Color(0.3, 0.6, 0.35)},
	{"name": "Taxi", "mass": 1000.0, "size": Vector3(1.9, 0.8, 4.0), "cabin": Vector3(1.7, 0.6, 2.0),
		"engine": 54.0, "brake": 32.0, "steer": 0.48, "max_speed": 26.0, "radius": 0.35,
		"color": Color(1.0, 0.78, 0.1)},
]

var kind := 0
var driven := false
var max_speed := 20.0
var _engine_max := 40.0
var _brake_max := 30.0
var _max_steer := 0.5
var _built := false
var _touch_ctrl = null
var _engine: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("car")
	_build()


func kind_name() -> String:
	return KINDS[kind]["name"]


func kind_color() -> Color:
	return KINDS[kind]["color"]


func set_driven(on: bool) -> void:
	driven = on
	sleeping = false


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func _build() -> void:
	if _built:
		return
	_built = true
	var k: Dictionary = KINDS[kind]
	var size: Vector3 = k["size"]
	var cabin: Vector3 = k["cabin"]
	var col: Color = k["color"]
	mass = k["mass"]
	_engine_max = k["engine"]
	_brake_max = k["brake"]
	_max_steer = k["steer"]
	max_speed = k["max_speed"]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.3, 0.0)

	_engine = AudioStreamPlayer3D.new()
	_engine.stream = Sfx.get_stream("engine")
	_engine.unit_size = 6.0
	_engine.max_distance = 45.0
	_engine.volume_db = -14.0
	add_child(_engine)

	var shape := BoxShape3D.new()
	shape.size = size
	var col_node := CollisionShape3D.new()
	col_node.shape = shape
	col_node.position = Vector3(0.0, 0.0, 0.0)
	add_child(col_node)

	var body_mat := _mat(col, 0.35, 0.3)
	_add_box(Vector3.ZERO, size, body_mat)
	var cabin_y := size.y * 0.5 + cabin.y * 0.5 - 0.05
	var cabin_z := -cabin.z * 0.15 if kind != 3 else 0.0
	_add_box(Vector3(0.0, cabin_y, cabin_z), cabin, _mat(Color(0.12, 0.14, 0.17), 0.2, 0.1))
	if kind == 2:
		# Pickup bed behind the cab.
		_add_box(Vector3(0.0, size.y * 0.5 + 0.05, size.z * 0.3), Vector3(size.x * 0.95, 0.15, size.z * 0.4),
			body_mat)
	# Lights: amber at the back, white at the front.
	_add_box(Vector3(size.x * 0.32, 0.0, -size.z * 0.5 - 0.02), Vector3(0.3, 0.12, 0.05),
		_emissive(Color(1.0, 0.95, 0.8)))
	_add_box(Vector3(-size.x * 0.32, 0.0, -size.z * 0.5 - 0.02), Vector3(0.3, 0.12, 0.05),
		_emissive(Color(1.0, 0.95, 0.8)))
	_add_box(Vector3(size.x * 0.32, 0.0, size.z * 0.5 + 0.02), Vector3(0.3, 0.12, 0.05),
		_emissive(Color(1.0, 0.4, 0.1)))
	_add_box(Vector3(-size.x * 0.32, 0.0, size.z * 0.5 + 0.02), Vector3(0.3, 0.12, 0.05),
		_emissive(Color(1.0, 0.4, 0.1)))

	var radius: float = k["radius"]
	var front_z := -size.z * 0.34
	var rear_z := size.z * 0.34
	var half_w := size.x * 0.5 - 0.12
	var mount_y := -size.y * 0.5 + 0.02
	_add_wheel("FL", Vector3(-half_w, mount_y, front_z), radius, true)
	_add_wheel("FR", Vector3(half_w, mount_y, front_z), radius, true)
	_add_wheel("RL", Vector3(-half_w, mount_y, rear_z), radius, false)
	_add_wheel("RR", Vector3(half_w, mount_y, rear_z), radius, false)


func _add_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _add_wheel(wname: String, pos: Vector3, radius: float, steer: bool) -> void:
	var wheel := VehicleWheel3D.new()
	wheel.name = wname
	wheel.position = pos
	wheel.wheel_radius = radius
	wheel.wheel_rest_length = 0.2
	wheel.suspension_travel = 0.25
	wheel.suspension_stiffness = 45.0
	wheel.suspension_max_force = 6000.0
	wheel.damping_compression = 0.9
	wheel.damping_relaxation = 1.1
	wheel.wheel_friction_slip = 2.4
	wheel.wheel_roll_influence = 0.5
	wheel.use_as_steering = steer
	wheel.use_as_traction = true
	# The first child is the wheel mesh, centred on the wheel.
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = radius * 0.6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	mi.material_override = _mat(Color(0.08, 0.08, 0.09), 0.9, 0.0)
	wheel.add_child(mi)
	add_child(wheel)


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _emissive(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.5
	return m


func _physics_process(delta: float) -> void:
	if not driven:
		engine_force = 0.0
		brake = 12.0
		steering = lerpf(steering, 0.0, minf(1.0, delta * 6.0))
		if _engine and _engine.playing:
			_engine.stop()
		return

	if _touch_ctrl == null:
		_touch_ctrl = get_tree().get_first_node_in_group("touch_controls")
	var stick := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_back", "move_forward"))
	if _touch_ctrl and _touch_ctrl.stick != Vector2.ZERO:
		stick = _touch_ctrl.stick
	var rt := Input.is_action_pressed("btn_rt")
	var handbrake := Input.is_action_pressed("btn_a")

	var forward_speed := linear_velocity.dot(-global_basis.z)
	var throttle := 0.0
	var brk := 0.0
	if rt:
		throttle = 1.0
	if stick.y > 0.1:
		throttle = maxf(throttle, stick.y)
	elif stick.y < -0.1:
		if forward_speed > 1.0:
			brk = -stick.y
		else:
			throttle = stick.y
	if handbrake:
		brk = maxf(brk, 1.0)

	var going_fast := absf(forward_speed) > max_speed and sign(forward_speed) == sign(throttle)
	engine_force = 0.0 if going_fast else throttle * _engine_max
	brake = brk * _brake_max
	steering = lerpf(steering, -stick.x * _max_steer, minf(1.0, delta * 8.0))
	if _engine:
		if not _engine.playing:
			_engine.play()
		_engine.pitch_scale = 0.6 + clampf(absf(forward_speed) / max_speed, 0.0, 1.0) * 1.1
