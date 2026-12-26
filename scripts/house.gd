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
var _segs: Array = []        # per floor: wall sections {mesh, cols, center, gone}
var _holes := 0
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

	# The exterior is cut into wall sections. Each section has its own mesh and collider,
	# so a hit punches a hole in just that part of the wall, on every floor.
	var body := StaticBody3D.new()
	add_child(body)
	var mat := _shared_mat()
	for f in floors:
		var root := Node3D.new()
		add_child(root)
		var interior := SurfaceTool.new()
		interior.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ranges: Array = _seg_ranges(f == 0)
		var sts: Array = []
		for r in ranges:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts.append(st)
		var walls: Array = _build_floor(interior, sts, ranges, f)
		interior.set_material(mat)
		var imi := MeshInstance3D.new()
		imi.mesh = interior.commit()
		root.add_child(imi)
		var cols: Array = []
		var segs: Array = []
		for i in ranges.size():
			var st: SurfaceTool = sts[i]
			st.set_material(mat)
			var smi := MeshInstance3D.new()
			smi.mesh = st.commit()
			root.add_child(smi)
			var col := _box_shape(body, _seg_box(ranges[i], f))
			cols.append(col)
			segs.append({"mesh": smi, "cols": [col], "center": _seg_center(ranges[i]), "gone": false})
		# Interior walls block too, so rooms feel like rooms.
		for wl in walls:
			var x0c := (float(wl[0]) - 1.0) * S
			var z0c := (float(wl[1]) - 1.0) * S
			var x1c := (float(wl[2]) - 1.0) * S
			var z1c := (float(wl[3]) - 1.0) * S
			var box := {"pos": Vector3((x0c + x1c) * 0.5, f * FH + FH * 0.5, (z0c + z1c) * 0.5),
				"size": Vector3(maxf(0.05, x1c - x0c), FH, maxf(0.05, z1c - z0c))}
			cols.append(_box_shape(body, box))
		_floor_nodes.append(root)
		_floor_cols.append(cols)
		_segs.append(segs)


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


const SIDE_T := W * S      # wall thickness in world units

## Wall sections as [side, from, to, is_door] in cell units. The ground-floor south side has a door in the middle.
func _seg_ranges(ground: bool) -> Array:
	var out: Array = []
	for k in ["N", "W", "E"]:
		out.append([k, 0.0, 1.0, false])
		out.append([k, 1.0, 2.0, false])
	if ground:
		out.append(["S", 0.0, 0.84, false])
		out.append(["S", 0.84, 1.16, true])
		out.append(["S", 1.16, 2.0, false])
	else:
		out.append(["S", 0.0, 1.0, false])
		out.append(["S", 1.0, 2.0, false])
	return out


## Middle of a wall section in house-local xz, on the outer edge of its side.
func _seg_center(r: Array) -> Vector2:
	var mid := ((float(r[1]) + float(r[2])) * 0.5 - 1.0) * S
	match r[0]:
		"N":
			return Vector2(mid, -HALF)
		"S":
			return Vector2(mid, HALF)
		"W":
			return Vector2(-HALF, mid)
	return Vector2(HALF, mid)


## Collider box for one wall section on floor f. A door section only blocks the door itself.
func _seg_box(r: Array, f: int) -> Dictionary:
	var a := (float(r[1]) - 1.0) * S
	var b := (float(r[2]) - 1.0) * S
	var mid := (a + b) * 0.5
	var span := b - a
	var edge := HALF - SIDE_T * 0.5
	var y := f * FH + FH * 0.5
	var h := FH
	if r[3]:
		y = 0.44
		h = 0.72
	var pos := Vector3.ZERO
	var size := Vector3.ZERO
	match r[0]:
		"N":
			pos = Vector3(mid, y, -edge)
			size = Vector3(span, h, SIDE_T)
		"S":
			pos = Vector3(mid, y, edge)
			size = Vector3(span, h, SIDE_T)
		"W":
			pos = Vector3(-edge, y, mid)
			size = Vector3(SIDE_T, h, span)
		_:
			pos = Vector3(edge, y, mid)
			size = Vector3(SIDE_T, h, span)
	return {"pos": pos, "size": size}


func _box_shape(body: StaticBody3D, box: Dictionary) -> CollisionShape3D:
	var shp := BoxShape3D.new()
	shp.size = box["size"]
	var col := CollisionShape3D.new()
	col.shape = shp
	col.position = box["pos"]
	body.add_child(col)
	return col


