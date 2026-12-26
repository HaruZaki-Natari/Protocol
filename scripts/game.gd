extends Node2D
## The open world: a generated town with houses, a pixel hero with a class, a 25-slot bag with a
## quickbar on its bottom row, containers and ground items, slimes, and phone touch controls.
## Roofs fade when the hero walks inside a house.

signal to_title

const S := preload("res://scripts/settings.gd")
const LOC := preload("res://scripts/loc.gd")
const CLASSES := preload("res://scripts/classes.gd")
const ITEMS := preload("res://scripts/items.gd")
const WG := preload("res://scripts/world_gen.gd")
const SAVE := preload("res://scripts/save_system.gd")
const HUD := preload("res://scripts/hud.gd")
const PAUSE := preload("res://scripts/pause_menu.gd")
const SHOPS := preload("res://scripts/shops.gd")
const SHOP_MENU := preload("res://scripts/shop_menu.gd")

const TILE := 32
const HERO_SPEED := 170.0
const SLIME_COUNT := 16
const AUTOSAVE_EVERY := 60.0
const STICK_RADIUS := 90.0
const AIM_RADIUS := 90.0
const AIM_DEADZONE := 0.25
const INV_SIZE := 25
const QUICK_START := 20
const ROOF_FADE_A := 0.12
## Oblique view: the world is drawn squashed vertically, so you see more ground ahead and the walls read as 3D.
const TILT_Y := 0.78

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

var w = null
var world_seed := 1
var map_tiles := 240
var class_id := "soldier"
var cls: Dictionary = {}
var slot := 0
var home := Vector2.ZERO
var hero := Vector2.ZERO
var face := Vector2.DOWN
var walk_t := 0.0
var step_t := 0.0
var moving := false
var hp := 6
var hp_max := 6
var hurt_t := 0.0
var cooldown := 0.0
var slash_t := 0.0
var slash_col := Color.WHITE
var speed_t := 0.0
var held := "fists"
var inv: Array = []
var money := 0
var opened: Dictionary = {}
var picked: Array = []
var dropped: Array = []
var roof_a := PackedFloat32Array()
var inside_b := -1
var slimes: Array = []
var proj: Array = []
var fx: Array = []
var coins: Array = []
var kills := 0
var stick := Vector2.ZERO
var stick_touch := -1
var stick_center := Vector2.ZERO
## Right aim stick: drag to aim, release to fire. Under the deadzone a release cancels (no ammo spent).
var aim_touch := -1
var aim_center := Vector2.ZERO
var aim_vec := Vector2.ZERO
var btn_touch := -1
var paused := false
var msg := ""
var msg_t := 0.0
var map_tex: ImageTexture
var camera: Camera2D
var hud = null
var roof_tex: Texture2D = null
var pause = null
var _autosave_t := 0.0
var shop_ui = null
var wall_hp := {}      # tile index -> remaining HP of a damaged wall tile
var broken_walls := [] # tile indices of breached walls (kept in saves)
var debris := []       # small flying pieces: {pos, vel, t, col}
var shop_open := false


## params: new-game choice {seed, size, class}. save: a saved game (wins over params when present).
func setup(params: Dictionary, save: Dictionary, slot_id: int) -> void:
	var src: Dictionary = save if not save.is_empty() else params
	world_seed = int(src.get("seed", 1))
	map_tiles = int(src.get("size", 240))
	class_id = str(src.get("class", "soldier"))
	slot = slot_id
	cls = CLASSES.find(class_id)
	hp_max = int(cls["hp"])

	w = WG.new()
	w.generate(world_seed, map_tiles)
	_build_map_tex()

	inv = []
	for i in INV_SIZE:
		inv.append(null)
	home = _free_near(map_tiles / 2, map_tiles / 2)
	if save.is_empty():
		hp = hp_max
		for e in cls["start"]:
			add_item(str(e[0]), int(e[1]))
		held = _first_weapon()
		hero = home
	else:
		_restore(save)
		hero = Vector2(float(save.get("hx", home.x)), float(save.get("hy", home.y)))

	roof_a.resize(w.buildings.size())
	roof_a.fill(1.0)
	for i in 16:
		slimes.append(_new_slime())

	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)
	camera.make_current()
	camera.global_position = Vector2(hero.x, hero.y * TILT_Y)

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

	var shop_layer := CanvasLayer.new()
	shop_layer.layer = 19
	add_child(shop_layer)
	shop_ui = SHOP_MENU.new()
	shop_ui.game = self
	shop_ui.closed.connect(_close_shop)
	shop_layer.add_child(shop_ui)

	_show_msg(LOC.t("hint_move"), 4.0)


## Nearest walkable road or sidewalk tile to the given tile, as a pixel position.
func _free_near(tx0: int, ty0: int) -> Vector2:
	for r in range(0, map_tiles):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var x := tx0 + dx
				var y := ty0 + dy
				if x < 1 or y < 1 or x >= map_tiles - 1 or y >= map_tiles - 1:
					continue
				var k: int = w.kind_at(x, y)
				if (k == WG.K_ROAD or k == WG.K_SIDEWALK) and not w.is_solid(x, y) and w.bid_at(x, y) < 0:
					return Vector2(x * TILE + 16, y * TILE + 16)
	return Vector2(tx0 * TILE + 16, ty0 * TILE + 16)


