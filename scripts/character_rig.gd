class_name CharacterRig
extends Node3D

## Athletic humanoid built in code: jointed, with proper joint directions.
## Conventions (all rotations in radians):
##   hip / sh (shoulder) positive = forward, negative = back
##   knee negative = shin folds back (only bends backward), el (elbow) positive = forearm folds forward
##   hipz / shz = sideways spread (left side negative = outward)
##   torso_x negative = lean forward

const SKIN := Color(0.78, 0.6, 0.46)
const HAIR := Color(0.07, 0.05, 0.05)
const SHIRT := Color(0.09, 0.12, 0.2)
const ACCENT := Color(1.0, 0.45, 0.1)
const PANTS := Color(0.07, 0.07, 0.09)
const SHOES := Color(0.92, 0.92, 0.9)
const SOLE := Color(0.95, 0.4, 0.1)
const TRAIL_COLOR := Color(0.45, 0.95, 1.0)

const KEYS := ["pelvis_y", "torso_x", "torso_z", "head_y",
	"hip_l", "hip_r", "hipz_l", "hipz_r", "knee_l", "knee_r",
	"sh_l", "sh_r", "shz_l", "shz_r", "el_l", "el_r"]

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

var _phase := 0.0
var _time := 0.0
var _land_t := 0.0
var _land_s := 0.0
var _cur := {}
var _materials := {}
var _trails: Array[GPUParticles3D] = []
var _trail_markers: Array[Node3D] = []
var _trails_on := false


func _ready() -> void:
	_build()
	for key in KEYS:
		_cur[key] = 0.0
	_cur["pelvis_y"] = 0.955


## Called by the player on a hard landing. strength 0..1.
func land(strength: float) -> void:
	_land_t = 0.55
	_land_s = clampf(strength, 0.2, 1.0)


func animate(delta: float, st: Dictionary) -> void:
	_time += delta
	var mode: String = st["mode"]
	var speed: float = st["speed"]
	var vy: float = st["vy"]
	var wall_side: float = st["wall_side"]
	var move := clampf(speed / 9.5, 0.0, 1.0)

	var t := _neutral()
	match mode:
		"ground":
			if speed > 0.4:
				_phase += delta * (5.0 + 7.0 * move) * TAU * 0.5
				_gait(t, move)
			else:
				_idle(t)
		"air":
			if vy > 1.0:
				_rise_pose(t)
			else:
				_fall_pose(t)
		"wall_jump":
			_rise_pose(t)
			t["sh_l"] = 1.5
			t["sh_r"] = 1.5
			t["shz_l"] = -0.9
			t["shz_r"] = 0.9
		"charge":
			_charge_pose(t)
		"glide":
			_glide_pose(t)
		"wall_run":
			_phase += delta * 10.0
			_gait(t, 1.0)
			t["torso_x"] = -0.15
			t["torso_z"] = -wall_side * 0.22
			t["shz_l"] = -1.25
			t["shz_r"] = 1.25
			t["sh_l"] = 0.25
			t["sh_r"] = 0.25
			t["el_l"] = 0.2
			t["el_r"] = 0.2
		"climb":
			_phase += delta * 5.5
			var s := sin(_phase)
			t["sh_l"] = 2.5 + 0.35 * s
			t["sh_r"] = 2.5 - 0.35 * s
			t["el_l"] = 0.25
			t["el_r"] = 0.25
			t["hip_l"] = 0.95 * maxf(0.0, s)
			t["knee_l"] = -1.45 * maxf(0.0, s)
			t["hip_r"] = 0.95 * maxf(0.0, -s)
			t["knee_r"] = -1.45 * maxf(0.0, -s)
			t["torso_x"] = -0.12
			t["pelvis_y"] = 0.9
		"mantle":
			t["sh_l"] = 2.6
			t["sh_r"] = 2.6
			t["el_l"] = 0.15
			t["el_r"] = 0.15
			t["hip_l"] = 1.0
			t["knee_l"] = -1.2
			t["hip_r"] = 0.35
			t["knee_r"] = -0.9
			t["torso_x"] = -0.45
			t["pelvis_y"] = 0.9
		"slide":
			t["torso_x"] = 0.4
			t["hip_l"] = 1.4
			t["knee_l"] = -0.05
			t["hip_r"] = 1.1
			t["knee_r"] = -0.6
			t["sh_l"] = -0.5
			t["sh_r"] = -0.5
			t["shz_l"] = -0.5
			t["shz_r"] = 0.5
			t["el_l"] = 0.3
			t["el_r"] = 0.3
			t["pelvis_y"] = 0.62

	# Landing: a deep absorbing crouch with arms out for balance, then recover.
	if _land_t > 0.0:
		_land_t = maxf(0.0, _land_t - delta)
		var a := (_land_t / 0.55) * _land_s
		t["hip_l"] = lerpf(t["hip_l"], 1.0, a)
		t["hip_r"] = lerpf(t["hip_r"], 1.0, a)
		t["knee_l"] = lerpf(t["knee_l"], -1.7, a)
		t["knee_r"] = lerpf(t["knee_r"], -1.7, a)
		t["pelvis_y"] = lerpf(t["pelvis_y"], 0.6, a)
		t["torso_x"] = lerpf(t["torso_x"], -0.35, a)
		t["sh_l"] = lerpf(t["sh_l"], 1.1, a)
		t["sh_r"] = lerpf(t["sh_r"], 1.1, a)
		t["shz_l"] = lerpf(t["shz_l"], -0.9, a)
		t["shz_r"] = lerpf(t["shz_r"], 0.9, a)

	_apply(delta, t)
	_set_trails(mode == "glide")


