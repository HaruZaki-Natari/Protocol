extends Node3D

## A glowing magic bolt. Flies straight, hits the first enemy it touches, and stops at walls.

const SPEED := 18.0
const HIT_RADIUS := 0.7
const HOUSE_RADIUS := 2.3   # houses are big and stop bolts at their walls, so they count from further out

var dir := Vector3(0.0, 0.0, -1.0)
var damage := 1
var world = null
var _life := 1.1


func _ready() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 1.0, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.4, 1.0, 1.0)
	m.emission_energy_multiplier = 3.0
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	add_child(mi)


func _process(delta: float) -> void:
	global_position += dir * SPEED * delta
	_life -= delta
	for e in get_tree().get_nodes_in_group("hittable"):
		var d: Vector3 = e.global_position - global_position
		d.y = 0.0
		var r: float = HOUSE_RADIUS if e.is_in_group("house") else HIT_RADIUS
		if d.length() < r:
			Vfx.sparks(get_parent(), global_position)
			e.take_damage(damage, global_position - dir)
			queue_free()
			return
	if _life <= 0.0 or (world and world.is_solid_at(global_position)):
		queue_free()
