extends Node3D

## Top-down roguelike floor. The world is real 3D geometry (textured floor and walls),
## the camera looks down from an angle, and characters are pixel sprites that face the camera.
## Clear the way to the glowing exit to go deeper. Dying sends you back to floor 1.

const CELL := 2.0
const WALL_H := 2.2
const MAP_W := 44
const MAP_H := 44
const TARGET_ROOMS := 8
const CAM_OFFSET := Vector3(0.0, 20.8, 12.0)
const CAM_SIZE := 15.0
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const ENEMY_SCRIPT := preload("res://scripts/enemy.gd")

var depth := 1
var kills := 0
var player = null

var _rng := RandomNumberGenerator.new()
var _level: Node3D
var _camera: Camera3D
var _grid := PackedByteArray()
var _w := 0
var _h := 0
var _exit_pos := Vector3.ZERO
var _floor_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _exit_mat: StandardMaterial3D
var _shake := 0.0


func _ready() -> void:
	InputSetup.ensure()
	add_to_group("world")
	_rng.randomize()
	_setup_env()
	_floor_mat = _tex_mat("res://art/game/floor.png")
	_wall_mat = _tex_mat("res://art/game/wall.png")
	_exit_mat = StandardMaterial3D.new()
	_exit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_exit_mat.albedo_color = Color(0.4, 1.0, 1.0)
	_exit_mat.emission_enabled = true
	_exit_mat.emission = Color(0.3, 0.9, 1.0)
	_exit_mat.emission_energy_multiplier = 2.5

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = CAM_SIZE
	_camera.rotation_degrees = Vector3(-60.0, 0.0, 0.0)
	add_child(_camera)
	_camera.current = true

	_level = Node3D.new()
	add_child(_level)
	player = PLAYER_SCRIPT.new()
	add_child(player)
	_build_floor()
	call_deferred("_show", "Floor 1")


func _process(delta: float) -> void:
	if player == null:
		return
	var p: Vector3 = player.global_position
	_camera.global_position = _camera.global_position.lerp(p + CAM_OFFSET, minf(1.0, delta * 6.0))
	_shake = maxf(0.0, _shake - delta * 2.0)
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.25
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.25
	if Vector2(p.x - _exit_pos.x, p.z - _exit_pos.z).length() < 1.3:
		next_floor()


## Used by projectiles and other spawned effects so they share the level's lifetime.
func add_to_level(n: Node) -> void:
	_level.add_child(n)


## True when the point is inside a wall or outside the map. Projectiles use this.
func is_solid_at(p: Vector3) -> bool:
	var cx := int(floor(p.x / CELL))
	var cy := int(floor(p.z / CELL))
	if cx < 0 or cy < 0 or cx >= _w or cy >= _h:
		return true
	return _grid[cy * _w + cx] == 0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func on_kill() -> void:
	kills += 1


func next_floor() -> void:
	depth += 1
	player.heal(1)
	_build_floor()
	_show("Floor %d" % depth)


func on_player_dead() -> void:
	depth = 1
	kills = 0
	player.reset_for_new_run()
	_build_floor()
	_show("You fell. Back to floor 1.")


func _show(text: String) -> void:
	var ui = get_tree().get_first_node_in_group("ui")
	if ui:
		ui.show_message(text)


func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.7)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	sun.light_energy = 0.7
	sun.light_color = Color(1.0, 0.92, 0.8)
	add_child(sun)


func _tex_mat(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path) as Texture2D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_floor() -> void:
	for c in _level.get_children():
		c.queue_free()
	var d: Dictionary = Dungeon.generate(_rng, MAP_W, MAP_H, TARGET_ROOMS + mini(depth, 4))
	_grid = d["grid"]
	_w = d["w"]
	_h = d["h"]

	var mi := MeshInstance3D.new()
	mi.mesh = _build_mesh()
	_level.add_child(mi)
	_build_collision()

	_exit_pos = _cell_center(d["exit"])
	_build_exit()
	_spawn_enemies(d["rooms"])

	player.place_at(_cell_center(d["start"]))
	_camera.global_position = player.global_position + CAM_OFFSET


