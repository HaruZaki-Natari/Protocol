extends Node3D

## A destructible house with its own floor plan: 1 to 3 floors, each with bedrooms, bathrooms,
## kitchens, living rooms or a study, decorated differently every time. Hits crack it in stages:
## the roof flies off, the top floor drops, and the rest falls into rubble that stays on the street.

const CELL := 2.0
const S := 2.0             # the house plan is drawn for one cell and stretched to a 2x2 footprint
const HALF := CELL * S * 0.5
const FH := 1.0            # floor height
const SLAB := 0.08         # floor slab thickness
const W := 0.12            # wall thickness

const WALLS := [Color(0.93, 0.88, 0.76), Color(0.7, 0.84, 0.93), Color(0.95, 0.78, 0.8), Color(0.72, 0.84, 0.7), Color(0.9, 0.84, 0.66), Color(0.86, 0.86, 0.9)]
const ROOFS := [Color(0.7, 0.25, 0.2), Color(0.3, 0.33, 0.4), Color(0.5, 0.34, 0.22), Color(0.2, 0.5, 0.5), Color(0.25, 0.45, 0.25)]
const CARPETS := [Color(0.3, 0.45, 0.8), Color(0.55, 0.35, 0.7), Color(0.3, 0.6, 0.4), Color(0.7, 0.4, 0.25)]
const FURN := [Color(0.85, 0.2, 0.3), Color(0.2, 0.6, 0.85), Color(0.95, 0.75, 0.2), Color(0.5, 0.3, 0.2), Color(0.3, 0.7, 0.35), Color(0.9, 0.5, 0.7)]
const WOOD := Color(0.72, 0.52, 0.32)
const WOOD_DARK := Color(0.45, 0.28, 0.18)
const WOOD_LIGHT := Color(0.8, 0.62, 0.42)
const TILE_A := Color(0.8, 0.95, 0.95)
const TILE_B := Color(0.5, 0.78, 0.82)
const CHECK_A := Color(0.95, 0.95, 0.93)
const CHECK_B := Color(0.35, 0.35, 0.4)
const WHITE := Color(0.96, 0.96, 0.98)
const STEEL := Color(0.7, 0.72, 0.76)
const BLACK := Color(0.12, 0.12, 0.14)
const GLASS := Color(0.55, 0.78, 0.95)
const GREEN := Color(0.3, 0.65, 0.3)
const POT := Color(0.75, 0.42, 0.25)
const DARK_SLAB := Color(0.3, 0.29, 0.3)
const BRICK := Color(0.6, 0.3, 0.25)
const WATER := Color(0.6, 0.85, 1.0)

## Floor plans in cell-local coordinates (0..2). Rooms are [x0, z0, x1, z1, type].
## Interior walls are [x0, z0, x1, z1]. The front (z = 2) is the street side and has the door.
const GROUND_PLANS := [
	{"rooms": [[0, 0, 1, 1, "bed"], [1, 0, 2, 1, "bath"], [0, 1, 1, 2, "living"], [1, 1, 2, 2, "kitchen"]],
		"walls": [[0.94, 0, 1.06, 1.0], [0.94, 1.0, 1.06, 2.0], [0, 0.94, 0.88, 1.06], [1.12, 0.94, 2, 1.06]]},
	{"rooms": [[0, 0, 1, 2, "kitchen"], [1, 0, 2, 1, "bath"], [1, 1, 2, 2, "living"]],
		"walls": [[0.94, 0, 1.06, 2.0], [1.0, 0.94, 2.0, 1.06]]},
]
const UPPER_PLANS := [
	{"rooms": [[0, 0, 1, 1, "bed"], [1, 0, 2, 1, "bath"], [0, 1, 1, 2, "bed"], [1, 1, 2, 2, "bed"]],
		"walls": [[0.94, 0, 1.06, 1.0], [0.94, 1.0, 1.06, 2.0], [0, 0.94, 0.88, 1.06], [1.12, 0.94, 2, 1.06]]},
	{"rooms": [[0, 0, 1, 2, "study"], [1, 0, 2, 1, "bath"], [1, 1, 2, 2, "bed"]],
		"walls": [[0.94, 0, 1.06, 2.0], [1.0, 0.94, 2.0, 1.06]]},
	{"rooms": [[0, 0, 2, 1, "bed"], [0, 1, 1, 2, "bath"], [1, 1, 2, 2, "bed"]],
		"walls": [[0.94, 1.0, 1.06, 2.0], [0, 0.94, 0.85, 1.06], [1.15, 0.94, 2, 1.06]]},
]

