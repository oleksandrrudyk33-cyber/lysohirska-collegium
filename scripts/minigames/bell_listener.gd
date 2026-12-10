class_name BellListener
extends MiniGame
## «Слухач» (розділ 10): десять дзвонів, кожен з ритмом. Дев'ять ритмів збігаються,
## один — невпопад. Гравець може послухати будь-який дзвін (listen) і вказати хибний (pick).
## Три помилки — Лука зупиняє гру.

var rhythms: Array = []  # для кожного дзвону рядок ритму
var odd: int = 0
var mistakes: int = 0
var max_mistakes: int = 3
var listens: int = 0


static func generate(game_id: String, seed_value: int, count: int = 10) -> BellListener:
	var b := BellListener.new()
	b.id = game_id
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var base := _pattern(rng, 6)
	var odd_pattern := base
	while odd_pattern == base:
		odd_pattern = _pattern(rng, 6)
	b.odd = rng.randi_range(0, count - 1)
	for i in count:
		b.rhythms.append(odd_pattern if i == b.odd else base)
	return b


static func _pattern(rng: RandomNumberGenerator, length: int) -> String:
	var s := ""
	for i in length:
		s += "x" if rng.randf() < 0.55 else "."
	return s


func listen(bell: int) -> String:
	listens += 1
	return rhythms[bell]


func pick(bell: int) -> bool:
	if finished:
		return false
	if bell == odd:
		finish(true, 1.0 - float(mistakes) / float(max_mistakes + 1))
		return true
	mistakes += 1
	if mistakes >= max_mistakes:
		finish(false, 0.0)
	return false


func auto_solve() -> void:
	pick(odd)
