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


## Footstep puffs. They are children of the walker and placed at its feet, so they stay on the feet.
## Swimming: little bubbles and rings of light blue water that rise around the hero.
static func swim_ripple(walker: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, int(3 * particle_scale))
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0.0, 0.4, 0.0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	p.color = Color(0.75, 0.92, 1.0, 0.7)
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	walker.add_child(p)
	p.position = Vector3(0.0, 0.05, 0.0)
	p.emitting = true
	walker.get_tree().create_timer(0.9).timeout.connect(p.queue_free)


static func footstep(walker: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, int(4 * particle_scale))
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0.0, -0.6, 0.0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.0
	p.color = Color(0.8, 0.77, 0.7, 0.6)
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	walker.add_child(p)
	p.position = Vector3(0.0, 0.12, 0.0)
	p.emitting = true
	walker.get_tree().create_timer(0.8).timeout.connect(p.queue_free)


static func smoke(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.45, 0.45, 0.48, 0.7), 5, 0.6, -0.3, 0.6, 0.3)


static func sparks(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(1.0, 0.85, 0.35), 14, 4.5, -9.0, 0.3, 0.1)


static func blood(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.75, 0.08, 0.1), 10, 2.5, -9.0, 0.4, 0.12)


## Floating text that rises and fades, used for reputation and mission feedback.
static func floating_text(parent: Node, pos: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 42
	l.pixel_size = 0.012
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 8
	l.modulate = color
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", pos.y + 1.4, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tw.tween_callback(l.queue_free)