func _restore(save: Dictionary) -> void:
	hp = clampi(int(save.get("hp", hp_max)), 1, hp_max)
	kills = int(save.get("kills", 0))
	money = int(save.get("money", 0))
	held = str(save.get("held", "fists"))
	var saved_inv: Array = save.get("inv", [])
	for i in mini(saved_inv.size(), INV_SIZE):
		var e = saved_inv[i]
		if e is Dictionary:
			inv[i] = {"id": str(e["id"]), "n": int(e["n"])}
	for o in save.get("opened", []):
		opened[int(o)] = true
	for p in save.get("picked", []):
		picked.append(int(p))
		w.items.erase(int(p))
	for bw in save.get("broken", []):
		var bi := int(bw)
		broken_walls.append(bi)
		w.kinds[bi] = WG.K_RUBBLE
	for e in save.get("walls", []):
		wall_hp[int(e[0])] = int(e[1])
	for d in save.get("dropped", []):
		w.items[int(d[0])] = str(d[1])
		dropped.append([int(d[0]), str(d[1])])


func _first_weapon() -> String:
	for s in inv:
		if s != null and ITEMS.is_weapon(str(s["id"])):
			return str(s["id"])
	return "fists"


func _show_msg(text: String, secs: float) -> void:
	msg = text
	msg_t = secs


# ---- bag ---------------------------------------------------------------------

func count_item(id: String) -> int:
	var total := 0
	for s in inv:
		if s != null and str(s["id"]) == id:
			total += int(s["n"])
	return total


func add_item(id: String, amount := 1) -> bool:
	for _i in amount:
		if not _add_one(id):
			return false
	return true


func _add_one(id: String) -> bool:
	var cap := ITEMS.stack_max(id)
	for i in inv.size():
		var s = inv[i]
		if s != null and str(s["id"]) == id and int(s["n"]) < cap:
			s["n"] = int(s["n"]) + 1
			return true
	for i in inv.size():
		if inv[i] == null:
			inv[i] = {"id": id, "n": 1}
			return true
	return false


func remove_item(id: String, amount := 1) -> void:
	var left := amount
	for i in inv.size():
		if left <= 0:
			break
		var s = inv[i]
		if s != null and str(s["id"]) == id:
			var take := mini(left, int(s["n"]))
			s["n"] = int(s["n"]) - take
			left -= take
			if int(s["n"]) <= 0:
				inv[i] = null


## Use a bag slot: equip a weapon, eat food, or drink a buff.
func bag_use(i: int) -> void:
	if i < 0 or i >= inv.size() or inv[i] == null:
		return
	var id := str(inv[i]["id"])
	var kind := ITEMS.kind_of(id)
	if ITEMS.is_weapon(id):
		held = id
		_show_msg("%s: %s" % [LOC.t("equipped"), ITEMS.name_of(id)], 1.5)
	elif kind == "food":
		hp = mini(hp_max, hp + int(ITEMS.get_item(id)["heal"]))
		remove_item(id, 1)
		_show_msg(LOC.t("fed"), 1.5)
	elif kind == "buff":
		speed_t = float(ITEMS.get_item(id)["secs"])
		remove_item(id, 1)
		_show_msg(LOC.t("buff"), 1.5)
	else:
		_show_msg(LOC.t("need_gun"), 1.2)


## Drop one unit of a bag slot on the hero's tile.
func bag_drop(i: int) -> void:
	if i < 0 or i >= inv.size() or inv[i] == null:
		return
	var idx := _hero_idx()
	if w.items.has(idx):
		_show_msg(LOC.t("no_room"), 1.2)
		return
	var id := str(inv[i]["id"])
	var left := int(inv[i]["n"]) - 1
	if left > 0:
		inv[i]["n"] = left
	else:
		inv[i] = null
	w.items[idx] = id
	dropped.append([idx, id])
	if held == id and count_item(id) == 0:
		held = "fists"
	_show_msg(LOC.t("dropped"), 1.2)


# ---- interaction -------------------------------------------------------------

func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func _hero_idx() -> int:
	var t := tile_of(hero)
	return t.y * map_tiles + t.x


## Closest interactable within one tile: ground items first, then containers, ATM and beds.
func near_target() -> Dictionary:
	var t := tile_of(hero)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var x := t.x + dx
			var y := t.y + dy
			if x < 0 or y < 0 or x >= map_tiles or y >= map_tiles:
				continue
			var i := y * map_tiles + x
			if w.items.has(i):
				return {"kind": "item", "idx": i, "x": x, "y": y}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var x := t.x + dx
			var y := t.y + dy
			if x < 0 or y < 0 or x >= map_tiles or y >= map_tiles:
				continue
			var d: int = w.decor_at(x, y)
			var kind := ""
			var b: int = w.bid_at(x, y)
			if d == WG.D_COUNTER and b >= 0 and int(w.buildings[b]["shop"]) >= 0:
				return {"kind": "shop", "idx": y * map_tiles + x, "x": x, "y": y, "shop": int(w.buildings[b]["shop"])}
			if d == WG.D_FRIDGE:
				kind = "fridge"
			elif d == WG.D_SHELF:
				kind = "shelf"
			elif d == WG.D_CRATE:
				kind = "crate"
			elif d == WG.D_ATM:
				kind = "atm"
			elif d == WG.D_BED:
				kind = "bed"
			if kind != "":
				return {"kind": kind, "idx": y * map_tiles + x, "x": x, "y": y}
	return {}


