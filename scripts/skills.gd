class_name Skills
extends RefCounted

## Skill tree for the hero. Every node levels up by spending one skill point. Levels last for the run.
## Skill points come from kills (see world.gd). mods() turns the levels into stat changes for the player.

const TREE := [
	{"branch": "BRAWLER", "color": Color(1.0, 0.55, 0.35), "nodes": [
		{"id": "thick_skin", "name": "THICK SKIN", "desc": "+1 max HP per level", "max": 3},
		{"id": "heavy_hands", "name": "HEAVY HANDS", "desc": "+1 melee damage per level", "max": 3},
	]},
	{"branch": "GUNNER", "color": Color(0.5, 0.85, 1.0), "nodes": [
		{"id": "steady_aim", "name": "STEADY AIM", "desc": "+1 shot damage per level", "max": 2},
		{"id": "rapid", "name": "RAPID FIRE", "desc": "-10% time between shots per level", "max": 3},
	]},
	{"branch": "RUNNER", "color": Color(0.6, 1.0, 0.55), "nodes": [
		{"id": "light_feet", "name": "LIGHT FEET", "desc": "+8% walk and run speed per level", "max": 3},
		{"id": "quick_dash", "name": "QUICK DASH", "desc": "-12% dash cooldown per level", "max": 3},
	]},
]


static func node_max(id: String) -> int:
	for b in TREE:
		for n in b["nodes"]:
			if n["id"] == id:
				return int(n["max"])
	return 0


static func mods(levels: Dictionary) -> Dictionary:
	var m := {"hp": 0, "melee": 0, "fire_dmg": 0, "fire_cd": 0.0, "speed": 0.0, "dash": 0.0}
	m["hp"] = int(levels.get("thick_skin", 0))
	m["melee"] = int(levels.get("heavy_hands", 0))
	m["fire_dmg"] = int(levels.get("steady_aim", 0))
	m["fire_cd"] = 0.1 * float(levels.get("rapid", 0))
	m["speed"] = 0.08 * float(levels.get("light_feet", 0))
	m["dash"] = 0.12 * float(levels.get("quick_dash", 0))
	return m
