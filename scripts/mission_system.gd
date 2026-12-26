extends Node3D

## Quest system. Quest givers stand around the start of town; talk to one with Y to hear a job.
## Jobs:
##   PACKAGE RUN   pick up a package at one spot and deliver it to another.
##   QUICK STICKUP hold Y at a shop register to rob it, then survive the cops for 25 seconds.
##   MARKED MAN    find the mark on the street and take him out before his guards do.
##   COURIER RUN   drive a car to the drop-off before time runs out.
##   CLEAN UP      three goons have taken the block. Clear them out.
## Each job pays cash and changes reputation. One job is active at a time.

const CELL := 2.0
const K_ROAD := 0
const K_SIDEWALK := 1
const K_BUILDING := 3
const NPC_SCRIPT := preload("res://scripts/npc.gd")
const GIVERS := [
	{"name": "THE FIXER", "sprite": "res://art/game/thief.png", "jobs": ["rob", "hunt", "clean"], "offset": Vector2(-6.0, 4.0)},
	{"name": "MAMA ROSA", "sprite": "res://art/game/npc.png", "jobs": ["fetch", "courier"], "offset": Vector2(6.0, -2.0)},
	{"name": "DOC SAM", "sprite": "res://art/game/cultist.png", "jobs": ["hunt", "fetch", "clean"], "offset": Vector2(-2.0, -6.0)},
]
const MARK_NAMES := ["Vinnie", "Lena", "Otto", "Marisol", "Ruben", "Tessa", "Kenji", "Dmitri"]
const TYPES := {
	"fetch": {"title": "PACKAGE RUN", "cash": 180, "rep": 10.0, "color": Color(0.4, 0.9, 1.0)},
	"rob": {"title": "QUICK STICKUP", "cash": 500, "rep": -10.0, "color": Color(1.0, 0.5, 0.2)},
	"hunt": {"title": "MARKED MAN", "cash": 400, "rep": 5.0, "color": Color(1.0, 0.3, 0.7)},
	"courier": {"title": "COURIER RUN", "cash": 150, "rep": 12.0, "color": Color(1.0, 0.82, 0.35)},
	"clean": {"title": "CLEAN UP THE BLOCK", "cash": 200, "rep": 15.0, "color": Color(1.0, 0.35, 0.3)},
}
const PITCH := {
	"fetch": "I need a package picked up and dropped off. Don't open it, and don't be late.",
	"rob": "The corner shop keeps its cash in the back. Get to the register and hold Y. Then run before the cops arrive.",
	"hunt": "A man named %s owes me money and is hiding behind two guards. Find him and take care of it.",
	"courier": "Get me a car, drive it to the drop-off, and don't crash the merchandise.",
	"clean": "Some goons took over the block. Three of them. Clear them out before they open shop.",
}

var world = null
var current: Dictionary = {}
var givers: Array = []

var _t := 0.0


func setup() -> void:
	for g in GIVERS:
		var n = NPC_SCRIPT.new()
		n.idle = true
		n.sprite_path = g["sprite"]
		n.target = world.player
		add_child(n)
		var spot := _find_kind(world.spawn_pos, 4.0, 14.0, K_SIDEWALK)
		n.global_position = spot + Vector3(g["offset"].x, 0.0, g["offset"].y)
		var bang := Label3D.new()
		bang.text = "!"
		bang.font_size = 72
		bang.pixel_size = 0.014
		bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bang.no_depth_test = true
		bang.outline_size = 10
		bang.modulate = Color(1.0, 0.85, 0.3)
		bang.position.y = 2.4
		bang.name = "Bang"
		n.add_child(bang)
		var name_l := Label3D.new()
		name_l.text = g["name"]
		name_l.font_size = 30
		name_l.pixel_size = 0.012
		name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_l.no_depth_test = true
		name_l.outline_size = 8
		name_l.modulate = Color(0.95, 0.9, 0.8)
		name_l.position.y = 2.9
		n.add_child(name_l)
		givers.append({"name": g["name"], "sprite": g["sprite"], "jobs": g["jobs"], "node": n})


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	_t += delta
	if current.is_empty() and world.in_run() and Input.is_action_just_pressed("btn_y"):
		var g := near_giver()
		if not g.is_empty():
			_talk(g)
			return
	for g in givers:
		var bang: Label3D = g["node"].get_node("Bang")
		bang.visible = current.is_empty()
		bang.position.y = 2.4 + sin(_t * 3.0) * 0.12
	if current.is_empty():
		return
	if current.has("time") and current["time"] >= 0.0:
		current["time"] -= delta
		if current["time"] <= 0.0:
			if current["on_timeout"] == "win":
				_complete()
			else:
				_fail("Time ran out.")
			return
	_run_step(delta)
	_animate_marker()


## Opens the quest dialogue with a giver. Accepting starts the job.
func _talk(g: Dictionary) -> void:
	var offer := make_offer(g)
	var text: String = "%s\n\nREWARD  $%d    REP %+d" % [offer["pitch"], offer["cash"], int(offer["rep"])]
	world.dialogue.open(g["name"], g["sprite"], text,
		func() -> void: start_job(g, offer["job"]),
		func() -> void: pass)