## Where a hit on the house lands: a point on the outer edge, on the side facing the attacker.
func _hit_point(from: Vector3) -> Vector2:
	var l := to_local(from)
	if absf(l.x) < 0.01 and absf(l.z) < 0.01:
		return Vector2(0.0, HALF)
	if absf(l.x) >= absf(l.z):
		return Vector2(signf(l.x) * HALF, clampf(l.z, -HALF, HALF))
	return Vector2(clampf(l.x, -HALF, HALF), signf(l.z) * HALF)


## Opens one wall section on every floor, at the spot nearest to the hit.
func _breach_near(from: Vector3) -> void:
	var p := _hit_point(from)
	var at := global_position + Vector3(p.x, 0.9, p.y)
	var out := Vector3(p.x, 0.0, p.y).normalized()
	var any := false
	for f in _segs.size():
		if _floor_nodes[f] == null:
			continue
		var best := -1
		var best_d := INF
		for i in _segs[f].size():
			var sg: Dictionary = _segs[f][i]
			if sg["gone"]:
				continue
			var d: float = (sg["center"] as Vector2).distance_to(p)
			if d < best_d:
				best_d = d
				best = i
		if best < 0:
			continue
		any = true
		_breach_seg(f, best, out, at)
	if not any:
		return
	Vfx.burst(get_parent(), at, _wall_col, 22, 5.0, -9.0, 0.7, 0.16)
	Vfx.burst(get_parent(), at, Color(0.86, 0.86, 0.82), 14, 3.0, -4.0, 1.0, 0.22)
	Vfx.burst(get_parent(), at, Color(0.55, 0.55, 0.58, 0.8), 8, 1.5, -0.8, 1.4, 0.4)
	for i in 8:
		_spawn_rubble(at, out)
	Sfx.play_at(get_tree().root, "smash", at, 0.12, -1.0)
	if world:
		world.shake(0.3)
		world.show_message("WALL BROKEN")


## One wall section on one floor: its collider goes, and the piece is pushed out and sinks away.
func _breach_seg(f: int, i: int, out: Vector3, at: Vector3) -> void:
	var sg: Dictionary = _segs[f][i]
	sg["gone"] = true
	for c in sg["cols"]:
		if is_instance_valid(c):
			c.set_deferred("disabled", true)
	var smi = sg["mesh"]
	if not is_instance_valid(smi):
		return
	var tw: Tween = smi.create_tween()
	tw.tween_property(smi, "position", smi.position + out * 1.2 + Vector3(0.0, -FH * 0.9, 0.0), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(smi, "rotation", Vector3(out.z * 0.9, 0.0, -out.x * 0.9), 0.8)
	tw.tween_callback(smi.queue_free)


## One chunk of wall that flies out of the hole, bounces on the ground and fades away.
func _spawn_rubble(at: Vector3, out: Vector3) -> void:
	var rb := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var s := _rng.randf_range(0.14, 0.34)
	bm.size = Vector3(s, _rng.randf_range(0.1, 0.22), s * _rng.randf_range(0.8, 1.3))
	rb.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = _wall_col.darkened(_rng.randf_range(0.0, 0.25)) if _rng.randf() < 0.7 else BRICK
	m.roughness = 1.0
	rb.material_override = m
	get_parent().add_child(rb)
	var start := at + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.0, 0.6), _rng.randf_range(-0.6, 0.6))
	rb.global_position = start
	var land := start + out * _rng.randf_range(1.2, 3.0) + Vector3(_rng.randf_range(-0.8, 0.8), -start.y + 0.1, _rng.randf_range(-0.8, 0.8))
	var tw: Tween = rb.create_tween()
	tw.tween_property(rb, "global_position", land, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rb, "rotation:y", _rng.randf() * TAU, 0.6)
	tw.tween_interval(2.0)
	tw.tween_callback(rb.queue_free)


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


## One floor: a generated layout of 3 to 6 rooms with doorway gaps, then the walls, then furniture.
func _build_floor(st: SurfaceTool, sts: Array, ranges: Array, f: int) -> Array:
	var base := f * FH
	if f > 0:
		_cb(st, 0, base, 0, CELL, base + SLAB, CELL, DARK_SLAB)
	var wi := _wall_col.lightened(0.18)
	var plan := _gen_plan(f == 0)
	for r in plan["rooms"]:
		_room_floor(st, r, base)
	for w in plan["walls"]:
		_cb(st, w[0], base + SLAB, w[1], w[2], base + FH, w[3], wi)
	# Thin trim along each interior wall, so the rooms read as walled rooms from above.
	for w in plan["walls"]:
		_cb(st, w[0] - 0.02, base + SLAB, w[1] - 0.02, w[2] + 0.02, base + SLAB + 0.05, w[3] + 0.02, wi.darkened(0.25))
	_exterior(sts, ranges, base, f == 0)
	for r in plan["rooms"]:
		_furnish(st, r, base)
	return plan["walls"]


