class_name ShopGoods
extends RefCounted

## What each shop type sells. Index = the shop type index in world.gd SHOP_TYPES.
## Every type has its own three goods, so no two shop types sell the same thing.
## kind: "heal" (value = hit points back), "speed" (value = run speed multiplier, secs),
## "fire" (value = fire cooldown multiplier, secs; below 1.0 is faster).

const GOODS := [
	[ # Pawn Shop
		{"name": "Pocket Watch", "price": 60, "kind": "speed", "value": 1.25, "secs": 20.0, "desc": "Run 25% faster for 20 s"},
		{"name": "Brass Knuckles", "price": 90, "kind": "fire", "value": 0.7, "secs": 15.0, "desc": "Shoot 30% faster for 15 s"},
		{"name": "Lucky Coin", "price": 40, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"}],
	[ # Pharmacy
		{"name": "Painkillers", "price": 50, "kind": "heal", "value": 2, "secs": 0.0, "desc": "Restore 2 HP"},
		{"name": "Energy Pills", "price": 80, "kind": "speed", "value": 1.3, "secs": 25.0, "desc": "Run 30% faster for 25 s"},
		{"name": "Focus Drops", "price": 70, "kind": "fire", "value": 0.8, "secs": 20.0, "desc": "Shoot 20% faster for 20 s"}],
	[ # Convenience
		{"name": "Cold Soda", "price": 15, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Energy Bar", "price": 20, "kind": "speed", "value": 1.15, "secs": 15.0, "desc": "Run 15% faster for 15 s"},
		{"name": "Lucky Chips", "price": 25, "kind": "fire", "value": 0.9, "secs": 10.0, "desc": "Shoot 10% faster for 10 s"}],
	[ # Tailor
		{"name": "Stitched Vest", "price": 120, "kind": "heal", "value": 3, "secs": 0.0, "desc": "Restore 3 HP"},
		{"name": "Silk Scarf", "price": 45, "kind": "speed", "value": 1.1, "secs": 30.0, "desc": "Run 10% faster for 30 s"},
		{"name": "Tailored Gloves", "price": 65, "kind": "fire", "value": 0.85, "secs": 30.0, "desc": "Shoot 15% faster for 30 s"}],
	[ # Gun Shop
		{"name": "Speed Loader", "price": 110, "kind": "fire", "value": 0.6, "secs": 12.0, "desc": "Shoot 40% faster for 12 s"},
		{"name": "Ammo Box", "price": 75, "kind": "fire", "value": 0.75, "secs": 25.0, "desc": "Shoot 25% faster for 25 s"},
		{"name": "Gun Oil", "price": 50, "kind": "fire", "value": 0.85, "secs": 40.0, "desc": "Shoot 15% faster for 40 s"}],
	[ # Noodle Bar
		{"name": "Hot Broth", "price": 30, "kind": "heal", "value": 2, "secs": 0.0, "desc": "Restore 2 HP"},
		{"name": "Spicy Ramen", "price": 35, "kind": "speed", "value": 1.2, "secs": 20.0, "desc": "Run 20% faster for 20 s"},
		{"name": "Chili Bowl", "price": 25, "kind": "fire", "value": 0.9, "secs": 20.0, "desc": "Shoot 10% faster for 20 s"}],
	[ # Barber
		{"name": "Fresh Cut", "price": 40, "kind": "speed", "value": 1.15, "secs": 40.0, "desc": "Run 15% faster for 40 s"},
		{"name": "Hair Pomade", "price": 35, "kind": "fire", "value": 0.9, "secs": 30.0, "desc": "Shoot 10% faster for 30 s"},
		{"name": "Shave Kit", "price": 25, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"}],
	[ # Pizza
		{"name": "Slice", "price": 12, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Garlic Bread", "price": 22, "kind": "heal", "value": 2, "secs": 0.0, "desc": "Restore 2 HP"},
		{"name": "Hot Pie", "price": 18, "kind": "speed", "value": 1.2, "secs": 15.0, "desc": "Run 20% faster for 15 s"}],
	[ # Electronics
		{"name": "Power Bank", "price": 150, "kind": "speed", "value": 1.1, "secs": 60.0, "desc": "Run 10% faster for 60 s"},
		{"name": "Wireless Earbuds", "price": 140, "kind": "fire", "value": 0.8, "secs": 30.0, "desc": "Shoot 20% faster for 30 s"},
		{"name": "Smart Watch", "price": 160, "kind": "heal", "value": 2, "secs": 0.0, "desc": "Restore 2 HP"}],
	[ # Bakery
		{"name": "Croissant", "price": 9, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Sugar Rush", "price": 16, "kind": "speed", "value": 1.3, "secs": 10.0, "desc": "Run 30% faster for 10 s"},
		{"name": "Espresso Eclair", "price": 14, "kind": "fire", "value": 0.9, "secs": 15.0, "desc": "Shoot 10% faster for 15 s"}],
	[ # Tattoo
		{"name": "Ink Charm", "price": 80, "kind": "fire", "value": 0.85, "secs": 60.0, "desc": "Shoot 15% faster for 60 s"},
		{"name": "Dragon Sleeve", "price": 90, "kind": "speed", "value": 1.15, "secs": 60.0, "desc": "Run 15% faster for 60 s"},
		{"name": "Heartmark", "price": 100, "kind": "heal", "value": 2, "secs": 0.0, "desc": "Restore 2 HP"}],
	[ # Pet Store
		{"name": "Catnip Treat", "price": 20, "kind": "speed", "value": 1.2, "secs": 20.0, "desc": "Run 20% faster for 20 s"},
		{"name": "Puppy Biscuit", "price": 15, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Parrot Whistle", "price": 30, "kind": "fire", "value": 0.9, "secs": 25.0, "desc": "Shoot 10% faster for 25 s"}],
	[ # Cafe
		{"name": "Latte", "price": 12, "kind": "speed", "value": 1.15, "secs": 25.0, "desc": "Run 15% faster for 25 s"},
		{"name": "Cold Brew", "price": 14, "kind": "fire", "value": 0.85, "secs": 25.0, "desc": "Shoot 15% faster for 25 s"},
		{"name": "Croissant Set", "price": 18, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"}],
	[ # Hardware
		{"name": "Wrench", "price": 40, "kind": "fire", "value": 0.9, "secs": 60.0, "desc": "Shoot 10% faster for 60 s"},
		{"name": "Duct Tape", "price": 20, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Work Gloves", "price": 30, "kind": "speed", "value": 1.1, "secs": 90.0, "desc": "Run 10% faster for 90 s"}],
	[ # Florist
		{"name": "Rose Bouquet", "price": 45, "kind": "heal", "value": 2, "secs": 0.0, "desc": "Restore 2 HP"},
		{"name": "Lavender Oil", "price": 35, "kind": "speed", "value": 1.15, "secs": 40.0, "desc": "Run 15% faster for 40 s"},
		{"name": "Sunflower", "price": 30, "kind": "fire", "value": 0.9, "secs": 30.0, "desc": "Shoot 10% faster for 30 s"}],
	[ # Pawn & Loan
		{"name": "Gold Ring", "price": 200, "kind": "heal", "value": 3, "secs": 0.0, "desc": "Restore 3 HP"},
		{"name": "Vintage Watch", "price": 180, "kind": "speed", "value": 1.3, "secs": 30.0, "desc": "Run 30% faster for 30 s"},
		{"name": "Silver Pistol", "price": 240, "kind": "fire", "value": 0.6, "secs": 15.0, "desc": "Shoot 40% faster for 15 s"}],
	[ # Bike Repair
		{"name": "Chain Lube", "price": 55, "kind": "speed", "value": 1.2, "secs": 30.0, "desc": "Run 20% faster for 30 s"},
		{"name": "Spare Tube", "price": 20, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Turbo Pedal", "price": 90, "kind": "speed", "value": 1.35, "secs": 15.0, "desc": "Run 35% faster for 15 s"}],
	[ # Vinyl Records
		{"name": "Jazz LP", "price": 35, "kind": "fire", "value": 0.9, "secs": 40.0, "desc": "Shoot 10% faster for 40 s"},
		{"name": "Rock LP", "price": 35, "kind": "speed", "value": 1.15, "secs": 40.0, "desc": "Run 15% faster for 40 s"},
		{"name": "Mixtape", "price": 10, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"}],
	[ # Donut Shop
		{"name": "Glazed Donut", "price": 8, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Sprinkle Box", "price": 18, "kind": "speed", "value": 1.15, "secs": 20.0, "desc": "Run 15% faster for 20 s"},
		{"name": "Coffee Refill", "price": 12, "kind": "fire", "value": 0.9, "secs": 20.0, "desc": "Shoot 10% faster for 20 s"}],
	[ # Laundromat
		{"name": "Clean Shirt", "price": 25, "kind": "heal", "value": 1, "secs": 0.0, "desc": "Restore 1 HP"},
		{"name": "Fresh Socks", "price": 22, "kind": "speed", "value": 1.1, "secs": 40.0, "desc": "Run 10% faster for 40 s"},
		{"name": "Dryer Sheet", "price": 15, "kind": "fire", "value": 0.95, "secs": 30.0, "desc": "Shoot 5% faster for 30 s"}],
]


static func for_type(ty: int) -> Array:
	return GOODS[ty % GOODS.size()]