static var _mat_cache: StandardMaterial3D = null

var gx := 0
var gy := 0
var world = null
var floors := 1
var _rng := RandomNumberGenerator.new()
var _hp_max := 1
var _dmg := 0
var _stage := 0
var _dead := false
var _roof_node: MeshInstance3D = null
var _floor_nodes: Array = []
var _floor_cols: Array = []
var _wall_col := Color.WHITE
var _roof_col := Color.WHITE
var _roof_mat: StandardMaterial3D = null
var _roof_alpha := 1.0
var _peek_t := 0.0
var _fade_tw: Tween = null


## Builds the house for cell (cx, cy). The same cell always gives the same house.
func setup(cx: int, cy: int, w) -> void:
	gx = cx
	gy = cy
	world = w
	_rng.seed = (cx * 73856093) ^ (cy * 19349663) ^ 0x2F6B
	floors = _rng.randi_range(1, 3)
	_wall_col = WALLS[_rng.randi() % WALLS.size()]
	_roof_col = ROOFS[_rng.randi() % ROOFS.size()]
	_hp_max = 3 + floors * 2
	add_to_group("hittable")
	add_to_group("house")

	var body := StaticBody3D.new()
	add_child(body)
	for f in floors:
		var shp := BoxShape3D.new()
		shp.size = Vector3(CELL * S, FH, CELL * S)
		var col := CollisionShape3D.new()
		col.shape = shp
		col.position = Vector3(0.0, f * FH + FH * 0.5, 0.0)
		body.add_child(col)
		_floor_cols.append(col)

	var mat := _shared_mat()
	for f in floors:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_build_floor(st, f)
		st.set_material(mat)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
		_floor_nodes.append(mi)

	var rs := SurfaceTool.new()
	rs.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_roof(rs)
	rs.set_material(mat)
	_roof_node = MeshInstance3D.new()
	_roof_node.mesh = rs.commit()
	# Own transparent copy of the material, so this roof can fade without touching other houses.
	_roof_mat = mat.duplicate() as StandardMaterial3D
	_roof_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_roof_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_roof_node.material_override = _roof_mat
	# Roofless cutaway: the rooms are always visible from above. The roof is kept for the pop effect.
	_roof_node.visible = false
	add_child(_roof_node)


## Fades the roof out while the player is inside or right next to the house, so the rooms show.
func _process(delta: float) -> void:
	if _roof_node == null or _roof_mat == null or world == null:
		return
	_peek_t -= delta
	if _peek_t > 0.0:
		return
	_peek_t = 0.15
	var pl = world.get("player")
	if pl == null or not is_instance_valid(pl):
		return
	var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	var target := 0.12 if d < HALF + 0.6 else 1.0
	if absf(target - _roof_alpha) < 0.01:
		return
	_roof_alpha = target
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = create_tween()
	_fade_tw.tween_property(_roof_mat, "albedo_color:a", target, 0.25)


static func _shared_mat() -> StandardMaterial3D:
	if _mat_cache == null:
		_mat_cache = StandardMaterial3D.new()
		_mat_cache.vertex_color_use_as_albedo = true
		_mat_cache.roughness = 1.0
		_mat_cache.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat_cache


## One coloured box. Coordinates are cell-local (0..2) and get centred on the house origin.
func _cb(st: SurfaceTool, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, col: Color) -> void:
	var a := Vector3((x0 - CELL * 0.5) * S, y0, (z0 - CELL * 0.5) * S)
	var b := Vector3((x1 - CELL * 0.5) * S, y1, (z1 - CELL * 0.5) * S)
	var quads := [
		[Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP],
		[Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.BACK],
		[Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3.FORWARD],
		[Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3.LEFT],
		[Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3.RIGHT],
	]
	for q in quads:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_normal(q[4])
			st.add_vertex(q[i])


