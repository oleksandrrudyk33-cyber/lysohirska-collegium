class_name ThreadMaze
extends MiniGame
## Лабіринт ниток у Книгозбірні (розділ 4) і порятунок книг (розділ 9).
## Вузли сітки cols×rows; деякі нитки «дзвенять» (дзвінок = тривога).
## Гравець рухається між сусідніми вузлами; успіх — дійти до виходу, тривог <= max_alarms.

var cols: int = 5
var rows: int = 4
var bells: Dictionary = {}  # вузол (x,y) -> true; вхід у вузол дзвенить
var start: Vector2i = Vector2i(0, 0)
var goal: Vector2i = Vector2i(4, 3)
var pos: Vector2i = Vector2i(0, 0)
var alarms: int = 0
var max_alarms: int = 2
var moves: int = 0


static func generate(game_id: String, seed_value: int, c: int = 5, r: int = 4, bell_count: int = 6) -> ThreadMaze:
	var m := ThreadMaze.new()
	m.id = game_id
	m.cols = c
	m.rows = r
	m.goal = Vector2i(c - 1, r - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# безпечний шлях гарантує розв'язність
	var safe := {}
	var p := Vector2i(0, 0)
	safe[p] = true
	while p != m.goal:
		if p.x < c - 1 and (p.y == r - 1 or rng.randf() < 0.5):
			p.x += 1
		else:
			p.y += 1
		safe[p] = true
	var guard := 0
	while m.bells.size() < bell_count and guard < 500:
		guard += 1
		var q := Vector2i(rng.randi_range(0, c - 1), rng.randi_range(0, r - 1))
		if not safe.has(q):
			m.bells[q] = true
	return m


func neighbors(p: Vector2i) -> Array:
	var out: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = p + d
		if q.x >= 0 and q.y >= 0 and q.x < cols and q.y < rows:
			out.append(q)
	return out


## Крок у сусідній вузол. Повертає "ok" | "alarm" | "illegal" | "done".
func move_to(q: Vector2i) -> String:
	if finished:
		return "done"
	if not neighbors(pos).has(q):
		return "illegal"
	pos = q
	moves += 1
	var res := "ok"
	if bells.has(q):
		alarms += 1
		res = "alarm"
	if alarms > max_alarms:
		finish(false, 0.0)
		return "alarm"
	if pos == goal:
		finish(true, 1.0 - float(alarms) / float(max_alarms + 1))
	return res


## Найкоротший шлях без дзвінків (BFS). Порожній, якщо немає.
func safe_path() -> Array:
	var prev := {start: start}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			break
		for q in neighbors(cur):
			if not prev.has(q) and not bells.has(q):
				prev[q] = cur
				queue.append(q)
	if not prev.has(goal):
		return []
	var path: Array = []
	var c: Vector2i = goal
	while c != start:
		path.push_front(c)
		c = prev[c]
	return path


func auto_solve() -> void:
	for q in safe_path():
		move_to(q)
