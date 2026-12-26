extends Node2D
## Protocol 0.0.1 - foundation build.
## A top-down tile town, a pixel hero, a follow camera and phone controls:
##   left half of the screen = floating stick, bottom-right ATK button (hold to keep attacking).
## Desktop test keys: WASD / arrows move, Space attacks.

const VERSION := "0.0.1"
const TILE := 32
const MAP_TILES := 120
const HERO_SPEED := 170.0
const ATTACK_COOLDOWN := 0.35
const SLIME_COUNT := 14
const STICK_RADIUS := 90.0

enum { ROAD, SIDEWALK, GRASS, TREE, BUILDING, WATER }

const ROOF_COLORS := [Color("#7a4f3a"), Color("#3f5a7a"), Color("#6b3a5e"), Color("#4f6b3a")]

const SPRITE := [
	"..kkkkkk..",
	".khhhhhhk.",
	".khhhhhhk.",
	".kssssssk.",
	".ksesssek.",
	".kssssssk.",
	".kbbbbbbk.",
	"kbbbbbbbbk",
	"sbbbbbbbbs",
	".kppppppk.",
	".kppkkppk.",
	".kwwk.kwwk",
]

var hero := Vector2.ZERO
var face := Vector2.DOWN
var walk_t := 0.0
var moving := false
var cooldown := 0.0
var slash_t := 0.0
var kills := 0
var slimes: Array = []
var stick := Vector2.ZERO
var stick_touch := -1
var stick_center := Vector2.ZERO
var btn_touch := -1
var camera: Camera2D


func _ready() -> void:
	randomize()
	hero = Vector2(60 * TILE + 16, 60 * TILE + 16)
	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)
	camera.make_current()
	camera.global_position = hero
	for i in SLIME_COUNT:
		slimes.append(_new_slime())
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud: Control = preload("res://scripts/hud.gd").new()
	hud.main = self
	layer.add_child(hud)


func _input(event: InputEvent) -> void:
	# Touch only (phone-first). Coordinates are in logical viewport space.
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _in_button(t.position, vp) and btn_touch < 0:
				btn_touch = t.index
			elif t.position.x < vp.x * 0.5 and stick_touch < 0:
				stick_touch = t.index
				stick_center = t.position
				stick = Vector2.ZERO
		else:
			if t.index == btn_touch:
				btn_touch = -1
			if t.index == stick_touch:
				stick_touch = -1
				stick = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == stick_touch:
			stick = ((d.position - stick_center) / STICK_RADIUS).limit_length(1.0)


func _in_button(p: Vector2, vp: Vector2) -> bool:
	return p.distance_to(Vector2(vp.x - 150.0, vp.y - 150.0)) <= 90.0


func _process(delta: float) -> void:
	var kb := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
			- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
			- float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var dir := (kb if kb.length() > 0.01 else stick).limit_length(1.0)
	cooldown = maxf(0.0, cooldown - delta)
	slash_t = maxf(0.0, slash_t - delta)
	moving = dir.length() > 0.05
	if moving:
		face = dir.normalized()
		walk_t += delta * 10.0
		_move_hero(face * HERO_SPEED * dir.length() * delta)
	if (btn_touch >= 0 or Input.is_key_pressed(KEY_SPACE)) and cooldown <= 0.0:
		_attack()
	for s in slimes:
		_update_slime(s, delta)
	camera.global_position = hero
	queue_redraw()


# ---- world -----------------------------------------------------------------

func _hash(a: int, b: int) -> int:
	var h: int = a * 374761393 + b * 668265263 + 1442695041
	h = (h ^ (h >> 13)) * 9973
	return (h ^ (h >> 7)) & 0x7fffffff


