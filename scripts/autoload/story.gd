extends Node
## Сюжетний рушій: розклад сцен, блокування часу обов'язковими сценами,
## квести, завершення гри. Дані — data/story/chapters.json, quests.json.
##
## Сцена: {id, file, label, day, slot, mandatory, slot_cost, requires, after, title}
##  - day/slot: з якого моменту сцена «настала»
##  - mandatory: настала й не зіграна => Calendar.advance_slot() заблоковано
##  - slot_cost: скільки слотів споживає (0 для ланцюжка сцен підряд)
##  - requires: умова-вираз (як у діалогах); якщо хибна, сцена пропускається
##  - after: id сцени, що має бути зіграна раніше

signal scene_available(scene_id: String)
signal scene_completed(scene_id: String)
signal chapter_completed(chapter_id: String)
signal quest_changed(quest_id: String, state: String)
signal game_finished(ending_id: String)

const CHAPTERS_PATH := "res://data/story/chapters.json"
const QUESTS_PATH := "res://data/story/quests.json"
const EVENTS_PATH := "res://data/story/events.json"
const EVENT_CHANCE := 0.35
const DIALOGUE_DIR := "res://data/dialogues/"

var chapters: Array = []
var scenes: Dictionary = {}  # id -> scene (з полем chapter)
var scene_order: Array = []
var quests: Dictionary = {}
var events: Array = []
var unlocked: Dictionary = {}  # id необов'язкових сцен, відкритих командою @unlock
var finished_ending: String = ""
var current_scene_id: String = ""
var _env := DialogueEnv.new()
var _expr_cache: Dictionary = {}


func _ready() -> void:
	_load()
	Dialogue.scene_finished.connect(_on_dialogue_finished)
	Dialogue.ending_reached.connect(_on_ending)
	Economy.tuition_paid.connect(_on_tuition_paid)


func _load() -> void:
	chapters = _read_json(CHAPTERS_PATH, [])
	scenes = {}
	scene_order = []
	for ch in chapters:
		for s in ch["scenes"]:
			s["chapter"] = ch["id"]
			s["mandatory"] = bool(s.get("mandatory", true))
			s["slot_cost"] = int(s.get("slot_cost", 1))
			s["slot"] = int(s.get("slot", 0))
			s["day"] = int(s.get("day", 1))
			scenes[s["id"]] = s
			scene_order.append(s["id"])
	events = _read_json(EVENTS_PATH, [])
	var q: Variant = _read_json(QUESTS_PATH, {})
	quests = q if typeof(q) == TYPE_DICTIONARY else {}


func _read_json(path: String, fallback: Variant) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return fallback
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return fallback if parsed == null else parsed


func reset() -> void:
	unlocked = {}
	finished_ending = ""
	current_scene_id = ""


# ---------- розклад ----------

func is_done(scene_id: String) -> bool:
	return GameState.done_scenes.has(scene_id)


func _cond(expr: String) -> bool:
	if expr == "":
		return true
	var e: Expression
	if _expr_cache.has(expr):
		e = _expr_cache[expr]
	else:
		e = Expression.new()
		if e.parse(expr) != OK:
			push_error("Умова сцени '%s': %s" % [expr, e.get_error_text()])
			return false
		_expr_cache[expr] = e
	var r: Variant = e.execute([], _env, false)
	return false if e.has_execute_failed() else bool(r)


## Чи настав момент сцени (за календарем).
func _time_reached(s: Dictionary) -> bool:
	if Calendar.day > int(s["day"]):
		return true
	return Calendar.day == int(s["day"]) and Calendar.slot >= int(s["slot"])


## Чи сцену можна зіграти зараз (настала, умови, залежності).
func is_available(scene_id: String) -> bool:
	if not scenes.has(scene_id) or is_done(scene_id):
		return false
	var s: Dictionary = scenes[scene_id]
	if not s["mandatory"] and bool(s.get("unlock_required", false)) and not unlocked.has(scene_id):
		return false
	if not _time_reached(s):
		return false
	if s.has("until") and Calendar.day > int(s["until"]):
		return false
	var after: String = s.get("after", "")
	if after != "" and not is_done(after):
		return false
	return _cond(s.get("requires", ""))


## Перша обов'язкова сцена, що настала й не зіграна. Вона блокує час.
func blocking_scene() -> String:
	if finished_ending != "":
		return ""
	for id in scene_order:
		var s: Dictionary = scenes[id]
		if s["mandatory"] and is_available(id):
			return id
	return ""


## Необов'язкові сцени, доступні зараз (події в локаціях, побічні лінії).
func optional_scenes() -> Array:
	var out: Array = []
	for id in scene_order:
		if not scenes[id]["mandatory"] and is_available(id):
			out.append(id)
	return out


func unlock_scene(scene_id: String) -> void:
	unlocked[scene_id] = true


func scene_info(scene_id: String) -> Dictionary:
	return scenes.get(scene_id, {})


## Запускає сцену. UI слухає сигнали Dialogue і викликає advance()/choose().
func begin(scene_id: String) -> bool:
	if not scenes.has(scene_id) or Dialogue.is_active():
		return false
	var s: Dictionary = scenes[scene_id]
	current_scene_id = scene_id
	return Dialogue.start(DIALOGUE_DIR + s["file"] + ".dlg", s["label"], scene_id)


func begin_next_mandatory() -> bool:
	var id := blocking_scene()
	return id != "" and begin(id)


