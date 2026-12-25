extends Node3D

## Procedural chibi island world.
## Size: 3000 x 4000 units (X x Z), split into square chunks, surrounded by sea.
## Terrain, colours, trees, rocks and flowers are generated from one seed.

const WORLD_SIZE := Vector2(3000.0, 4000.0)
const CHUNK_SIZE := 250.0
const CHUNKS_X := 12   # 3000 / 250
const CHUNKS_Z := 16   # 4000 / 250
const CELLS := 25                  # quads per chunk side
const CELL := CHUNK_SIZE / CELLS   # 10 units per quad
const WATER_LEVEL := 0.0
const WORLD_SEED := 55555

const TREE_ATTEMPTS := 14
const ROCK_ATTEMPTS := 3
const FLOWER_ATTEMPTS := 10

var _height_noise := FastNoiseLite.new()
var _detail_noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()

var _terrain_mat: StandardMaterial3D
var _veg_mat: StandardMaterial3D
var _trunk_mesh: CylinderMesh
var _canopy_mesh: SphereMesh
var _rock_mesh: SphereMesh
var _flower_mesh: SphereMesh


func _ready() -> void:
	_setup_noise()
	_setup_materials()
	_setup_environment()
	_build_water()

	for cz in CHUNKS_Z:
		for cx in CHUNKS_X:
			_build_chunk(cx, cz)

	# Place the player on the island, just above the ground.
	var player := get_parent().get_node_or_null("Player") as Node3D
	if player:
		player.position = Vector3(0.0, height_at(0.0, 0.0) + 3.0, 0.0)


func _setup_noise() -> void:
	_height_noise.seed = WORLD_SEED
	_height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_height_noise.frequency = 0.0011
	_height_noise.fractal_octaves = 4

	_detail_noise.seed = WORLD_SEED + 1
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.02
	_detail_noise.fractal_octaves = 2


func _setup_materials() -> void:
	_terrain_mat = StandardMaterial3D.new()
	_terrain_mat.vertex_color_use_as_albedo = true
	_terrain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_terrain_mat.roughness = 0.9

	_veg_mat = StandardMaterial3D.new()
	_veg_mat.vertex_color_use_as_albedo = true
	_veg_mat.roughness = 0.8

	_trunk_mesh = CylinderMesh.new()
	_trunk_mesh.top_radius = 0.22
	_trunk_mesh.bottom_radius = 0.3
	_trunk_mesh.height = 2.0

	_canopy_mesh = SphereMesh.new()
	_canopy_mesh.radius = 1.5
	_canopy_mesh.height = 2.6

	_rock_mesh = SphereMesh.new()
	_rock_mesh.radius = 1.0
	_rock_mesh.height = 0.7

	_flower_mesh = SphereMesh.new()
	_flower_mesh.radius = 0.18
	_flower_mesh.height = 0.36


func _setup_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.42, 0.72, 1.0)
	sky_material.sky_horizon_color = Color(0.86, 0.95, 1.0)

	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.93, 1.0)
	env.fog_density = 0.0004

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(WORLD_SIZE.x + 800.0, WORLD_SIZE.y + 800.0)

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.3, 0.75, 0.95, 0.8)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.15

	var water := MeshInstance3D.new()
	water.mesh = plane
	water.material_override = water_mat
	water.position = Vector3(0.0, WATER_LEVEL, 0.0)
	add_child(water)


## Height of the island surface at a world position.
func height_at(x: float, z: float) -> float:
	var d := sqrt(pow(x / (WORLD_SIZE.x * 0.5), 2.0) + pow(z / (WORLD_SIZE.y * 0.5), 2.0))
	var mask := clampf(1.0 - pow(d, 2.4), 0.0, 1.0)  # 1 at centre, 0 at the coast
	var n := _height_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var land := mask * 8.0 + pow(n, 1.7) * 55.0 * mask
	return land + _detail_noise.get_noise_2d(x, z) * 1.5 - (1.0 - mask) * 15.0