func act_label() -> String:
	var t := near_target()
	if t.is_empty():
		return ""
	var kind := str(t["kind"])
	if kind == "item":
		return "%s %s" % [LOC.t("act_pick"), ITEMS.name_of(str(w.items[int(t["idx"])]))]
	if kind == "atm":
		return LOC.t("act_atm")
	if kind == "shop":
		return LOC.t("act_shop")
	if kind == "bed":
		return LOC.t("act_sleep")
	return LOC.t("act_open")


func act() -> void:
	var t := near_target()
	if t.is_empty():
		_show_msg(LOC.t("nothing"), 1.2)
		return
	var idx := int(t["idx"])
	var kind := str(t["kind"])
	if kind == "item":
		var id := str(w.items[idx])
		if add_item(id, 1):
			w.items.erase(idx)
			var was_dropped := false
			for j in dropped.size():
				if int(dropped[j][0]) == idx:
					dropped.remove_at(j)
					was_dropped = true
					break
			if not was_dropped:
				picked.append(idx)
			_show_msg("%s: %s" % [LOC.t("picked"), ITEMS.name_of(id)], 1.5)
		else:
			_show_msg(LOC.t("bag_full"), 1.5)
	elif kind == "shop":
		_open_shop(int(t["shop"]))
	elif kind == "bed":
		hp = hp_max
		_save_game()
		_show_msg(LOC.t("slept"), 2.0)
	elif kind == "atm":
		if opened.has(idx):
			_show_msg(LOC.t("empty_box"), 1.2)
			return
		opened[idx] = true
		var amount: int = 40 + int(w.hash2(idx, 3)) % 80
		money += amount
		_show_msg("+$%d" % amount, 1.5)
	else:
		if opened.has(idx):
			_show_msg(LOC.t("empty_box"), 1.2)
			return
		opened[idx] = true
		var pool: Array = ITEMS.FRIDGE_LOOT if kind == "fridge" else ITEMS.SHELF_LOOT
		var count: int = 1 + int(w.hash2(idx, 5)) % 2
		var names: Array = []
		for c in count:
			var pick := str(pool[w.hash2(idx + c, 7) % pool.size()])
			if add_item(pick, 1):
				names.append(ITEMS.name_of(pick))
		if names.is_empty():
			_show_msg(LOC.t("bag_full"), 1.5)
		else:
			_show_msg("%s: %s" % [LOC.t("found"), ", ".join(names)], 2.0)


# ---- input -------------------------------------------------------------------

func stick_default(vp: Vector2) -> Vector2:
	var x := vp.x - 150.0 if S.left_handed else 150.0
	return Vector2(x, vp.y - 150.0)


func atk_pos(vp: Vector2) -> Vector2:
	var x := 150.0 if S.left_handed else vp.x - 150.0
	return Vector2(x, vp.y - 150.0)


func act_pos(vp: Vector2) -> Vector2:
	return atk_pos(vp) + Vector2(0, -170)


func bag_pos(vp: Vector2) -> Vector2:
	return Vector2(vp.x - 136.0, 56.0)


func menu_pos(vp: Vector2) -> Vector2:
	return Vector2(vp.x - 56.0, 56.0)


func qb_pos(i: int, vp: Vector2) -> Vector2:
	return Vector2(vp.x * 0.5 + (i - 2) * 84.0, vp.y - 50.0)


func _in_stick_zone(p: Vector2, vp: Vector2) -> bool:
	return (p.x < vp.x * 0.5) != S.left_handed


func _input(event: InputEvent) -> void:
	if paused:
		return
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			# Touches on a HUD button belong to that button, never to a stick.
			if hud != null and hud.hit(t.position):
				return
			if _in_stick_zone(t.position, vp):
				if stick_touch < 0:
					stick_touch = t.index
					stick_center = t.position
					stick = Vector2.ZERO
			elif aim_touch < 0 and not shop_open and not paused:
				aim_touch = t.index
				aim_center = t.position
				aim_vec = Vector2.ZERO
		else:
			if t.index == stick_touch:
				stick_touch = -1
				stick = Vector2.ZERO
			if t.index == aim_touch:
				_release_aim()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == stick_touch:
			stick = ((d.position - stick_center) / STICK_RADIUS).limit_length(1.0)
		if d.index == aim_touch:
			aim_vec = ((d.position - aim_center) / AIM_RADIUS).limit_length(1.0)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			_open_pause(0)
		elif k.keycode == KEY_E:
			act()
		elif k.keycode >= KEY_1 and k.keycode <= KEY_5:
			bag_use(QUICK_START + (k.keycode - KEY_1))


func _open_shop(shop: int) -> void:
	shop_open = true
	paused = true
	stick_touch = -1
	btn_touch = -1
	_cancel_aim()
	stick = Vector2.ZERO
	shop_ui.open(shop)


