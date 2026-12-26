extends RefCounted
## Procedural town: streets, parks with ponds, houses with four rooms and furniture,
## yards with bushes, containers and ground items.
## Everything is stored in flat arrays so drawing and collision stay cheap.

const ITEMS := preload("res://scripts/items.gd")
const SHOPS := preload("res://scripts/shops.gd")

# Tile kinds
const K_ROAD := 0
const K_SIDEWALK := 1
const K_GRASS := 2
const K_TREE := 3
const K_WATER := 4
const K_WALL := 5
const K_FLOOR_LIVING := 6
const K_FLOOR_BED := 7
const K_FLOOR_KITCHEN := 8
const K_FLOOR_BATH := 9
const K_DOOR := 10
const K_RUBBLE := 11

# Decor types (stored per tile)
const D_NONE := 0
const D_TABLE := 1
const D_CHAIR := 2
const D_BED := 3
const D_SHELF := 4
const D_COUNTER := 5
const D_FRIDGE := 6
const D_BATHTUB := 7
const D_TV := 8
const D_PLANT := 9
const D_LAMP := 10
const D_BENCH := 11
const D_BIN := 12
const D_BUSH := 13
const D_ATM := 14
const D_CRATE := 15
const D_SOFA := 16
const D_SIGN := 17

## Brick wall strength: a wall tile breaks after this much damage (SOR2 uses per-material strength).
const BRICK_HP := 6

const PASSABLE := [D_CHAIR, D_PLANT, D_BENCH]

const KIND_COLORS := [
	Color("#3a3f4b"), Color("#7d8290"), Color("#3f7d4a"), Color("#2b5c35"), Color("#2e6fa3"),
	Color("#2a2233"), Color("#8a5a3c"), Color("#6d4f7a"), Color("#cdbf9a"), Color("#bfe3e8"), Color("#a07850"), Color("#5b5560"),
]
const ROOF_COLORS := [Color("#7a4f3a"), Color("#3f5a7a"), Color("#6b3a5e"), Color("#4f6b3a"), Color("#8a3b2e")]

var n := 0
var seed_v := 1
var kinds := PackedByteArray()
var bid := PackedInt32Array()
var decor := {}
var items := {}
var buildings: Array = []


func generate(world_seed: int, size: int) -> void:
	seed_v = world_seed
	n = size
	kinds = PackedByteArray()
	kinds.resize(n * n)
	bid = PackedInt32Array()
	bid.resize(n * n)
	bid.fill(-1)
	decor.clear()
	items.clear()
	buildings.clear()
	var blocks := floori(n / 20.0)
	for by in blocks:
		for bx in blocks:
			_block(bx, by)
	_scatter_items()


func idx(x: int, y: int) -> int:
	return y * n + x


func hash2(a: int, b: int) -> int:
	var h: int = a * 374761393 + b * 668265263 + seed_v * 2147483 + 1442695041
	h = (h ^ (h >> 13)) * 9973
	return (h ^ (h >> 7)) & 0x7fffffff


func kind_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= n or y >= n:
		return K_WALL
	return kinds[y * n + x]


func decor_at(x: int, y: int) -> int:
	return int(decor.get(y * n + x, D_NONE))


func bid_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= n or y >= n:
		return -1
	return bid[y * n + x]


func is_solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= n or y >= n:
		return true
	var k := kinds[y * n + x]
	if k == K_TREE or k == K_WATER or k == K_WALL:
		return true
	var d := decor_at(x, y)
	return d != D_NONE and not PASSABLE.has(d)


# ---- blocks ------------------------------------------------------------------

func _block(bx: int, by: int) -> void:
	var ox := bx * 20
	var oy := by * 20
	var h := hash2(bx, by)
	for ly in 20:
		for lx in 20:
			var k := K_GRASS
			if lx < 3 or ly < 3:
				k = K_ROAD
			elif lx == 3 or lx == 19 or ly == 3 or ly == 19:
				k = K_SIDEWALK
			kinds[idx(ox + lx, oy + ly)] = k
	_set_decor(ox + 3, oy + 3, D_LAMP)
	_set_decor(ox + 19, oy + 19, D_LAMP)
	if hash2(bx + 7, by) % 4 == 0:
		_set_decor(ox + 3, oy + 10, D_BIN)
	if h % 3 == 0:
		_park(ox, oy, h)
	else:
		_house(ox, oy, h)


