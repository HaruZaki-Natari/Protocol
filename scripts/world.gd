extends Node3D

## Procedural city: 3000 x 4000 units of city blocks, streets, buildings with
## balconies (ledges) and parked cars. Generated from one seed, so every run matches.
## Blocks beyond the render distance are hidden to keep the frame rate up.

const WORLD_SIZE := Vector2(3000.0, 4000.0)
const BLOCK := 110.0
const STREET := 24.0
const PITCH := 134.0          # BLOCK + STREET
const COLS := 22
const ROWS := 29
const WORLD_SEED := 55555
const CULL_MARGIN := 80.0
const CULL_INTERVAL := 0.3
const CAR_SCRIPT := preload("res://scripts/car.gd")
const CIRCUIT := [Vector2i(15, 14), Vector2i(15, 18), Vector2i(11, 18), Vector2i(7, 18),
	Vector2i(7, 10), Vector2i(11, 10), Vector2i(15, 10), Vector2i(11, 14)]
const LANDMARK_BLOCK := Vector2i(10, 10)
const CHECKPOINT_RADIUS := 3.2

enum Zone { DOWNTOWN, MIDTOWN, RESIDENTIAL, INDUSTRIAL }
const ZONE_NAMES := ["Downtown", "Midtown", "Residential", "Industrial"]

var _rng := RandomNumberGenerator.new()
var _facade_mats: Array[StandardMaterial3D] = []
var _ledge_mat: StandardMaterial3D
var _asphalt_mat: StandardMaterial3D
var _sidewalk_mat: StandardMaterial3D
var _car_colors: Array[Color] = [
	Color(0.8, 0.15, 0.15), Color(0.92, 0.92, 0.94), Color(0.15, 0.3, 0.7),
	Color(0.95, 0.75, 0.2), Color(0.2, 0.2, 0.22)]
var _start_x := 0.0
var _start_z := 0.0
var _container: Node3D
var _footprints: Array = []
var _blocks: Array[Node3D] = []
var _block_centers: Array[Vector2] = []
var _player: Node3D = null
var _world_env: WorldEnvironment
var _cull_timer := 0.0
var _parks: Array[Rect2] = []
var _cars: Array[Node3D] = []
var _checkpoints: Array[Area3D] = []
var _checkpoint_rings: Array[MeshInstance3D] = []
var _next_checkpoint := 0
var _circuit_time := 0.0
var _circuit_running := false
var _landmark_pos := Vector3.ZERO
var _objective: Label
var _toast_time := 0.0
var _park_mat: StandardMaterial3D
var _tree_trunk_mat: StandardMaterial3D
var _tree_leaf_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _ring_next_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("world")
	_rng.seed = WORLD_SEED
	_start_x = -(COLS * PITCH - STREET) * 0.5
	_start_z = -(ROWS * PITCH - STREET) * 0.5
	_player = get_parent().get_node_or_null("Player") as Node3D
	_make_materials()
	_setup_environment()
	_build_ground()
	for gz in ROWS:
		for gx in COLS:
			_build_block(gx, gz)
	_build_circuit()
	_build_objective_label()

	# Spawn on the street crossing near the centre of the city.
	if _player:
		var spawn_x := _start_x + 11.0 * PITCH - STREET * 0.5
		var spawn_z := _start_z + 14.0 * PITCH - STREET * 0.5
		_player.position = Vector3(spawn_x, 0.5, spawn_z)
	apply_settings()


func _process(delta: float) -> void:
	if _circuit_running:
		_circuit_time += delta
	_update_objective()
	_toast_time = maxf(0.0, _toast_time - delta)
	_cull_timer -= delta
	if _cull_timer > 0.0 or _player == null:
		return
	_cull_timer = CULL_INTERVAL
	var p := Vector2(_player.global_position.x, _player.global_position.z)
	var limit := Settings.render_distance + CULL_MARGIN
	for i in _blocks.size():
		_blocks[i].visible = _block_centers[i].distance_to(p) <= limit
	for car in _cars:
		car.visible = Vector2(car.global_position.x, car.global_position.z).distance_to(p) <= limit