func _close_shop() -> void:
	shop_open = false
	paused = false
	shop_ui.visible = false


## Buy one unit of an item from the open shop. Money is taken only when the bag has room.
func shop_buy(id: String, price: int) -> void:
	if money < price:
		_show_msg(LOC.t("no_money"), 1.5)
		return
	if not add_item(id, 1):
		_show_msg(LOC.t("bag_full"), 1.5)
		return
	money -= price
	_show_msg("%s: %s" % [LOC.t("bought"), ITEMS.name_of(id)], 1.5)


func _open_pause(tab: int) -> void:
	paused = true
	stick_touch = -1
	btn_touch = -1
	_cancel_aim()
	stick = Vector2.ZERO
	pause.open(tab)


func _close_pause() -> void:
	paused = false
	pause.visible = false


func _snapshot() -> Dictionary:
	return {
		"seed": world_seed, "size": map_tiles, "class": class_id,
		"hx": hero.x, "hy": hero.y, "hp": hp, "kills": kills, "money": money,
		"held": held, "inv": inv.duplicate(true),
		"opened": opened.keys(), "picked": picked, "dropped": dropped,
		"broken": broken_walls,
		"walls": wall_hp.keys().map(func(k: int) -> Array: return [k, wall_hp[k]]),
	}


func _save_game() -> void:
	SAVE.write(maxi(slot, 0), _snapshot())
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
	speed_t = maxf(0.0, speed_t - delta)
	msg_t = maxf(0.0, msg_t - delta)
	moving = dir.length() > 0.05
	if moving:
		face = dir.normalized()
		walk_t += delta * 10.0
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.28
			_fx(hero + Vector2(0, 5), Color(0.85, 0.82, 0.75, 0.55), 2.0, 0.45)
		var mul := 1.4 if speed_t > 0.0 else 1.0
		_move_hero(face * HERO_SPEED * float(cls["speed"]) * mul * dir.length() * delta)
	if (btn_touch >= 0 or Input.is_key_pressed(KEY_SPACE)) and cooldown <= 0.0:
		attack()
	for s in slimes:
		_update_slime(s, delta)
		if (s["pos"] as Vector2).distance_to(hero) < 18.0 and hurt_t <= 0.0:
			_take_hit()
	_update_projectiles(delta)
	_update_fx(delta)
	_update_debris(delta)
	_update_coins()
	_update_roofs(delta)
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_EVERY:
		_autosave_t = 0.0
		SAVE.write(maxi(slot, 0), _snapshot())
	camera.global_position = Vector2(hero.x, hero.y * TILT_Y)
	queue_redraw()


func _update_roofs(delta: float) -> void:
	var t := tile_of(hero)
	inside_b = w.bid_at(t.x, t.y)
	for b in roof_a.size():
		var target := 1.0
		if b == inside_b:
			target = ROOF_FADE_A
		elif _near_building(b, t, 2):
			target = 0.45
		roof_a[b] = move_toward(roof_a[b], target, delta * 3.0)


## True when the tile t is within `margin` tiles of building b's footprint.
func _near_building(b: int, t: Vector2i, margin: int) -> bool:
	var bd: Dictionary = w.buildings[b]
	var x0: int = bd["x"]
	var y0: int = bd["y"]
	var x1: int = x0 + int(bd["w"]) - 1
	var y1: int = y0 + int(bd["h"]) - 1
	var dx: int = maxi(maxi(x0 - t.x, t.x - x1), 0)
	var dy: int = maxi(maxi(y0 - t.y, t.y - y1), 0)
	return dx <= margin and dy <= margin


func _update_coins() -> void:
	var i := coins.size() - 1
	while i >= 0:
		if (coins[i] as Vector2).distance_to(hero) < 18.0:
			money += 5
			_fx(coins[i], Color("#ffd23f"), 3.0, 0.3)
			coins.remove_at(i)
		i -= 1


func _update_fx(delta: float) -> void:
	var i := fx.size() - 1
	while i >= 0:
		fx[i]["t"] = float(fx[i]["t"]) - delta
		if float(fx[i]["t"]) <= 0.0:
			fx.remove_at(i)
		i -= 1


func _fx(pos: Vector2, col: Color, r: float, secs: float) -> void:
	fx.append({"pos": pos, "col": col, "r": r, "t": secs, "max": secs})


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	if hp <= 0:
		hp = hp_max
		hero = home
		_show_msg(LOC.t("respawned"), 3.0)


# ---- combat ------------------------------------------------------------------

## Let go of the aim stick: fire along the aim if it passed the deadzone, otherwise cancel for free.
func _release_aim() -> void:
	var v := aim_vec
	aim_touch = -1
	aim_vec = Vector2.ZERO
	if v.length() < AIM_DEADZONE:
		return
	face = v.normalized()
	if cooldown <= 0.0:
		attack()


func _cancel_aim() -> void:
	aim_touch = -1
	aim_vec = Vector2.ZERO


