extends Node2D
## The open world: a tile town built from a seed, a pixel hero with a class,
## slimes to fight, phone touch controls, the pause menu and autosave.

signal to_title

const S := preload("res://scripts/settings.gd")
const LOC := preload("res://scripts/loc.gd")
const CLASSES := preload("res://scripts/classes.gd")
const SAVE := preload("res://scripts/save_system.gd")
const HUD := preload("res://scripts/hud.gd")
const PAUSE := preload("res://scripts/pause_menu.gd")

const TILE := 32
const HERO_SPEED := 170.0
const ATTACK_COOLDOWN := 0.35
const SLIME_COUNT := 14
const AUTOSAVE_EVERY := 60.0
const STICK_RADIUS := 90.0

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

enum { ROAD, SIDEWALK, GRASS, TREE, BUILDING, WATER }
const KIND_COLORS := [Color("#3a3f4b"), Color("#7d8290"), Color("#3f7d4a"), Color("#2b5c35"), Color("#5b4a6e"), Color("#2e6fa3")]
const ROOFS := [Color("#7a4f3a"), Color("#3f5a7a"), Color("#6b3a5e"), Color("#4f6b3a")]

var world_seed := 1
var map_tiles := 240
var class_id := "soldier"
var cls: Dictionary = {}
var slot := 0
var home := Vector2.ZERO
var hero := Vector2.ZERO
var face := Vector2.DOWN
var walk_t := 0.0
var moving := false
var hp := 6
var hp_max := 6
var hurt_t := 0.0
var cooldown := 0.0
var slash_t := 0.0
var kills := 0
var slimes: Array = []
var stick := Vector2.ZERO
var stick_touch := -1
var stick_center := Vector2.ZERO
var btn_touch := -1
var paused := false
var msg := ""
var msg_t := 0.0
var map_tex: ImageTexture
var camera: Camera2D
var hud = null
var pause = null
var _autosave_t := 0.0


## params: new-game choice {seed, size, class}. save: a saved game (wins over params when present).
func setup(params: Dictionary, save: Dictionary, slot_id: int) -> void:
	var src: Dictionary = save if not save.is_empty() else params
	world_seed = int(src.get("seed", 1))
	map_tiles = int(src.get("size", 240))
	class_id = str(src.get("class", "soldier"))
	slot = slot_id
	cls = CLASSES.find(class_id)
	hp_max = int(cls["hp"])
	hp = hp_max

	# Home: a road crossing near the middle of the town.
	var half := floori(map_tiles / 40.0) * 20 + 1
	home = Vector2(half * TILE + 16, half * TILE + 16)
	hero = home
	if not save.is_empty():
		hero = Vector2(float(save.get("hx", home.x)), float(save.get("hy", home.y)))
		hp = clampi(int(save.get("hp", hp_max)), 1, hp_max)
		kills = int(save.get("kills", 0))

	_build_map()
	for i in SLIME_COUNT:
		slimes.append(_new_slime())

	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)
	camera.make_current()
	camera.global_position = hero

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = HUD.new()
	hud.game = self
	hud_layer.add_child(hud)

	var pause_layer := CanvasLayer.new()
	pause_layer.layer = 20
	add_child(pause_layer)
	pause = PAUSE.new()
	pause.game = self
	pause.resume_requested.connect(_close_pause)
	pause.save_requested.connect(_save_game)
	pause.title_requested.connect(_leave)
	pause_layer.add_child(pause)
	pause.visible = false

	_show_msg(LOC.t("hint_move"), 4.0)


func _show_msg(text: String, secs: float) -> void:
	msg = text
	msg_t = secs


# ---- input -------------------------------------------------------------------

func stick_default(vp: Vector2) -> Vector2:
	var x := vp.x - 150.0 if S.left_handed else 150.0
	return Vector2(x, vp.y - 150.0)


func atk_pos(vp: Vector2) -> Vector2:
	var x := 150.0 if S.left_handed else vp.x - 150.0
	return Vector2(x, vp.y - 150.0)


func menu_pos(vp: Vector2) -> Vector2:
	return Vector2(vp.x - 56.0, 56.0)


func _in_stick_zone(p: Vector2, vp: Vector2) -> bool:
	return (p.x < vp.x * 0.5) != S.left_handed


func _input(event: InputEvent) -> void:
	if paused:
		return
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if t.position.distance_to(menu_pos(vp)) <= 44.0:
				_open_pause()
			elif t.position.distance_to(atk_pos(vp)) <= 90.0 and btn_touch < 0:
				btn_touch = t.index
			elif _in_stick_zone(t.position, vp) and stick_touch < 0:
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
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			_open_pause()