const WALL_T := 0.12

## Splits the 2x2 footprint into rooms. Rooms are [x0, z0, x1, z1, kind]; walls are [x0, z0, x1, z1].
func _gen_plan(ground: bool) -> Dictionary:
	var xs := 0.7 + _rng.randf() * 0.6
	var zs := 0.7 + _rng.randf() * 0.6
	var rects: Array = [[0.0, 0.0, xs, zs], [xs, 0.0, 2.0, zs], [0.0, zs, xs, 2.0], [xs, zs, 2.0, 2.0]]
	var walls: Array = []
	_wall_run(walls, true, xs, 0.0, zs)          # vertical wall between the west and east halves, north
	_wall_run(walls, true, xs, zs, 2.0)          # and south
	_wall_run(walls, false, zs, 0.0, 2.0)        # horizontal wall across the whole house
	# Split one or two rooms further for a third and fourth room.
	for _i in 1 + _rng.randi() % 2:
		var k := _rng.randi() % rects.size()
		var r: Array = rects[k]
		var w := float(r[2]) - float(r[0])
		var d := float(r[3]) - float(r[1])
		if w < 1.1 and d < 1.1:
			continue
		rects.remove_at(k)
		if w >= d:
			var m := (float(r[0]) + float(r[2])) * 0.5 + _rng.randf_range(-0.2, 0.2)
			_wall_run(walls, true, m, float(r[1]), float(r[3]))
			rects.append([r[0], r[1], m, r[3]])
			rects.append([m, r[1], r[2], r[3]])
		else:
			var m := (float(r[1]) + float(r[3])) * 0.5 + _rng.randf_range(-0.2, 0.2)
			_wall_run(walls, false, m, float(r[0]), float(r[2]))
			rects.append([r[0], r[1], r[2], m])
			rects.append([r[0], m, r[2], r[3]])
	# Assign kinds: biggest room is the living room on the ground floor (or a bedroom above),
	# the next one is the kitchen (ground) or a bedroom, the smallest is the bathroom.
	rects.sort_custom(func(a, b) -> bool: return _area(a) > _area(b))
	var rooms: Array = []
	for i in rects.size():
		var r: Array = rects[i]
		var kind := "bed"
		if i == 0:
			kind = "living" if ground else "bed"
		elif i == 1 and ground:
			kind = "kitchen"
		elif i == rects.size() - 1:
			kind = "bath"
		elif not ground and _rng.randf() < 0.3:
			kind = "study"
		elif ground and _rng.randf() < 0.35:
			kind = "study"
		rooms.append([r[0], r[1], r[2], r[3], kind])
	# Always at least one bathroom: promote the smallest room if the list had none.
	var has_bath := false
	for r in rooms:
		if r[4] == "bath":
			has_bath = true
	if not has_bath and rooms.size() > 2:
		rooms[rooms.size() - 1][4] = "bath"
	return {"rooms": rooms, "walls": walls}


func _area(r: Array) -> float:
	return (float(r[2]) - float(r[0])) * (float(r[3]) - float(r[1]))


## A full interior wall with one doorway gap, so rooms connect the way houses do.
## vertical = true: the wall runs along z at x = pos, from a to b. Otherwise it runs along x at z = pos.
func _wall_run(walls: Array, vertical: bool, pos: float, a: float, b: float) -> void:
	var lo := pos - WALL_T * 0.5
	var hi := pos + WALL_T * 0.5
	var length := b - a
	if length < 1.0:
		_push_wall(walls, vertical, lo, hi, a, b)
		return
	var gap := 0.5
	var g0 := a + 0.25 + _rng.randf() * (length - gap - 0.5)
	_push_wall(walls, vertical, lo, hi, a, g0)
	_push_wall(walls, vertical, lo, hi, g0 + gap, b)