func _park(ox: int, oy: int, h: int) -> void:
	for ly in range(4, 19):
		for lx in range(4, 19):
			var x := ox + lx
			var y := oy + ly
			var r := hash2(x, y)
			if r % 8 == 0:
				kinds[idx(x, y)] = K_TREE
			elif r % 23 == 1:
				_set_decor(x, y, D_BENCH)
			elif r % 17 == 2:
				_set_decor(x, y, D_PLANT)
	if floori(h / 5.0) % 2 == 0:
		_pond(ox + 11, oy + 11)


func _pond(cx: int, cy: int) -> void:
	for y in range(cy - 4, cy + 5):
		for x in range(cx - 4, cx + 5):
			if absi(x - cx) + absi(y - cy) <= 4:
				var k := idx(x, y)
				kinds[k] = K_WATER
				decor.erase(k)


## One house: a random footprint, a wall ring, and a random split into 3-5 rooms.
## Every split adds a wall with one door, so rooms connect. Room types, counts and furniture are random per house.
func _house(ox: int, oy: int, h: int) -> void:
	var r1 := hash2(ox + 13, oy + 7)
	var r2 := hash2(ox + 3, oy + 29)
	var r3 := hash2(oy + 5, ox + 11)
	var r4 := hash2(ox * 3 + 1, oy * 5 + 2)
	var w := 9 + r1 % 6
	var hh := 7 + r2 % 5
	var x0 := ox + 4 + r3 % (15 - w)
	var y0 := oy + 4 + r4 % (15 - hh)
	var id := buildings.size()
	var roof: Color = ROOF_COLORS[hash2(ox + 17, oy + 19) % ROOF_COLORS.size()]
	var shop := -1
	if hash2(ox + 41, oy + 43) % 6 == 0:
		shop = hash2(ox + 47, oy + 53) % SHOPS.LIST.size()
	buildings.append({"id": id, "x": x0, "y": y0, "w": w, "h": hh, "roof": roof, "shop": shop})

	# Wall ring around the whole footprint. Each tile belongs to this building (for roof fading).
	for y in range(y0, y0 + hh):
		for x in range(x0, x0 + w):
			var i := idx(x, y)
			kinds[i] = K_WALL
			bid[i] = id
	# Interior starts as living floor; splits below carve the rooms.
	for y in range(y0 + 1, y0 + hh - 1):
		for x in range(x0 + 1, x0 + w - 1):
			kinds[idx(x, y)] = K_FLOOR_LIVING

	# Entrances: a main door on a random side (0 left, 1 right, 2 top, 3 bottom) and a second door
	# on a different side, so each house can be entered from more than one direction.
	var main_side := hash2(ox + 61, oy + 67) % 4
	_door_on_side(main_side, x0, y0, w, hh, hash2(ox + 61, oy + 67))
	var second_side := (main_side + 1 + hash2(ox + 91, oy + 97) % 3) % 4
	_door_on_side(second_side, x0, y0, w, hh, hash2(ox + 101, oy + 103))

	# Split the largest room until we have 3-5 rooms. Each split is a wall with one door.
	var leaves: Array = [[x0 + 1, y0 + 1, w - 2, hh - 2]]
	var splits := 2 + hash2(ox + 71, oy + 73) % 2
	for k in splits:
		var bi := 0
		for j in leaves.size():
			if leaves[j][2] * leaves[j][3] > leaves[bi][2] * leaves[bi][3]:
				bi = j
		var rc: Array = leaves[bi]
		var rx: int = rc[0]
		var ry: int = rc[1]
		var rw: int = rc[2]
		var rh: int = rc[3]
		var salt := hash2(ox + 79 + k, oy + 83)
		if rw >= rh:
			if rw < 5 or rh < 3:
				break
			var s := rx + 2 + salt % (rw - 4)
			for y in range(ry, ry + rh):
				kinds[idx(s, y)] = K_WALL
			_door(s, ry + 1 + floori(salt / 7.0) % (rh - 2))
			leaves[bi] = [rx, ry, s - rx, rh]
			leaves.append([s + 1, ry, rx + rw - 1 - s, rh])
		else:
			if rh < 5 or rw < 3:
				break
			var s2 := ry + 2 + salt % (rh - 4)
			for x in range(rx, rx + rw):
				kinds[idx(x, s2)] = K_WALL
			_door(rx + 1 + floori(salt / 7.0) % (rw - 2), s2)
			leaves[bi] = [rx, ry, rw, s2 - ry]
			leaves.append([rx, s2 + 1, rw, ry + rh - 1 - s2])

	# Room types: first room is a bedroom, second is living, the last (if 3+ rooms) a bathroom, others random.
	var nl := leaves.size()
	var bath_leaf := nl - 1 if nl >= 3 else -1
	var shop_room := -1
	for j in nl:
		var lf: Array = leaves[j]
		var kind_name := ""
		if j == 0:
			kind_name = "bed"
		elif j == 1:
			kind_name = "living"
		elif j == bath_leaf:
			kind_name = "bath"
		else:
			kind_name = ["kitchen", "office", "bed", "living"][hash2(ox + j * 5 + 89, oy + 97) % 4]
		var floor_k := K_FLOOR_LIVING
		if kind_name == "bed":
			floor_k = K_FLOOR_BED
		elif kind_name == "kitchen":
			floor_k = K_FLOOR_KITCHEN
		elif kind_name == "bath":
			floor_k = K_FLOOR_BATH
		for y in range(lf[1], lf[1] + lf[3]):
			for x in range(lf[0], lf[0] + lf[2]):
				kinds[idx(x, y)] = floor_k
		_furnish(kind_name, lf, ox, oy, id, j)
		if j == 1:
			shop_room = j

	# Shops: a counter across the middle of the living room, and a sign outside the door.
	if shop >= 0 and shop_room >= 0:
		var sl: Array = leaves[shop_room]
		var row: int = sl[1] + floori(sl[3] / 2.0)
		for x in range(sl[0] + 1, sl[0] + sl[2] - 1):
			_set_decor_safe(x, row, D_COUNTER)
		_set_decor(x0 + 3, y0 + hh, D_SIGN)

	# Outside: a bin by the front door, bushes and a few trees in the yard (never on the path row).
	_set_decor(x0 + 4, y0 + hh, D_BIN)
	for y in range(y0 - 1, y0 + hh + 1):
		for x in range(x0 - 1, x0 + w + 1):
			if x >= x0 and x < x0 + w and y >= y0 and y < y0 + hh:
				continue
			if y == y0 + hh or x < ox + 4 or x > ox + 18 or y < oy + 4 or y > oy + 18:
				continue
			var k := idx(x, y)
			if decor.has(k) or kinds[k] != K_GRASS:
				continue
			var r := hash2(x * 7 + 3, y * 11 + 5)
			if r % 9 == 0:
				_set_decor(x, y, D_BUSH)
			elif r % 13 == 1:
				kinds[k] = K_TREE