func _cell_center(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL + CELL * 0.5, 0.0, c.y * CELL + CELL * 0.5)


func _is_floor(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= _w or y >= _h:
		return false
	return _grid[y * _w + x] == 1


func _has_floor_neighbour(x: int, y: int) -> bool:
	return _is_floor(x - 1, y) or _is_floor(x + 1, y) or _is_floor(x, y - 1) or _is_floor(x, y + 1)


## One mesh with two surfaces (floor and walls) so the whole level is a single draw call per material.
func _build_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in _h:
		for x in _w:
			if _is_floor(x, y):
				_floor_quad(st, x, y)
	st.set_material(_floor_mat)
	st.commit(mesh)

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in _h:
		for x in _w:
			if not _is_floor(x, y) and _has_floor_neighbour(x, y):
				_wall_cell(st, x, y)
	st.set_material(_wall_mat)
	st.commit(mesh)
	return mesh


func _floor_quad(st: SurfaceTool, x: int, y: int) -> void:
	var x0 := x * CELL
	var z0 := y * CELL
	var x1 := x0 + CELL
	var z1 := z0 + CELL
	_quad(st, Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1), Vector3.UP)


func _wall_cell(st: SurfaceTool, x: int, y: int) -> void:
	var x0 := x * CELL
	var x1 := x0 + CELL
	var z0 := y * CELL
	var z1 := z0 + CELL
	var top := WALL_H
	_quad(st, Vector3(x0, top, z0), Vector3(x1, top, z0), Vector3(x1, top, z1), Vector3(x0, top, z1), Vector3.UP)
	if _is_floor(x, y - 1):
		_quad(st, Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, top, z0), Vector3(x0, top, z0), Vector3(0, 0, -1))
	if _is_floor(x, y + 1):
		_quad(st, Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1), Vector3(x0, top, z1), Vector3(x1, top, z1), Vector3(0, 0, 1))
	if _is_floor(x - 1, y):
		_quad(st, Vector3(x0, 0.0, z1), Vector3(x0, 0.0, z0), Vector3(x0, top, z0), Vector3(x0, top, z1), Vector3(-1, 0, 0))
	if _is_floor(x + 1, y):
		_quad(st, Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x1, top, z1), Vector3(x1, top, z0), Vector3(1, 0, 0))


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void:
	var pts := [p0, p1, p2, p3]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


## Solid rock is merged into one box per horizontal run, so collision stays cheap.
func _build_collision() -> void:
	var body := StaticBody3D.new()
	_level.add_child(body)
	for y in _h:
		var run_start := -1
		for x in range(_w + 1):
			var solid := x < _w and not _is_floor(x, y)
			if solid and run_start < 0:
				run_start = x
			elif not solid and run_start >= 0:
				_add_box(body, run_start, x - 1, y)
				run_start = -1


func _add_box(body: StaticBody3D, x0: int, x1: int, y: int) -> void:
	var n := x1 - x0 + 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(n * CELL, WALL_H, CELL)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3((x0 + x1 + 1) * 0.5 * CELL, WALL_H * 0.5, y * CELL + CELL * 0.5)
	body.add_child(col)


func _build_exit() -> void:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.1
	cyl.height = 0.06
	m.mesh = cyl
	m.material_override = _exit_mat
	m.position = _exit_pos + Vector3(0.0, 0.03, 0.0)
	_level.add_child(m)
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 1.0, 1.0)
	light.omni_range = 4.0
	light.light_energy = 1.2
	light.position = _exit_pos + Vector3(0.0, 1.2, 0.0)
	_level.add_child(light)


func _spawn_enemies(rooms: Array) -> void:
	for i in range(1, rooms.size()):
		var r: Rect2i = rooms[i]
		var count := mini(1 + _rng.randi_range(0, 1) + depth / 3, 5)
		for k in count:
			var cx := r.position.x + 1 + _rng.randi_range(0, r.size.x - 3)
			var cy := r.position.y + 1 + _rng.randi_range(0, r.size.y - 3)
			if not _is_floor(cx, cy):
				continue
			var e = ENEMY_SCRIPT.new()
			_level.add_child(e)
			e.global_position = _cell_center(Vector2i(cx, cy))
			e.target = player