func _open_pause() -> void:
	paused = true
	stick_touch = -1
	btn_touch = -1
	stick = Vector2.ZERO
	pause.visible = true
	pause.open()


func _close_pause() -> void:
	paused = false
	pause.visible = false


func _save_game() -> void:
	SAVE.write(slot, {
		"seed": world_seed,
		"size": map_tiles,
		"class": class_id,
		"hx": hero.x,
		"hy": hero.y,
		"hp": hp,
		"kills": kills,
	})
	_show_msg(LOC.t("saved"), 2.0)


func _leave() -> void:
	_save_game()
	to_title.emit()


# ---- loop --------------------------------------------------------------------

func _process(delta: float) -> void:
	if paused:
		return
	var kb := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
			- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
			- float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var dir := (kb if kb.length() > 0.01 else stick).limit_length(1.0)
	cooldown = maxf(0.0, cooldown - delta)
	slash_t = maxf(0.0, slash_t - delta)
	hurt_t = maxf(0.0, hurt_t - delta)
	msg_t = maxf(0.0, msg_t - delta)
	moving = dir.length() > 0.05
	if moving:
		face = dir.normalized()
		walk_t += delta * 10.0
		_move_hero(face * HERO_SPEED * float(cls["speed"]) * dir.length() * delta)
	if (btn_touch >= 0 or Input.is_key_pressed(KEY_SPACE)) and cooldown <= 0.0:
		_attack()
	for s in slimes:
		_update_slime(s, delta)
		if (s["pos"] as Vector2).distance_to(hero) < 18.0 and hurt_t <= 0.0:
			_take_hit()
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_EVERY:
		_autosave_t = 0.0
		SAVE.write(slot, {
			"seed": world_seed, "size": map_tiles, "class": class_id,
			"hx": hero.x, "hy": hero.y, "hp": hp, "kills": kills,
		})
	camera.global_position = hero
	queue_redraw()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	if hp <= 0:
		hp = hp_max
		hero = home
		_show_msg(LOC.t("respawned"), 3.0)


# ---- world -------------------------------------------------------------------

func _hash(a: int, b: int) -> int:
	var h: int = a * 374761393 + b * 668265263 + world_seed * 2147483 + 1442695041
	h = (h ^ (h >> 13)) * 9973
	return (h ^ (h >> 7)) & 0x7fffffff


func _kind(tx: int, ty: int) -> int:
	if tx < 0 or ty < 0 or tx >= map_tiles or ty >= map_tiles:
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


func _build_map() -> void:
	var img := Image.create(map_tiles, map_tiles, false, Image.FORMAT_RGBA8)
	for ty in map_tiles:
		for tx in map_tiles:
			img.set_pixel(tx, ty, KIND_COLORS[_kind(tx, ty)])
	map_tex = ImageTexture.create_from_image(img)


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
		var tx := randi() % map_tiles
		var ty := randi() % map_tiles
		var k := _kind(tx, ty)
		if k == ROAD or k == SIDEWALK or k == GRASS:
			var p := Vector2(tx * TILE + 16, ty * TILE + 16)
			if p.distance_to(hero) > 260.0:
				return p
	return home


func _new_slime() -> Dictionary:
	return {"pos": _spawn_point(), "dir": Vector2.ZERO, "t": randf_range(0.5, 2.0), "hp": 2, "hit": 0.0}


func _update_slime(s: Dictionary, delta: float) -> void:
	s["t"] = float(s["t"]) - delta
	if float(s["t"]) <= 0.0:
		s["t"] = randf_range(0.8, 2.5)
		s["dir"] = Vector2.from_angle(randf() * TAU) if randf() < 0.7 else Vector2.ZERO
	s["hit"] = maxf(0.0, float(s["hit"]) - delta)
	var np: Vector2 = (s["pos"] as Vector2) + (s["dir"] as Vector2) * 40.0 * delta
	if _blocked(np):
		s["dir"] = -(s["dir"] as Vector2)
	else:
		s["pos"] = np


func _attack() -> void:
	cooldown = ATTACK_COOLDOWN
	slash_t = 0.2
	var dmg := int(cls["damage"])
	for s in slimes:
		var to: Vector2 = (s["pos"] as Vector2) - hero
		if to.length() < 56.0 and to.normalized().dot(face) > 0.2:
			s["hp"] = int(s["hp"]) - dmg
			s["hit"] = 0.15
			s["pos"] = (s["pos"] as Vector2) + to.normalized() * 14.0
			if int(s["hp"]) <= 0:
				kills += 1
				s["hp"] = 2
				s["pos"] = _spawn_point()


