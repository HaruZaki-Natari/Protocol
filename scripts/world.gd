extends Node3D

## Open world: an endless city made of chunks. Roads run in a grid, blocks have sidewalks,
## parks and buildings. Chunks are generated from a seed as the player walks, and far ones are freed.

const CELL := 2.0
const CHUNK := 12          # cells per chunk side
const BLOCK := 8           # road grid period (cells)
const LOAD_R := 2          # chunks loaded around the player
const KEEP_R := 3          # chunks farther than this are freed
const WORLD_SEED := 1337
const K_ROAD := 0
const K_SIDEWALK := 1
const K_PARK := 2
const K_BUILDING := 3
const K_WATER := 4          # a pond inside a park: swimmable, not solid
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const CLASS_SELECT_SCRIPT := preload("res://scripts/class_select.gd")
const TITLE_SCRIPT := preload("res://scripts/title_screen.gd")
const LOADING_SCRIPT := preload("res://scripts/loading_screen.gd")
const PAUSE_SCRIPT := preload("res://scripts/pause_menu.gd")
const EDIT_SCRIPT := preload("res://scripts/edit_toolbar.gd")
const OPTIONS_SCRIPT := preload("res://scripts/options_menu.gd")
const MISSION_SCRIPT := preload("res://scripts/mission_system.gd")
const DIALOGUE_SCRIPT := preload("res://scripts/dialogue.gd")
const WORLD_MAP_SCRIPT := preload("res://scripts/world_map.gd")
const NPC_SCRIPT := preload("res://scripts/npc.gd")
const CAR_SCRIPT := preload("res://scripts/car.gd")
const HOUSE_SCRIPT := preload("res://scripts/house.gd")
const BANK_SCRIPT := preload("res://scripts/bank.gd")
const CHARACTER_SCRIPT := preload("res://scripts/character_menu.gd")
const SHOP_MENU_SCRIPT := preload("res://scripts/shop_menu.gd")
const SKILLS := preload("res://scripts/skills.gd")
const MUTATIONS := preload("res://scripts/mutations.gd")
const CLINIC_SCRIPT := preload("res://scripts/clinic.gd")

var kills := 0
var skill_points := 0
var skill_levels := {}
var _char = null
var _clinic = null
var _shop_menu = null
var mutation_id := ""
var evolved := false
var money := 0
var rep := Reputation.new()
var missions = null
var dialogue = null
var map = null
var player = null
var spawn_pos := Vector3(3.0, 0.0, 3.0)

var _camera: Camera3D
var _chunks := {}          # Vector2i -> Node3D
var _queue: Array = []     # Vector2i waiting to build
var _shake := 0.0
var _class_select = null
var _title = null
var _loading = null
var _pending_def: Dictionary = {}
var _pause = null
var _edit_bar = null
var editing_layout := false
var _options = null
var _road_mat: StandardMaterial3D
var _side_mat: StandardMaterial3D
var _park_mat: StandardMaterial3D
var _bld_mat: StandardMaterial3D


# ---------- deterministic city layout ----------

static func _h(x: int, y: int, salt: int) -> float:
	var v: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	v = (v ^ (v >> 13)) * 1274126177
	v = v & 0x7fffffff
	return float(v % 10000) / 10000.0