func _kind(tx: int, ty: int) -> int:
	if tx < 0 or ty < 0 or tx >= MAP_TILES or ty >= MAP_TILES:
		return BUILDING
	var lx := tx % 20
	var ly := ty % 20
	if lx < 3 or ly < 3:
		return ROAD
	var h := _hash(floori(tx / 20.0), floori(ty / 20.0))
	if h % 5 == 0:
		if absi(lx - 11) + absi(ly - 11) <= 6:
			return WATER
		return GRASS
	if h % 3 == 0:
		return TREE if _hash(tx, ty) % 6 == 0 else GRASS
	if lx >= 4 and lx <= 17 and ly >= 4 and ly <= 17:
		return BUILDING
	return SIDEWALK


func _solid_tile(p: Vector2) -> bool:
	var k := _kind(floori(p.x / TILE), floori(p.y / TILE))
	return k == TREE or k == BUILDING or k == WATER


func _blocked(p: Vector2) -> bool:
	for o in [Vector2(-6, 0), Vector2(6, 0), Vector2(-6, 8), Vector2(6, 8)]:
		if _solid_tile(p + o):
			return true
	return false


func _move_hero(v: Vector2) -> void:
	var nx := hero + Vector2(v.x, 0.0)
	if not _blocked(nx):
		hero = nx
	var ny := hero + Vector2(0.0, v.y)
	if not _blocked(ny):
		hero = ny


func _spawn_point() -> Vector2:
	for i in 60:
		var tx := randi() % MAP_TILES
		var ty := randi() % MAP_TILES
		var k := _kind(tx, ty)
		if k == ROAD or k == SIDEWALK or k == GRASS:
			var p := Vector2(tx * TILE + 16, ty * TILE + 16)
			if p.distance_to(hero) > 260.0:
				return p
	return Vector2(60 * TILE + 16, 60 * TILE + 16)


func _new_slime() -> Dictionary:
	return {"pos": _spawn_point(), "dir": Vector2.ZERO, "t": randf_range(0.5, 2.0), "hp": 2, "hit": 0.0}


func _update_slime(s: Dictionary, delta: float) -> void:
	s["t"] = float(s["t"]) - delta
	if float(s["t"]) <= 0.0:
		s["t"] = randf_range(0.8, 2.5)
		s["dir"] = Vector2.from_angle(randf() * TAU) if randf() < 0.7 else Vector2.ZERO
	s["hit"] = maxf(0.0, float(s["hit"]) - delta)
	var np: Vector2 = s["pos"] + (s["dir"] as Vector2) * 40.0 * delta
	if _blocked(np):
		s["dir"] = -(s["dir"] as Vector2)
	else:
		s["pos"] = np


func _attack() -> void:
	cooldown = ATTACK_COOLDOWN
	slash_t = 0.2
	for s in slimes:
		var to: Vector2 = (s["pos"] as Vector2) - hero
		if to.length() < 56.0 and to.normalized().dot(face) > 0.2:
			s["hp"] = int(s["hp"]) - 1
			s["hit"] = 0.15
			s["pos"] = (s["pos"] as Vector2) + to.normalized() * 14.0
			if int(s["hp"]) <= 0:
				kills += 1
				s["hp"] = 2
				s["pos"] = _spawn_point()


# ---- drawing ---------------------------------------------------------------

func _draw() -> void:
	var vp := get_viewport_rect().size
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var tl: Vector2 = inv * Vector2.ZERO
	var br: Vector2 = inv * vp
	var x0 := maxi(0, floori(tl.x / TILE) - 1)
	var y0 := maxi(0, floori(tl.y / TILE) - 1)
	var x1 := mini(MAP_TILES - 1, floori(br.x / TILE) + 1)
	var y1 := mini(MAP_TILES - 1, floori(br.y / TILE) + 1)
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			_draw_tile(tx, ty)
	for s in slimes:
		_draw_slime(s)
	_draw_hero()


