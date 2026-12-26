extends RefCounted
## Item data. kind: melee / gun / ammo / food / buff.
## Weapons use dmg (times the class damage), range and cd; food heals; buffs last `secs`.

const LOC := preload("res://scripts/loc.gd")

const DATA := {
	"fists": {"name": "Fists", "name_th": "หมัด", "kind": "melee", "dmg": 1, "range": 44.0, "cd": 0.3, "color": "#e0b08c", "abbr": "FST", "stack": 1},
	"bat": {"name": "Baseball Bat", "name_th": "ไม้เบสบอล", "kind": "melee", "dmg": 2, "range": 60.0, "cd": 0.5, "color": "#b5835a", "abbr": "BAT", "stack": 1},
	"knife": {"name": "Knife", "name_th": "มีด", "kind": "melee", "dmg": 1, "range": 40.0, "cd": 0.2, "color": "#c9d3dd", "abbr": "KNF", "stack": 1},
	"sledge": {"name": "Sledgehammer", "name_th": "ค้อนปอนด์", "kind": "melee", "dmg": 4, "range": 66.0, "cd": 0.95, "color": "#8c8c9a", "abbr": "SLG", "stack": 1},
	"pistol": {"name": "Pistol", "name_th": "ปืนพก", "kind": "gun", "dmg": 2, "range": 0.0, "cd": 0.35, "color": "#4a4f5c", "abbr": "PST", "stack": 1},
	"bullet": {"name": "Bullets", "name_th": "กระสุน", "kind": "ammo", "color": "#f2c94c", "abbr": "BUL", "stack": 30},
	"first_aid": {"name": "First Aid Kit", "name_th": "กล่องพยาบาล", "kind": "food", "heal": 4, "color": "#ff6b6b", "abbr": "AID", "stack": 5},
	"burger": {"name": "Burger", "name_th": "เบอร์เกอร์", "kind": "food", "heal": 2, "color": "#e8a33d", "abbr": "BUR", "stack": 5},
	"wrench": {"name": "Wrench", "name_th": "ประแจ", "kind": "melee", "dmg": 2, "range": 46.0, "cd": 0.4, "color": "#e07a3a", "abbr": "WRN", "stack": 1},
	"shotgun": {"name": "Shotgun", "name_th": "ปืนลูกซอง", "kind": "gun", "dmg": 3, "range": 0.0, "cd": 0.8, "color": "#6b4a2e", "abbr": "SHG", "stack": 1},
	"sugar": {"name": "Sugar Rush", "name_th": "น้ำตาลพลัง", "kind": "buff", "secs": 8.0, "color": "#ff8ad8", "abbr": "SUG", "stack": 5},
}

## Items that can lie on the ground in the town.
const DROP_POOL := ["bat", "knife", "pistol", "bullet", "bullet", "first_aid", "burger", "sugar", "sledge", "bullet"]
const FRIDGE_LOOT := ["burger", "burger", "first_aid", "sugar"]
const SHELF_LOOT := ["bat", "knife", "bullet", "bullet", "first_aid", "pistol", "sledge", "burger"]


static func get_item(id: String) -> Dictionary:
	return DATA.get(id, {})


static func name_of(id: String) -> String:
	var d := get_item(id)
	if d.is_empty():
		return id
	return LOC.pair(str(d["name"]), str(d["name_th"]))


static func kind_of(id: String) -> String:
	return str(get_item(id).get("kind", ""))


static func is_weapon(id: String) -> bool:
	var k := kind_of(id)
	return k == "melee" or k == "gun"


static func stack_max(id: String) -> int:
	return int(get_item(id).get("stack", 1))