## Map: 9000 x 12000 world units (4500 x 6000 cells), three times the old size on each side. Outside the map is solid.
const CELLS_W := 4500
const CELLS_H := 6000
const MAP_W := 9000.0
const MAP_H := 12000.0
const Z_DOWNTOWN := 0
const Z_RESIDENTIAL := 1
const Z_INDUSTRIAL := 2
const Z_PARK := 3
const Z_STRIP := 4
const ZONE_TINT := [Color(0.74, 0.8, 0.96), Color(1.0, 0.9, 0.74), Color(0.72, 0.72, 0.68), Color(1, 1, 1), Color(1.0, 0.82, 0.92)]
const SHOP_PREFIX := ["Lucky", "Golden", "Neon", "Rusty", "Velvet", "Midnight", "Sunny", "Iron", "Copper", "Silver", "Crimson", "Jade", "Blue", "Old", "Happy", "Royal", "Lone", "Sky", "Honest", "Wild"]
const SHOP_TYPES := ["Pawn Shop", "Pharmacy", "Convenience", "Tailor", "Gun Shop", "Noodle Bar", "Barber", "Pizza", "Electronics", "Bakery", "Tattoo", "Pet Store", "Cafe", "Hardware", "Florist", "Pawn & Loan", "Bike Repair", "Vinyl Records", "Donut Shop", "Laundromat"]
const SHOP_COLORS := [Color(0.95, 0.8, 0.2), Color(0.3, 0.9, 0.5), Color(0.95, 0.35, 0.3), Color(0.6, 0.4, 0.95), Color(0.5, 0.5, 0.55), Color(1.0, 0.55, 0.2), Color(0.2, 0.7, 0.95), Color(1.0, 0.3, 0.5), Color(0.3, 0.8, 0.85), Color(0.95, 0.7, 0.5), Color(0.8, 0.3, 0.8), Color(0.6, 0.9, 0.4), Color(0.7, 0.5, 0.3), Color(0.9, 0.2, 0.2), Color(1.0, 0.6, 0.8), Color(0.9, 0.85, 0.5), Color(0.4, 0.6, 0.3), Color(0.5, 0.3, 0.7), Color(1.0, 0.75, 0.6), Color(0.4, 0.8, 0.7)]

var _used_names := {}
var _shop_cache := {}
var shops: Array = []
var banks: Array = []
var bank_done := {}          # Vector2i cell -> true once the bank was robbed
var _gone := {}              # Vector2i cell -> true once the house was demolished
var _tree_tex: Texture2D


## Districts are 4 x 4 blocks each, so neighbourhoods feel distinct.
static func zone_at(gx: int, gy: int) -> int:
	var cx := floori(float(gx) / float(BLOCK * 4))
	var cy := floori(float(gy) / float(BLOCK * 4))
	var r := _h(cx, cy, 91)
	if r < 0.22:
		return Z_DOWNTOWN
	if r < 0.5:
		return Z_RESIDENTIAL
	if r < 0.68:
		return Z_INDUSTRIAL
	if r < 0.82:
		return Z_PARK
	return Z_STRIP


static func kind_at(gx: int, gy: int) -> int:
	if gx < 0 or gy < 0 or gx >= CELLS_W or gy >= CELLS_H:
		return K_BUILDING
	var mx := posmod(gx, BLOCK)
	var my := posmod(gy, BLOCK)
	if mx < 2 or my < 2:
		return K_ROAD
	var lx := mx - 2
	var ly := my - 2
	if lx == 0 or ly == 0 or lx == 5 or ly == 5:
		return K_SIDEWALK
	var r := _h(gx, gy, WORLD_SEED)
	if zone_at(gx, gy) == Z_PARK:
		# Ponds: blobs of about 4x4 cells in some parks. Cells at the edge of a blob are left out, so it looks irregular.
		if _h(gx >> 2, gy >> 2, 301) < 0.35 and _h(gx, gy, 302) < 0.8:
			return K_WATER
		return K_PARK if r < 0.55 else K_BUILDING
	return K_PARK if r < 0.12 else K_BUILDING


static func building_height(gx: int, gy: int) -> float:
	var r := _h(gx, gy, 7)
	match zone_at(gx, gy):
		Z_DOWNTOWN:
			return 3.5 + r * 5.5
		Z_RESIDENTIAL:
			return 1.6 + r * 1.2
		Z_INDUSTRIAL:
			return 1.3 + r * 0.5
		Z_STRIP:
			return 2.2 + r * 1.6
	return 2.0


