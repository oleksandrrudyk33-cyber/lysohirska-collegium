extends Node
## Календар: три слоти на день, чотири сезони по 30 днів (рік = 120 днів).
## Свята, терміни плати й іспити описані в data/calendar.json.
## Якщо на цей слот призначена обов'язкова сюжетна сцена, час не рухається,
## доки її не зіграно (Story.blocking_scene()).

signal slot_changed
signal day_changed(day: int)
signal season_changed(season_index: int)
signal holiday_started(holiday_id: String)
signal blocked(scene_id: String)
signal year_ended

enum Slot { MORNING, DAY, EVENING }

const SLOT_NAMES := ["Ранок", "День", "Вечір"]
const SEASONS := ["Осінь", "Зима", "Весна", "Літо"]
const DAYS_PER_SEASON := 30
const SLEEP_MEMORY_RESTORE := 5
const DATA_PATH := "res://data/calendar.json"

var day: int = 1
var slot: int = Slot.MORNING
var total_days: int = 120
var holidays: Array = []
var tuition_dates: Array = []
var exams: Array = []


func _ready() -> void:
	_load_data()


func _load_data() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	total_days = int(parsed.get("total_days", 120))
	holidays = parsed.get("holidays", [])
	tuition_dates = parsed.get("tuition_due", [])
	exams = parsed.get("exams", [])


func reset() -> void:
	day = 1
	slot = Slot.MORNING
	slot_changed.emit()


## Рухає час на один слот. Повертає false, якщо шлях перекриває обов'язкова сцена.
func advance_slot() -> bool:
	var blocking: String = Story.blocking_scene()
	if blocking != "":
		blocked.emit(blocking)
		return false
	slot += 1
	if slot > Slot.EVENING:
		slot = Slot.MORNING
		_new_day()
	slot_changed.emit()
	return true


## Спати: проходить решту дня до ранку (зупиняється на обов'язковій сцені).
func sleep() -> bool:
	var start_day := day
	while day == start_day:
		if not advance_slot():
			return false
	return true


func _new_day() -> void:
	var old_season := season_index()
	day += 1
	GameState.restore_memory(SLEEP_MEMORY_RESTORE)
	Economy.on_new_day()
	day_changed.emit(day)
	if season_index() != old_season:
		Economy.on_new_season()
		season_changed.emit(season_index())
	var h := holiday_today()
	if not h.is_empty():
		GameState.restore_memory(int(h.get("memory_bonus", 0)))
		holiday_started.emit(h["id"])
	if day > total_days:
		year_ended.emit()


func season_index() -> int:
	return mini(floori(float(day - 1) / DAYS_PER_SEASON), SEASONS.size() - 1)


func season_name() -> String:
	return SEASONS[season_index()]


func day_of_season() -> int:
	return (day - 1) % DAYS_PER_SEASON + 1


func slot_name() -> String:
	return SLOT_NAMES[slot]


func holiday_today() -> Dictionary:
	for h in holidays:
		if int(h["day"]) == day:
			return h
	return {}


func date_text() -> String:
	return "%s, день %d (%d/%d) · %s" % [season_name(), day_of_season(), day, total_days, slot_name()]