## Aim guide from the player: a dotted line for guns, a short arc for melee. Dim while under the deadzone.
func _draw_aim() -> void:
	if aim_touch < 0 or aim_vec.length() < 0.02:
		return
	var hc := Vector2(hero.x, hero.y * TILT_Y)
	var v := aim_vec.normalized()
	var dir := Vector2(v.x, v.y * TILT_Y).normalized()
	var wd: Dictionary = ITEMS.get_item(held)
	var kind := "melee"
	var reach := 56.0
	if not wd.is_empty():
		kind = str(wd["kind"])
		reach = maxf(float(wd.get("range", 0.0)), 40.0)
	var ok := aim_vec.length() >= AIM_DEADZONE
	var col := Color(1, 1, 1, 0.9) if ok else Color(1, 1, 1, 0.22)
	if kind == "gun":
		var length := 240.0
		for i in range(1, 13):
			draw_circle(hc + dir * length * float(i) / 12.0, 2.2, col)
		draw_circle(hc + dir * length, 5.0, col)
	else:
		var a := dir.angle()
		draw_arc(hc, reach, a - 0.7, a + 0.7, 16, col, 4.0)


func attack() -> void:
	var wd: Dictionary = ITEMS.get_item(held)
	if wd.is_empty():
		wd = ITEMS.get_item("fists")
	var dmg := int(wd["dmg"]) * int(cls["damage"])
	if str(wd["kind"]) == "gun":
		cooldown = float(wd["cd"])
		if count_item("bullet") <= 0:
			_show_msg(LOC.t("no_bullets"), 1.0)
			return
		remove_item("bullet", 1)
		var muzzle := hero + face * 14.0
		proj.append({"pos": muzzle, "vel": face * 460.0, "life": 0.7, "dmg": dmg})
		_fx(muzzle, Color("#ffe27a"), 3.0, 0.12)
		return
	cooldown = float(wd["cd"])
	slash_t = 0.2
	slash_col = Color("#ffffff")
	var reach := float(wd["range"])
	_hit_wall(hero + face * 22.0, dmg)
	for s in slimes:
		var to: Vector2 = (s["pos"] as Vector2) - hero
		if to.length() < reach + 8.0 and to.normalized().dot(face) > 0.2:
			_hit_slime(s, dmg)


func _update_projectiles(delta: float) -> void:
	var i := proj.size() - 1
	while i >= 0:
		var p: Dictionary = proj[i]
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["life"] = float(p["life"]) - delta
		var pos: Vector2 = p["pos"]
		var t := tile_of(pos)
		var dead: bool = float(p["life"]) <= 0.0 or bool(w.is_solid(t.x, t.y))
		if dead and _wall_at(t) >= 0:
			_hit_wall(pos, int(p["dmg"]))
		if not dead:
			for s in slimes:
				if (s["pos"] as Vector2).distance_to(pos) < 12.0:
					_hit_slime(s, int(p["dmg"]))
					dead = true
					break
		if dead:
			proj.remove_at(i)
		i -= 1


func _hit_slime(s: Dictionary, dmg: int) -> void:
	s["hp"] = int(s["hp"]) - dmg
	s["hit"] = 0.15
	var away := ((s["pos"] as Vector2) - hero).normalized()
	s["pos"] = (s["pos"] as Vector2) + away * 12.0
	_fx(s["pos"], Color("#ffffff"), 2.5, 0.2)
	if int(s["hp"]) <= 0:
		kills += 1
		if w.hash2(kills, 9) % 2 == 0:
			coins.append(s["pos"])
		s["hp"] = 2
		s["pos"] = _spawn_point()


# ---- destruction -------------------------------------------------------------

func _wall_at(t: Vector2i) -> int:
	if t.x < 0 or t.y < 0 or t.x >= map_tiles or t.y >= map_tiles:
		return -1
	var i := t.y * map_tiles + t.x
	if w.kinds[i] != WG.K_WALL or w.bid[i] < 0:
		return -1
	return i


## Damage the house wall at point p. Only the struck tile breaks: a one-tile hole you can walk through.
func _hit_wall(p: Vector2, dmg: int) -> void:
	var t := tile_of(p)
	var i := _wall_at(t)
	if i < 0:
		return
	var hp: int = int(wall_hp.get(i, WG.BRICK_HP)) - dmg
	var c := Vector2(t.x * TILE + 16, t.y * TILE + 16)
	if hp <= 0:
		wall_hp.erase(i)
		w.kinds[i] = WG.K_RUBBLE
		broken_walls.append(i)
		_burst(c, Color("#c8b89a"), 14)
		_burst(c, Color("#5b5560"), 8)
		_show_msg(LOC.t("wall_broke"), 1.2)
	else:
		wall_hp[i] = hp
		_burst(c, Color("#e8dcc4"), 4)
		_fx(c, Color(1, 1, 1, 0.9), 3.0, 0.1)


func _burst(p: Vector2, col: Color, n: int) -> void:
	for _k in n:
		var ang := randf() * TAU
		var sp := randf_range(40.0, 150.0)
		debris.append({"pos": p, "vel": Vector2.from_angle(ang) * sp, "t": randf_range(0.35, 0.7), "col": col})


func _update_debris(delta: float) -> void:
	var i := debris.size() - 1
	while i >= 0:
		var d: Dictionary = debris[i]
		d["t"] = float(d["t"]) - delta
		if float(d["t"]) <= 0.0:
			debris.remove_at(i)
		else:
			d["vel"] = (d["vel"] as Vector2) * (1.0 - minf(1.0, delta * 5.0))
			d["pos"] = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
		i -= 1