## Each shop gets a unique name for the whole session, and is remembered per cell.
func _shop_at(gx: int, gy: int) -> Dictionary:
	var key := Vector2i(gx, gy)
	if _shop_cache.has(key):
		return _shop_cache[key]
	var n := SHOP_PREFIX.size() * SHOP_TYPES.size()
	var start := int(_h(gx, gy, 41) * n) % n
	var info := {}
	for i in n:
		var k := (start + i) % n
		var pre: String = SHOP_PREFIX[k % SHOP_PREFIX.size()]
		var ty: int = k / SHOP_PREFIX.size()
		var name := "%s %s" % [pre, SHOP_TYPES[ty]]
		if not _used_names.has(name):
			_used_names[name] = true
			info = {"name": name, "type": ty, "color": SHOP_COLORS[ty], "pos": Vector3((gx + 0.5) * CELL, 0.0, (gy + 0.5) * CELL)}
			break
	_shop_cache[key] = info
	if not info.is_empty():
		shops.append(info)
	return info


# ---------- lifecycle ----------

func _ready() -> void:
	InputSetup.ensure()
	add_to_group("world")
	_setup_env()
	_road_mat = _tex_mat("res://art/game/road.png", Color(1, 1, 1))
	_side_mat = _tex_mat("res://art/game/road.png", Color(0.72, 0.7, 0.66))
	_park_mat = _tex_mat("res://art/game/road.png", Color(0.3, 0.62, 0.28))
	_bld_mat = _tex_mat("res://art/game/building.png", Color(1, 1, 1))
	_bld_mat.vertex_color_use_as_albedo = true
	_tree_tex = load("res://art/game/tree.png") as Texture2D
	_build_bounds()

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 15.0
	_camera.rotation_degrees = Vector3(-60.0, 0.0, 0.0)
	add_child(_camera)
	_camera.current = true

	player = PLAYER_SCRIPT.new()
	add_child(player)
	player.place_at(spawn_pos)
	player.active = false
	_camera.global_position = spawn_pos + Vector3(0.0, 20.8, 12.0)
	_class_select = CLASS_SELECT_SCRIPT.new()
	add_child(_class_select)
	_class_select.visible = false
	_class_select.chosen.connect(_on_class_chosen)
	_loading = LOADING_SCRIPT.new()
	add_child(_loading)
	_loading.finished.connect(_on_loading_done)
	_title = TITLE_SCRIPT.new()
	add_child(_title)
	_title.play_requested.connect(_on_play)
	_title.options_requested.connect(open_options)
	GameSettings.apply()
	_options = OPTIONS_SCRIPT.new()
	add_child(_options)
	_pause = PAUSE_SCRIPT.new()
	_pause.world = self
	add_child(_pause)
	_char = CHARACTER_SCRIPT.new()
	_char.world = self
	add_child(_char)
	_shop_menu = SHOP_MENU_SCRIPT.new()
	_shop_menu.world = self
	add_child(_shop_menu)
	_clinic = CLINIC_SCRIPT.new()
	_clinic.world = self
	_clinic.position = Vector3(9.0, 0.0, 3.0)
	add_child(_clinic)
	_edit_bar = EDIT_SCRIPT.new()
	_edit_bar.world = self
	add_child(_edit_bar)
	map = WORLD_MAP_SCRIPT.new()
	add_child(map)
	map.setup(self)
	missions = MISSION_SCRIPT.new()
	missions.world = self
	add_child(missions)
	missions.setup()
	dialogue = DIALOGUE_SCRIPT.new()
	add_child(dialogue)
	call_deferred("_set_hud", false)

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_load_chunk(_chunk_of(spawn_pos) + Vector2i(dx, dy))
	for dy in range(-LOAD_R, LOAD_R + 1):
		for dx in range(-LOAD_R, LOAD_R + 1):
			_request(_chunk_of(spawn_pos) + Vector2i(dx, dy))