func _on_dialogue_finished(id: String) -> void:
	if id.begins_with("event:"):
		var eid := id.substr(6)
		GameState.set_flag("event_done_" + eid)
		scene_completed.emit(id)
		if finished_ending == "":
			Calendar.advance_slot()
		return
	if not scenes.has(id):
		return
	var s: Dictionary = scenes[id]
	if not bool(s.get("repeat", false)):
		GameState.done_scenes[id] = Calendar.day
	current_scene_id = ""
	scene_completed.emit(id)
	_check_chapter(s["chapter"])
	if finished_ending == "":
		for i in int(s["slot_cost"]):
			if not Calendar.advance_slot():
				break


func _check_chapter(chapter_id: String) -> void:
	for ch in chapters:
		if ch["id"] != chapter_id:
			continue
		for s in ch["scenes"]:
			if s["mandatory"] and not is_done(s["id"]) and _cond(s.get("requires", "")):
				return
		var flag_name := "chapter_done_" + chapter_id
		if not GameState.flag(flag_name):
			GameState.set_flag(flag_name)
			chapter_completed.emit(chapter_id)


func current_chapter() -> Dictionary:
	for ch in chapters:
		for s in ch["scenes"]:
			if s["mandatory"] and not is_done(s["id"]) and _cond(s.get("requires", "")):
				return ch
	return {}


func chapter_progress() -> Dictionary:
	var done := 0
	for ch in chapters:
		if GameState.flag("chapter_done_" + ch["id"]):
			done += 1
	return {"done": done, "total": chapters.size()}


# ---------- випадкові події ----------

func _event_eligible(e: Dictionary) -> bool:
	if bool(e.get("once", true)) and GameState.flag("event_done_" + e["id"]):
		return false
	if Calendar.season_index() < int(e.get("season_from", 0)) or Calendar.season_index() > int(e.get("season_to", 3)):
		return false
	if Calendar.day < int(e.get("day_from", 1)) or Calendar.day > int(e.get("day_to", 999)):
		return false
	var sl: int = int(e.get("slot", -1))
	if sl >= 0 and sl != Calendar.slot:
		return false
	return _cond(e.get("requires", ""))


## Детермінована (за днем і слотом) подія для вільного слота. "" — нічого не сталося.
## Викликається UI на початку вільного слота, коли обов'язкових сцен немає.
func roll_event() -> String:
	if finished_ending != "" or blocking_scene() != "":
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = Calendar.day * 131 + Calendar.slot * 17 + GameState.counter("event_salt")
	if rng.randf() > EVENT_CHANCE:
		return ""
	var pool: Array = []
	var total := 0.0
	for e in events:
		if _event_eligible(e):
			pool.append(e)
			total += float(e.get("weight", 1.0))
	if pool.is_empty():
		return ""
	var pick := rng.randf() * total
	for e in pool:
		pick -= float(e.get("weight", 1.0))
		if pick <= 0.0:
			return e["id"]
	return pool[-1]["id"]


func begin_event(event_id: String) -> bool:
	if Dialogue.is_active():
		return false
	for e in events:
		if e["id"] == event_id:
			return Dialogue.start(DIALOGUE_DIR + e["file"] + ".dlg", e["label"], "event:" + event_id)
	return false


# ---------- кубок домів ----------

## Очки домів за рік: власні справи героя (@add cup_<дім> N) + детерміновані очки інших.
func cup_points(house_id: String) -> int:
	var idx: int = GameState.HOUSES.find(house_id)
	var npc := 0
	for season in range(Calendar.season_index() + 1):
		npc += 9 + (idx * 3 + season * 2) % 5
	return npc + GameState.counter("cup_" + house_id)


func cup_standings() -> Array:
	var out: Array = []
	for h in GameState.HOUSES:
		out.append({"house": h, "points": cup_points(h)})
	out.sort_custom(func(a, b): return a["points"] > b["points"])
	return out


# ---------- квести ----------

func start_quest(quest_id: String) -> void:
	if not quests.has(quest_id):
		push_warning("Невідомий квест: " + quest_id)
	if GameState.flag_value("quest_" + quest_id, "") == "":
		GameState.set_flag("quest_" + quest_id, "active")
		quest_changed.emit(quest_id, "active")


func finish_quest(quest_id: String) -> void:
	GameState.set_flag("quest_" + quest_id, "done")
	quest_changed.emit(quest_id, "done")


func quest_state(quest_id: String) -> String:
	return str(GameState.flag_value("quest_" + quest_id, ""))


func active_quests() -> Array:
	var out: Array = []
	for id in quests:
		if quest_state(id) == "active":
			out.append(id)
	return out


# ---------- завершення ----------

func _on_tuition_paid(semester: int) -> void:
	if semester >= 2:
		finish_quest("tuition")


func _on_ending(ending_id: String) -> void:
	finished_ending = ending_id
	finish_quest("name_of_wind")
	game_finished.emit(ending_id)


## Які кінцівки доступні гравцеві в сцені вибору (перевіряється і діалогами).
func available_endings() -> Array:
	var out: Array = ["silence"]
	var told: bool = GameState.flag("told_beregynia") or GameState.flag("told_friends")
	var gave: bool = GameState.flag("gave_syllables") or GameState.flag("deal_with_kornii")
	if GameState.syllable_count() >= 6 and told and not gave and GameState.memory >= GameState.TIER_FORGET:
		out.append("true_name")
	out.append("return")
	return out


func to_dict() -> Dictionary:
	return {"unlocked": unlocked.duplicate(), "ending": finished_ending}


func from_dict(d: Dictionary) -> void:
	reset()
	unlocked = d.get("unlocked", {}).duplicate()
	finished_ending = d.get("ending", "")
