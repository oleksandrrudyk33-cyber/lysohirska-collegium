class_name MiniGame
extends RefCounted
## Базовий клас логіки мініігор. Візуалізація (інший агент) створює екземпляр,
## подає ввід і читає стан. Після finished == true викликає
## Dialogue.submit_minigame(success, score).

var id: String = ""
var finished: bool = false
var success: bool = false
var score: float = 0.0  # 0..1


func finish(ok: bool, final_score: float) -> void:
	finished = true
	success = ok
	score = clampf(final_score, 0.0, 1.0)


## Розв'язує мініігру ідеально (для тестів/ботів). Підкласи перевизначають.
func auto_solve() -> void:
	finish(true, 1.0)