# ---- movement and slimes -----------------------------------------------------

func _solid_at(p: Vector2) -> bool:
	var t := tile_of(p)
	return w.is_solid(t.x, t.y)


func _blocked(p: Vector2) -> bool:
	for o in [Vector2(-6, 0), Vector2(6, 0), Vector2(-6, 8), Vector2(6, 8)]:
		if _solid_at(p + o):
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
	for i in 80:
		var tx := randi() % map_tiles
		var ty := randi() % map_tiles
		var k: int = w.kind_at(tx, ty)
		if (k == WG.K_ROAD or k == WG.K_SIDEWALK or k == WG.K_GRASS) and not w.is_solid(tx, ty) and w.bid_at(tx, ty) < 0:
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


# ---- drawing -----------------------------------------------------------------

func _build_map_tex() -> void:
	var img := Image.create(map_tiles, map_tiles, false, Image.FORMAT_RGBA8)
	for ty in map_tiles:
		for tx in map_tiles:
			var i := ty * map_tiles + tx
			var col: Color = WG.KIND_COLORS[w.kinds[i]]
			var b: int = w.bid[i]
			if b >= 0:
				col = w.buildings[b]["roof"]
			img.set_pixel(tx, ty, col)
	map_tex = ImageTexture.create_from_image(img)


func _draw() -> void:
	if w == null:
		return
	var vp := get_viewport_rect().size
	var inv_t := get_viewport().get_canvas_transform().affine_inverse()
	var tl: Vector2 = inv_t * Vector2.ZERO
	var br: Vector2 = inv_t * vp
	# Canvas y is squashed by TILT_Y, so convert back to world y for the tile range.
	tl.y = tl.y / TILT_Y
	br.y = br.y / TILT_Y
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, TILT_Y))
	var x0 := maxi(0, floori(tl.x / TILE) - 1)
	var y0 := maxi(0, floori(tl.y / TILE) - 1)
	var x1 := mini(map_tiles - 1, floori(br.x / TILE) + 1)
	var y1 := mini(map_tiles - 1, floori(br.y / TILE) + 1)
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			_draw_tile(tx, ty)
	for c in coins:
		draw_circle(c, 5.0, Color("#ffd23f"))
		draw_circle(c, 2.0, Color("#fff3b0"))
	for s in slimes:
		_draw_slime(s)
	for p in proj:
		var pos: Vector2 = p["pos"]
		draw_line(pos - (p["vel"] as Vector2).normalized() * 8.0, pos, Color("#ffe27a"), 2.0)
	for f in fx:
		var a := float(f["t"]) / float(f["max"])
		var col: Color = f["col"]
		col.a *= a
		draw_circle(f["pos"], float(f["r"]) + (1.0 - a) * 3.0, col)
	for d in debris:
		var dc: Color = d["col"]
		dc.a = clampf(float(d["t"]) / 0.5, 0.0, 1.0)
		draw_rect(Rect2((d["pos"] as Vector2) - Vector2(2, 2), Vector2(4, 4)), dc)
	# Roof slabs: one shape per building covering everything except the front wall row, so doors show.
	for b in w.buildings.size():
		var bd: Dictionary = w.buildings[b]
		var rx := float(int(bd["x"]) * TILE)
		var ry := float(int(bd["y"]) * TILE)
		var rw := float(int(bd["w"]) * TILE)
		var rh := float((int(bd["h"]) - 1) * TILE)
		if rx > br.x + TILE or rx + rw < tl.x - TILE or ry > br.y + TILE or ry + rh < tl.y - TILE:
			continue
		var a: float = roof_a[b]
		if a <= 0.02:
			continue
		var rc: Color = bd["roof"]
		if roof_tex == null:
			roof_tex = load("res://art/tiles/roof.png") as Texture2D
		# Textured shingle slab, tinted to this building's roof colour. Source size follows the slab size.
		var tint := Color(minf(rc.r * 1.6, 1.0), minf(rc.g * 1.6, 1.0), minf(rc.b * 1.6, 1.0), a)
		if roof_tex != null:
			var src := Rect2(0, 0, minf(float(int(bd["w"])) * 96.0, 1536.0), minf(float(int(bd["h"]) - 1) * 96.0, 1536.0))
			draw_texture_rect_region(roof_tex, Rect2(rx, ry, rw, rh), src, tint)
		else:
			draw_rect(Rect2(rx, ry, rw, rh), Color(rc.r, rc.g, rc.b, a))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hero()
	_draw_aim()


