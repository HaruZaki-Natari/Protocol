class_name Mutations
extends RefCounted

## Black-market clinic. The hero can take one mutation per run (it changes stats and the look),
## then pay once more to evolve. Costs are cash. Values are added on top of skills and class stats.

const LIST := [
	{"id": "gorilla", "name": "GORILLA STRAIN", "desc": "+3 max HP, +2 melee, -10% speed",
		"cost": 300, "mods": {"hp": 3, "melee": 2, "speed": -0.1}, "tint": Color(1.0, 0.85, 0.6)},
	{"id": "cyborg", "name": "CYBORG RIG", "desc": "+1 shot damage, 20% faster shots",
		"cost": 400, "mods": {"fire_dmg": 1, "fire_cd": 0.2}, "tint": Color(0.7, 0.9, 1.0)},
	{"id": "gecko", "name": "GECKO GENE", "desc": "+12% speed, 25% shorter dash cooldown",
		"cost": 350, "mods": {"speed": 0.12, "dash": 0.25}, "tint": Color(0.75, 1.0, 0.7)},
	{"id": "toxic", "name": "TOXIC BLOOD", "desc": "+1 shot damage, +2 max HP",
		"cost": 500, "mods": {"fire_dmg": 1, "hp": 2}, "tint": Color(0.9, 0.6, 1.0)},
]
const EVOLVE := {"name": "EVOLUTION", "desc": "+2 max HP, +1 melee, bigger body",
	"cost": 900, "mods": {"hp": 2, "melee": 1}, "scale": 1.18}


static func find(id: String) -> Dictionary:
	for m in LIST:
		if m["id"] == id:
			return m
	return {}


## Sum of the mutation and (if evolved) evolution changes, with every key present.
static func mods(id: String, evolved: bool) -> Dictionary:
	var out := {"hp": 0, "melee": 0, "fire_dmg": 0, "fire_cd": 0.0, "speed": 0.0, "dash": 0.0}
	var parts: Array = []
	var m := find(id)
	if not m.is_empty():
		parts.append(m["mods"])
	if evolved:
		parts.append(EVOLVE["mods"])
	for p in parts:
		for k in p:
			out[k] = out[k] + p[k]
	return out


static func tint(id: String) -> Color:
	var m := find(id)
	return m["tint"] if not m.is_empty() else Color.WHITE


static func body_scale(evolved: bool) -> float:
	return float(EVOLVE["scale"]) if evolved else 1.0
