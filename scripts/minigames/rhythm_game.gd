class_name RhythmGame
extends MiniGame
## Ритм: ноти падають по доріжках. Ужито для «Співи й вода», сопілки на Покрову,
## колядки, гопака Вовка й фінального проголошення.
## Час — у секундах від початку; UI передає свій час у hit()/update().

const WINDOW_PERFECT := 0.08
const WINDOW_GOOD := 0.18

var notes: Array = []  # {t, lane, state: "wait"|"perfect"|"good"|"miss"}
var threshold: float = 0.6
var combo: int = 0
var best_combo: int = 0
var lanes: int = 3


## pattern: рядок біт, наприклад "1 0 2 . 1 1", де . — пауза, число — доріжка.
static func from_pattern(game_id: String, pattern: String, bpm: float, thr: float = 0.6) -> RhythmGame:
	var g := RhythmGame.new()
	g.id = game_id
	g.threshold = thr
	var beat := 60.0 / bpm
	var i := 0
	for tok in pattern.split(" ", false):
		if tok != ".":
			var lane := int(tok)
			g.notes.append({"t": (i + 1) * beat, "lane": lane, "state": "wait"})
			g.lanes = maxi(g.lanes, lane + 1)
		i += 1
	return g


static func from_chart(name: String) -> RhythmGame:
	var f := FileAccess.open("res://data/minigames/charts.json", FileAccess.READ)
	if f == null:
		return null
	var charts: Dictionary = JSON.parse_string(f.get_as_text())
	if not charts.has(name):
		return null
	var c: Dictionary = charts[name]
	return from_pattern(name, c["pattern"], float(c["bpm"]), float(c.get("threshold", 0.6)))


func duration() -> float:
	return 0.0 if notes.is_empty() else float(notes[-1]["t"]) + 1.0


## Повертає "perfect" | "good" | "miss" (хибний натиск) для найближчої активної ноти доріжки.
func hit(time: float, lane: int) -> String:
	if finished:
		return "miss"
	var best := -1
	var best_d := 999.0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if n["state"] != "wait" or n["lane"] != lane:
			continue
		var d := absf(float(n["t"]) - time)
		if d < best_d:
			best_d = d
			best = i
	if best < 0 or best_d > WINDOW_GOOD:
		combo = 0
		return "miss"
	var grade := "perfect" if best_d <= WINDOW_PERFECT else "good"
	notes[best]["state"] = grade
	combo += 1
	best_combo = maxi(best_combo, combo)
	_check_end(time)
	return grade


## Викликається щокадру: нотам, що пройшли вікно, ставить "miss".
func update(time: float) -> void:
	if finished:
		return
	for n in notes:
		if n["state"] == "wait" and time - float(n["t"]) > WINDOW_GOOD:
			n["state"] = "miss"
			combo = 0
	_check_end(time)


func _check_end(_time: float) -> void:
	for n in notes:
		if n["state"] == "wait":
			return
	var s := accuracy()
	finish(s >= threshold, s)


func accuracy() -> float:
	if notes.is_empty():
		return 1.0
	var pts := 0.0
	for n in notes:
		match n["state"]:
			"perfect":
				pts += 1.0
			"good":
				pts += 0.6
	return pts / notes.size()


func auto_solve() -> void:
	for n in notes:
		n["state"] = "perfect"
	finish(true, 1.0)
