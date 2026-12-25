class_name Dungeon
extends RefCounted

## Grid-based roguelike layout: rooms joined by two-tile corridors, with pillars in big rooms.
## grid cells are 1 (floor) or 0 (solid). Coordinates are Vector2i(x, y) where y maps to world Z.

static func generate(rng: RandomNumberGenerator, w: int, h: int, target_rooms: int) -> Dictionary:
	var grid := PackedByteArray()
	grid.resize(w * h)
	grid.fill(0)
	var rooms: Array[Rect2i] = []

	for attempt in 400:
		if rooms.size() >= target_rooms:
			break
		var rw := rng.randi_range(5, 9)
		var rh := rng.randi_range(5, 9)
		var rx := rng.randi_range(1, w - rw - 2)
		var ry := rng.randi_range(1, h - rh - 2)
		var r := Rect2i(rx, ry, rw, rh)
		var padded := Rect2i(rx - 2, ry - 2, rw + 4, rh + 4)
		var ok := true
		for other in rooms:
			if padded.intersects(other):
				ok = false
				break
		if not ok:
			continue
		rooms.append(r)
		for y in range(ry, ry + rh):
			for x in range(rx, rx + rw):
				grid[y * w + x] = 1

	# Join each room to the next one with an L-shaped corridor.
	for i in range(1, rooms.size()):
		var a := _center(rooms[i - 1])
		var b := _center(rooms[i])
		_carve(grid, w, h, a, Vector2i(b.x, a.y))
		_carve(grid, w, h, Vector2i(b.x, a.y), b)

	# Pillars give cover inside large rooms (never in the start room).
	for i in rooms.size():
		var r := rooms[i]
		if i == 0 or r.size.x < 7:
			continue
		if rng.randf() < 0.5:
			var px := r.position.x + 2
			var py := r.position.y + 2
			grid[py * w + px] = 0

	return {
		"grid": grid,
		"w": w,
		"h": h,
		"rooms": rooms,
		"start": _center(rooms[0]),
		"exit": _center(rooms[rooms.size() - 1]),
	}


static func _center(r: Rect2i) -> Vector2i:
	return Vector2i(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2)


static func _carve(grid: PackedByteArray, w: int, h: int, a: Vector2i, b: Vector2i) -> void:
	if a.x != b.x:
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			_set(grid, w, h, x, a.y)
			_set(grid, w, h, x, a.y + 1)
	elif a.y != b.y:
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			_set(grid, w, h, a.x, y)
			_set(grid, w, h, a.x + 1, y)


static func _set(grid: PackedByteArray, w: int, h: int, x: int, y: int) -> void:
	if x >= 0 and y >= 0 and x < w and y < h:
		grid[y * w + x] = 1
