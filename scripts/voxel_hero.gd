class_name VoxelHero
extends Node3D

## The hero as a small 3D figure built from blocks with a pixel-art texture, animated with
## limb swings instead of a flat sprite. Stays cheap: about a dozen boxes, no shadows.
## Each class gets its own palette (see PALETTE). The figure faces +Z in its local space.

const PALETTE := {
	"drifter": {"skin": Color(0.96, 0.8, 0.64), "top": Color(0.8, 0.27, 0.22), "bottom": Color(0.24, 0.26, 0.38), "hair": Color(0.28, 0.17, 0.1), "arm": 1.0},
	"thief": {"skin": Color(0.9, 0.74, 0.58), "top": Color(0.15, 0.15, 0.19), "bottom": Color(0.2, 0.2, 0.25), "hair": Color(0.07, 0.06, 0.06), "arm": 1.0},
	"gorilla": {"skin": Color(0.45, 0.31, 0.22), "top": Color(0.42, 0.27, 0.17), "bottom": Color(0.3, 0.2, 0.14), "hair": Color(0.2, 0.14, 0.1), "arm": 1.3},
	"cultist": {"skin": Color(0.9, 0.76, 0.62), "top": Color(0.44, 0.2, 0.52), "bottom": Color(0.26, 0.1, 0.32), "hair": Color(0.86, 0.85, 0.8), "arm": 1.0},
}

static var _noise: ImageTexture = null

var _mats: Array = []          # [StandardMaterial3D, base Color]
var _body: Node3D
var _torso: MeshInstance3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _head: Node3D
var _t := 0.0
var _arm_scale := 1.0


func setup(class_id: String) -> void:
	var p: Dictionary = PALETTE.get(class_id, PALETTE["drifter"])
	_arm_scale = float(p["arm"])
	var skin := _mat(p["skin"])
	var top := _mat(p["top"])
	var bottom := _mat(p["bottom"])
	var hair := _mat(p["hair"])
	var dark := _mat(Color(0.12, 0.1, 0.12))
	var shoe := _mat(Color(0.14, 0.12, 0.14))

	_body = Node3D.new()
	add_child(_body)

	_torso = _box(_body, Vector3(0.0, 0.65, 0.0), Vector3(0.42, 0.4, 0.26), top)
	var belt := _box(_body, Vector3(0.0, 0.47, 0.0), Vector3(0.44, 0.06, 0.28), dark)
	belt.name = "Belt"

	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.83, 0.0)
	_body.add_child(_head)
	_box(_head, Vector3(0.0, 0.17, 0.0), Vector3(0.34, 0.34, 0.32), skin)
	_box(_head, Vector3(0.0, 0.36, -0.01), Vector3(0.36, 0.1, 0.34), hair)
	_box(_head, Vector3(-0.08, 0.2, 0.165), Vector3(0.06, 0.07, 0.02), dark)
	_box(_head, Vector3(0.08, 0.2, 0.165), Vector3(0.06, 0.07, 0.02), dark)

	_arm_l = _limb(_body, Vector3(-0.28, 0.84, 0.0))
	_arm_r = _limb(_body, Vector3(0.28, 0.84, 0.0))
	var w := 0.14 * _arm_scale
	_box(_arm_l, Vector3(0.0, -0.2, 0.0), Vector3(w, 0.4, w + 0.02), top)
	_box(_arm_l, Vector3(0.0, -0.42, 0.0), Vector3(w, 0.07, w), skin)
	_box(_arm_r, Vector3(0.0, -0.2, 0.0), Vector3(w, 0.4, w + 0.02), top)
	_box(_arm_r, Vector3(0.0, -0.42, 0.0), Vector3(w, 0.07, w), skin)

	_leg_l = _limb(self, Vector3(-0.11, 0.45, 0.0))
	_leg_r = _limb(self, Vector3(0.11, 0.45, 0.0))
	for leg in [_leg_l, _leg_r]:
		_box(leg, Vector3(0.0, -0.22, 0.0), Vector3(0.17, 0.44, 0.18), bottom)
		_box(leg, Vector3(0.0, -0.44, 0.03), Vector3(0.18, 0.08, 0.24), shoe)


## Tint from mutations (multiplies every colour) and body size.
func set_tint(c: Color) -> void:
	for pair in _mats:
		(pair[0] as StandardMaterial3D).albedo_color = (pair[1] as Color) * c


func set_body_scale(s: float) -> void:
	scale = Vector3.ONE * s


## Poses the figure for this frame. Blends between poses so changes look smooth.
func animate(delta: float, moving: bool, speed_ratio: float, swimming: bool, dashing: bool, facing: Vector3) -> void:
	_t += delta
	if facing.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 14.0))
	var k := minf(1.0, delta * 12.0)
	var arm_l := 0.0
	var arm_r := 0.0
	var leg_l := 0.0
	var leg_r := 0.0
	var lean := 0.0
	var bob := 0.0
	var body_y := 0.0
	if swimming:
		# Breaststroke-style paddle: arms sweep forward and back, legs kick slowly.
		var s := sin(_t * 6.0)
		arm_l = -1.3 + s * 0.9
		arm_r = -1.3 - s * 0.9
		leg_l = sin(_t * 4.0) * 0.3
		leg_r = -sin(_t * 4.0) * 0.3
		body_y = -0.22
		lean = 0.25
	elif dashing:
		lean = 0.38
		arm_l = -1.1
		arm_r = -1.1
		leg_l = 0.5
		leg_r = -0.4
	elif moving:
		var phase := _t * (9.0 + 4.0 * speed_ratio)
		var amp := 0.5 + 0.35 * speed_ratio
		leg_l = sin(phase) * amp
		leg_r = -sin(phase) * amp
		arm_l = -sin(phase) * amp * 0.9 * _arm_scale * 0.6
		arm_r = sin(phase) * amp * 0.9 * _arm_scale * 0.6
		bob = absf(sin(phase)) * 0.05
		lean = 0.05 + speed_ratio * 0.08
	else:
		# Idle: slow breathing and a small head bob.
		bob = sin(_t * 2.0) * 0.015
		arm_l = sin(_t * 2.0) * 0.06
		arm_r = -sin(_t * 2.0) * 0.06
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, arm_l, k)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arm_r, k)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, leg_l, k)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, leg_r, k)
	_body.rotation.x = lerpf(_body.rotation.x, lean, k)
	_body.position.y = lerpf(_body.position.y, body_y + bob, k)
	_head.rotation.x = lerpf(_head.rotation.x, -lean * 0.5, k)


func _limb(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## One material per colour. A shared pixel-noise texture gives each block a pixel-art grain.
func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _pixel_noise()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	_mats.append([m, c])
	return m


static func _pixel_noise() -> ImageTexture:
	if _noise != null:
		return _noise
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var seed_v := 7
	for y in 8:
		for x in 8:
			seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
			var g := 0.92 + float(seed_v % 100) / 100.0 * 0.12
			img.set_pixel(x, y, Color(g, g, g, 1.0))
	_noise = ImageTexture.create_from_image(img)
	return _noise
