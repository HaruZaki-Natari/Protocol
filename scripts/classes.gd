extends RefCounted
## Starting classes, SOR2-style: a class sets stats, a starting kit and a side quest.
## Numbers are placeholders for the 0.0.x builds and will be tuned as systems arrive.

const LIST := [
	{"id": "soldier", "name": "Soldier", "name_th": "ทหาร", "color": "#8fbf5a",
		"hp": 6, "speed": 1.0, "damage": 1,
		"blurb": "Tough and well armed. Steady in every fight.", "blurb_th": "อึดและมีอาวุธครบ มั่นคงทุกการต่อสู้",
		"kit": "Rifle, helmet", "kit_th": "ปืนไรเฟิล, หมวกกันน็อก",
		"quest": "Clear the armoury", "quest_th": "เคลียร์คลังอาวุธ"},
	{"id": "thief", "name": "Thief", "name_th": "โจร", "color": "#4f8dff",
		"hp": 4, "speed": 1.25, "damage": 1,
		"blurb": "Fast and quiet. Slips past trouble.", "blurb_th": "ว่องไวและเงียบ หลบปัญหาได้เก่ง",
		"kit": "Lockpick, smoke bomb", "kit_th": "ไขกุญแจ, ระเบิดควัน",
		"quest": "Rob the First City Bank", "quest_th": "ปล้นธนาคารเฟิร์สซิตี้"},
	{"id": "farmer", "name": "Farmer", "name_th": "ชาวไร่", "color": "#e6b84a",
		"hp": 5, "speed": 1.0, "damage": 1,
		"blurb": "Hard working. Builds a life from the soil up.", "blurb_th": "ขยันทำงาน สร้างชีวิตจากพื้นดิน",
		"kit": "Shovel, seed bag", "kit_th": "พลั่ว, ถุงเมล็ดพันธุ์",
		"quest": "Plant the first field", "quest_th": "ปลูกแปลงแรก"},
	{"id": "gorilla", "name": "Gorilla", "name_th": "กอริลลา", "color": "#c97a3a",
		"hp": 8, "speed": 0.85, "damage": 2,
		"blurb": "Slow, huge and hits like a truck.", "blurb_th": "ช้าแต่ตัวใหญ่ ตีแรงเหมือนรถบรรทุก",
		"kit": "Bare fists", "kit_th": "มือเปล่า",
		"quest": "Smash the city gate", "quest_th": "ทุบประตูเมือง"},
]


static func find(id: String) -> Dictionary:
	for c in LIST:
		if str(c["id"]) == id:
			return c
	return LIST[0]