func _neutral() -> Dictionary:
	var t := {}
	for key in KEYS:
		t[key] = 0.0
	t["pelvis_y"] = 0.955
	return t


# Walking and running. move 0..1 blends walk into sprint.
func _gait(t: Dictionary, move: float) -> void:
	var s := sin(_phase)
	var c := cos(_phase)
	var stride := 0.3 + 0.5 * move
	t["hip_l"] = s * stride
	t["hip_r"] = -s * stride
	var bend := 0.2 + 1.0 * move
	t["knee_l"] = -bend * maxf(0.0, c)
	t["knee_r"] = -bend * maxf(0.0, -c)
	# Arms swing opposite to the legs: back when that leg goes forward.
	t["sh_l"] = -s * (0.45 + 0.5 * move)
	t["sh_r"] = s * (0.45 + 0.5 * move)
	t["el_l"] = 0.95 + 0.6 * move
	t["el_r"] = 0.95 + 0.6 * move
	t["torso_x"] = -(0.05 + 0.22 * move)
	t["torso_z"] = s * 0.03 * move
	t["pelvis_y"] = 0.955 + absf(s) * 0.025 * move


func _idle(t: Dictionary) -> void:
	# Breathing, a slow weight shift, and an occasional look around.
	var breath := sin(_time * 1.9)
	var shift := sin(_time * 0.55)
	t["torso_x"] = -0.03 + breath * 0.012
	t["torso_z"] = shift * 0.025
	t["head_y"] = sin(_time * 0.37) * 0.35
	t["pelvis_y"] = 0.955 + breath * 0.004 + shift * 0.004
	t["hip_l"] = 0.02 + shift * 0.03
	t["hip_r"] = -0.03 - shift * 0.03
	t["knee_l"] = -0.05
	t["knee_r"] = -0.08
	t["hipz_l"] = -0.04
	t["hipz_r"] = 0.04
	t["sh_l"] = 0.12 + breath * 0.02
	t["sh_r"] = 0.12 - breath * 0.02
	t["shz_l"] = -0.12
	t["shz_r"] = 0.12
	t["el_l"] = 0.5
	t["el_r"] = 0.5


func _rise_pose(t: Dictionary) -> void:
	# Tuck the knees and throw the arms up.
	t["hip_l"] = 0.9
	t["hip_r"] = 0.9
	t["knee_l"] = -1.5
	t["knee_r"] = -1.5
	t["sh_l"] = 2.4
	t["sh_r"] = 2.4
	t["shz_l"] = -0.35
	t["shz_r"] = 0.35
	t["el_l"] = 0.3
	t["el_r"] = 0.3
	t["torso_x"] = 0.05
	t["pelvis_y"] = 0.95