func _draw_tile(tx: int, ty: int) -> void:
	var i := ty * map_tiles + tx
	var k: int = w.kinds[i]
	var r := Rect2(tx * TILE, ty * TILE, TILE, TILE)
	var v: int = w.hash2(tx, ty) % 5
	var base: Color = WG.KIND_COLORS[k]
	draw_rect(r, base)
	if k == WG.K_ROAD:
		if tx % 20 == 1 and ty % 2 == 0 and ty % 20 >= 3:
			_rr(r.position, 14, 4, 4, 16, Color("#d9c25a"))
		if ty % 20 == 1 and tx % 2 == 0 and tx % 20 >= 3:
			_rr(r.position, 4, 14, 16, 4, Color("#d9c25a"))
	elif k == WG.K_GRASS:
		if v == 0:
			_rr(r.position, 10, 12, 3, 3, Color("#5a9a5e"))
	elif k == WG.K_SIDEWALK:
		_rr(r.position, 0, 0, TILE, 2, Color("#666b78"))
	elif k == WG.K_TREE:
		_rr(r.position, 14, 22, 4, 8, Color("#5a3b26"))
		_rr(r.position, 3, 3, 26, 22, WG.KIND_COLORS[WG.K_TREE])
		_rr(r.position, 7, 6, 9, 6, Color("#3f8048"))
	elif k == WG.K_WATER:
		var ph := sin(Time.get_ticks_msec() * 0.003 + tx * 0.7 + ty * 0.5)
		_rr(r.position, 6, 10 + ph * 2.0, 10, 2, Color("#7fc2e8"))
	elif k == WG.K_WALL:
		if w.kind_at(tx, ty + 1) != WG.K_WALL:
			# Front facade: brick face with a darker bottom edge, so the door and wall read clearly.
			_rr(r.position, 0, 0, TILE, TILE - 12, Color("#9a5a46"))
			_rr(r.position, 0, TILE - 12, TILE, 12, Color("#6e3a2e"))
		else:
			_rr(r.position, 2, 2, 28, 28, base.lightened(0.08))
		if wall_hp.has(i):
			var frac := float(wall_hp[i]) / float(WG.BRICK_HP)
			var crack := Color(0.05, 0.04, 0.06, 0.85)
			draw_line(r.position + Vector2(6, 8), r.position + Vector2(16, 16), crack, 2.0)
			if frac < 0.5:
				draw_line(r.position + Vector2(16, 16), r.position + Vector2(24, 10), crack, 2.0)
				draw_line(r.position + Vector2(16, 16), r.position + Vector2(12, 26), crack, 2.0)
	elif k == WG.K_RUBBLE:
		_rr(r.position, 0, 0, TILE, TILE, base)
		_rr(r.position, 5, 7, 6, 5, Color("#8a8390"))
		_rr(r.position, 18, 16, 8, 6, Color("#7a7480"))
		_rr(r.position, 11, 22, 5, 4, Color("#9a94a0"))
	elif k == WG.K_DOOR:
		_rr(r.position, 4, 4, 24, 24, Color("#b98b5e"))
	elif k >= WG.K_FLOOR_LIVING and k <= WG.K_FLOOR_BATH:
		_rr(r.position, 0, 0, TILE, 1, base.darkened(0.2))
		if k == WG.K_FLOOR_BATH:
			_rr(r.position, 0, 0, 1, TILE, base.darkened(0.2))

	var d: int = w.decor_at(tx, ty)
	if d != WG.D_NONE:
		_draw_decor(d, r)
	var it := str(w.items.get(i, ""))
	if it != "":
		_draw_item(it, r)



func _rr(p: Vector2, x: float, y: float, rw: float, rh: float, col: Color) -> void:
	draw_rect(Rect2(p.x + x, p.y + y, rw, rh), col)


func _draw_item(id: String, r: Rect2) -> void:
	var col := Color(str(ITEMS.get_item(id).get("color", "#ffffff")))
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006 + r.position.x)
	draw_circle(r.position + Vector2(16, 16), 12.0, Color(1, 1, 1, 0.15 * pulse))
	_rr(r.position, 9, 9, 14, 14, Color(0.05, 0.04, 0.08, 0.9))
	_rr(r.position, 11, 11, 10, 10, col)


