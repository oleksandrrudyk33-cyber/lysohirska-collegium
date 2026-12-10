extends RefCounted
## Бот проходить гру без UI: розклад, заробіток, вибори за побажаннями.
## prefs — масив підрядків: перший варіант відповіді, що містить підрядок, обирається.

var prefs: Array = []
var log: Array = []
var scenes_played: Array = []
var lines_total: int = 0
var minigame_result: bool = true
var max_days: int = 125
var rng: RandomNumberGenerator = null  # якщо задано — випадкові вибори (фаз-тест)
var do_social: bool = false
var do_lessons: bool = false
var do_events: bool = false
var rotate_crafts: bool = false
var events_played: Array = []


func _policy(opts: Array) -> int:
	if rng != null:
		return rng.randi_range(0, opts.size() - 1)
	for p in prefs:
		for o in opts:
			if String(o["text"]).find(p) >= 0:
				return int(o["index"])
	return 0


func play_scene(id: String) -> bool:
	if not Story.begin(id):
		log.append("не вдалося почати " + id)
		return false
	scenes_played.append(id)
	lines_total += Dialogue.drive(Callable(self, "_policy"))
	return true


## Вільний слот: заробляє ремеслом; платить за навчання, коли можна.
func free_slot() -> void:
	if Calendar.day >= 20 and Economy.tuition_status(1) != "paid":
		Economy.pay_tuition(1)
	if Calendar.day >= 65 and Economy.tuition_status(2) != "paid":
		Economy.pay_tuition(2)
	if do_social and Calendar.slot == Calendar.Slot.EVENING:
		var fr := Social.friends_available()
		if not fr.is_empty():
			var f: String = fr[0] if rng == null else fr[rng.randi_range(0, fr.size() - 1)]
			if Social.hang_out(f):
				lines_total += Dialogue.drive(Callable(self, "_policy"))
				return
	if do_events:
		var ev := Story.roll_event()
		if ev != "" and Story.begin_event(ev):
			events_played.append(ev)
			lines_total += Dialogue.drive(Callable(self, "_policy"))
			return
	if do_lessons:
		for oid in Story.optional_scenes():
			if oid != "lavka_hub" and play_scene(oid):
				return
	if rotate_crafts:
		var keys := Economy.crafts.keys()
		keys.sort()
		Economy.work(keys[(Calendar.day + Calendar.slot) % keys.size()])
		Calendar.advance_slot()
		return
	Economy.work("pysankarstvo")
	Calendar.advance_slot()


func run(strategy_prefs: Array, memory_floor: int = 0) -> String:
	prefs = strategy_prefs
	Dialogue.auto_minigame = minigame_result if rng == null else Callable(self, "_coin")
	Game.new_game()
	var guard := 0
	while Story.finished_ending == "" and Calendar.day <= max_days and guard < 4000:
		guard += 1
		var id := Story.blocking_scene()
		if id != "":
			if not play_scene(id):
				return "ERROR:" + id
			continue
		if GameState.memory < memory_floor:
			Calendar.sleep()
			continue
		free_slot()
	return Story.finished_ending


func _coin() -> bool:
	return rng.randf() < 0.6
