class_name CharacterRig
extends Node3D

## Procedural crash-test-dummy style mannequin with articulated joints.
## Built in code and animated from the player's movement state.

const BODY_COLOR := Color(0.88, 0.88, 0.9)
const JOINT_COLOR := Color(0.16, 0.16, 0.19)
const STRIPE_COLOR := Color(0.95, 0.45, 0.1)
const KEYS := ["hip_l", "hip_r", "knee_l", "knee_r", "sh_l", "sh_r", "shz_l", "shz_r",
	"el_l", "el_r", "torso_x", "torso_z", "pelvis_y"]

var pelvis: Node3D
var torso: Node3D
var head: Node3D
var shoulder_l: Node3D
var shoulder_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var foot_left: Node3D
var foot_right: Node3D
var hand_l: Node3D
var hand_r: Node3D
var toe_l: Node3D
var toe_r: Node3D
var _trails: Array = []

var _phase := 0.0
var _time := 0.0
var _squash := 0.0
var _cur := {}


func _ready() -> void:
	_build()
	for key in KEYS:
		_cur[key] = 0.0
	_cur["pelvis_y"] = 0.98


## Called by the player when it lands hard.
func land(strength: float) -> void:
	_squash = 0.12 * strength


func animate(delta: float, st: Dictionary) -> void:
	_time += delta
	var mode: String = st["mode"]
	var speed: float = st["speed"]
	var vy: float = st["vy"]
	var wall_side: float = st["wall_side"]
	var move := clampf(speed / 9.5, 0.0, 1.0)

	var t := {}
	for key in KEYS:
		t[key] = 0.0
	t["pelvis_y"] = 0.98

	match mode:
		"ground":
			if speed > 0.3:
				_phase += delta * (4.5 + 6.0 * move)
				_locomotion(t, move)
			else:
				_idle(t)
		"air":
			if vy > 1.0:
				_jump_pose(t)
			else:
				_fall_pose(t)
		"wall_jump":
			_jump_pose(t)
		"charge":
			t["hip_l"] = 0.45
			t["hip_r"] = 0.45
			t["knee_l"] = -0.6
			t["knee_r"] = -0.6
			t["torso_x"] = -0.2
			t["sh_l"] = 0.4
			t["sh_r"] = 0.4
			t["el_l"] = -1.0
			t["el_r"] = -1.0
			t["pelvis_y"] = 0.78
		"glide":
			# Arms spread like wings, body leaning into a dive.
			t["torso_x"] = -0.45
			t["sh_l"] = -0.25
			t["sh_r"] = -0.25
			t["shz_l"] = -1.3
			t["shz_r"] = 1.3
			t["el_l"] = 0.0
			t["el_r"] = 0.0
			t["hip_l"] = -0.15
			t["hip_r"] = -0.15
		"wall_run":
			_phase += delta * 9.0
			_locomotion(t, 1.0)
			t["torso_z"] = -wall_side * 0.25
			t["shz_l"] = -1.2
			t["shz_r"] = 1.2
		"climb":
			_phase += delta * 5.0
			var s := sin(_phase)
			t["sh_l"] = -2.6 + 0.5 * s
			t["sh_r"] = -2.6 - 0.5 * s
			t["el_l"] = -0.5
			t["el_r"] = -0.5
			t["hip_l"] = 0.8 * maxf(0.0, s)
			t["knee_l"] = -1.2 * maxf(0.0, s)
			t["hip_r"] = 0.8 * maxf(0.0, -s)
			t["knee_r"] = -1.2 * maxf(0.0, -s)
			t["torso_x"] = -0.12
		"mantle":
			t["sh_l"] = -2.2
			t["sh_r"] = -2.2
			t["el_l"] = -0.4
			t["el_r"] = -0.4
			t["hip_l"] = 0.9
			t["knee_l"] = -1.0
			t["torso_x"] = -0.2
		"dash":
			t["torso_x"] = -0.35
			t["hip_l"] = 0.9
			t["hip_r"] = -0.4
			t["knee_r"] = -0.6
			t["sh_l"] = 0.8
			t["sh_r"] = 0.8
			t["el_l"] = -0.3
			t["el_r"] = -0.3
		"slide":
			t["torso_x"] = 0.35
			t["hip_l"] = 1.3
			t["hip_r"] = 1.3
			t["sh_l"] = -0.4
			t["sh_r"] = -0.4
			t["pelvis_y"] = 0.7

	_apply(delta, t)
	_update_trails(mode == "glide")