func _fall_pose(t: Dictionary) -> void:
	# Legs reach forward and arms spread to catch balance.
	t["hip_l"] = 0.35
	t["hip_r"] = 0.35
	t["knee_l"] = -0.25
	t["knee_r"] = -0.25
	t["sh_l"] = 0.7
	t["sh_r"] = 0.7
	t["shz_l"] = -0.85
	t["shz_r"] = 0.85
	t["el_l"] = 0.4
	t["el_r"] = 0.4
	t["torso_x"] = -0.1


func _charge_pose(t: Dictionary) -> void:
	# Low athletic crouch, arms loaded back, a slight shake while charging.
	var shake := sin(_time * 40.0) * 0.012
	t["hip_l"] = 0.8
	t["hip_r"] = 0.8
	t["knee_l"] = -1.6
	t["knee_r"] = -1.6
	t["pelvis_y"] = 0.62 + shake
	t["torso_x"] = -0.42
	t["sh_l"] = -0.75
	t["sh_r"] = -0.75
	t["shz_l"] = -0.2
	t["shz_r"] = 0.2
	t["el_l"] = 1.1
	t["el_r"] = 1.1


func _glide_pose(t: Dictionary) -> void:
	# Wingsuit: chest forward, arms and legs spread wide, head up.
	var flutter := sin(_time * 6.0) * 0.04
	t["torso_x"] = -0.95
	t["head_y"] = 0.0
	t["sh_l"] = -0.1 + flutter
	t["sh_r"] = -0.1 + flutter
	t["shz_l"] = -1.45
	t["shz_r"] = 1.45
	t["el_l"] = 0.1
	t["el_r"] = 0.1
	t["hip_l"] = -0.3
	t["hip_r"] = -0.3
	t["hipz_l"] = -0.12
	t["hipz_r"] = 0.12
	t["knee_l"] = -0.08
	t["knee_r"] = -0.08
	t["pelvis_y"] = 0.95


func _apply(delta: float, t: Dictionary) -> void:
	var k := minf(1.0, delta * 12.0)
	for key in KEYS:
		_cur[key] = lerpf(_cur[key], t[key], k)
	pelvis.position.y = _cur["pelvis_y"]
	torso.rotation = Vector3(_cur["torso_x"], 0.0, _cur["torso_z"])
	head.rotation = Vector3(-_cur["torso_x"] * 0.7, _cur["head_y"], -_cur["torso_z"] * 0.5)
	hip_l.rotation = Vector3(_cur["hip_l"], 0.0, _cur["hipz_l"])
	hip_r.rotation = Vector3(_cur["hip_r"], 0.0, _cur["hipz_r"])
	knee_l.rotation = Vector3(_cur["knee_l"], 0.0, 0.0)
	knee_r.rotation = Vector3(_cur["knee_r"], 0.0, 0.0)
	shoulder_l.rotation = Vector3(_cur["sh_l"], 0.0, _cur["shz_l"])
	shoulder_r.rotation = Vector3(_cur["sh_r"], 0.0, _cur["shz_r"])
	elbow_l.rotation = Vector3(_cur["el_l"], 0.0, 0.0)
	elbow_r.rotation = Vector3(_cur["el_r"], 0.0, 0.0)


# ---------- Trails: glowing ribbons that stream from hands and ankles while gliding ----------

func _set_trails(on: bool) -> void:
	if on != _trails_on:
		_trails_on = on
		for tr in _trails:
			tr.emitting = on
	if on:
		for i in _trails.size():
			_trails[i].global_position = _trail_markers[i].global_position