## Furniture for one room, by room type. Counts come from hashes, so no two rooms match.
func _furnish(kind_name: String, lf: Array, ox: int, oy: int, id: int, j: int) -> void:
	var lx: int = lf[0]
	var ly: int = lf[1]
	var lw: int = lf[2]
	var lh: int = lf[3]
	var x1 := lx + lw - 1
	var y1 := ly + lh - 1
	var salt := hash2(ox + 101 + j, oy + 103 + id)
	if kind_name == "bed":
		_scatter(lx, x1, ly, y1, D_BED, 1, salt)
		_scatter(lx, x1, ly, y1, D_SHELF, 1, salt + 1)
		_scatter(lx, x1, ly, y1, D_LAMP, 1, salt + 2)
		if salt % 2 == 0:
			_scatter(lx, x1, ly, y1, D_PLANT, 1, salt + 3)
	elif kind_name == "living":
		_scatter(lx, x1, ly, y1, D_SOFA, 1, salt)
		_scatter(lx, x1, ly, y1, D_TV, 1, salt + 1)
		_scatter(lx, x1, ly, y1, D_TABLE, 1, salt + 2)
		_scatter(lx, x1, ly, y1, D_CHAIR, 2, salt + 3)
		_scatter(lx, x1, ly, y1, D_LAMP, 1, salt + 4)
		if salt % 3 == 0:
			_scatter(lx, x1, ly, y1, D_PLANT, 1, salt + 5)
	elif kind_name == "kitchen":
		for x in range(lx, x1 + 1):
			_set_decor_safe(x, ly, D_COUNTER)
		_scatter(lx, x1, ly, y1, D_FRIDGE, 1, salt)
		_scatter(lx, x1, ly, y1, D_TABLE, 1, salt + 1)
		_scatter(lx, x1, ly, y1, D_CHAIR, 1, salt + 2)
	elif kind_name == "bath":
		_scatter(lx, x1, ly, y1, D_BATHTUB, 1, salt)
		if salt % 2 == 1:
			_scatter(lx, x1, ly, y1, D_PLANT, 1, salt + 1)
	else:
		_scatter(lx, x1, ly, y1, D_TABLE, 1, salt)
		_scatter(lx, x1, ly, y1, D_CHAIR, 2, salt + 1)
		_scatter(lx, x1, ly, y1, D_SHELF, 2, salt + 2)
		_scatter(lx, x1, ly, y1, D_TV, 1, salt + 3)
		_scatter(lx, x1, ly, y1, D_PLANT, 1, salt + 4)