func _process(delta: float) -> void:
	if player == null:
		return
	if in_run() and not shop_open() and not character_open() and Input.is_action_just_pressed("btn_y") and player.in_vehicle == null:
		var s := _shop_in_reach()
		if not s.is_empty() and context_action() == "shop":
			open_shop(s)
	var pc := _chunk_of(player.global_position)
	for dy in range(-LOAD_R, LOAD_R + 1):
		for dx in range(-LOAD_R, LOAD_R + 1):
			_request(pc + Vector2i(dx, dy))
	# Build at most one queued chunk per frame to avoid hitches.
	if not _queue.is_empty():
		var c: Vector2i = _queue.pop_front()
		if not _chunks.has(c):
			_load_chunk(c)
	for c in _chunks.keys():
		if maxi(absi(c.x - pc.x), absi(c.y - pc.y)) > KEEP_R:
			_chunks[c].queue_free()
			_chunks.erase(c)

	var target: Vector3 = player.global_position + Vector3(0.0, 20.8, 12.0)
	_camera.global_position = _camera.global_position.lerp(target, minf(1.0, delta * 6.0))
	_shake = maxf(0.0, _shake - delta * 2.0)
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.25
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.25


func _chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / (CHUNK * CELL)), floori(p.z / (CHUNK * CELL)))


func _in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x * CHUNK < CELLS_W and c.y * CHUNK < CELLS_H


func _request(c: Vector2i) -> void:
	if not _in_map(c):
		return
	if not _chunks.has(c) and not _queue.has(c):
		_queue.append(c)


func _load_chunk(c: Vector2i) -> void:
	if not _in_map(c) or _chunks.has(c):
		return
	_chunks[c] = _build_chunk(c)


# ---------- queries used by other scripts ----------

## True when the point is inside a building. Projectiles use this.
## True when the point is over a pond. The hero swims there.
func water_at(p: Vector3) -> bool:
	return kind_at(floori(p.x / CELL), floori(p.z / CELL)) == K_WATER


var _water_mat_cache: StandardMaterial3D = null


## Pond surface: a light translucent blue, unshaded so it stays cheap to draw.
func _water_material() -> StandardMaterial3D:
	if _water_mat_cache == null:
		_water_mat_cache = StandardMaterial3D.new()
		_water_mat_cache.albedo_color = Color(0.26, 0.6, 0.92, 0.8)
		_water_mat_cache.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_water_mat_cache.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_mat_cache.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _water_mat_cache


func is_solid_at(p: Vector3) -> bool:
	var gx := floori(p.x / CELL)
	var gy := floori(p.z / CELL)
	if _gone.has(Vector2i(gx, gy)):
		return false
	return kind_at(gx, gy) == K_BUILDING


## Called by a house when it is demolished, so the rubble stops blocking and the house is not rebuilt.
func mark_gone(gx: int, gy: int) -> void:
	# gx, gy is the house's top-left cell; the whole 2x2 block stops blocking.
	for dx in 2:
		for dy in 2:
			_gone[Vector2i(gx + dx, gy + dy)] = true


func add_to_level(n: Node) -> void:
	add_child(n)


func shake(amount: float) -> void:
	if GameSettings.get_val("shake"):
		_shake = maxf(_shake, amount)


func on_kill() -> void:
	kills += 1
	if kills % 6 == 0:
		skill_points += 1
		var ui_node := get_tree().get_first_node_in_group("ui")
		if ui_node:
			ui_node.show_message("SKILL POINT +1")


## Spends one skill point on a node. Returns false when there is no point or the node is maxed.
func buy_skill(id: String) -> bool:
	var lv := int(skill_levels.get(id, 0))
	if skill_points <= 0 or lv >= SKILLS.node_max(id):
		return false
	skill_points -= 1
	skill_levels[id] = lv + 1
	_apply_mods()
	return true