func _make_trail_fx(marker: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.amount = 48
	p.lifetime = 0.6
	p.local_coords = false
	p.trail_enabled = true
	p.trail_lifetime = 0.25
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.ZERO
	pm.spread = 0.0
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 1.0
	pm.scale_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(TRAIL_COLOR.r, TRAIL_COLOR.g, TRAIL_COLOR.b, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	p.process_material = pm

	var mesh := RibbonTrailMesh.new()
	mesh.size = 0.07
	mesh.sections = 12
	mesh.section_length = 0.12
	mesh.section_segments = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = TRAIL_COLOR
	mat.emission_energy_multiplier = 3.0
	mat.use_particle_trails = true
	mesh.material = mat
	p.draw_pass_1 = mesh

	add_child(p)
	_trails.append(p)
	_trail_markers.append(marker)


# ---------- Model ----------

func _build() -> void:
	pelvis = _pivot(self, Vector3(0.0, 0.955, 0.0))
	_capsule(pelvis, 0.14, 0.12, Vector3(0.0, 0.0, 0.0), PANTS)

	torso = _pivot(pelvis, Vector3(0.0, 0.1, 0.0))
	# Chest: a tapered athletic torso built from a capsule and a box for the shoulders.
	_capsule(torso, 0.17, 0.3, Vector3(0.0, 0.22, 0.0), SHIRT)
	_box(torso, Vector3(0.36, 0.2, 0.2), Vector3(0.0, 0.3, 0.0), SHIRT)
	_box(torso, Vector3(0.05, 0.36, 0.01), Vector3(0.0, 0.2, -0.165), ACCENT)
	_box(torso, Vector3(0.1, 0.12, 0.2), Vector3(0.0, -0.02, 0.0), PANTS)

	head = _pivot(torso, Vector3(0.0, 0.5, 0.0))
	_capsule(head, 0.05, 0.08, Vector3(0.0, -0.09, 0.0), SKIN)
	_sphere(head, 0.12, Vector3(0.0, 0.07, 0.0), SKIN)
	_sphere(head, 0.125, Vector3(0.0, 0.1, 0.01), HAIR, Vector3(1.0, 0.7, 1.05))
	for side in [-1.0, 1.0]:
		_sphere(head, 0.02, Vector3(0.045 * side, 0.08, -0.105), Color(0.05, 0.05, 0.05))

	for side in [-1.0, 1.0]:
		var sh := _pivot(torso, Vector3(0.22 * side, 0.36, 0.0))
		_sphere(sh, 0.07, Vector3.ZERO, SHIRT)
		_capsule(sh, 0.055, 0.28, Vector3(0.0, -0.16, 0.0), SHIRT)
		var el := _pivot(sh, Vector3(0.0, -0.3, 0.0))
		_sphere(el, 0.05, Vector3.ZERO, SHIRT)
		_capsule(el, 0.046, 0.26, Vector3(0.0, -0.14, 0.0), SKIN)
		_box(el, Vector3(0.1, 0.1, 0.06), Vector3(0.0, -0.3, 0.0), SKIN)
		var hand := _pivot(el, Vector3(0.0, -0.36, 0.0))
		if side < 0.0:
			shoulder_l = sh
			elbow_l = el
			hand_l = hand
		else:
			shoulder_r = sh
			elbow_r = el
			hand_r = hand

	for side in [-1.0, 1.0]:
		var hp := _pivot(pelvis, Vector3(0.1 * side, -0.05, 0.0))
		_sphere(hp, 0.08, Vector3.ZERO, PANTS)
		_capsule(hp, 0.075, 0.42, Vector3(0.0, -0.21, 0.0), PANTS)
		var kn := _pivot(hp, Vector3(0.0, -0.42, 0.0))
		_sphere(kn, 0.065, Vector3.ZERO, PANTS)
		_capsule(kn, 0.06, 0.4, Vector3(0.0, -0.2, 0.0), PANTS)
		var ft := _pivot(kn, Vector3(0.0, -0.4, 0.0))
		_box(ft, Vector3(0.12, 0.09, 0.28), Vector3(0.0, -0.03, -0.05), SHOES)
		_box(ft, Vector3(0.125, 0.02, 0.29), Vector3(0.0, -0.075, -0.05), SOLE)
		if side < 0.0:
			hip_l = hp
			knee_l = kn
			foot_left = ft
		else:
			hip_r = hp
			knee_r = kn
			foot_right = ft

	_make_trail_fx(hand_l)
	_make_trail_fx(hand_r)
	_make_trail_fx(foot_left)
	_make_trail_fx(foot_right)


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _material(color: Color) -> StandardMaterial3D:
	if _materials.has(color):
		return _materials[color]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	_materials[color] = m
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(parent, mesh, pos, Vector3.ONE, color)


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, scale_v: Vector3 = Vector3.ONE) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	_add_mesh(parent, mesh, pos, scale_v, color)


func _capsule(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	mesh.rings = 4
	_add_mesh(parent, mesh, pos, Vector3.ONE, color)


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, scale_v: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(color)
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
