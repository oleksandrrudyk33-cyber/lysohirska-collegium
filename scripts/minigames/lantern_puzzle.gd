class_name LanternPuzzle
extends MiniGame
## Колядка-зв'язок (розділ 5): чотири ліхтарі на узгір'ї, треба з'єднати їх
## у порядку мелодії. Кожен ліхтар має ноту; послідовність відома з колядки.

var sequence: Array = [2, 0, 3, 1]  # індекси ліхтарів у порядку мелодії
var progress: int = 0
var mistakes: int = 0
var max_mistakes: int = 3


static func generate(game_id: String, seed_value: int, count: int = 4) -> LanternPuzzle:
	var p := LanternPuzzle.new()
	p.id = game_id
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	p.sequence = range(count)
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = p.sequence[i]
		p.sequence[i] = p.sequence[j]
		p.sequence[j] = tmp
	return p


func light(lantern: int) -> String:
	if finished:
		return "done"
	if lantern == sequence[progress]:
		progress += 1
		if progress >= sequence.size():
			finish(true, 1.0 - float(mistakes) / float(max_mistakes + 1))
		return "ok"
	mistakes += 1
	progress = 0
	if mistakes > max_mistakes:
		finish(false, 0.0)
	return "wrong"


func auto_solve() -> void:
	for l in sequence:
		light(l)