func _normal_at(x: float, z: float) -> Vector3:
	var dx := height_at(x + CELL, z) - height_at(x - CELL, z)
	var dz := height_at(x, z + CELL) - height_at(x, z - CELL)
	return Vector3(-dx, 2.0 * CELL, -dz).normalized()


func _terrain_color(h: float, normal_y: float, x: float, z: float) -> Color:
	var patch := clampf(_detail_noise.get_noise_2d(x * 0.02, z * 0.02) * 0.5 + 0.5, 0.0, 1.0)
	var sand := Color(0.98, 0.91, 0.62)
	var grass_light := Color(0.68, 0.93, 0.52)
	var grass_deep := Color(0.42, 0.8, 0.45)
	var rock := Color(0.8, 0.72, 0.66)
	var snow := Color(0.98, 0.98, 1.0)

	var c: Color
	if h < WATER_LEVEL + 1.5:
		c = sand
	elif h < 20.0:
		c = grass_light.lerp(grass_deep, patch)
	elif h < 45.0:
		c = grass_deep.lerp(rock, clampf((h - 35.0) / 10.0, 0.0, 1.0))
	else:
		c = rock.lerp(snow, clampf((h - 55.0) / 10.0, 0.0, 1.0))

	# Steep faces show rock.
	if normal_y < 0.75:
		c = c.lerp(rock, clampf((0.75 - normal_y) / 0.25, 0.0, 1.0))
	return c


func _build_chunk(cx: int, cz: int) -> void:
	var origin := Vector3(
		-WORLD_SIZE.x * 0.5 + (cx + 0.5) * CHUNK_SIZE,
		0.0,
		-WORLD_SIZE.y * 0.5 + (cz + 0.5) * CHUNK_SIZE)

	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_%d" % [cx, cz]
	chunk.position = origin
	add_child(chunk)

	var samples := CELLS + 1
	var half := CELLS * 0.5
	var heights := PackedFloat32Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	heights.resize(samples * samples)
	normals.resize(samples * samples)
	colors.resize(samples * samples)

	for j in samples:
		for i in samples:
			var idx := j * samples + i
			var wx := origin.x + (i - half) * CELL
			var wz := origin.z + (j - half) * CELL
			var h := height_at(wx, wz)
			var n := _normal_at(wx, wz)
			heights[idx] = h
			normals[idx] = n
			colors[idx] = _terrain_color(h, n.y, wx, wz)

	# Visual mesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in CELLS:
		for i in CELLS:
			var a := j * samples + i
			var b := a + 1
			var c := a + samples
			var d := c + 1
			_emit(st, a, i, j, half, heights, normals, colors)
			_emit(st, c, i, j + 1, half, heights, normals, colors)
			_emit(st, b, i + 1, j, half, heights, normals, colors)
			_emit(st, b, i + 1, j, half, heights, normals, colors)
			_emit(st, c, i, j + 1, half, heights, normals, colors)
			_emit(st, d, i + 1, j + 1, half, heights, normals, colors)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = _terrain_mat
	chunk.add_child(mesh_instance)

	# Collision uses a heightmap scaled to the chunk grid.
	var shape := HeightMapShape3D.new()
	shape.map_width = samples
	shape.map_depth = samples
	shape.map_data = heights

	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.scale = Vector3(CELL, 1.0, CELL)
	var body := StaticBody3D.new()
	body.add_child(collision)
	chunk.add_child(body)

	_scatter_vegetation(chunk, origin, cx, cz)


func _emit(st: SurfaceTool, idx: int, i: int, j: int, half: float,
		heights: PackedFloat32Array, normals: PackedVector3Array, colors: PackedColorArray) -> void:
	st.set_color(colors[idx])
	st.set_normal(normals[idx])
	st.add_vertex(Vector3((i - half) * CELL, heights[idx], (j - half) * CELL))