## Skills + mutation + evolution, combined into one set of stat changes.
func _full_mods() -> Dictionary:
	var m: Dictionary = SKILLS.mods(skill_levels)
	var x: Dictionary = MUTATIONS.mods(mutation_id, evolved)
	for k in m:
		m[k] = m[k] + x[k]
	return m


func _apply_mods() -> void:
	if player == null:
		return
	player.apply_mods(_full_mods())
	player.set_look(MUTATIONS.tint(mutation_id), MUTATIONS.body_scale(evolved))


## Clinic: buy one mutation for the run. Returns false if the cash is short or one is already taken.
func buy_mutation(id: String) -> bool:
	var m: Dictionary = MUTATIONS.find(id)
	if m.is_empty() or mutation_id != "" or money < int(m["cost"]):
		return false
	money -= int(m["cost"])
	mutation_id = id
	_apply_mods()
	return true


## Clinic: evolve the mutation once. Needs a mutation first and enough cash.
func buy_evolve() -> bool:
	if mutation_id == "" or evolved or money < int(MUTATIONS.EVOLVE["cost"]):
		return false
	money -= int(MUTATIONS.EVOLVE["cost"])
	evolved = true
	_apply_mods()
	return true


## The shop whose door is in reach, or null.
func _shop_in_reach() -> Dictionary:
	for s in shops:
		if (s["pos"] as Vector3).distance_to(player.global_position) < 3.2:
			return s
	return {}


## Shop: open the window of the shop next to the hero. Called on Y.
func open_shop(info: Dictionary) -> void:
	_pause.visible = false
	_pause._open = false
	_shop_menu.open(info)


func shop_open() -> bool:
	return _shop_menu != null and _shop_menu.visible


## Shop: buy good i of this shop. Cash is taken, then the effect is applied to the hero.
func buy_good(info: Dictionary, i: int) -> bool:
	var goods: Array = ShopGoods.for_type(int(info["type"]))
	var g: Dictionary = goods[i]
	if money < int(g["price"]) or player == null:
		return false
	money -= int(g["price"])
	if g["kind"] == "heal":
		player.hp = mini(player.max_hp_v, player.hp + int(g["value"]))
	else:
		player.add_buff(str(g["kind"]), float(g["value"]), float(g["secs"]))
	var ui_node := get_tree().get_first_node_in_group("ui")
	if ui_node:
		ui_node.show_message("%s: %s" % [g["name"], g["desc"]])
	Sfx.play_ui(self, "buy")
	return true


func open_clinic() -> void:
	_pause.visible = false
	_pause._open = false
	_char.open("CLINIC")


func character_open() -> bool:
	return _char != null and _char.visible


## What the touch Y button would do right now. Priority: in car > car nearby > quest giver > vault.
## Returns "" when nothing is in reach, which hides the button.
func context_action() -> String:
	if player == null or not player.active:
		return ""
	if player.in_vehicle != null:
		return "exit"
	if nearest_car(player.global_position, 2.4) != null:
		return "car"
	if _clinic != null and _clinic.global_position.distance_to(player.global_position) < 2.8:
		return "doctor"
	if player.in_vehicle == null and not _shop_in_reach().is_empty():
		return "shop"
	if missions != null:
		for g in missions.givers:
			if g["node"].global_position.distance_to(player.global_position) < 2.8:
				return "talk"
	for b in banks:
		if b._vault().distance_to(player.global_position) < 2.4 and player.in_vehicle == null:
			return "vault"
	return ""


func open_character() -> void:
	_pause.visible = false
	_pause._open = false
	_char.open()


## Character menu -> back to the pause menu.
func close_character() -> void:
	_pause.reopen()