func get_world_size() -> Vector2:
	return WORLD_SIZE


func get_footprints() -> Array:
	return _footprints


func get_parks() -> Array[Rect2]:
	return _parks


func get_cars() -> Array[Node3D]:
	return _cars


func get_checkpoints() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a in _checkpoints:
		out.append(a.global_position)
	return out


func get_next_checkpoint() -> int:
	return _next_checkpoint


func get_landmark() -> Vector3:
	return _landmark_pos


## Called by the Settings autoload whenever a graphics option changes.
func apply_settings() -> void:
	var rd := Settings.render_distance
	var cam := get_parent().get_node_or_null("Player/CameraPivot/SpringArm/Camera") as Camera3D
	if cam:
		cam.far = rd + 60.0
	if _world_env and _world_env.environment:
		_world_env.environment.fog_density = 2.2 / rd
	var sun := get_parent().get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.shadow_enabled = Settings.shadows
	_cull_timer = 0.0


func _make_materials() -> void:
	var tex := _window_texture()
	var facade_colors := [
		Color(0.92, 0.9, 0.86), Color(0.7, 0.75, 0.8),
		Color(0.85, 0.62, 0.52), Color(0.55, 0.6, 0.67)]
	for c in facade_colors:
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = c
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.15, 0.15, 0.15)
		m.roughness = 0.6
		_facade_mats.append(m)

	_ledge_mat = StandardMaterial3D.new()
	_ledge_mat.albedo_color = Color(0.78, 0.76, 0.72)
	_ledge_mat.roughness = 0.85

	_asphalt_mat = StandardMaterial3D.new()
	_asphalt_mat.albedo_color = Color(0.16, 0.16, 0.18)
	_asphalt_mat.roughness = 0.95

	_sidewalk_mat = StandardMaterial3D.new()
	_sidewalk_mat.albedo_color = Color(0.62, 0.6, 0.58)
	_sidewalk_mat.roughness = 0.9

	_park_mat = StandardMaterial3D.new()
	_park_mat.albedo_color = Color(0.3, 0.52, 0.28)
	_park_mat.roughness = 0.95
	_tree_trunk_mat = StandardMaterial3D.new()
	_tree_trunk_mat.albedo_color = Color(0.36, 0.25, 0.15)
	_tree_leaf_mat = StandardMaterial3D.new()
	_tree_leaf_mat.albedo_color = Color(0.2, 0.46, 0.22)
	_ring_mat = _emissive_mat(Color(0.2, 0.9, 1.0))
	_ring_next_mat = _emissive_mat(Color(1.0, 0.85, 0.2))


func _emissive_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.0
	return m


## Simple window grid used as the facade texture (tinted per material).
func _window_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	var glass := Color(0.3, 0.38, 0.46)
	var floor_line := Color(0.8, 0.8, 0.8)
	for y in range(64):
		for x in range(64):
			var in_window_x := (x >= 8 and x < 28) or (x >= 36 and x < 56)
			var in_window_y := y >= 10 and y < 40
			if in_window_x and in_window_y:
				img.set_pixel(x, y, glass)
			elif y >= 40 and y < 43:
				img.set_pixel(x, y, floor_line)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _setup_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.36, 0.56, 0.86)
	sky_material.sky_horizon_color = Color(0.82, 0.86, 0.9)
	sky_material.ground_horizon_color = Color(0.6, 0.62, 0.66)
	sky_material.ground_bottom_color = Color(0.3, 0.3, 0.33)

	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.76, 0.84)

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)


