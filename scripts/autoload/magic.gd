extends Node
## Магія: Слово · Знак · Стихія. Чиста логіка, без візуалу.
## Ціна — у згадках (див. docs/DESIGN.md): слово 1, слово+знак+стихія 3,
## закляття справжнього імені 10, великий ритуал 25.

signal spell_cast(result: Dictionary)

const DATA_PATH := "res://data/words.json"

var words: Dictionary = {}
var signs: Array = []
var sign_names: Dictionary = {}
var elements: Array = []
var element_names: Dictionary = {}
var costs: Dictionary = {"word": 1, "full": 3, "true_name": 10, "ritual": 25}
var spells: Array = []


func _ready() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			words = d.get("words", {})
			signs = d.get("signs", [])
			sign_names = d.get("sign_names", {})
			elements = d.get("elements", [])
			element_names = d.get("element_names", {})
			costs = d.get("costs", costs)
	_load_spells()


func _load_spells() -> void:
	spells = []
	var dir := DirAccess.open("res://data/spells")
	if dir == null:
		return
	for entry in dir.get_files():
		var file := entry.trim_suffix(".remap")
		if file.ends_with(".tres"):
			var s: Resource = load("res://data/spells/" + file)
			if s is Spell:
				spells.append(s)


func find_spell(word_id: String, sign_id: String, element_id: String) -> Spell:
	for s in spells:
		if s.word == word_id and s.sign == sign_id and s.element == element_id:
			return s
	return null


func cost_of(sign_id: String, element_id: String, true_name: String, ritual: bool) -> int:
	if ritual:
		return int(costs["ritual"])
	if true_name != "":
		return int(costs["true_name"])
	if sign_id != "" and element_id != "":
		return int(costs["full"])
	return int(costs["word"])


## Накладає закляття. Повертає {ok, reason, cost, spell, text}.
## reason: unknown_word | forgotten | incomplete | bad_sign | bad_element | no_memory
func cast(word_id: String, sign_id: String = "", element_id: String = "", true_name: String = "", ritual: bool = false) -> Dictionary:
	var result := {"ok": false, "reason": "", "cost": 0, "spell": null, "text": ""}
	if not words.has(word_id) or not GameState.knows_word(word_id):
		result["reason"] = "unknown_word"
		return _finish(result)
	if GameState.memory_tier() >= 3:
		GameState.lose_word(word_id)
		GameState.set_flag("lost_word")
		GameState.set_flag("lost_word_id", word_id)
		result["reason"] = "forgotten"
		result["text"] = "Слово вислизає з пам'яті."
		return _finish(result)
	var free := GameState.flag("kupala_free")
	if (sign_id == "") != (element_id == ""):
		result["reason"] = "incomplete"
		return _finish(result)
	if sign_id != "" and not (signs.has(sign_id) and GameState.flag("sign_" + sign_id)):
		result["reason"] = "bad_sign"
		return _finish(result)
	if element_id != "" and not (elements.has(element_id) and GameState.flag("element_" + element_id)):
		result["reason"] = "bad_element"
		return _finish(result)
	var cost := cost_of(sign_id, element_id, true_name, ritual)
	if free:
		cost = 0
	if not GameState.spend_memory(cost):
		result["reason"] = "no_memory"
		result["cost"] = cost
		return _finish(result)
	result["ok"] = true
	result["cost"] = cost
	var spell := find_spell(word_id, sign_id, element_id)
	result["spell"] = spell
	if spell != null:
		result["text"] = spell.description
	else:
		result["text"] = "%s: %s" % [words[word_id]["name"], words[word_id]["desc"]]
	return _finish(result)


func _finish(result: Dictionary) -> Dictionary:
	spell_cast.emit(result)
	return result


## Забування Слів на межі 15 згадок: перевіряється раз на день (вночі).
func nightly_forgetting() -> String:
	if GameState.memory_tier() < 3:
		return ""
	var w := GameState.pick_word_to_lose(Calendar.day)
	if w != "":
		GameState.lose_word(w)
		GameState.set_flag("lost_word")
		GameState.set_flag("lost_word_id", w)
	return w


## Лука повертає втрачене Слово на уроці.
func relearn(word_id: String) -> bool:
	if GameState.lost_words.has(word_id):
		GameState.learn_word(word_id)
		return true
	return false