func _push_wall(walls: Array, vertical: bool, lo: float, hi: float, a: float, b: float) -> void:
	if b - a < 0.02:
		return
	if vertical:
		walls.append([lo, a, hi, b])
	else:
		walls.append([a, lo, b, hi])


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
			for i in 4:
				var sw := (x1 - x0) / 4.0
				_cb(st, x0 + i * sw, y0, z0, x0 + (i + 1) * sw, y1, z1, WOOD if i % 2 == 0 else WOOD_LIGHT)
		"study":
			_cb(st, x0, y0, z0, x1, y1, z1, WOOD_DARK)
		_:
			_cb(st, x0, y0, z0, x1, y1, z1, CARPETS[_rng.randi() % CARPETS.size()])


func _exterior(sts: Array, ranges: Array, base: float, ground: bool) -> void:
	var y0 := base + SLAB
	var y1 := base + FH
	var wc := _wall_col
	for i in ranges.size():
		var r: Array = ranges[i]
		var st: SurfaceTool = sts[i]
		var a := float(r[1])
		var b := float(r[2])
		match r[0]:
			"N":
				_cb(st, a, y0, 0, b, y1, W, wc)
			"W":
				_cb(st, 0, y0, a, W, y1, b, wc)
			"E":
				_cb(st, CELL - W, y0, a, CELL, y1, b, wc)
			_:
				if r[3]:
					# Door: a closed wooden door under a lintel.
					_cb(st, a, y0 + 0.8, CELL - W, b, y1, CELL, wc)
					_cb(st, 0.86, y0, CELL - W + 0.02, 1.14, y0 + 0.8, CELL - 0.02, WOOD_DARK)
				else:
					_cb(st, a, y0, CELL - W, b, y1, CELL, wc)
		# Windows: thin glass panes proud of the walls, one per section that is wide enough.
		if r[3] or (b - a) < 0.8:
			continue
		var wy0 := y0 + 0.35
		var wy1 := y0 + 0.75
		var w0 := a + (b - a) * 0.3
		var w1 := a + (b - a) * 0.7
		match r[0]:
			"N":
				_cb(st, w0, wy0, -0.01, w1, wy1, W + 0.01, GLASS)
			"W":
				_cb(st, -0.01, wy0, w0, W + 0.01, wy1, w1, GLASS)
			"E":
				_cb(st, CELL - W - 0.01, wy0, w0, CELL + 0.01, wy1, w1, GLASS)
			_:
				_cb(st, w0, wy0, CELL - W - 0.01, w1, wy1, CELL + 0.01, GLASS)


func _furnish(st: SurfaceTool, r: Array, base: float) -> void:
	var y := base + SLAB + 0.02
	var m := 0.14
	var x0: float = r[0] + m
	var z0: float = r[1] + m
	var x1: float = r[2] - m
	var z1: float = r[3] - m
	if x1 - x0 < 0.4 or z1 - z0 < 0.4:
		return
	var kind: String = r[4]
	match kind:
		"bed":
			_bedroom(st, x0, z0, x1, z1, y)
		"bath":
			_bathroom(st, x0, z0, x1, z1, y)
		"kitchen":
			_kitchen(st, x0, z0, x1, z1, y)
		"living":
			_living(st, x0, z0, x1, z1, y)
		"study":
			_study(st, x0, z0, x1, z1, y)
	# Potted plant in a corner of most rooms, for life.
	if kind != "bath" and _rng.randf() < 0.55:
		_fur(st, x1 - 0.2, z1 - 0.2, x1, z1, y, 0.16, POT)
		_fur(st, x1 - 0.26, z1 - 0.26, x1 - 0.02, z1 - 0.02, y + 0.14, 0.3, GREEN)