## A box sitting on a floor at height y, footprint in cell-local coordinates.
func _fur(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, h: float, col: Color) -> void:
	_cb(st, x0, y, z0, x1, y + h, z1, col)


func _build_floor(st: SurfaceTool, f: int) -> void:
	var base := f * FH
	var plans: Array = GROUND_PLANS if f == 0 else UPPER_PLANS
	var plan: Dictionary = plans[_rng.randi() % plans.size()]
	if f > 0:
		_cb(st, 0, base, 0, CELL, base + SLAB, CELL, DARK_SLAB)
	var wi := _wall_col.lightened(0.18)
	for r in plan["rooms"]:
		_room_floor(st, r, base)
	for w in plan["walls"]:
		_cb(st, w[0], base + SLAB, w[1], w[2], base + FH, w[3], wi)
	_exterior(st, base, f == 0)
	for r in plan["rooms"]:
		_furnish(st, r, base)


func _room_floor(st: SurfaceTool, r: Array, base: float) -> void:
	var y0 := base + SLAB
	var y1 := y0 + 0.02
	var kind: String = r[4]
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	match kind:
		"bath", "kitchen":
			var hw := (x1 - x0) * 0.5
			var hd := (z1 - z0) * 0.5
			for i in 2:
				for j in 2:
					var c := TILE_A if (i + j) % 2 == 0 else TILE_B
					if kind == "kitchen":
						c = CHECK_A if (i + j) % 2 == 0 else CHECK_B
					_cb(st, x0 + i * hw, y0, z0 + j * hd, x0 + (i + 1) * hw, y1, z0 + (j + 1) * hd, c)
		"living":
			for i in 3:
				var sw := (x1 - x0) / 3.0
				_cb(st, x0 + i * sw, y0, z0, x0 + (i + 1) * sw, y1, z1, WOOD if i % 2 == 0 else WOOD_LIGHT)
		"study":
			_cb(st, x0, y0, z0, x1, y1, z1, WOOD_DARK)
		_:
			_cb(st, x0, y0, z0, x1, y1, z1, CARPETS[_rng.randi() % CARPETS.size()])


func _exterior(st: SurfaceTool, base: float, ground: bool) -> void:
	var y0 := base + SLAB
	var y1 := base + FH
	var wc := _wall_col
	_cb(st, 0, y0, 0, CELL, y1, W, wc)
	_cb(st, 0, y0, 0, W, y1, CELL, wc)
	_cb(st, CELL - W, y0, 0, CELL, y1, CELL, wc)
	if ground:
		_cb(st, 0, y0, CELL - W, 0.84, y1, CELL, wc)
		_cb(st, 1.16, y0, CELL - W, CELL, y1, CELL, wc)
		_cb(st, 0.84, y0 + 0.8, CELL - W, 1.16, y1, CELL, wc)
		_cb(st, 0.86, y0, CELL - W + 0.02, 1.14, y0 + 0.8, CELL - 0.02, WOOD_DARK)
	else:
		_cb(st, 0, y0, CELL - W, CELL, y1, CELL, wc)
	# Windows: thin glass panes proud of the walls.
	var wy0 := y0 + 0.35
	var wy1 := y0 + 0.75
	_cb(st, 0.3, wy0, -0.01, 0.7, wy1, W + 0.01, GLASS)
	_cb(st, 1.3, wy0, -0.01, 1.7, wy1, W + 0.01, GLASS)
	_cb(st, -0.01, wy0, 0.7, W + 0.01, wy1, 1.3, GLASS)
	_cb(st, CELL - W - 0.01, wy0, 0.7, CELL + 0.01, wy1, 1.3, GLASS)
	if ground:
		_cb(st, 0.1, wy0, CELL - W - 0.01, 0.5, wy1, CELL + 0.01, GLASS)
	else:
		_cb(st, 0.3, wy0, CELL - W - 0.01, 0.7, wy1, CELL + 0.01, GLASS)
		_cb(st, 1.3, wy0, CELL - W - 0.01, 1.7, wy1, CELL + 0.01, GLASS)


