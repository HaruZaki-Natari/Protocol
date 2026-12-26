extends RefCounted
## Ten save slots in user://saves. A game writes to its own slot: autosave every minute and SAVE in the pause menu.

const DIR := "user://saves"
const SLOTS := 10


static func path(slot: int) -> String:
	return "%s/slot_%02d.json" % [DIR, slot]


static func write(slot: int, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	data["saved_at"] = Time.get_unix_time_from_system()
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()


static func read(slot: int) -> Dictionary:
	if not FileAccess.file_exists(path(slot)):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path(slot)))
	return parsed if parsed is Dictionary else {}


static func delete(slot: int) -> void:
	if FileAccess.file_exists(path(slot)):
		DirAccess.remove_absolute(path(slot))


static func latest_slot() -> int:
	var best := -1
	var best_t := -1.0
	for i in SLOTS:
		var d := read(i)
		if not d.is_empty() and float(d.get("saved_at", 0.0)) > best_t:
			best_t = float(d["saved_at"])
			best = i
	return best


## An empty slot if there is one, otherwise the oldest save.
static func free_slot() -> int:
	var oldest := 0
	var oldest_t := INF
	for i in SLOTS:
		var d := read(i)
		if d.is_empty():
			return i
		var t := float(d.get("saved_at", 0.0))
		if t < oldest_t:
			oldest_t = t
			oldest = i
	return oldest
