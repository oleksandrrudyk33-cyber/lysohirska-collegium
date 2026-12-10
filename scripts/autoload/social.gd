extends Node
## Стосунки: вечори з друзями, довіра 0..5, подарунки. Дані — data/story/social.json.
##
## Бейт: {id, friend, file, label, min_trust, season_from, requires, gain}
## Один вечір із другом на день: +5 до пам'яті, +довіра, займає слот «Вечір».

signal hangout_started(friend: String, beat_id: String)

const DATA_PATH := "res://data/story/social.json"

var beats: Array = []
var likes: Dictionary = {}
var last_hangout_day: int = -1
var _env := DialogueEnv.new()


func _ready() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			beats = d.get("beats", [])
			likes = d.get("likes", {})
	Dialogue.scene_finished.connect(_on_finished)


func reset() -> void:
	last_hangout_day = -1


func _done_key(beat_id: String) -> String:
	return "social_" + beat_id


func is_done(beat_id: String) -> bool:
	return GameState.flag(_done_key(beat_id))


func _cond(expr: String) -> bool:
	if expr == "":
		return true
	var e := Expression.new()
	if e.parse(expr) != OK:
		return false
	var r: Variant = e.execute([], _env, false)
	return false if e.has_execute_failed() else bool(r)


## Наступний доступний бейт для друга або {}.
func next_beat(friend: String) -> Dictionary:
	for b in beats:
		if b["friend"] != friend or is_done(b["id"]):
			continue
		if GameState.trust_of(friend) < int(b.get("min_trust", 0)):
			continue
		if Calendar.season_index() < int(b.get("season_from", 0)):
			continue
		if int(b.get("day_from", 1)) > Calendar.day:
			continue
		if not _cond(b.get("requires", "")):
			continue
		return b
	return {}


func can_hang_out(friend: String) -> bool:
	if Calendar.slot != Calendar.Slot.EVENING or last_hangout_day == Calendar.day:
		return false
	return not next_beat(friend).is_empty()


func friends_available() -> Array:
	var out: Array = []
	for f in GameState.FRIENDS:
		if can_hang_out(f):
			out.append(f)
	return out


func hang_out(friend: String) -> bool:
	if not can_hang_out(friend) or Dialogue.is_active():
		return false
	var b := next_beat(friend)
	last_hangout_day = Calendar.day
	hangout_started.emit(friend, b["id"])
	return Dialogue.start("res://data/dialogues/social_%s.dlg" % friend, b["label"], "social:" + b["id"])


func _on_finished(id: String) -> void:
	if not id.begins_with("social:"):
		return
	var beat_id := id.substr(7)
	GameState.set_flag(_done_key(beat_id))
	for b in beats:
		if b["id"] == beat_id:
			GameState.add_trust(b["friend"], int(b.get("gain", 1)))
			break
	GameState.restore_memory(5)
	Calendar.advance_slot()


## Подарунок: +1 довіри, якщо другові подобається (раз на сезон на друга).
func gift(friend: String, item: String) -> bool:
	if int(GameState.inventory.get(item, 0)) < 1:
		return false
	var key := "gift_%s_%d" % [friend, Calendar.season_index()]
	if GameState.flag(key):
		return false
	GameState.inventory[item] -= 1
	GameState.set_flag(key)
	if likes.get(friend, []).has(item):
		GameState.add_trust(friend, 1)
		return true
	return false


func to_dict() -> Dictionary:
	return {"last": last_hangout_day}


func from_dict(d: Dictionary) -> void:
	last_hangout_day = int(d.get("last", -1))
