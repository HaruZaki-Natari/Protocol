extends Node3D

## Visual effects: cracks in the ground under running feet and hard landings,
## plus dust puffs. Cracks fade out and are removed after a few seconds.

const MAX_CRACKS := 90
const CRACK_LIFE := 6.0
const CRACK_FADE := 2.0

var _crack_tex: ImageTexture
var _cracks: Array = []


func _ready() -> void:
	add_to_group("effects")
	_crack_tex = _make_crack_texture()


## Spawns one crack decal on the ground. scale_f scales it, big makes a heavier crack.
func crack(pos: Vector3, normal: Vector3, scale_f: float, big: bool) -> void:
	var side := (1.5 if big else 0.9) * scale_f
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(side, side)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _crack_tex
	mat.albedo_color = Color(1, 1, 1, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos + normal * 0.03
	mi.rotate_y(randf() * TAU)

	var tw := create_tween()
	tw.tween_interval(CRACK_LIFE)
	tw.tween_property(mat, "albedo_color:a", 0.0, CRACK_FADE)
	tw.tween_callback(mi.queue_free)

	_cracks.append(mi)
	if _cracks.size() > MAX_CRACKS:
		var old = _cracks.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## One-shot dust puff at pos. power scales how far it spreads.
func dust(pos: Vector3, amount: int, power: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(amount, 4)
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0 * power
	p.initial_velocity_max = 3.0 * power
	p.gravity = Vector3(0.0, -4.0, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.color = Color(0.72, 0.68, 0.62, 0.8)

	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 0.82, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh

	add_child(p)
	p.global_position = pos + Vector3.UP * 0.1
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)


func _make_crack_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for n in 9:
		var pos := Vector2(size * 0.5, size * 0.5)
		var ang := rng.randf() * TAU
		for step in 40:
			ang += rng.randf_range(-0.5, 0.5)
			pos += Vector2(cos(ang), sin(ang)) * rng.randf_range(1.5, 3.0)
			if pos.x < 0.0 or pos.y < 0.0 or pos.x >= size or pos.y >= size:
				break
			_stamp(img, pos, 1 + int(rng.randf() * 1.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _stamp(img: Image, p: Vector2, r: int) -> void:
	var col := Color(0.08, 0.07, 0.07, 0.9)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := int(p.x) + dx
			var y := int(p.y) + dy
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, col)