func nearest_car(pos: Vector3, max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for c in get_tree().get_nodes_in_group("car"):
		if c.occupied:
			continue
		var d: float = c.global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = c
	return best


func enter_car(car: Node3D) -> void:
	car.reparent(self, true)
	car.occupied = true
	player.in_vehicle = car


func exit_car() -> void:
	var car = player.in_vehicle
	if car == null:
		return
	car.occupied = false
	player.in_vehicle = null
	for off in [Vector3(2.0, 0, 0), Vector3(-2.0, 0, 0), Vector3(0, 0, 2.0), Vector3(0, 0, -2.0)]:
		var p: Vector3 = car.global_position + off
		if not is_solid_at(p):
			player.place_at(p)
			return
	player.place_at(car.global_position)


## Reputation changes from civilians, goons, and missions. Floating text shows the change.
func add_rep(amount: float, pos: Vector3) -> void:
	var tier_changed: bool = rep.change(amount)
	var txt := ("+" if amount > 0.0 else "") + str(int(amount)) + " REP"
	var col := Color(0.6, 1.0, 0.6) if amount > 0.0 else Color(1.0, 0.45, 0.4)
	Vfx.floating_text(self, pos, txt, col)
	if tier_changed:
		var ui_node := get_tree().get_first_node_in_group("ui")
		if ui_node:
			ui_node.show_message("REPUTATION: " + rep.tier_name())


func on_player_dead() -> void:
	missions.cancel()
	player.reset_for_new_run()
	if player.in_vehicle != null:
		exit_car()
	_set_hud(false)
	_class_select.visible = true
	var ui = get_tree().get_first_node_in_group("ui")
	if ui:
		ui.show_message("You were knocked out. Pick a class to run again.")


# Title -> class pick -> loading screen -> run.
func _on_play() -> void:
	_title.visible = false
	_class_select.visible = true


func _on_class_chosen(class_id: String) -> void:
	for def in Classes.LIST:
		if def["id"] == class_id:
			_pending_def = def
	_class_select.visible = false
	_loading.start(_pending_def)


func _on_loading_done() -> void:
	player.setup(_pending_def)
	player.place_at(spawn_pos)
	kills = 0
	skill_points = 0
	skill_levels = {}
	mutation_id = ""
	evolved = false
	_apply_mods()
	money = 0
	rep = Reputation.new()
	missions.cancel()
	_set_hud(true)


## Hides the HUD and touch buttons on menus, and shows them during a run.
func _set_hud(on: bool) -> void:
	for n in get_tree().get_nodes_in_group("ui"):
		n.visible = on
	for n in get_tree().get_nodes_in_group("touch_controls"):
		if n.has_method("set_active"):
			n.set_active(on)
		else:
			n.visible = on


func options_open() -> bool:
	return _options != null and _options.visible


func open_options() -> void:
	_options.open()


func in_run() -> bool:
	return player != null and player.active and not editing_layout


## Pause -> Edit buttons: the world stays paused while the player moves the controls.
func start_edit_mode() -> void:
	editing_layout = true
	get_tree().paused = true
	var touch = get_tree().get_first_node_in_group("touch_controls")
	if touch:
		touch.start_edit()
	_edit_bar.show_for(touch)


func end_edit() -> void:
	editing_layout = false
	get_tree().paused = false


## Pause -> Back to title: ends the run and returns to the title screen.
func return_to_title() -> void:
	get_tree().paused = false
	if player.in_vehicle != null:
		exit_car()
	player.reset_for_new_run()
	_class_select.visible = false
	_loading.visible = false
	missions.cancel()
	_set_hud(false)
	_title.visible = true


# ---------- chunk building ----------

func _build_chunk(c: Vector2i) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var mesh := ArrayMesh.new()
	var st_road := SurfaceTool.new()
	var st_side := SurfaceTool.new()
	var st_park := SurfaceTool.new()
	var st_bld := SurfaceTool.new()
	var st_water := SurfaceTool.new()
	for s in [st_road, st_side, st_park, st_bld, st_water]:
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var counts := [0, 0, 0, 0, 0]
	var body := StaticBody3D.new()
	root.add_child(body)
	var spawns: Array = []

	for ly in CHUNK:
		for lx in CHUNK:
			var gx := c.x * CHUNK + lx
			var gy := c.y * CHUNK + ly
			if gx >= CELLS_W or gy >= CELLS_H:
				continue
			var k := kind_at(gx, gy)
			var x0 := gx * CELL
			var z0 := gy * CELL
			var seed_r := _h(gx, gy, 11)
			match k:
				K_ROAD:
					_flat(st_road, x0, z0, 0.0)
					counts[0] += 1
					if seed_r < 0.05 and posmod(gx, BLOCK) != 0 and posmod(gy, BLOCK) != 0 and posmod(gx, BLOCK) != 1 and posmod(gy, BLOCK) != 1:
						spawns.append({"type": "car", "pos": Vector3(x0 + CELL * 0.5, 0.0, z0 + CELL * 0.5)})
				K_SIDEWALK:
					_flat(st_side, x0, z0, 0.0)
					counts[1] += 1
					if seed_r < 0.06:
						spawns.append({"type": "npc", "pos": Vector3(x0 + CELL * 0.5, 0.0, z0 + CELL * 0.5)})
					elif seed_r > 0.94:
						spawns.append({"type": "tree", "pos": Vector3(x0 + CELL * 0.5, 0.0, z0 + CELL * 0.5)})
				K_PARK:
					_flat(st_park, x0, z0, 0.0)
					counts[2] += 1
					if _h(gx, gy, 53) < 0.45:
						spawns.append({"type": "tree", "pos": Vector3(x0 + CELL * 0.5, 0.0, z0 + CELL * 0.5)})
				K_WATER:
					_flat(st_water, x0, z0, 0.02)
					counts[4] += 1
				K_BUILDING:
					_flat(st_road, x0, z0, 0.0)
					counts[0] += 1
					var z := zone_at(gx, gy)
					var center := Vector3(x0 + CELL * 0.5, 0.0, z0 + CELL * 0.5)
					if z == Z_RESIDENTIAL:
						# A house covers a 2x2 block of cells; only its top-left cell spawns it.
						var ax := gx - posmod(gx, 2)
						var ay := gy - posmod(gy, 2)
						if gx == ax and gy == ay and not _gone.has(Vector2i(gx, gy)):
							var hc := Vector3((gx + 1) * CELL, 0.0, (gy + 1) * CELL)
							spawns.append({"type": "house", "pos": hc, "gx": gx, "gy": gy})
					else:
						var h := building_height(gx, gy)
						st_bld.set_color(ZONE_TINT[z])
						_box(st_bld, x0, z0, h)
						counts[3] += 1
						var shape := BoxShape3D.new()
						shape.size = Vector3(CELL, h, CELL)
						var col := CollisionShape3D.new()
						col.shape = shape
						col.position = Vector3(x0 + CELL * 0.5, h * 0.5, z0 + CELL * 0.5)
						body.add_child(col)
						if z == Z_DOWNTOWN and _h(gx, gy, 61) < 0.03 and kind_at(gx, gy + 1) == K_SIDEWALK:
							spawns.append({"type": "bank", "key": Vector2i(gx, gy), "pos": center, "h": h})
						elif (z == Z_DOWNTOWN or z == Z_STRIP) and _h(gx, gy, 31) < 0.12 and kind_at(gx, gy + 1) == K_SIDEWALK:
							var info := _shop_at(gx, gy)
							if not info.is_empty():
								spawns.append({"type": "shop", "pos": Vector3(x0, 0.0, z0), "info": info, "h": h})

	var mats := [_road_mat, _side_mat, _park_mat, _bld_mat, _water_material()]
	var sts := [st_road, st_side, st_park, st_bld, st_water]
	for i in 5:
		if counts[i] > 0:
			sts[i].set_material(mats[i])
			sts[i].commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)

	for sp in spawns:
		match sp["type"]:
			"tree":
				root.add_child(_make_tree(sp["pos"]))
			"shop":
				_make_shop(root, sp["pos"], sp["info"], sp["h"])
			"house":
				var hs = HOUSE_SCRIPT.new()
				root.add_child(hs)
				hs.position = sp["pos"]
				hs.setup(sp["gx"], sp["gy"], self)
			"bank":
				var bk = BANK_SCRIPT.new()
				root.add_child(bk)
				bk.setup(sp["key"], sp["pos"], sp["h"], self)
			"car":
				var car = CAR_SCRIPT.new()
				root.add_child(car)
				car.global_position = sp["pos"]
			"npc":
				var npc = NPC_SCRIPT.new()
				npc.hostile = _h(int(sp["pos"].x), int(sp["pos"].z), 23) < 0.2
				npc.target = player
				root.add_child(npc)
				npc.global_position = sp["pos"]
	return root


