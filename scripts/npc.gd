extends Node3D

## Simple pedestrian: walks back and forth along a sidewalk between two points.
## Built from a handful of meshes, with a leg and arm swing.

var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _target := Vector3.ZERO
var _speed := 1.4
var _phase := randf() * TAU
var _hip_l: Node3D
var _hip_r: Node3D
var _sh_l: Node3D
var _sh_r: Node3D


func setup(a: Vector3, b: Vector3, shirt: Color, pants: Color, speed: float) -> void:
	_a = a
	_b = b
	_target = b
	_speed = speed
	position = a
	_build(shirt, pants)
	_face_target()


func _process(delta: float) -> void:
	var to := _target - position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.2:
		_target = _b if _target == _a else _a
		_face_target()
		return
	position += to.normalized() * _speed * delta
	_phase += delta * _speed * 3.2
	var s := sin(_phase)
	_hip_l.rotation.x = s * 0.45
	_hip_r.rotation.x = -s * 0.45
	_sh_l.rotation.x = -s * 0.35
	_sh_r.rotation.x = s * 0.35


func _face_target() -> void:
	var d := _target - position
	rotation.y = atan2(-d.x, -d.z)


func _build(shirt: Color, pants: Color) -> void:
	var skin := Color(0.72, 0.52, 0.38)
	var hair := Color(0.06, 0.04, 0.04)
	var h := randf_range(0.93, 1.07)
	scale = Vector3(h, h, h)
	for side in [-1.0, 1.0]:
		var hp := Node3D.new()
		hp.position = Vector3(0.1 * side, 0.9, 0.0)
		add_child(hp)
		_capsule(hp, 0.08, 0.84, Vector3(0.0, -0.42, 0.0), pants)
		if side < 0.0:
			_hip_l = hp
		else:
			_hip_r = hp
		var sp := Node3D.new()
		sp.position = Vector3(0.27 * side, 1.42, 0.0)
		add_child(sp)
		_capsule(sp, 0.06, 0.62, Vector3(0.0, -0.31, 0.0), shirt)
		if side < 0.0:
			_sh_l = sp
		else:
			_sh_r = sp
	_capsule(self, 0.17, 0.62, Vector3(0.0, 1.22, 0.0), shirt)
	_capsule(self, 0.15, 0.2, Vector3(0.0, 1.6, 0.0), skin)
	_sphere(self, 0.13, Vector3(0.0, 1.73, 0.0), skin)
	_sphere(self, 0.135, Vector3(0.0, 1.78, 0.01), hair, Vector3(1.0, 0.6, 1.05))


func _capsule(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 3
	_add(parent, mesh, pos, Vector3.ONE, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, scale_v: Vector3 = Vector3.ONE) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	_add(parent, mesh, pos, scale_v, color)


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, scale_v: Vector3, color: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.7
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
