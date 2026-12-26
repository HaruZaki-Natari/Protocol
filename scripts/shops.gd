extends RefCounted
## Shops in town. Each shop sells its own goods, so no two shops share a shelf list.
## goods: [item id, price in $]. Shop houses are assigned by the town generator.

const LIST := [
	{"name": "Burger Hut", "name_th": "ร้านเบอร์เกอร์ฮัท", "color": "#e8a33d",
		"goods": [["burger", 6], ["sugar", 9]]},
	{"name": "Pawn & Pistol", "name_th": "ร้านจำนำปืน", "color": "#4a4f5c",
		"goods": [["pistol", 60], ["shotgun", 120], ["knife", 12]]},
	{"name": "Night Pharmacy", "name_th": "ร้านขายยาเปิดดึก", "color": "#ff6b6b",
		"goods": [["first_aid", 12], ["sugar", 7]]},
	{"name": "Slugger Sports", "name_th": "ร้านอุปกรณ์กีฬา", "color": "#b5835a",
		"goods": [["bat", 25], ["sledge", 70]]},
	{"name": "Iron Hardware", "name_th": "ร้านฮาร์ดแวร์เหล็ก", "color": "#e07a3a",
		"goods": [["wrench", 20], ["bullet", 5]]},
	{"name": "Candy Corner", "name_th": "มุมขนม", "color": "#ff8ad8",
		"goods": [["sugar", 5], ["burger", 5]]},
]


static func get_shop(i: int) -> Dictionary:
	return LIST[posmod(i, LIST.size())]