func _make_tree(pos: Vector3) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _tree_tex
	s.pixel_size = 0.022
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	var jitter := Vector3(_h(int(pos.x), int(pos.z), 61) - 0.5, 0.0, _h(int(pos.x), int(pos.z), 67) - 0.5) * 1.2
	s.position = pos + jitter + Vector3(0.0, 1.05, 0.0)
	return s


## Storefront: coloured awning over the sidewalk and a sign on the front of the building.
func _make_shop(root: Node3D, pos: Vector3, info: Dictionary, h: float) -> void:
	var awning := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 0.14, 0.7)
	awning.mesh = bm
	var am := StandardMaterial3D.new()
	am.albedo_color = info["color"]
	awning.material_override = am
	awning.position = pos + Vector3(1.0, 1.15, CELL + 0.35)
	root.add_child(awning)

	var sign := Label3D.new()
	sign.text = info["name"]
	sign.font_size = 34
	sign.pixel_size = 0.011
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.outline_size = 8
	sign.modulate = (info["color"] as Color).lightened(0.35)
	sign.position = pos + Vector3(1.0, minf(h, 2.6) - 0.35, CELL + 0.1)
	root.add_child(sign)


func _flat(st: SurfaceTool, x0: float, z0: float, y: float) -> void:
	var x1 := x0 + CELL
	var z1 := z0 + CELL
	_tri(st, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP, 1.0)