func _scatter_vegetation(chunk: Node3D, origin: Vector3, cx: int, cz: int) -> void:
	_rng.seed = WORLD_SEED + cx * 7919 + cz * 104729

	var trunk_t: Array[Transform3D] = []
	var trunk_c: Array[Color] = []
	var canopy_t: Array[Transform3D] = []
	var canopy_c: Array[Color] = []
	var rock_t: Array[Transform3D] = []
	var rock_c: Array[Color] = []
	var flower_t: Array[Transform3D] = []
	var flower_c: Array[Color] = []

	for k in TREE_ATTEMPTS:
		var lx := _rng.randf_range(-CHUNK_SIZE * 0.5, CHUNK_SIZE * 0.5)
		var lz := _rng.randf_range(-CHUNK_SIZE * 0.5, CHUNK_SIZE * 0.5)
		var wx := origin.x + lx
		var wz := origin.z + lz
		var h := height_at(wx, wz)
		if h < WATER_LEVEL + 3.0 or h > 40.0 or _normal_at(wx, wz).y < 0.85:
			continue
		var s := _rng.randf_range(0.8, 1.4)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
		trunk_t.append(Transform3D(basis, Vector3(lx, h + s, lz)))
		trunk_c.append(Color(0.6, 0.42, 0.28))
		canopy_t.append(Transform3D(basis, Vector3(lx, h + 2.8 * s, lz)))
		canopy_c.append(_canopy_color())

	for k in ROCK_ATTEMPTS:
		var lx := _rng.randf_range(-CHUNK_SIZE * 0.5, CHUNK_SIZE * 0.5)
		var lz := _rng.randf_range(-CHUNK_SIZE * 0.5, CHUNK_SIZE * 0.5)
		var wx := origin.x + lx
		var wz := origin.z + lz
		var h := height_at(wx, wz)
		if h < WATER_LEVEL + 1.0:
			continue
		var r := _rng.randf_range(0.8, 2.2)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(r, r, r))
		rock_t.append(Transform3D(basis, Vector3(lx, h + 0.2 * r, lz)))
		rock_c.append(Color(0.7, 0.7, 0.75))

	for k in FLOWER_ATTEMPTS:
		var lx := _rng.randf_range(-CHUNK_SIZE * 0.5, CHUNK_SIZE * 0.5)
		var lz := _rng.randf_range(-CHUNK_SIZE * 0.5, CHUNK_SIZE * 0.5)
		var wx := origin.x + lx
		var wz := origin.z + lz
		var h := height_at(wx, wz)
		if h < WATER_LEVEL + 1.5 or h > 25.0 or _normal_at(wx, wz).y < 0.8:
			continue
		flower_t.append(Transform3D(Basis(), Vector3(lx, h + 0.15, lz)))
		flower_c.append(_flower_color())

	_add_multimesh(chunk, _trunk_mesh, trunk_t, trunk_c)
	_add_multimesh(chunk, _canopy_mesh, canopy_t, canopy_c)
	_add_multimesh(chunk, _rock_mesh, rock_t, rock_c)
	_add_multimesh(chunk, _flower_mesh, flower_t, flower_c)


func _add_multimesh(chunk: Node3D, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for k in transforms.size():
		mm.set_instance_transform(k, transforms[k])
		mm.set_instance_color(k, colors[k])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _veg_mat
	chunk.add_child(mmi)


func _canopy_color() -> Color:
	match _rng.randi() % 4:
		0:
			return Color(0.45, 0.85, 0.5)
		1:
			return Color(0.55, 0.9, 0.45)
		2:
			return Color(1.0, 0.72, 0.82)  # cherry blossom
		_:
			return Color(0.6, 0.86, 0.95)


func _flower_color() -> Color:
	match _rng.randi() % 3:
		0:
			return Color(1.0, 0.95, 0.4)
		1:
			return Color(1.0, 0.6, 0.7)
		_:
			return Color(0.75, 0.6, 1.0)
