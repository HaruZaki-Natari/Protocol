extends RefCounted
## English (default) and Thai text. Language is chosen in Options.

const S := preload("res://scripts/settings.gd")

const STR := {
	"resume": ["RESUME", "เล่นต่อ"],
	"new_game": ["NEW GAME", "เกมใหม่"],
	"load_game": ["LOAD GAME", "โหลดเกม"],
	"load": ["LOAD", "โหลด"],
	"options": ["OPTIONS", "ตั้งค่า"],
	"multiplayer": ["MULTIPLAYER · SOON", "ผู้เล่นหลายคน · เร็วๆ นี้"],
	"quit": ["QUIT", "ออก"],
	"back": ["BACK", "กลับ"],
	"start": ["START", "เริ่ม"],
	"world_size": ["WORLD SIZE", "ขนาดโลก"],
	"seed": ["WORLD SEED", "รหัสโลก"],
	"random": ["RANDOM", "สุ่ม"],
	"choose_class": ["CHOOSE YOUR CLASS", "เลือกคลาส"],
	"small": ["SMALL", "เล็ก"],
	"normal": ["NORMAL", "ปกติ"],
	"large": ["LARGE", "ใหญ่"],
	"kit": ["Starting kit", "ของติดตัว"],
	"quest": ["Side quest", "ภารกิจข้างเคียง"],
	"status": ["STATUS", "สถานะ"],
	"map": ["MAP", "แผนที่"],
	"settings": ["SETTINGS", "ตั้งค่า"],
	"continue": ["CONTINUE", "ไปต่อ"],
	"save": ["SAVE", "บันทึก"],
	"title": ["TITLE", "หน้าหลัก"],
	"language": ["LANGUAGE", "ภาษา"],
	"left_hand": ["LEFT-HANDED LAYOUT", "จัดปุ่มถนัดซ้าย"],
	"hints": ["SHOW HINTS", "แสดงคำแนะนำ"],
	"touch_note": ["Left stick moves · ATK attacks · MENU opens this menu", "ก้านซ้ายเดิน · ATK โจมตี · MENU เปิดเมนู"],
	"on": ["ON", "เปิด"],
	"off": ["OFF", "ปิด"],
	"no_save": ["No saves yet", "ยังไม่มีเซฟ"],
	"slot": ["Slot", "ช่อง"],
	"slot_empty": ["Empty", "ว่าง"],
	"delete": ["DEL", "ลบ"],
	"saved": ["Game saved", "บันทึกแล้ว"],
	"respawned": ["Knocked out. Back home.", "สลบ กลับถึงบ้านแล้ว"],
	"hint_move": ["Left stick: move    ATK: attack", "ก้านซ้าย: เดิน    ATK: โจมตี"],
	"hp": ["HP", "HP"],
	"speed": ["Speed", "ความเร็ว"],
	"damage": ["Damage", "ความแรง"],
	"kills": ["Slimes defeated", "สไลม์ที่กำจัด"],
	"tiles": ["tiles", "ช่อง"],
	"english": ["ENGLISH", "ENGLISH"],
	"thai": ["ไทย", "ไทย"],
}


static func t(key: String) -> String:
	var pair: Array = STR.get(key, [key, key])
	return str(pair[1]) if S.lang == "th" else str(pair[0])


static func pair(en: String, th: String) -> String:
	return th if S.lang == "th" else en