## Places decor only on a floor tile that is not next to a door (so doorways stay open).
func _set_decor_safe(x: int, y: int, d: int) -> void:
	if x < 0 or y < 0 or x >= n or y >= n:
		return
	if _is_floor(kinds[idx(x, y)]) and not _near_door(x, y):
		_set_decor(x, y, d)


func _room(x0: int, x1: int, y0: int, y1: int, kind: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			kinds[idx(x, y)] = kind


func _door_on_side(side: int, x0: int, y0: int, w: int, hh: int, t: int) -> void:
	match side:
		0:
			_door(x0, y0 + 2 + t % (hh - 4))
		1:
			_door(x0 + w - 1, y0 + 2 + t % (hh - 4))
		2:
			_door(x0 + 2 + t % (w - 4), y0)
		_:
			_door(x0 + 2 + t % (w - 4), y0 + hh - 1)


func _door(x: int, y: int) -> void:
	kinds[idx(x, y)] = K_DOOR


func _set_decor(x: int, y: int, d: int) -> void:
	if x < 0 or y < 0 or x >= n or y >= n:
		return
	decor[idx(x, y)] = d


func _is_floor(k: int) -> bool:
	return k >= K_FLOOR_LIVING and k <= K_FLOOR_BATH


func _near_door(x: int, y: int) -> bool:
	return kind_at(x + 1, y) == K_DOOR or kind_at(x - 1, y) == K_DOOR or kind_at(x, y + 1) == K_DOOR or kind_at(x, y - 1) == K_DOOR


## Places `count` decor pieces at pseudo-random floor tiles inside the rectangle.
func _scatter(x0: int, x1: int, y0: int, y1: int, d: int, count: int, salt: int) -> void:
	var span_x := x1 - x0 + 1
	var span_y := y1 - y0 + 1
	if span_x <= 0 or span_y <= 0:
		return
	for i in count:
		var tx := x0 + hash2(salt + i * 3, y0 + i) % span_x
		var ty := y0 + hash2(x1 + i, salt - i) % span_y
		var k := idx(tx, ty)
		if _is_floor(kinds[k]) and not decor.has(k) and not _near_door(tx, ty):
			decor[k] = d


func _scatter_items() -> void:
	for y in n:
		for x in n:
			var k := idx(x, y)
			var kd := kinds[k]
			if (kd == K_ROAD or kd == K_GRASS or kd == K_SIDEWALK) and not decor.has(k):
				var r := hash2(x * 3 + 1, y * 5 + 2)
				if r % 260 == 0:
					items[k] = ITEMS.DROP_POOL[floori(r / 260.0) % ITEMS.DROP_POOL.size()]
