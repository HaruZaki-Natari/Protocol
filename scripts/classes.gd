class_name Classes
extends RefCounted

## Playable classes, chosen at the start of every run (like Streets of Rogue 2).
## Each class sets sprite, health, speed, attack timing and damage, and dash cooldown.

const LIST := [
	{
		"id": "drifter", "name": "Drifter", "sprite": "res://art/game/hero.png",
		"desc": "Balanced street brawler. Bolts, fists and a quick dash.",
		"hp": 5, "speed": 1.0, "fire_cd": 0.26, "fire_dmg": 1, "melee": 2, "dash_cd": 0.7,
	},
	{
		"id": "thief", "name": "Thief", "sprite": "res://art/game/thief.png",
		"desc": "Fast and slippery. Low health, quick dash, rapid bolts.",
		"hp": 4, "speed": 1.25, "fire_cd": 0.35, "fire_dmg": 1, "melee": 1, "dash_cd": 0.45,
	},
	{
		"id": "gorilla", "name": "Gorilla", "sprite": "res://art/game/gorilla.png",
		"desc": "Tough melee brute. Slow, but hits hard and takes a beating.",
		"hp": 8, "speed": 0.8, "fire_cd": 0.5, "fire_dmg": 1, "melee": 4, "dash_cd": 1.0,
	},
	{
		"id": "cultist", "name": "Cultist", "sprite": "res://art/game/cultist.png",
		"desc": "Glass cannon. Bolts that burn hard, but fragile up close.",
		"hp": 4, "speed": 1.0, "fire_cd": 0.22, "fire_dmg": 2, "melee": 1, "dash_cd": 0.8,
	},
]
