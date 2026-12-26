class_name Reputation
extends RefCounted

## Reputation with the city, from -100 (Public Enemy) to 100 (Local Hero).
## Civilians flee from a feared hero and greet a respected one. Tiers change the HUD colour.

const MIN_VALUE := -100.0
const MAX_VALUE := 100.0
const TIER_NAMES := ["PUBLIC ENEMY", "TROUBLEMAKER", "UNKNOWN", "RESPECTED", "LOCAL HERO"]
const TIER_COLORS := [
	Color(0.92, 0.25, 0.25),
	Color(0.95, 0.55, 0.22),
	Color(0.72, 0.74, 0.8),
	Color(0.5, 0.86, 0.55),
	Color(1.0, 0.86, 0.32),
]

var value := 0.0


## Adds (or removes) reputation. Returns true when the tier changed.
func change(amount: float) -> bool:
	var before := tier_index()
	value = clampf(value + amount, MIN_VALUE, MAX_VALUE)
	return tier_index() != before


func tier_index() -> int:
	if value <= -60.0:
		return 0
	if value <= -25.0:
		return 1
	if value < 25.0:
		return 2
	if value < 60.0:
		return 3
	return 4


func tier_name() -> String:
	return TIER_NAMES[tier_index()]


func tier_color() -> Color:
	return TIER_COLORS[tier_index()]


## 0..1 position of the value on the bar.
func fraction() -> float:
	return (value - MIN_VALUE) / (MAX_VALUE - MIN_VALUE)