func _locomotion(t: Dictionary, move: float) -> void:
	var s := sin(_phase)
	var c := cos(_phase)
	var amp := 0.25 + 0.55 * move
	t["hip_l"] = s * amp
	t["hip_r"] = -s * amp
	var bend := 0.15 + 0.9 * move
	t["knee_l"] = -bend * maxf(0.0, c)
	t["knee_r"] = -bend * maxf(0.0, -c)
	t["sh_l"] = -s * 0.7 * (0.4 + move)
	t["sh_r"] = s * 0.7 * (0.4 + move)
	t["el_l"] = -(0.3 + 0.6 * move)
	t["el_r"] = -(0.3 + 0.6 * move)
	t["torso_x"] = -(0.04 + 0.2 * move)
	t["pelvis_y"] = 0.98 + absf(s) * 0.03 * move


func _idle(t: Dictionary) -> void:
	var b := sin(_time * 2.0)
	t["torso_x"] = b * 0.015
	t["sh_l"] = 0.08 + b * 0.02
	t["sh_r"] = 0.08 - b * 0.02
	t["el_l"] = -0.15
	t["el_r"] = -0.15
	t["pelvis_y"] = 0.98 + b * 0.005


func _jump_pose(t: Dictionary) -> void:
	t["hip_l"] = 0.6
	t["hip_r"] = 0.6
	t["knee_l"] = -1.0
	t["knee_r"] = -1.0
	t["sh_l"] = -2.4
	t["sh_r"] = -2.4
	t["el_l"] = -0.2
	t["el_r"] = -0.2


func _fall_pose(t: Dictionary) -> void:
	t["hip_l"] = 0.25
	t["hip_r"] = 0.25
	t["knee_l"] = -0.35
	t["knee_r"] = -0.35
	t["sh_l"] = -0.4
	t["sh_r"] = -0.4
	t["shz_l"] = -1.0
	t["shz_r"] = 1.0
	t["el_l"] = -0.3
	t["el_r"] = -0.3
	t["torso_x"] = 0.05


func _apply(delta: float, t: Dictionary) -> void:
	var k := minf(1.0, delta * 14.0)
	for key in KEYS:
		_cur[key] = lerpf(_cur[key], t[key], k)
	_squash = lerpf(_squash, 0.0, minf(1.0, delta * 8.0))

	pelvis.position.y = _cur["pelvis_y"] - _squash
	torso.rotation = Vector3(_cur["torso_x"], 0.0, _cur["torso_z"])
	head.rotation = Vector3(-_cur["torso_x"] * 0.6, 0.0, -_cur["torso_z"] * 0.6)
	hip_l.rotation = Vector3(_cur["hip_l"], 0.0, 0.0)
	hip_r.rotation = Vector3(_cur["hip_r"], 0.0, 0.0)
	knee_l.rotation = Vector3(_cur["knee_l"], 0.0, 0.0)
	knee_r.rotation = Vector3(_cur["knee_r"], 0.0, 0.0)
	shoulder_l.rotation = Vector3(_cur["sh_l"], 0.0, _cur["shz_l"])
	shoulder_r.rotation = Vector3(_cur["sh_r"], 0.0, _cur["shz_r"])
	elbow_l.rotation = Vector3(_cur["el_l"], 0.0, 0.0)
	elbow_r.rotation = Vector3(_cur["el_r"], 0.0, 0.0)