func near_giver() -> Dictionary:
	if world == null or world.player == null or world.player.in_vehicle != null:
		return {}
	for g in givers:
		if g["node"].global_position.distance_to(world.player.global_position) < 2.8:
			return g
	return {}


func cancel() -> void:
	_end()
	current = {}


## Starts a job offered by a giver (called when the player accepts it).
func start_job(giver: Dictionary, job: String) -> void:
	if not current.is_empty():
		return
	var base: Dictionary = TYPES[job]
	var m := {
		"type": job, "giver": giver["name"], "title": base["title"], "objective": "",
		"cash": base["cash"], "rep": base["rep"], "color": base["color"],
		"step": 0, "progress": 0, "total": 1, "time": -1.0, "on_timeout": "fail",
		"pos": Vector3.ZERO, "marker": null, "targets": [], "carrying": false, "hold": 0.0,
	}
	match job:
		"fetch":
			m["pos"] = _find_kind(giver["node"].global_position, 12.0, 22.0, K_SIDEWALK)
			m["drop"] = _find_kind(world.player.global_position, 30.0, 42.0, K_SIDEWALK)
			m["objective"] = "Pick up the package at the marked spot"
			_set_marker(m, m["pos"], "PICK UP")
		"rob":
			m["pos"] = _find_kind(giver["node"].global_position, 14.0, 24.0, K_SIDEWALK)
			m["objective"] = "Hold Y at the register"
			m["total"] = 1
			_set_marker(m, m["pos"], "REGISTER")
		"hunt":
			m["pos"] = _find_kind(giver["node"].global_position, 16.0, 26.0, K_SIDEWALK)
			m["time"] = 150.0
			m["total"] = 1
			m["objective"] = "Find the mark and take him out"
			var mark = NPC_SCRIPT.new()
			mark.hp = 6
			mark.target = world.player
			add_child(mark)
			mark.global_position = m["pos"]
			m["targets"].append(mark)
			for i in 2:
				var guard = NPC_SCRIPT.new()
				guard.hostile = true
				guard.target = world.player
				add_child(guard)
				var a := randf() * TAU
				guard.global_position = m["pos"] + Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
				m["targets"].append(guard)
			_set_marker(m, m["pos"], "MARK")
		"courier":
			m["pos"] = _find_kind(world.player.global_position, 28.0, 40.0, K_ROAD)
			m["time"] = 75.0
			m["objective"] = "Drive the car to the drop-off"
			_set_marker(m, m["pos"], "DROP-OFF")
		"clean":
			m["pos"] = _find_kind(world.player.global_position, 28.0, 40.0, K_ROAD)
			m["time"] = 90.0
			m["total"] = 3
			m["objective"] = "Take out the goons"
			_set_marker(m, m["pos"], "HOSTILES")
			for i in 3:
				var a := TAU * float(i) / 3.0
				var n = NPC_SCRIPT.new()
				n.hostile = true
				n.target = world.player
				add_child(n)
				n.global_position = m["pos"] + Vector3(cos(a) * 3.0, 0.0, sin(a) * 3.0)
				m["targets"].append(n)
	current = m
	world.show_message("NEW JOB: " + m["title"])


## Builds the job a giver offers. The dialogue shows its pitch and reward.
func make_offer(giver: Dictionary) -> Dictionary:
	var job: String = giver["jobs"][randi() % giver["jobs"].size()]
	var base: Dictionary = TYPES[job]
	var pitch: String = PITCH[job]
	if job == "hunt":
		pitch = pitch % MARK_NAMES[randi() % MARK_NAMES.size()]
	return {"job": job, "pitch": pitch, "title": base["title"], "cash": base["cash"], "rep": base["rep"]}


func _run_step(delta: float) -> void:
	var pos: Vector3 = current["pos"]
	var here: Vector3 = world.player.global_position
	match current["type"]:
		"fetch":
			if current["step"] == 0 and here.distance_to(pos) < 2.5:
				current["carrying"] = true
				current["step"] = 1
				current["objective"] = "Deliver the package to the marked spot"
				_set_marker(current, current["drop"], "DELIVER")
				world.show_message("PACKAGE ACQUIRED")
			elif current["step"] == 1 and here.distance_to(current["drop"]) < 2.5:
				_complete()
		"rob":
			if current["step"] == 0:
				if here.distance_to(pos) < 2.2 and Input.is_action_pressed("btn_y"):
					current["hold"] += delta
					current["objective"] = "Hold Y at the register  (%d%%)" % int(minf(1.0, current["hold"] / 2.5) * 100.0)
					if current["hold"] >= 2.5:
						current["step"] = 1
						current["time"] = 25.0
						current["on_timeout"] = "win"
						current["objective"] = "Get away! Survive the cops"
						current["total"] = 3
						current["progress"] = 0
						world.shake(0.5)
						Vfx.burst(self, pos + Vector3(0, 1.0, 0), Color(0.5, 1.0, 0.5), 30, 6.0, -7.0, 0.7, 0.14)
						world.show_message("CASH GRABBED! RUN!")
						for i in 3:
							var a := TAU * float(i) / 3.0 + 0.5
							var cop = NPC_SCRIPT.new()
							cop.hostile = true
							cop.target = world.player
							add_child(cop)
							cop.global_position = pos + Vector3(cos(a) * 4.0, 0.0, sin(a) * 4.0)
							current["targets"].append(cop)
				else:
					current["hold"] = maxf(0.0, current["hold"] - delta * 2.0)
					current["objective"] = "Hold Y at the register"
			else:
				_update_clean_count()
		"hunt":
			var mark = current["targets"][0]
			if is_instance_valid(mark) and mark.is_in_group("hittable"):
				current["marker"].global_position = mark.global_position + Vector3(0, 0.0, 0)
				_update_hunt_count()
			else:
				_complete()
		"courier":
			var car = world.player.in_vehicle
			if car != null and car.global_position.distance_to(pos) < 3.0:
				_complete()
		"clean":
			_update_clean_count()