func _furnish(st: SurfaceTool, r: Array, base: float) -> void:
	var y := base + SLAB + 0.02
	var x0: float = r[0] + 0.12
	var z0: float = r[1] + 0.12
	var x1: float = r[2] - 0.12
	var z1: float = r[3] - 0.12
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var kind: String = r[4]
	match kind:
		"bed":
			var blanket: Color = FURN[_rng.randi() % FURN.size()]
			var bw := minf(0.55, x1 - x0)
			_fur(st, x0, z0, x0 + bw, z0 + 0.8, y, 0.2, WOOD)
			_fur(st, x0 + 0.03, z0 + 0.18, x0 + bw - 0.03, z0 + 0.8, y, 0.26, blanket)
			_fur(st, x0 + 0.08, z0 + 0.02, x0 + bw - 0.08, z0 + 0.16, y, 0.3, WHITE)
			_fur(st, x1 - 0.3, z0, x1, z0 + 0.22, y, 0.6, WOOD_DARK)
		"bath":
			_fur(st, x0, z0, x1, z0 + 0.4, y, 0.3, WHITE)
			_fur(st, x0 + 0.06, z0 + 0.06, x1 - 0.06, z0 + 0.34, y, 0.32, WATER)
			_fur(st, x1 - 0.2, z1 - 0.24, x1, z1, y, 0.35, WHITE)
			_fur(st, x0, z1 - 0.2, x0 + 0.2, z1, y, 0.45, WHITE)
			_fur(st, x0 + 0.04, z1 - 0.16, x0 + 0.16, z1 - 0.04, y, 0.47, WATER)
		"kitchen":
			_fur(st, x0, z0, x1, z0 + 0.24, y, 0.5, STEEL)
			_fur(st, x0 + 0.05, z0 + 0.04, x0 + 0.2, z0 + 0.2, y, 0.53, BLACK)
			_fur(st, x1 - 0.22, z0 + 0.3, x1, z0 + 0.52, y, 0.75, WHITE)
			_fur(st, x0 + 0.08, z1 - 0.3, x0 + 0.36, z1 - 0.04, y, 0.3, WOOD_LIGHT)
		"living":
			_fur(st, cx - 0.3, cz - 0.25, cx + 0.3, cz + 0.25, y, 0.02, FURN[_rng.randi() % FURN.size()].lightened(0.3))
			var sofa: Color = FURN[_rng.randi() % FURN.size()]
			_fur(st, x0, z0, x0 + 0.6, z0 + 0.3, y, 0.3, sofa)
			_fur(st, x0 + 0.04, z0 + 0.04, x0 + 0.56, z0 + 0.26, y, 0.4, sofa.lightened(0.2))
			_fur(st, x1 - 0.06, cz - 0.3, x1, cz + 0.3, y, 0.5, BLACK)
			_fur(st, cx - 0.16, cz - 0.1, cx + 0.16, cz + 0.1, y, 0.12, WOOD)
		"study":
			_fur(st, x0, z0, x0 + 0.5, z0 + 0.24, y, 0.4, WOOD)
			_fur(st, x1 - 0.22, z0, x1, z0 + 0.5, y, 0.75, WOOD_DARK)
			_fur(st, cx - 0.08, cz + 0.1, cx + 0.08, cz + 0.26, y, 0.3, FURN[_rng.randi() % FURN.size()])
	if (kind == "living" or kind == "bed") and _rng.randf() < 0.6:
		_fur(st, x1 - 0.18, z1 - 0.18, x1 - 0.02, z1 - 0.02, y, 0.14, POT)
		_fur(st, x1 - 0.24, z1 - 0.24, x1, z1, y + 0.1, 0.3, GREEN)


func _build_roof(st: SurfaceTool) -> void:
	var top := floors * FH
	_cb(st, -0.06, top, -0.06, CELL + 0.06, top + 0.16, CELL + 0.06, _roof_col)
	_cb(st, 0.2, top + 0.16, 0.2, 1.8, top + 0.26, 1.8, _roof_col.darkened(0.15))
	if _rng.randf() < 0.6:
		_cb(st, 1.3, top + 0.16, 0.25, 1.52, top + 0.55, 0.47, BRICK)
	if _rng.randf() < 0.4:
		_cb(st, 0.2, top + 0.16, 0.2, 0.5, top + 0.34, 0.5, STEEL)