func _draw_decor(d: int, r: Rect2) -> void:
	var p := r.position
	if d == WG.D_TABLE:
		_rr(p, 4, 8, 24, 14, Color("#8a5a3c"))
		_rr(p, 6, 22, 3, 6, Color("#5a3b26"))
		_rr(p, 23, 22, 3, 6, Color("#5a3b26"))
	elif d == WG.D_CHAIR:
		_rr(p, 10, 6, 12, 5, Color("#6a4226"))
		_rr(p, 10, 12, 12, 12, Color("#7a4f2e"))
	elif d == WG.D_BED:
		_rr(p, 3, 3, 26, 26, Color("#2f2a3d"))
		_rr(p, 5, 5, 22, 10, Color("#f1ecf7"))
		_rr(p, 5, 15, 22, 12, Color("#5b7cc4"))
	elif d == WG.D_SHELF:
		_rr(p, 4, 3, 24, 26, Color("#6e4b2e"))
		_rr(p, 5, 11, 22, 2, Color("#4c321d"))
		_rr(p, 5, 20, 22, 2, Color("#4c321d"))
		_rr(p, 7, 5, 3, 5, Color("#e04f5f"))
		_rr(p, 11, 5, 3, 5, Color("#4f8dff"))
		_rr(p, 18, 13, 3, 6, Color("#f2c94c"))
	elif d == WG.D_COUNTER:
		_rr(p, 0, 6, 32, 22, Color("#8f8779"))
		_rr(p, 0, 4, 32, 4, Color("#cfc7b8"))
	elif d == WG.D_FRIDGE:
		_rr(p, 6, 2, 20, 28, Color("#dfe6ee"))
		_rr(p, 6, 14, 20, 1, Color("#9aa6b2"))
		_rr(p, 22, 6, 2, 5, Color("#7d8a96"))
	elif d == WG.D_BATHTUB:
		_rr(p, 2, 6, 28, 20, Color("#f2f7fa"))
		_rr(p, 5, 9, 22, 14, Color("#8fd3e0"))
	elif d == WG.D_TV:
		_rr(p, 4, 8, 24, 16, Color("#1d1d24"))
		_rr(p, 7, 11, 18, 10, Color("#5ad0ff"))
	elif d == WG.D_PLANT:
		_rr(p, 11, 18, 10, 10, Color("#8a4f2e"))
		draw_circle(p + Vector2(16, 13), 9.0, Color("#3f8048"))
		draw_circle(p + Vector2(12, 10), 3.0, Color("#5fb36a"))
	elif d == WG.D_LAMP:
		_rr(p, 15, 6, 3, 24, Color("#4a4a55"))
		_rr(p, 11, 2, 11, 6, Color("#ffe08a"))
	elif d == WG.D_BENCH:
		_rr(p, 2, 14, 28, 5, Color("#9a6a42"))
		_rr(p, 4, 19, 3, 8, Color("#4a4a55"))
		_rr(p, 25, 19, 3, 8, Color("#4a4a55"))
	elif d == WG.D_BIN:
		_rr(p, 9, 8, 14, 20, Color("#3b4a3a"))
		_rr(p, 8, 6, 16, 3, Color("#56695a"))
	elif d == WG.D_BUSH:
		draw_circle(p + Vector2(16, 17), 13.0, Color("#2f6b3a"))
		draw_circle(p + Vector2(11, 13), 4.0, Color("#4b8f52"))
	elif d == WG.D_ATM:
		_rr(p, 5, 2, 22, 28, Color("#1f3a5f"))
		_rr(p, 9, 7, 14, 8, Color("#7fe0ff"))
		_rr(p, 11, 19, 10, 3, Color("#0c1a2c"))
	elif d == WG.D_CRATE:
		_rr(p, 4, 6, 24, 22, Color("#9c7a4a"))
		_rr(p, 4, 15, 24, 2, Color("#6e5532"))
		_rr(p, 15, 6, 2, 22, Color("#6e5532"))
	elif d == WG.D_SIGN:
		_rr(p, 14, 12, 4, 18, Color("#4a3a2a"))
		_rr(p, 3, 4, 26, 12, Color("#ffd23f"))
		_rr(p, 6, 7, 20, 2, Color("#3a2a10"))
	elif d == WG.D_SOFA:
		_rr(p, 2, 8, 28, 18, Color("#7a3b5e"))
		_rr(p, 2, 6, 28, 6, Color("#94496f"))


func _draw_slime(s: Dictionary) -> void:
	var p: Vector2 = s["pos"]
	var body := Color("#6fd96a") if float(s["hit"]) <= 0.0 else Color.WHITE
	draw_rect(Rect2(p + Vector2(-9, -2), Vector2(18, 10)), body.darkened(0.3))
	draw_rect(Rect2(p + Vector2(-7, -7), Vector2(14, 8)), body)
	draw_rect(Rect2(p + Vector2(-5, -5), Vector2(3, 3)), Color("#101018"))
	draw_rect(Rect2(p + Vector2(2, -5), Vector2(3, 3)), Color("#101018"))


func _draw_hero() -> void:
	var hc := Vector2(hero.x, hero.y * TILT_Y)
	draw_rect(Rect2(hc + Vector2(-9, -3), Vector2(18, 6)), Color(0, 0, 0, 0.3))
	if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0:
		return
	var bob := -2.0 if (moving and int(walk_t) % 2 == 1) else 0.0
	var flip := face.x < -0.2
	var top := hc + Vector2(-10.0, -24.0 + bob)

	# Same sprite as before: every row, bobbing up while walking (no limb animation).
	for y in SPRITE.size():
		var row: String = SPRITE[y]
		for x in row.length():
			_cell(top, x, y, row.substr(x, 1), flip)

	if slash_t > 0.0:
		var a := face.angle()
		var reach := 44.0
		draw_arc(hc, reach, a - 1.1, a + 1.1, 16, Color(slash_col.r, slash_col.g, slash_col.b, slash_t / 0.2), 5.0)


## One sprite pixel (2x2 screen px). Mirrors the x position when the hero faces left.
func _cell(top: Vector2, x: int, y: int, ch: String, flip: bool) -> void:
	var cx := 9 - x if flip else x
	var col := _sprite_color(ch)
	if col.a > 0.0:
		draw_rect(Rect2(top + Vector2(cx * 2, y * 2), Vector2(2, 2)), col)


func _sprite_color(ch: String) -> Color:
	match ch:
		"k": return Color("#1a1a22")
		"h": return Color("#3b2a5a")
		"s": return Color("#f0c39a")
		"e": return Color("#101018")
		"b": return Color(str(cls.get("color", "#2f8fd6")))
		"p": return Color("#34384a")
		"w": return Color("#1f1a1a")
	return Color(0, 0, 0, 0)
