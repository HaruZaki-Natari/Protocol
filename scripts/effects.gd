extends Node3D

## Visual effects: cracks in the ground under running feet and hard landings,
## plus dust puffs. Cracks fade out and are removed after a few seconds.

const MAX_CRACKS := 90
const CRACK_LIFE := 6.0
const CRACK_FADE := 2.0

var _crack_tex: ImageTexture
var _cracks: Array = []
var _whoosh: AudioStreamPlayer


func _ready() -> void:
	add_to_group("effects")
	_crack_tex = _make_crack_texture()
	_whoosh = AudioStreamPlayer.new()
	_whoosh.stream = Sfx.get_stream("whoosh")
	add_child(_whoosh)


## Plays a positional one-shot sound at pos. Freed when finished.
func sfx(sound: String, pos: Vector3, pitch_var: float = 0.08, volume_db: float = 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = Sfx.get_stream(sound)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.volume_db = volume_db
	p.unit_size = 4.0
	p.max_distance = 60.0
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## Wind loop while gliding. strength 0..1 sets the loudness.
func set_whoosh(on: bool, strength: float) -> void:
	if _whoosh == null:
		return
	if on:
		if not _whoosh.playing:
			_whoosh.play()
		_whoosh.volume_db = lerpf(-30.0, -10.0, clampf(strength, 0.0, 1.0))
	elif _whoosh.playing:
		_whoosh.stop()


## Spawns one crack decal on the ground. scale_f scales it, big makes a heavier crack.
func crack(pos: Vector3, normal: Vector3, scale_f: float, big: bool) -> void:
	var side := (1.6 if big else 0.9) * scale_f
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
	# Thin branching fractures radiating from an impact point, with a light dusty rim.
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var centre := Vector2(size * 0.5, size * 0.5)
	# Impact hole in the middle.
	for dy in range(-5, 6):
		for dx in range(-5, 6):
			if dx * dx + dy * dy <= 22:
				img.set_pixel(int(centre.x) + dx, int(centre.y) + dy, Color(0.05, 0.045, 0.04, 0.95))
	for n in 7:
		var ang := TAU * float(n) / 7.0 + rng.randf_range(-0.25, 0.25)
		_branch(img, rng, centre, ang, 70.0 + rng.randf_range(-15.0, 25.0), 1.2, 0)
	# Soft light rim around the cracks.
	var rim := img.duplicate()
	for y in range(1, size - 1):
		for x in range(1, size - 1):
			if img.get_pixel(x, y).a > 0.5:
				continue
			var near := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if img.get_pixel(x + dx, y + dy).a > 0.5:
						near = true
			if near:
				rim.set_pixel(x, y, Color(0.6, 0.57, 0.52, 0.22))
	rim.generate_mipmaps()
	return ImageTexture.create_from_image(rim)


func _branch(img: Image, rng: RandomNumberGenerator, start: Vector2, ang: float, length: float, width: float, depth: int) -> void:
	var pos := start
	var steps := int(length)
	for i in steps:
		ang += rng.randf_range(-0.2, 0.2)
		pos += Vector2(cos(ang), sin(ang))
		if pos.x < 1.0 or pos.y < 1.0 or pos.x >= img.get_width() - 1 or pos.y >= img.get_height() - 1:
			return
		_stamp(img, pos, width)
		if depth < 3 and i > 6 and rng.randf() < 0.03:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			_branch(img, rng, pos, ang + side * rng.randf_range(0.5, 1.0), length * 0.45, width * 0.55, depth + 1)


func _stamp(img: Image, p: Vector2, width: float) -> void:
	var col := Color(0.06, 0.055, 0.05, 0.92)
	var x := int(round(p.x))
	var y := int(round(p.y))
	var w := img.get_width()
	var h := img.get_height()
	if x < 0 or y < 0 or x >= w - 1 or y >= h - 1:
		return
	img.set_pixel(x, y, col)
	if width >= 1.0:
		img.set_pixel(x + 1, y, col)
		img.set_pixel(x, y + 1, col)