func _box(st: SurfaceTool, x0: float, z0: float, h: float) -> void:
	var x1 := x0 + CELL
	var z1 := z0 + CELL
	var v := h / CELL
	_tri(st, Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1), Vector3.UP, 1.0)
	_tri(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, h, z0), Vector3(x0, h, z0), Vector3(0, 0, -1), v)
	_tri(st, Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(0, 0, 1), v)
	_tri(st, Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(-1, 0, 0), v)
	_tri(st, Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3(1, 0, 0), v)


func _tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, vscale: float) -> void:
	var pts := [p0, p1, p2, p3]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, vscale), Vector2(0, vscale)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


## Invisible-edge walls around the 9000 x 12000 map so nobody walks off it.
func _build_bounds() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var walls := [
		[Vector3(-2.0, 3.0, MAP_H * 0.5), Vector3(4.0, 6.0, MAP_H)],
		[Vector3(MAP_W + 2.0, 3.0, MAP_H * 0.5), Vector3(4.0, 6.0, MAP_H)],
		[Vector3(MAP_W * 0.5, 3.0, -2.0), Vector3(MAP_W, 6.0, 4.0)],
		[Vector3(MAP_W * 0.5, 3.0, MAP_H + 2.0), Vector3(MAP_W, 6.0, 4.0)],
	]
	for w in walls:
		var shp := BoxShape3D.new()
		shp.size = w[1]
		var col := CollisionShape3D.new()
		col.shape = shp
		col.position = w[0]
		body.add_child(col)


func _tex_mat(path: String, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path) as Texture2D
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.4, 0.6, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	sun.light_energy = 0.7
	sun.light_color = Color(1.0, 0.95, 0.85)
	add_child(sun)
