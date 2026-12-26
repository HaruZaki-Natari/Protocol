class_name Vfx
extends RefCounted

## Lightweight pixel-style particle effects. Each burst is a short CPUParticles3D with square,
## camera-facing quads, so it stays cheap on phones. Bursts free themselves after they finish.

static var particle_scale := 1.0

static func burst(parent: Node, pos: Vector3, color: Color, amount: int, speed: float, gravity: float, life: float, size: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, int(amount * particle_scale))
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, gravity, 0.0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.0
	p.color = color

	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q

	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


static func dust(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.8, 0.77, 0.7, 0.6), 4, 0.8, -0.6, 0.45, 0.22)


static func smoke(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.45, 0.45, 0.48, 0.7), 5, 0.6, -0.3, 0.6, 0.3)


static func sparks(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(1.0, 0.85, 0.35), 14, 4.5, -9.0, 0.3, 0.1)


static func blood(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.75, 0.08, 0.1), 10, 2.5, -9.0, 0.4, 0.12)