func _draw_tile(tx: int, ty: int) -> void:
	var k := _kind(tx, ty)
	var r := Rect2(tx * TILE, ty * TILE, TILE, TILE)
	var v := _hash(tx, ty) % 5
	match k:
		ROAD:
			draw_rect(r, Color("#3a3f4b").lightened(0.02 * float(v % 2)))
			if tx % 20 == 1 and ty % 2 == 0 and ty % 20 >= 3:
				draw_rect(Rect2(r.position + Vector2(14, 4), Vector2(4, 16)), Color("#d9c25a"))
			if ty % 20 == 1 and tx % 2 == 0 and tx % 20 >= 3:
				draw_rect(Rect2(r.position + Vector2(4, 14), Vector2(16, 4)), Color("#d9c25a"))
		SIDEWALK:
			draw_rect(r, Color("#7d8290"))
			draw_rect(Rect2(r.position, Vector2(TILE, 2)), Color("#666b78"))
		GRASS:
			draw_rect(r, Color("#3f7d4a").darkened(0.04 * float(v)))
			if v == 0:
				draw_rect(Rect2(r.position + Vector2(10, 12), Vector2(3, 3)), Color("#5a9a5e"))
		TREE:
			draw_rect(r, Color("#3f7d4a").darkened(0.1))
			draw_rect(Rect2(r.position + Vector2(14, 22), Vector2(4, 8)), Color("#5a3b26"))
			draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(26, 22)), Color("#2b5c35"))
			draw_rect(Rect2(r.position + Vector2(7, 6), Vector2(9, 6)), Color("#3f8048"))
		BUILDING:
			var roof: Color = ROOF_COLORS[_hash(floori(tx / 20.0), floori(ty / 20.0)) % ROOF_COLORS.size()]
			draw_rect(r, roof.darkened(0.35))
			draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(28, 28)), roof)
			if v < 2:
				draw_rect(Rect2(r.position + Vector2(12, 12), Vector2(8, 8)), roof.lightened(0.25))
			if _kind(tx, ty + 1) != BUILDING:
				draw_rect(Rect2(r.position + Vector2(0, 26), Vector2(TILE, 6)), Color("#2a2233"))
		WATER:
			var ph := sin(Time.get_ticks_msec() * 0.003 + tx * 0.7 + ty * 0.5)
			draw_rect(r, Color("#2e6fa3"))
			draw_rect(Rect2(r.position + Vector2(6, 10 + ph * 2.0), Vector2(10, 2)), Color("#7fc2e8"))


func _draw_slime(s: Dictionary) -> void:
	var p: Vector2 = s["pos"]
	var body := Color("#6fd96a") if float(s["hit"]) <= 0.0 else Color.WHITE
	draw_rect(Rect2(p + Vector2(-9, -2), Vector2(18, 10)), body.darkened(0.3))
	draw_rect(Rect2(p + Vector2(-7, -7), Vector2(14, 8)), body)
	draw_rect(Rect2(p + Vector2(-5, -5), Vector2(3, 3)), Color("#101018"))
	draw_rect(Rect2(p + Vector2(2, -5), Vector2(3, 3)), Color("#101018"))


func _draw_hero() -> void:
	var bob := -2.0 if (moving and int(walk_t) % 2 == 1) else 0.0
	# shadow
	draw_rect(Rect2(hero + Vector2(-9, -3), Vector2(18, 6)), Color(0, 0, 0, 0.3))
	var flip := face.x < -0.2
	var top := hero + Vector2(-10.0, -24.0 + bob)
	for y in SPRITE.size():
		var row: String = SPRITE[y]
		for x in row.length():
			var sx := 9 - x if flip else x
			var ch := row.substr(sx, 1)
			var col := _sprite_color(ch)
			if col.a > 0.0:
				draw_rect(Rect2(top + Vector2(x * 2, y * 2), Vector2(2, 2)), col)
	if slash_t > 0.0:
		var a := face.angle()
		draw_arc(hero, 42.0, a - 1.1, a + 1.1, 16, Color(1, 1, 0.9, slash_t / 0.2), 5.0)


func _sprite_color(ch: String) -> Color:
	match ch:
		"k": return Color("#1a1a22")
		"h": return Color("#3b2a5a")
		"s": return Color("#f0c39a")
		"e": return Color("#101018")
		"b": return Color("#2f8fd6")
		"p": return Color("#34384a")
		"w": return Color("#1f1a1a")
	return Color(0, 0, 0, 0)