# ---- drawing -----------------------------------------------------------------

func _draw() -> void:
	var vp := get_viewport_rect().size
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var tl: Vector2 = inv * Vector2.ZERO
	var br: Vector2 = inv * vp
	var x0 := maxi(0, floori(tl.x / TILE) - 1)
	var y0 := maxi(0, floori(tl.y / TILE) - 1)
	var x1 := mini(map_tiles - 1, floori(br.x / TILE) + 1)
	var y1 := mini(map_tiles - 1, floori(br.y / TILE) + 1)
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
			draw_rect(r, KIND_COLORS[ROAD].lightened(0.02 * float(v % 2)))
			if tx % 20 == 1 and ty % 2 == 0 and ty % 20 >= 3:
				draw_rect(Rect2(r.position + Vector2(14, 4), Vector2(4, 16)), Color("#d9c25a"))
			if ty % 20 == 1 and tx % 2 == 0 and tx % 20 >= 3:
				draw_rect(Rect2(r.position + Vector2(4, 14), Vector2(16, 4)), Color("#d9c25a"))
		SIDEWALK:
			draw_rect(r, KIND_COLORS[SIDEWALK])
			draw_rect(Rect2(r.position, Vector2(TILE, 2)), Color("#666b78"))
		GRASS:
			draw_rect(r, KIND_COLORS[GRASS].darkened(0.04 * float(v)))
			if v == 0:
				draw_rect(Rect2(r.position + Vector2(10, 12), Vector2(3, 3)), Color("#5a9a5e"))
		TREE:
			draw_rect(r, KIND_COLORS[GRASS].darkened(0.1))
			draw_rect(Rect2(r.position + Vector2(14, 22), Vector2(4, 8)), Color("#5a3b26"))
			draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(26, 22)), KIND_COLORS[TREE])
			draw_rect(Rect2(r.position + Vector2(7, 6), Vector2(9, 6)), Color("#3f8048"))
		BUILDING:
			var roof: Color = ROOFS[_hash(floori(tx / 20.0), floori(ty / 20.0)) % ROOFS.size()]
			draw_rect(r, roof.darkened(0.35))
			draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(28, 28)), roof)
			if v < 2:
				draw_rect(Rect2(r.position + Vector2(12, 12), Vector2(8, 8)), roof.lightened(0.25))
			if _kind(tx, ty + 1) != BUILDING:
				draw_rect(Rect2(r.position + Vector2(0, 26), Vector2(TILE, 6)), Color("#2a2233"))
		WATER:
			var ph := sin(Time.get_ticks_msec() * 0.003 + tx * 0.7 + ty * 0.5)
			draw_rect(r, KIND_COLORS[WATER])
			draw_rect(Rect2(r.position + Vector2(6, 10 + ph * 2.0), Vector2(10, 2)), Color("#7fc2e8"))


func _draw_slime(s: Dictionary) -> void:
	var p: Vector2 = s["pos"]
	var body := Color("#6fd96a") if float(s["hit"]) <= 0.0 else Color.WHITE
	draw_rect(Rect2(p + Vector2(-9, -2), Vector2(18, 10)), body.darkened(0.3))
	draw_rect(Rect2(p + Vector2(-7, -7), Vector2(14, 8)), body)
	draw_rect(Rect2(p + Vector2(-5, -5), Vector2(3, 3)), Color("#101018"))
	draw_rect(Rect2(p + Vector2(2, -5), Vector2(3, 3)), Color("#101018"))


func _draw_hero() -> void:
	draw_rect(Rect2(hero + Vector2(-9, -3), Vector2(18, 6)), Color(0, 0, 0, 0.3))
	if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0:
		return  # blink while recovering from a hit
	var bob := -2.0 if (moving and int(walk_t) % 2 == 1) else 0.0
	var flip := face.x < -0.2
	var top := hero + Vector2(-10.0, -24.0 + bob)
	for y in SPRITE.size():
		var row: String = SPRITE[y]
		for x in row.length():
			var sx := 9 - x if flip else x
			var col := _sprite_color(row.substr(sx, 1))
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
		"b": return cls_color()
		"p": return Color("#34384a")
		"w": return Color("#1f1a1a")
	return Color(0, 0, 0, 0)


func cls_color() -> Color:
	return Color(str(cls["color"])) if not cls.is_empty() else Color("#2f8fd6")
