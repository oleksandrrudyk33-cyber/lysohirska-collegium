extends Node
## Верхній рівень: нова гра, збереження й завантаження (user://saves/slotN.json).

signal new_game_started
signal saved(slot: int)
signal loaded(slot: int)

const SAVE_DIR := "user://saves/"
const SAVE_VERSION := 1
const AUTO_SLOT := 0


func new_game() -> void:
	GameState.reset()
	Calendar.reset()
	Economy.reset()
	Story.reset()
	Social.reset()
	Dialogue.history = []
	new_game_started.emit()


func snapshot() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"calendar": {"day": Calendar.day, "slot": Calendar.slot},
		"state": GameState.to_dict(),
		"economy": Economy.to_dict(),
		"story": Story.to_dict(),
		"social": Social.to_dict(),
	}


func restore(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION:
		return false
	if not data.get("state") is Dictionary or not data.get("calendar") is Dictionary:
		return false
	var date: Dictionary = data["calendar"]
	if int(date.get("day", 0)) < 1 or int(date.get("day", 0)) > Calendar.total_days + 1 or int(date.get("slot", -1)) not in [0, 1, 2]:
		return false
	for section in ["economy", "story", "social"]:
		if not data.get(section, {}) is Dictionary:
			return false
	GameState.from_dict(data["state"])
	Economy.from_dict(data.get("economy", {}))
	Story.from_dict(data.get("story", {}))
	Social.from_dict(data.get("social", {}))
	Calendar.day = int(data["calendar"]["day"])
	Calendar.slot = int(data["calendar"]["slot"])
	Calendar.slot_changed.emit()
	return true


func slot_path(slot: int) -> String:
	return SAVE_DIR + "slot%d.json" % slot


func save_game(slot: int = 1) -> bool:
	if Dialogue.is_active():
		return false  # зберігатися можна лише поза діалогом
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(snapshot(), "\t"))
	f.flush()
	f.close()
	saved.emit(slot)
	return true


func load_game(slot: int = 1) -> bool:
	var f := FileAccess.open(slot_path(slot), FileAccess.READ)
	if f == null:
		return false
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not restore(d):
		return false
	loaded.emit(slot)
	return true


func has_save(slot: int = 1) -> bool:
	return FileAccess.file_exists(slot_path(slot))
