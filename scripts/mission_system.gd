extends Node3D

## Mission board. One mission is active at a time, and a glowing marker with a light beam shows
## where it is. Courier run: drive the car to the drop-off before time runs out.
## Clean up: take out three goons sent to the block. Missions alternate and pay reputation and cash.

const CELL := 2.0
const NPC_SCRIPT := preload("res://scripts/npc.gd")
const RING_GOLD := Color(1.0, 0.82, 0.35)
const RING_RED := Color(1.0, 0.35, 0.3)

var world = null
var current: Dictionary = {}

var _cooldown := 3.0
var _count := 0
var _t := 0.0


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	_t += delta
	if current.is_empty():
		if world.in_run():
			_cooldown -= delta
			if _cooldown <= 0.0:
				_start_next()
		return

	current["time"] -= delta
	_animate_marker()
	if current["time"] <= 0.0:
		_fail("Time ran out.")
		return
	match current["type"]:
		"courier":
			var car = world.player.in_vehicle
			if car != null and car.global_position.distance_to(current["pos"]) < 3.0:
				_complete()
		"clean":
			var alive := 0
			for t in current["targets"]:
				if is_instance_valid(t) and t.is_in_group("hittable"):
					alive += 1
			current["progress"] = current["total"] - alive
			if alive == 0:
				_complete()


func cancel() -> void:
	_end()
	current = {}
	_cooldown = 3.0


func _start_next() -> void:
	_count += 1
	var pos := _find_road_near(world.player.global_position)
	var m := {"pos": pos, "progress": 0, "targets": [], "node": null}
	if _count % 2 == 1:
		m["type"] = "courier"
		m["title"] = "COURIER RUN"
		m["objective"] = "Drive the car to the drop-off"
		m["total"] = 1
		m["time"] = 75.0
		m["rep"] = 12.0
		m["reward"] = 150
		m["node"] = _make_marker(pos, "DROP-OFF", RING_GOLD)
	else:
		m["type"] = "clean"
		m["title"] = "CLEAN UP THE BLOCK"
		m["objective"] = "Take out the goons"
		m["total"] = 3
		m["time"] = 90.0
		m["rep"] = 15.0
		m["reward"] = 200
		m["node"] = _make_marker(pos, "HOSTILES", RING_RED)
		for i in 3:
			var a := TAU * float(i) / 3.0
			var n = NPC_SCRIPT.new()
			n.hostile = true
			n.target = world.player
			add_child(n)
			n.global_position = pos + Vector3(cos(a) * 3.0, 0.0, sin(a) * 3.0)
			m["targets"].append(n)
	current = m
	world.show_message("NEW MISSION: " + m["title"])


func _complete() -> void:
	var pos: Vector3 = current["pos"]
	Vfx.burst(self, pos + Vector3(0, 1.2, 0), RING_GOLD, 36, 6.5, -7.0, 0.9, 0.16)
	Vfx.burst(self, pos + Vector3(0, 1.4, 0), Color(0.5, 0.9, 1.0), 26, 5.5, -7.0, 0.9, 0.14)
	Vfx.burst(self, pos + Vector3(0, 1.0, 0), Color(1.0, 0.45, 0.6), 22, 5.0, -7.0, 0.9, 0.14)
	Sfx.play_at(get_tree().root, "jump", pos, 0.05, -3.0)
	world.add_rep(current["rep"], pos)
	world.money += current["reward"]
	world.show_message("MISSION COMPLETE  +%d REP  +$%d" % [int(current["rep"]), current["reward"]])
	_end()
	_cooldown = 4.0


func _fail(reason: String) -> void:
	world.add_rep(-5.0, current["pos"])
	world.show_message("MISSION FAILED: " + reason)
	_end()
	_cooldown = 5.0


func _end() -> void:
	if not current.is_empty():
		if is_instance_valid(current["node"]):
			current["node"].queue_free()
		for t in current["targets"]:
			if is_instance_valid(t):
				t.queue_free()
	current = {}


func _make_marker(pos: Vector3, label: String, color: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos

	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.3
	cyl.bottom_radius = 1.3
	cyl.height = 0.05
	ring.mesh = cyl
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = color
	rm.emission_enabled = true
	rm.emission = color
	rm.emission_energy_multiplier = 2.0
	ring.material_override = rm
	ring.position.y = 0.03
	ring.name = "Ring"
	root.add_child(ring)

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 14.0, 0.18)
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(color.r, color.g, color.b, 0.35)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.position.y = 7.0
	beam.name = "Beam"
	root.add_child(beam)

	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 5.0
	light.light_energy = 1.4
	light.position.y = 1.5
	root.add_child(light)

	var tag := Label3D.new()
	tag.text = label
	tag.font_size = 40
	tag.pixel_size = 0.012
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 8
	tag.modulate = color
	tag.position.y = 3.0
	tag.name = "Tag"
	root.add_child(tag)
	return root


func _animate_marker() -> void:
	var node: Node3D = current["node"]
	if not is_instance_valid(node):
		return
	var ring: Node3D = node.get_node("Ring")
	var pulse := 1.0 + 0.12 * sin(_t * 4.0)
	ring.scale = Vector3(pulse, 1.0, pulse)
	var beam: MeshInstance3D = node.get_node("Beam")
	var mat: StandardMaterial3D = beam.material_override
	mat.albedo_color.a = 0.22 + 0.13 * sin(_t * 3.0)


func _find_road_near(p: Vector3) -> Vector3:
	var a := randf() * TAU
	var d := randf_range(28.0, 40.0)
	var gx := floori((p.x + cos(a) * d) / CELL)
	var gy := floori((p.z + sin(a) * d) / CELL)
	for r in range(0, 10):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if world.kind_at(gx + dx, gy + dy) == 0:
					return Vector3((gx + dx) * CELL + CELL * 0.5, 0.0, (gy + dy) * CELL + CELL * 0.5)
	return p