func take_damage(amount: int, from: Vector3) -> void:
	if _dead:
		return
	_dmg += amount
	var hit_pos := from
	hit_pos.y = clampf(from.y, 0.3, maxf(0.6, floors * FH))
	Vfx.burst(get_parent(), hit_pos, _wall_col, 8, 3.0, -9.0, 0.5, 0.1)
	Sfx.play_at(get_tree().root, "hit", hit_pos, 0.12, -4.0)
	if world:
		world.shake(0.08)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.03, 0.97, 1.03), 0.05)
	tw.tween_property(self, "scale", Vector3.ONE, 0.1)
	var frac := float(_dmg) / float(_hp_max)
	if _stage < 1 and frac >= 0.4:
		_stage = 1
		_pop_roof()
	if _stage < 2 and floors > 1 and frac >= 0.7:
		_stage = 2
		_drop_top()
	if _dmg >= _hp_max:
		_destroy()


func _pop_roof() -> void:
	if _roof_node == null:
		return
	var r := _roof_node
	_roof_node = null
	Vfx.burst(get_parent(), global_position + Vector3(0.0, floors * FH, 0.0), _roof_col, 24, 5.0, -9.0, 0.7, 0.18)
	var tw := create_tween()
	tw.tween_property(r, "position", Vector3(_rng.randf_range(-1.5, 1.5), 4.0, _rng.randf_range(-1.5, 1.5)), 0.8)
	tw.parallel().tween_property(r, "rotation:y", TAU * 2.0, 0.8)
	tw.tween_callback(r.queue_free)
	if world:
		world.show_message("ROOF SMASHED")


func _drop_top() -> void:
	var top := floors - 1
	if top <= 0 or _floor_nodes[top] == null:
		return
	var mi = _floor_nodes[top]
	_floor_nodes[top] = null
	_floor_cols[top].set_deferred("disabled", true)
	floors -= 1
	Vfx.burst(get_parent(), global_position + Vector3(0.0, top * FH + 0.5, 0.0), _wall_col, 20, 4.0, -9.0, 0.6, 0.16)
	var tw := create_tween()
	tw.tween_property(mi, "position:y", -FH * 1.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)
	if world:
		world.show_message("TOP FLOOR COLLAPSED")


func _destroy() -> void:
	_dead = true
	remove_from_group("hittable")
	remove_from_group("house")
	if world:
		world.mark_gone(gx, gy)
	for c in _floor_cols:
		c.set_deferred("disabled", true)
	var i := 0
	for mi in _floor_nodes:
		if mi == null:
			continue
		var tw := create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_property(mi, "position:y", -FH * 2.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
		i += 1
	_floor_nodes.clear()
	_pop_roof()

	var at := global_position + Vector3(0.0, 1.0, 0.0)
	Vfx.burst(get_parent(), at, _wall_col, 45, 8.0, -9.0, 0.9, 0.22)
	Vfx.burst(get_parent(), at, Color(0.8, 0.8, 0.78), 24, 4.0, -2.0, 1.2, 0.3)
	for k in 8:
		var rb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var s := _rng.randf_range(0.15, 0.4)
		bm.size = Vector3(s, _rng.randf_range(0.08, 0.25), s * _rng.randf_range(0.8, 1.4))
		rb.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = _wall_col if k % 2 == 0 else _roof_col
		m.roughness = 1.0
		rb.material_override = m
		rb.position = Vector3(_rng.randf_range(-0.9, 0.9), bm.size.y * 0.5, _rng.randf_range(-0.9, 0.9))
		rb.rotation.y = _rng.randf() * TAU
		add_child(rb)

	var loot := 25 + floors * 20
	if world:
		world.shake(0.35)
		world.add_rep(-3.0, at + Vector3(0.0, 1.0, 0.0))
		world.money += loot
		world.show_message("HOUSE DEMOLISHED  +$%d" % loot)
	Vfx.floating_text(get_parent(), at + Vector3(0.0, 2.0, 0.0), "+$%d" % loot, Color(1.0, 0.9, 0.3))