func _build_ground() -> void:
	# Sidewalk ground with collision; streets are thin strips on top.
	var full := Vector3(WORLD_SIZE.x + 400.0, 1.0, WORLD_SIZE.y + 400.0)
	var ground := StaticBody3D.new()
	add_child(ground)

	var mesh := BoxMesh.new()
	mesh.size = full
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _sidewalk_mat
	mi.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(mi)
	_add_box_collision(ground, full, Vector3(0.0, -0.5, 0.0))

	for k in range(ROWS + 1):
		_add_street(Vector3(WORLD_SIZE.x + 400.0, 0.04, STREET),
			Vector3(0.0, 0.02, _start_z + k * PITCH - STREET * 0.5))
	for k in range(COLS + 1):
		_add_street(Vector3(STREET, 0.04, WORLD_SIZE.y + 400.0),
			Vector3(_start_x + k * PITCH - STREET * 0.5, 0.02, 0.0))


func _add_street(size: Vector3, pos: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _asphalt_mat
	mi.position = pos
	add_child(mi)


func _zone_of(gx: int, gz: int) -> int:
	# Distance from the city centre, 0 at the middle and 1 at the edge.
	var cx := (COLS - 1) * 0.5
	var cz := (ROWS - 1) * 0.5
	var d := maxf(absf(gx - cx) / cx, absf(gz - cz) / cz)
	if d < 0.3:
		return Zone.DOWNTOWN
	if d < 0.6:
		return Zone.MIDTOWN
	if d < 0.85:
		return Zone.RESIDENTIAL
	return Zone.INDUSTRIAL


func _build_block(gx: int, gz: int) -> void:
	var bx := _start_x + gx * PITCH
	var bz := _start_z + gz * PITCH
	var zone := _zone_of(gx, gz)
	var is_landmark := Vector2i(gx, gz) == LANDMARK_BLOCK

	# Residential blocks sometimes become parks; industrial ones sometimes stay empty lots.
	if not is_landmark:
		if zone == Zone.RESIDENTIAL and _rng.randf() < 0.22:
			_build_park(bx, bz)
			return
		if zone == Zone.INDUSTRIAL and _rng.randf() < 0.3:
			return
		if _rng.randf() < 0.08:
			return

	# Everything in this block goes under one container so it can be hidden as a unit.
	_container = Node3D.new()
	add_child(_container)
	_blocks.append(_container)
	_block_centers.append(Vector2(bx + BLOCK * 0.5, bz + BLOCK * 0.5))

	var w: float
	var d: float
	var h: float
	match zone:
		Zone.DOWNTOWN:
			w = BLOCK * _rng.randf_range(0.75, 0.92)
			d = BLOCK * _rng.randf_range(0.75, 0.92)
			h = _rng.randf_range(70.0, 150.0) if _rng.randf() < 0.6 else _rng.randf_range(40.0, 70.0)
		Zone.MIDTOWN:
			w = BLOCK * _rng.randf_range(0.7, 0.9)
			d = BLOCK * _rng.randf_range(0.7, 0.9)
			h = _rng.randf_range(28.0, 70.0)
		Zone.RESIDENTIAL:
			w = BLOCK * _rng.randf_range(0.6, 0.8)
			d = BLOCK * _rng.randf_range(0.6, 0.8)
			h = _rng.randf_range(12.0, 30.0)
		_:
			# Industrial: wide, low warehouses.
			w = BLOCK * _rng.randf_range(0.85, 0.95)
			d = BLOCK * _rng.randf_range(0.5, 0.7)
			h = _rng.randf_range(8.0, 16.0)

	if is_landmark:
		w = 60.0
		d = 60.0
		h = 160.0

	var slack_x := (BLOCK - w) * 0.5
	var slack_z := (BLOCK - d) * 0.5
	var cx := bx + BLOCK * 0.5 + _rng.randf_range(-slack_x, slack_x)
	var cz := bz + BLOCK * 0.5 + _rng.randf_range(-slack_z, slack_z)
	if is_landmark:
		cx = bx + BLOCK * 0.5
		cz = bz + BLOCK * 0.5
		_landmark_pos = Vector3(cx, h, cz)
		_build_landmark_beacon(Vector3(cx, h, cz))
	_build_building(Vector3(cx, 0.0, cz), Vector3(w, h, d), zone)

	# Parked cars on the street beside the block. Denser downtown.
	var car_chance: float = [0.1, 0.06, 0.04, 0.02][zone]
	if _rng.randf() < car_chance:
		var car_z := bz + _rng.randf_range(10.0, BLOCK - 10.0)
		var kind := _rng.randi() % CAR_SCRIPT.KINDS.size()
		_spawn_car(kind, Vector3(bx + BLOCK + STREET * 0.5, 1.0, car_z), PI * 0.5 * float(_rng.randi() % 2) * 2.0)


func _build_park(bx: float, bz: float) -> void:
	var rect := Rect2(bx + 4.0, bz + 4.0, BLOCK - 8.0, BLOCK - 8.0)
	_parks.append(rect)
	var container := Node3D.new()
	add_child(container)
	_blocks.append(container)
	_block_centers.append(Vector2(bx + BLOCK * 0.5, bz + BLOCK * 0.5))
	_container = container

	var lawn := BoxMesh.new()
	lawn.size = Vector3(rect.size.x, 0.1, rect.size.y)
	var mi := MeshInstance3D.new()
	mi.mesh = lawn
	mi.material_override = _park_mat
	mi.position = Vector3(rect.get_center().x, 0.05, rect.get_center().y)
	container.add_child(mi)

	for k in _rng.randi_range(5, 9):
		var tx := rect.position.x + _rng.randf_range(4.0, rect.size.x - 4.0)
		var tz := rect.position.y + _rng.randf_range(4.0, rect.size.y - 4.0)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.25
		trunk.bottom_radius = 0.3
		trunk.height = 3.0
		var t := MeshInstance3D.new()
		t.mesh = trunk
		t.material_override = _tree_trunk_mat
		t.position = Vector3(tx, 1.5, tz)
		container.add_child(t)
		var leaves := SphereMesh.new()
		leaves.radius = 2.2
		leaves.height = 4.0
		var l := MeshInstance3D.new()
		l.mesh = leaves
		l.material_override = _tree_leaf_mat
		l.position = Vector3(tx, 4.2, tz)
		container.add_child(l)


func _build_landmark_beacon(top: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.2
	mesh.height = 2.4
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _emissive_mat(Color(1.0, 0.2, 0.2))
	mi.position = top + Vector3(0.0, 2.0, 0.0)
	_container.add_child(mi)


func _build_building(center: Vector3, size: Vector3, zone: int) -> void:
	var body := StaticBody3D.new()
	body.position = center
	_container.add_child(body)

	var half := size * 0.5
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _facade_mats[_rng.randi() % _facade_mats.size()]
	mi.position = Vector3(0.0, half.y, 0.0)
	body.add_child(mi)
	_add_box_collision(body, size, Vector3(0.0, half.y, 0.0))

	_footprints.append({
		"rect": Rect2(center.x - half.x, center.z - half.z, size.x, size.z),
		"h": size.y,
		"zone": zone,
	})

	# Balconies on taller buildings give something to climb.
	if size.y > 14.0 and zone != Zone.INDUSTRIAL:
		var ledge_count := _rng.randi_range(1, 4)
		for k in ledge_count:
			_add_ledge(body, size)


func _add_ledge(body: StaticBody3D, size: Vector3) -> void:
	var half := size * 0.5
	var faces := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var n: Vector3 = faces[_rng.randi() % faces.size()]
	var ledge_size: Vector3
	if n.x != 0.0:
		ledge_size = Vector3(1.6, 0.4, 3.2)
	else:
		ledge_size = Vector3(3.2, 0.4, 1.6)

	var y := _rng.randf_range(5.0, maxf(size.y - 5.0, 5.5))
	var pos := Vector3(
		n.x * (half.x + ledge_size.x * 0.5),
		y,
		n.z * (half.z + ledge_size.z * 0.5))
	if n.x != 0.0:
		pos.z = _rng.randf_range(-half.z + 2.0, half.z - 2.0)
	else:
		pos.x = _rng.randf_range(-half.x + 2.0, half.x - 2.0)

	_add_box_collision(body, ledge_size, pos)
	var mesh := BoxMesh.new()
	mesh.size = ledge_size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _ledge_mat
	mi.position = pos
	body.add_child(mi)


func _build_car(center: Vector3) -> void:
	var size := Vector3(1.9, 1.4, 4.2)
	var body := StaticBody3D.new()
	body.position = center
	_container.add_child(body)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = _car_colors[_rng.randi() % _car_colors.size()]
	mat.roughness = 0.35
	mat.metallic = 0.2

	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	_add_box_collision(body, size, Vector3.ZERO)


func _add_box_collision(body: Node3D, size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)


func _spawn_car(kind: int, pos: Vector3, yaw: float) -> void:
	var car = CAR_SCRIPT.new()
	car.kind = kind
	car.position = pos
	car.rotation.y = yaw
	add_child(car)
	_cars.append(car)


func _crossing(c: int, r: int) -> Vector3:
	return Vector3(_start_x + c * PITCH - STREET * 0.5, 0.0, _start_z + r * PITCH - STREET * 0.5)


## Street circuit: drive or run through the rings in order, starting from the spawn.
func _build_circuit() -> void:
	for i in CIRCUIT.size():
		var pos := _crossing(CIRCUIT[i].x, CIRCUIT[i].y)
		var area := Area3D.new()
		area.position = pos + Vector3(0.0, 1.6, 0.0)
		area.monitorable = false
		var shape := SphereShape3D.new()
		shape.radius = CHECKPOINT_RADIUS
		var col := CollisionShape3D.new()
		col.shape = shape
		area.add_child(col)
		add_child(area)
		area.body_entered.connect(_on_checkpoint.bind(i))
		_checkpoints.append(area)

		var ring := TorusMesh.new()
		ring.inner_radius = 1.9
		ring.outer_radius = 2.3
		var mi := MeshInstance3D.new()
		mi.mesh = ring
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mi.material_override = _ring_mat
		area.add_child(mi)
		_checkpoint_rings.append(mi)
	_refresh_rings()


func _on_checkpoint(body: Node3D, index: int) -> void:
	if index != _next_checkpoint:
		return
	if not (body.is_in_group("player") or body.is_in_group("car")):
		return
	if index == 0:
		_circuit_running = true
		_circuit_time = 0.0
	_next_checkpoint += 1
	if _next_checkpoint >= _checkpoints.size():
		_circuit_running = false
		_toast("Circuit complete: %.1f s" % _circuit_time)
		_next_checkpoint = 0
	else:
		_toast("Checkpoint %d / %d" % [_next_checkpoint, _checkpoints.size()])
	_refresh_rings()


func _refresh_rings() -> void:
	for i in _checkpoint_rings.size():
		_checkpoint_rings[i].material_override = _ring_next_mat if i == _next_checkpoint else _ring_mat


func _toast(text: String) -> void:
	_objective.set_meta("toast", text)
	_toast_time = 3.0


func _build_objective_label() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_objective = Label.new()
	_objective.position = Vector2(16.0, 48.0)
	_objective.add_theme_font_size_override("font_size", 18)
	layer.add_child(_objective)


func _update_objective() -> void:
	if _objective == null:
		return
	var zone_text := ""
	if _player:
		var p := _player.global_position
		var zone := _zone_at(p)
		zone_text = ZONE_NAMES[zone]
	var line := "Zone: %s   Circuit: %d / %d" % [zone_text, _next_checkpoint, _checkpoints.size()]
	if _circuit_running:
		line += "   Time: %.1f s" % _circuit_time
	if _toast_time > 0.0 and _objective.has_meta("toast"):
		line += "\n" + str(_objective.get_meta("toast"))
	_objective.text = line


func _zone_at(p: Vector3) -> int:
	var gx := clampi(int(floor((p.x - _start_x + STREET * 0.5) / PITCH)), 0, COLS - 1)
	var gz := clampi(int(floor((p.z - _start_z + STREET * 0.5) / PITCH)), 0, ROWS - 1)
	return _zone_of(gx, gz)
