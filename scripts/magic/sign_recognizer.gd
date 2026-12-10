class_name SignRecognizer
extends RefCounted
## Розпізнавання намальованих знаків (спрощений алгоритм $1 recognizer).
## Знаки: «коло», «промінь», «хвиля». Незалежний від розміру, місця і повороту.

const N := 32
const MIN_POINTS := 8
const ACCEPT_SCORE := 0.75
const HALF_DIAGONAL := 0.7071

static var _templates: Dictionary = {}


## Повертає {"name": String, "score": float}. Порожнє ім'я = знак не розпізнано.
static func recognize(points: PackedVector2Array) -> Dictionary:
	_ensure_templates()
	if points.size() < MIN_POINTS:
		return {"name": "", "score": 0.0}
	var candidate := _normalize(points)
	var best_name := ""
	var best_distance := INF
	for sign_name in _templates:
		for template in _templates[sign_name]:
			var d := _average_distance(candidate, template)
			if d < best_distance:
				best_distance = d
				best_name = sign_name
	var score := clampf(1.0 - best_distance / HALF_DIAGONAL, 0.0, 1.0)
	if score < ACCEPT_SCORE:
		best_name = ""
	return {"name": best_name, "score": score}


static func _ensure_templates() -> void:
	if not _templates.is_empty():
		return
	var circle := PackedVector2Array()
	for i in range(N + 1):
		var a := TAU * float(i) / N
		circle.append(Vector2(cos(a), sin(a)) * 100.0)
	var line := PackedVector2Array()
	for i in range(N):
		line.append(Vector2(i * 10.0, 0.0))
	var wave := PackedVector2Array()
	for i in range(N):
		var t := float(i) / (N - 1)
		wave.append(Vector2(t * 300.0, sin(t * TAU) * 60.0))
	_templates = {
		"коло": [_normalize(circle), _normalize(_reversed(circle))],
		"промінь": [_normalize(line)],
		"хвиля": [_normalize(wave), _normalize(_reversed(wave))],
	}


static func _reversed(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(points.size() - 1, -1, -1):
		out.append(points[i])
	return out


static func _path_length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


static func _resample(points: PackedVector2Array, n: int) -> PackedVector2Array:
	var interval := _path_length(points) / (n - 1)
	var work := points.duplicate()
	var out := PackedVector2Array([points[0]])
	var accumulated := 0.0
	var i := 1
	while i < work.size():
		var segment := work[i - 1].distance_to(work[i])
		if segment > 0.0 and accumulated + segment >= interval:
			var t := (interval - accumulated) / segment
			var q := work[i - 1].lerp(work[i], t)
			out.append(q)
			work.insert(i, q)
			accumulated = 0.0
		else:
			accumulated += segment
		i += 1
	while out.size() < n:
		out.append(work[work.size() - 1])
	return out


static func _centroid(points: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in points:
		sum += p
	return sum / points.size()


static func _normalize(raw: PackedVector2Array) -> PackedVector2Array:
	var pts := _resample(raw, N)
	var c := _centroid(pts)
	var theta := atan2(c.y - pts[0].y, c.x - pts[0].x)
	var out := PackedVector2Array()
	for p in pts:
		out.append((p - c).rotated(-theta))
	var min_p := out[0]
	var max_p := out[0]
	for p in out:
		min_p = Vector2(minf(min_p.x, p.x), minf(min_p.y, p.y))
		max_p = Vector2(maxf(max_p.x, p.x), maxf(max_p.y, p.y))
	var extent := maxf(max_p.x - min_p.x, max_p.y - min_p.y)
	if extent > 0.0001:
		for i in out.size():
			out[i] = out[i] / extent
	return out


static func _average_distance(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(mini(a.size(), b.size())):
		total += a[i].distance_to(b[i])
	return total / mini(a.size(), b.size())