func _bedroom(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var w := x1 - x0
	var d := z1 - z0
	var bw := minf(0.62, w * 0.6)
	var bd := minf(0.9, d * 0.6)
	var cx := x0 + bw * 0.5
	_fur(st, x0, z0, x0 + bw, z0 + 0.12, y, 0.55, WOOD_DARK)                 # headboard
	_fur(st, x0, z0 + 0.12, x0 + bw, z0 + bd, y, 0.22, WOOD)                 # frame
	_fur(st, x0 + 0.04, z0 + 0.14, x0 + bw - 0.04, z0 + bd - 0.02, y + 0.22, 0.12, WHITE)  # mattress
	_fur(st, x0 + 0.04, z0 + bd * 0.45, x0 + bw - 0.04, z0 + bd - 0.02, y + 0.33, 0.08, FURN[_rng.randi() % FURN.size()])  # blanket
	_fur(st, x0 + 0.08, z0 + 0.16, x0 + bw - 0.08, z0 + 0.36, y + 0.34, 0.07, WHITE)  # pillow
	if x1 - (x0 + bw) > 0.3:
		_fur(st, x0 + bw + 0.04, z0, x0 + bw + 0.3, z0 + 0.3, y, 0.36, WOOD)  # nightstand
		_fur(st, x0 + bw + 0.1, z0 + 0.08, x0 + bw + 0.24, z0 + 0.22, y + 0.36, 0.08, GLASS)  # lamp shade
	if d > 1.3:
		_fur(st, x1 - 0.58, z1 - 0.26, x1, z1, y, 0.9, WOOD_DARK)   # wardrobe
		_fur(st, x1 - 0.54, z1 - 0.22, x1 - 0.31, z1 - 0.02, y + 0.05, 0.8, WOOD)
		_fur(st, x1 - 0.27, z1 - 0.22, x1 - 0.04, z1 - 0.02, y + 0.05, 0.8, WOOD)
	if w > 1.2 and d > 1.0:
		_fur(st, cx + 0.5, z0 + 0.7, cx + 0.5 + 0.7, z0 + 0.9, y, 0.02, CARPETS[_rng.randi() % CARPETS.size()].lightened(0.1))  # rug
	if _rng.randf() < 0.5:
		_fur(st, x0 + bw + 0.4, z1 - 0.28, x0 + bw + 0.7, z1 - 0.06, y, 0.5, WOOD_LIGHT)  # desk
		_fur(st, x0 + bw + 0.45, z1 - 0.44, x0 + bw + 0.65, z1 - 0.3, y + 0.5, 0.28, BLACK)  # monitor


func _bathroom(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var w := x1 - x0
	var d := z1 - z0
	# Tub along the north wall with water inside.
	_fur(st, x0, z0, minf(x1, x0 + w * 0.8), z0 + 0.4, y, 0.35, WHITE)
	_fur(st, x0 + 0.05, z0 + 0.05, minf(x1, x0 + w * 0.8) - 0.05, z0 + 0.35, y, 0.38, WATER)
	# Toilet and sink on the east side.
	_fur(st, x1 - 0.26, z0 + 0.1, x1 - 0.02, z0 + 0.42, y, 0.22, WHITE)
	_fur(st, x1 - 0.22, z0 + 0.46, x1 - 0.04, z0 + 0.6, y, 0.5, WHITE)
	_fur(st, x1 - 0.3, z1 - 0.3, x1, z1, y, 0.7, STEEL)    # sink cabinet
	_fur(st, x1 - 0.28, z1 - 0.28, x1 - 0.02, z1 - 0.02, y + 0.7, 0.05, WHITE)
	# A towel rail on the back wall.
	_fur(st, x0, z1 - 0.06, x0 + 0.4, z1, y + 0.6, 0.05, GLASS)


func _kitchen(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var w := x1 - x0
	var d := z1 - z0
	# Counter along the north wall, with a sink and a stove top.
	_fur(st, x0, z0, x1 - 0.5, z0 + 0.42, y, 0.5, WOOD_LIGHT)
	_fur(st, x0, z0, x1 - 0.5, z0 + 0.46, y + 0.5, 0.05, STEEL)
	_fur(st, x0 + 0.1, z0 + 0.1, x0 + 0.42, z0 + 0.34, y + 0.55, 0.02, BLACK)     # sink
	_fur(st, x0 + 0.6, z0 + 0.1, x0 + 0.95, z0 + 0.34, y + 0.55, 0.03, BLACK)     # stove
	# Fridge in the north-east corner, tall and white with a dark door line.
	_fur(st, x1 - 0.5, z0, x1, z0 + 0.5, y, 1.25, WHITE)
	_fur(st, x1 - 0.5, z0 + 0.46, x1, z0 + 0.5, y + 0.8, 0.02, BLACK)
	# Wall cupboards above the counter (visible from above in the cutaway).
	_fur(st, x0, z0, x1 - 0.5, z0 + 0.22, y + 1.0, 0.1, WOOD)
	# Dining table and chairs in the middle when there is room.
	if w > 1.4 and d > 1.4:
		var tx := (x0 + x1) * 0.5
		var tz := (z0 + z1) * 0.5 + 0.2
		_fur(st, tx - 0.35, tz - 0.25, tx + 0.35, tz + 0.25, y, 0.45, WOOD)
		_fur(st, tx - 0.22, tz - 0.14, tx - 0.02, tz + 0.14, y, 0.5, FURN[_rng.randi() % FURN.size()])
		_fur(st, tx - 0.5, tz - 0.12, tx - 0.4, tz + 0.12, y, 0.4, WOOD_DARK)
		_fur(st, tx + 0.4, tz - 0.12, tx + 0.5, tz + 0.12, y, 0.4, WOOD_DARK)
		_fur(st, tx - 0.12, tz - 0.4, tx + 0.12, tz - 0.3, y, 0.4, WOOD_DARK)


func _living(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var w := x1 - x0
	var d := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var sofa: Color = FURN[_rng.randi() % FURN.size()]
	var sw := minf(1.1, w * 0.7)
	# Sofa against the south wall, facing north to a coffee table and the TV.
	_fur(st, cx - sw * 0.5, z1 - 0.34, cx + sw * 0.5, z1, y, 0.3, sofa)
	_fur(st, cx - sw * 0.5, z1 - 0.5, cx + sw * 0.5, z1 - 0.3, y, 0.5, sofa.lightened(0.15))
	_fur(st, cx - sw * 0.5 + 0.04, z1 - 0.46, cx + sw * 0.5 - 0.04, z1 - 0.34, y + 0.3, 0.08, sofa.lightened(0.35))
	# Coffee table.
	_fur(st, cx - 0.3, cz - 0.1, cx + 0.3, cz + 0.12, y, 0.16, WOOD)
	_fur(st, cx - 0.12, cz - 0.04, cx + 0.12, cz + 0.06, y + 0.16, 0.06, WHITE)     # cup and plate
	# TV unit on the north wall.
	_fur(st, cx - 0.5, z0, cx + 0.5, z0 + 0.3, y, 0.28, WOOD_DARK)
	_fur(st, cx - 0.42, z0 + 0.06, cx + 0.42, z0 + 0.1, y + 0.28, 0.62, BLACK)     # TV
	_fur(st, cx - 0.4, z0 + 0.11, cx + 0.4, z0 + 0.12, y + 0.34, 0.5, Color(0.25, 0.45, 0.7))  # screen glow
	# Bookshelf on the west wall, books in colour.
	if w > 1.2:
		_fur(st, x0, z0 + 0.1, x0 + 0.3, z0 + 1.0, y, 1.2, WOOD_DARK)
		for i in 4:
			_fur(st, x0 + 0.04, z0 + 0.16 + i * 0.22, x0 + 0.26, z0 + 0.16 + i * 0.22 + 0.16, y + 0.3 + 0.0, 0.1, FURN[(i + 2) % FURN.size()])
	# Floor lamp in the east corner.
	_fur(st, x1 - 0.12, z0 + 0.1, x1 - 0.04, z0 + 0.18, y, 1.0, STEEL)
	_fur(st, x1 - 0.2, z0 + 0.02, x1 - 0.0, z0 + 0.2, y + 0.9, 0.16, Color(1.0, 0.92, 0.6))
	# Rug under the coffee table.
	_fur(st, cx - 0.6, cz - 0.4, cx + 0.6, cz + 0.4, y, 0.015, CARPETS[_rng.randi() % CARPETS.size()].lightened(0.15))


func _study(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var w := x1 - x0
	# Desk with a monitor against the north wall, chair in front.
	var dx := x0 + minf(0.9, w * 0.7)
	_fur(st, x0, z0, dx, z0 + 0.4, y, 0.72, WOOD)
	_fur(st, x0 + 0.2, z0 + 0.05, x0 + 0.5, z0 + 0.3, y + 0.72, 0.36, BLACK)       # monitor
	_fur(st, x0 + 0.22, z0 + 0.07, x0 + 0.48, z0 + 0.28, y + 0.76, 0.28, Color(0.35, 0.6, 0.8))
	_fur(st, x0 + 0.1, z0 + 0.5, x0 + 0.42, z0 + 0.72, y, 0.44, WOOD_DARK)         # chair
	# Bookcase along the east wall.
	_fur(st, x1 - 0.3, z0 + 0.2, x1, z0 + 1.1, y, 1.3, WOOD_DARK)
	for i in 4:
		_fur(st, x1 - 0.26, z0 + 0.26 + i * 0.22, x1 - 0.04, z0 + 0.26 + i * 0.22 + 0.16, y + 0.3, 0.12, FURN[(i + 1) % FURN.size()])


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
	# Each step of damage punches one more hole where the attacker hit.
	var want := mini(6, int(floor(frac * 6.0)))
	while _holes < want:
		_holes += 1
		_breach_near(from)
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
	for c in _floor_cols[top]:
		c.set_deferred("disabled", true)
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
	for cols in _floor_cols:
		for c in cols:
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
