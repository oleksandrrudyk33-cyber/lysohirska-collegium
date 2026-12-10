extends Node
## Глобальний стан гри: гроші, пам'ять роду, прапори, довіра, склади Імені вітру.
## Валюта: талан (золото) = 10 місячок (срібло) = 100 дрібок (мідь).
## Усі гроші зберігаються в дрібках, щоб не було дробових значень.
## Весь стан серіалізується через to_dict()/from_dict() (див. SaveSystem).

signal money_changed
signal memory_changed
signal flag_changed(key: String, value: Variant)
signal trust_changed(who: String, value: int)
signal syllable_changed
signal word_changed
signal house_changed

const DRIBKY_PER_MISYACHKA := 10
const DRIBKY_PER_TALAN := 100
const MEMORY_MAX := 100

## Пороги пам'яті (див. docs/DESIGN.md).
const TIER_COLD := 70
const TIER_GAPS := 40
const TIER_FORGET := 15

const HOUSES := ["verba", "vovk", "polyn", "hrim"]
const HOUSE_NAMES := {"verba": "Верба", "vovk": "Вовк", "polyn": "Полин", "hrim": "Грім"}
const SYLLABLES_TOTAL := 7
const TRUST_MAX := 5
const FRIENDS := ["ruta", "hordii", "lukia", "pylypko", "mokryna"]

var hero_name: String = ""
var dribky: int = 15 * DRIBKY_PER_TALAN  # старт: 15 талан
var memory: int = MEMORY_MAX
## Скільки згадок зараз у заставі (зменшує стелю пам'яті).
var pawned_memories: int = 0
var house: String = ""
var house_points: Dictionary = {"verba": 0, "vovk": 0, "polyn": 0, "hrim": 0}
var stats: Dictionary = {"knowledge": 1, "courage": 1, "cunning": 1, "empathy": 1}
var flags: Dictionary = {}
var counters: Dictionary = {}
var trust: Dictionary = {}
## Склади Імені вітру: номер (1..7) -> "have" | "stolen".
var syllables: Dictionary = {}
## Вивчені Слова (id) і втрачені (з книги/забуті).
var known_words: Array = []
var lost_words: Array = []
## Рівні ремесел (id ремесла -> 1..5) і досвід.
var craft_levels: Dictionary = {}
var craft_xp: Dictionary = {}
var inventory: Dictionary = {}
var done_scenes: Dictionary = {}
var journal: Array = []


func reset() -> void:
	hero_name = ""
	dribky = 15 * DRIBKY_PER_TALAN
	memory = MEMORY_MAX
	pawned_memories = 0
	house = ""
	house_points = {"verba": 0, "vovk": 0, "polyn": 0, "hrim": 0}
	stats = {"knowledge": 1, "courage": 1, "cunning": 1, "empathy": 1}
	flags = {}
	counters = {}
	trust = {}
	syllables = {}
	known_words = []
	lost_words = []
	craft_levels = {}
	craft_xp = {}
	inventory = {}
	done_scenes = {}
	journal = []
	money_changed.emit()
	memory_changed.emit()


# ---------- прапори й лічильники ----------

func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value
	flag_changed.emit(key, value)


func unset_flag(key: String) -> void:
	flags.erase(key)
	flag_changed.emit(key, false)


func flag(key: String) -> bool:
	return bool(flags.get(key, false))


func flag_value(key: String, default: Variant = null) -> Variant:
	return flags.get(key, default)


func counter(key: String) -> int:
	return int(counters.get(key, 0))


func add_counter(key: String, amount: int) -> int:
	counters[key] = counter(key) + amount
	return counters[key]


func set_counter(key: String, value: int) -> void:
	counters[key] = value


# ---------- довіра ----------

func trust_of(who: String) -> int:
	return int(trust.get(who, 0))


func add_trust(who: String, amount: int) -> int:
	var value: int = clampi(trust_of(who) + amount, -3, TRUST_MAX)
	trust[who] = value
	trust_changed.emit(who, value)
	return value


# ---------- дім і характеристики ----------

func add_house_points(h: String, amount: int) -> void:
	if not house_points.has(h):
		return
	house_points[h] += amount


## Дім з найбільшою кількістю очок. При рівності перемагає той, що раніше в списку HOUSES.
func leading_house() -> String:
	var best: String = HOUSES[0]
	for h in HOUSES:
		if house_points[h] > house_points[best]:
			best = h
	return best


func set_house(h: String) -> void:
	house = h
	house_changed.emit()


func house_name() -> String:
	return HOUSE_NAMES.get(house, "")


func add_stat(stat: String, amount: int) -> void:
	stats[stat] = int(stats.get(stat, 0)) + amount


# ---------- склади Імені вітру ----------

func give_syllable(n: int) -> void:
	if syllables.get(n, "") == "stolen":
		return
	syllables[n] = "have"
	syllable_changed.emit()


func steal_syllable(n: int) -> void:
	syllables[n] = "stolen"
	syllable_changed.emit()


func has_syllable(n: int) -> bool:
	return syllables.get(n, "") == "have"


func syllable_count() -> int:
	var c := 0
	for k in syllables:
		if syllables[k] == "have":
			c += 1
	return c


func stolen_count() -> int:
	var c := 0
	for k in syllables:
		if syllables[k] == "stolen":
			c += 1
	return c


# ---------- Слова ----------

func learn_word(word_id: String) -> void:
	lost_words.erase(word_id)
	if not known_words.has(word_id):
		known_words.append(word_id)
		word_changed.emit()


func lose_word(word_id: String) -> void:
	if known_words.has(word_id):
		known_words.erase(word_id)
		lost_words.append(word_id)
		word_changed.emit()


func knows_word(word_id: String) -> bool:
	return known_words.has(word_id)