func _update_clean_count() -> void:
	if current["targets"].is_empty():
		return
	var alive := 0
	for t in current["targets"]:
		if is_instance_valid(t) and t.is_in_group("hittable"):
			alive += 1
	current["progress"] = current["total"] - alive
	if current["type"] == "rob" and current["step"] == 1:
		current["objective"] = "Get away! Cops left: %d" % alive
		if alive == 0:
			_complete()
	elif current["type"] == "clean" and alive == 0:
		_complete()


func _update_hunt_count() -> void:
	var guards := 0
	for t in current["targets"].slice(1):
		if is_instance_valid(t) and t.is_in_group("hittable"):
			guards += 1
	current["progress"] = 2 - guards
	current["objective"] = "Take out the mark  (guards left: %d)" % guards


func _complete() -> void:
	var pos: Vector3 = current["pos"]
	var col: Color = current["color"]
	Vfx.burst(self, pos + Vector3(0, 1.2, 0), col, 36, 6.5, -7.0, 0.9, 0.16)
	Vfx.burst(self, pos + Vector3(0, 1.4, 0), Color(0.5, 0.9, 1.0), 26, 5.5, -7.0, 0.9, 0.14)
	Vfx.burst(self, pos + Vector3(0, 1.0, 0), Color(1.0, 0.45, 0.6), 22, 5.0, -7.0, 0.9, 0.14)
	Sfx.play_at(get_tree().root, "jump", pos, 0.05, -3.0)
	world.add_rep(current["rep"], pos)
	world.money += current["cash"]
	world.show_message("JOB DONE  +%d REP  +$%d" % [int(current["rep"]), current["cash"]])
	_end()


func _fail(reason: String) -> void:
	world.add_rep(-5.0, current["pos"])
	world.show_message("JOB FAILED: " + reason)
	_end()


func _end() -> void:
	if not current.is_empty():
		if is_instance_valid(current["marker"]):
			current["marker"].queue_free()
		for t in current["targets"]:
			if is_instance_valid(t):
				t.queue_free()
	current = {}


func _set_marker(m: Dictionary, pos: Vector3, label: String) -> void:
	if m.get("marker") != null and is_instance_valid(m["marker"]):
		m["marker"].queue_free()
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos
	var col: Color = m["color"]

	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.3
	cyl.bottom_radius = 1.3
	cyl.height = 0.05
	ring.mesh = cyl
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = col
	rm.emission_enabled = true
	rm.emission = col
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
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.35)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.position.y = 7.0
	beam.name = "Beam"
	root.add_child(beam)

	var light := OmniLight3D.new()
	light.light_color = col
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
	tag.modulate = col
	tag.position.y = 3.0
	tag.name = "Tag"
	root.add_child(tag)
	m["marker"] = root


func _animate_marker() -> void:
	var node = current.get("marker")
	if node == null or not is_instance_valid(node):
		return
	var ring: Node3D = node.get_node("Ring")
	var pulse := 1.0 + 0.12 * sin(_t * 4.0)
	ring.scale = Vector3(pulse, 1.0, pulse)
	var beam: MeshInstance3D = node.get_node("Beam")
	var mat: StandardMaterial3D = beam.material_override
	mat.albedo_color.a = 0.22 + 0.13 * sin(_t * 3.0)


## Random spot of the wanted cell kind, between min_d and max_d units from the centre.
func _find_kind(center: Vector3, min_d: float, max_d: float, kind: int) -> Vector3:
	for i in 60:
		var a := randf() * TAU
		var d := randf_range(min_d, max_d)
		var p := center + Vector3(cos(a) * d, 0.0, sin(a) * d)
		var gx := floori(p.x / CELL)
		var gy := floori(p.z / CELL)
		if world.kind_at(gx, gy) == kind:
			return Vector3(gx * CELL + CELL * 0.5, 0.0, gy * CELL + CELL * 0.5)
	return center
