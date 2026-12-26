class_name Loc
extends RefCounted

## Short UI strings in English (default) and Thai. Look up with Loc.t("key").
## The language is kept in GameSettings ("lang": "en" or "th").

const STR := {
	"mission": ["ACTIVE MISSION", "ภารกิจปัจจุบัน"],
	"kills": ["KILLS", "ศัตรูที่กำจัด"],
	"skill_points": ["SKILL POINTS", "แต้มสกิล"],
	"talk": ["Y: Talk", "Y: คุย"],
	"enter_car": ["Y: Enter car", "Y: ขึ้นรถ"],
	"exit_car": ["Y: Exit car", "Y: ลงจากรถ"],
	"options": ["OPTIONS", "ตั้งค่า"],
	"back": ["BACK", "กลับ"],
	"general": ["GENERAL", "ทั่วไป"],
	"language": ["Language", "ภาษา"],
	"audio": ["AUDIO", "เสียง"],
	"graphics": ["GRAPHICS", "กราฟิก"],
	"controls": ["CONTROLS", "ควบคุม"],
	"master_volume": ["Master volume", "ระดับเสียงรวม"],
	"sfx_volume": ["Sound effects", "เอฟเฟกต์เสียง"],
}


static func lang() -> String:
	return str(GameSettings.get_val("lang"))


static func t(key: String) -> String:
	var pair: Array = STR.get(key, [key, key])
	return str(pair[1]) if lang() == "th" else str(pair[0])