## Детерміноване за зерном вивчене Слово, що буде втрачене.
func pick_word_to_lose(seed_value: int) -> String:
	if known_words.is_empty():
		return ""
	return known_words[seed_value % known_words.size()]


# ---------- ремесла ----------

const CRAFT_XP_STEPS := [0, 5, 12, 22, 35]  # накопичений досвід для рівнів 1..5


func craft_level(craft_id: String) -> int:
	return int(craft_levels.get(craft_id, 0))


func level_for_xp(xp: int) -> int:
	var level := 0
	for i in CRAFT_XP_STEPS.size():
		if xp >= CRAFT_XP_STEPS[i]:
			level = i + 1
	return level


func learn_craft(craft_id: String) -> void:
	if craft_level(craft_id) == 0:
		craft_levels[craft_id] = 1
		craft_xp[craft_id] = 0


## Практика в слоті: платить за роботу й дає досвід. Повертає новий рівень.
func practice_craft(craft: Craft, quality: float = 1.0) -> int:
	learn_craft(craft.id)
	var level: int = craft_level(craft.id)
	add_money(roundi(craft.income_dribky(level) * clampf(quality, 0.5, 1.5)))
	var xp: int = int(craft_xp.get(craft.id, 0)) + 1
	craft_xp[craft.id] = xp
	craft_levels[craft.id] = mini(craft.max_level, maxi(level, level_for_xp(xp)))
	return craft_levels[craft.id]


# ---------- гроші ----------

func add_money(amount_dribky: int) -> void:
	dribky += amount_dribky
	money_changed.emit()


func add_talan(amount: int) -> void:
	add_money(amount * DRIBKY_PER_TALAN)


func can_afford(amount_dribky: int) -> bool:
	return dribky >= amount_dribky


func spend_money(amount_dribky: int) -> bool:
	if not can_afford(amount_dribky):
		return false
	dribky -= amount_dribky
	money_changed.emit()
	return true


func money_text() -> String:
	var talany: int = dribky / DRIBKY_PER_TALAN
	var rest: int = dribky % DRIBKY_PER_TALAN
	var misyachky: int = rest / DRIBKY_PER_MISYACHKA
	var drib: int = rest % DRIBKY_PER_MISYACHKA
	return "%d т. %d м. %d д." % [talany, misyachky, drib]


# ---------- пам'ять роду ----------

func memory_cap() -> int:
	return MEMORY_MAX - pawned_memories


func spend_memory(cost: int) -> bool:
	if cost > memory:
		return false
	memory -= cost
	memory_changed.emit()
	return true


func restore_memory(amount: int) -> void:
	memory = clampi(memory + amount, 0, memory_cap())
	memory_changed.emit()


## Зміна пам'яті зі знаком: від'ємне — витрата (може піти в нуль), додатнє — відновлення.
func change_memory(delta: int) -> void:
	if delta >= 0:
		restore_memory(delta)
	else:
		memory = maxi(0, memory + delta)
		memory_changed.emit()


## 0 — ясна, 1 — холодніші знайомі, 2 — пропуски, 3 — забуваєш Слова.
func memory_tier() -> int:
	if memory < TIER_FORGET:
		return 3
	if memory < TIER_GAPS:
		return 2
	if memory < TIER_COLD:
		return 1
	return 0


func memory_tier_text() -> String:
	match memory_tier():
		3:
			return "Ти забуваєш вивчені Слова"
		2:
			return "У розмовах з'являються пропуски"
		1:
			return "Знайомі говорять холодніше"
	return "Пам'ять ясна"


# ---------- журнал ----------

func add_journal(text: String) -> void:
	journal.append({"day": Calendar.day, "text": text})


# ---------- серіалізація ----------

func to_dict() -> Dictionary:
	return {
		"hero_name": hero_name,
		"dribky": dribky,
		"memory": memory,
		"pawned_memories": pawned_memories,
		"house": house,
		"house_points": house_points.duplicate(),
		"stats": stats.duplicate(),
		"flags": flags.duplicate(),
		"counters": counters.duplicate(),
		"trust": trust.duplicate(),
		"syllables": _int_keys_to_str(syllables),
		"known_words": known_words.duplicate(),
		"lost_words": lost_words.duplicate(),
		"craft_levels": craft_levels.duplicate(),
		"craft_xp": craft_xp.duplicate(),
		"inventory": inventory.duplicate(),
		"done_scenes": done_scenes.duplicate(),
		"journal": journal.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	reset()
	hero_name = d.get("hero_name", "")
	dribky = int(d.get("dribky", dribky))
	memory = int(d.get("memory", memory))
	pawned_memories = int(d.get("pawned_memories", 0))
	house = d.get("house", "")
	house_points = _merge(house_points, d.get("house_points", {}))
	stats = _merge(stats, d.get("stats", {}))
	flags = d.get("flags", {}).duplicate()
	counters = _ints(d.get("counters", {}))
	trust = _ints(d.get("trust", {}))
	syllables = {}
	var raw: Dictionary = d.get("syllables", {})
	for k in raw:
		syllables[int(k)] = raw[k]
	known_words = d.get("known_words", []).duplicate()
	lost_words = d.get("lost_words", []).duplicate()
	craft_levels = _ints(d.get("craft_levels", {}))
	craft_xp = _ints(d.get("craft_xp", {}))
	inventory = _ints(d.get("inventory", {}))
	done_scenes = d.get("done_scenes", {}).duplicate()
	journal = d.get("journal", []).duplicate(true)
	money_changed.emit()
	memory_changed.emit()
	syllable_changed.emit()
	house_changed.emit()


func _int_keys_to_str(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[str(k)] = src[k]
	return out


func _ints(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[k] = int(src[k])
	return out


func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in over:
		out[k] = int(over[k])
	return out