func _build() -> void:
	pelvis = _pivot(self, Vector3(0.0, 0.98, 0.0))
	_box(pelvis, Vector3(0.34, 0.18, 0.22), Vector3.ZERO, BODY_COLOR)

	torso = _pivot(pelvis, Vector3(0.0, 0.1, 0.0))
	_box(torso, Vector3(0.36, 0.42, 0.22), Vector3(0.0, 0.2, 0.0), BODY_COLOR)
	_box(torso, Vector3(0.22, 0.05, 0.01), Vector3(0.0, 0.26, -0.115), STRIPE_COLOR)

	head = _pivot(torso, Vector3(0.0, 0.42, 0.0))
	_capsule(head, 0.045, 0.12, Vector3(0.0, -0.04, 0.0), JOINT_COLOR)
	_sphere(head, 0.13, Vector3(0.0, 0.14, 0.0), BODY_COLOR)
	_box(head, Vector3(0.16, 0.03, 0.02), Vector3(0.0, 0.16, -0.12), JOINT_COLOR)

	for side in [-1.0, 1.0]:
		var sh := _pivot(torso, Vector3(0.23 * side, 0.36, 0.0))
		_sphere(sh, 0.065, Vector3.ZERO, JOINT_COLOR)
		_capsule(sh, 0.05, 0.3, Vector3(0.0, -0.15, 0.0), BODY_COLOR)
		var el := _pivot(sh, Vector3(0.0, -0.3, 0.0))
		_sphere(el, 0.055, Vector3.ZERO, JOINT_COLOR)
		_capsule(el, 0.045, 0.28, Vector3(0.0, -0.14, 0.0), BODY_COLOR)
		_box(el, Vector3(0.09, 0.12, 0.08), Vector3(0.0, -0.33, 0.0), JOINT_COLOR)
		var hand := _pivot(el, Vector3(0.0, -0.37, 0.0))
		if side < 0.0:
			shoulder_l = sh
			elbow_l = el
			hand_l = hand
		else:
			shoulder_r = sh
			elbow_r = el
			hand_r = hand

	for side in [-1.0, 1.0]:
		var hp := _pivot(pelvis, Vector3(0.1 * side, -0.06, 0.0))
		_sphere(hp, 0.075, Vector3.ZERO, JOINT_COLOR)
		_capsule(hp, 0.07, 0.44, Vector3(0.0, -0.22, 0.0), BODY_COLOR)
		var kn := _pivot(hp, Vector3(0.0, -0.44, 0.0))
		_sphere(kn, 0.06, Vector3.ZERO, JOINT_COLOR)
		_capsule(kn, 0.06, 0.42, Vector3(0.0, -0.21, 0.0), BODY_COLOR)
		var ft := _pivot(kn, Vector3(0.0, -0.42, 0.0))
		_box(ft, Vector3(0.13, 0.08, 0.28), Vector3(0.0, -0.01, -0.05), JOINT_COLOR)
		var toe := _pivot(ft, Vector3(0.0, 0.0, -0.14))
		if side < 0.0:
			hip_l = hp
			knee_l = kn
			foot_left = ft
			toe_l = toe
		else:
			hip_r = hp
			knee_r = kn
			foot_right = ft
			toe_r = toe
	for marker in [hand_l, hand_r, toe_l, toe_r]:
		_trails.append([_make_trail(), marker])


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.55
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(parent, mesh, pos, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	_add_mesh(parent, mesh, pos, color)


func _capsule(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	_add_mesh(parent, mesh, pos, color)


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(color)
	mi.position = pos
	parent.add_child(mi)


func _make_trail() -> MeshInstance3D:
	var mesh := RibbonTrailMesh.new()
	mesh.size = 0.09
	mesh.sections = 14
	mesh.section_length = 0.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.4, 0.9, 1.0, 0.8)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.9, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


func _update_trails(show: bool) -> void:
	for pair in _trails:
		var mi: MeshInstance3D = pair[0]
		var marker: Node3D = pair[1]
		mi.visible = show
		if show:
			mi.global_position = marker.global_position
