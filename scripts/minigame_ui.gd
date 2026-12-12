extends VBoxContainer
## Controls send input into the engine's MiniGame instances; no scoring here.
signal completed(success: bool, score: float)
const SIGN_UI = preload("res://scripts/sign_drawing.gd")
var game: MiniGame
var kind := ""
var board: GridContainer
var feedback: Label
var sequence_label: Label
var elapsed := 0.0
var running := false
var sent := false
var bell_player: AudioStreamPlayer
var lane_labels: Array[Label] = []
var lane_meters: Array[ProgressBar] = []
var lane_buttons: Array[Button] = []
var rhythm_speed := 0.5
var rhythm_start_buttons: Array[Button] = []
var stop_button: Button
var last_grade := ""
var rhythm_tones: Array[AudioStreamWAV] = []

func setup(name: String, params: Dictionary) -> void:
	kind = name
	feedback = _label("")
	if name == "sign":
		var sign_ui := SIGN_UI.new()
		add_child(sign_ui)
		sign_ui.completed.connect(_complete)
		sign_ui.setup(str(params.get("shape", "kolo")))
	else:
		game = Minigames.create(name, params)
		if game == null:
			feedback.text = "Мінігра недоступна."
		else:
			match kind:
				"thread_maze":
					feedback.text = "Дійди до виходу, уникаючи дзвоників."
					board = GridContainer.new()
					add_child(board)
					_maze()
				"lanterns":
					feedback.text = "Запам'ятай послідовність ліхтарів."
					var puzzle := game as LanternPuzzle
					var order := PackedStringArray()
					for i in puzzle.sequence:
						order.append(str(int(i) + 1))
					sequence_label = _label(" · ".join(order))
					_button(self, "Почати", _lantern_start)
				"bells":
					bell_player = AudioStreamPlayer.new()
					add_child(bell_player)
					feedback.text = "Послухай ритм дзвонів. Обери той, що відрізняється."
					var bells := game as BellListener
					board = GridContainer.new()
					board.columns = 2
					add_child(board)
					for i in bells.rhythms.size():
						_button(board, "Слухати %d" % (i + 1), _listen.bind(i))
						_button(board, "Обрати %d" % (i + 1), _pick.bind(i))
				"rhythm":
					feedback.text = "Натискай доріжку, коли нота досягне позначки. Клавіші 1/2/3 або кнопки."
					rhythm_start_buttons.append(_button(self, "Почати ритм", _start_speed.bind(0.5)))
					rhythm_start_buttons.append(_button(self, "Повільний режим", _start_speed.bind(0.32)))
					bell_player = AudioStreamPlayer.new()
					add_child(bell_player)
	stop_button = _button(self, "Припинити спробу", func(): _complete(false, 0.0))

func _label(value: String) -> Label:
	var l := Label.new()
	l.text = value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l

func _button(parent: Node, value: String, callback: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(76, 44)
	b.pressed.connect(callback)
	b.disabled = disabled
	parent.add_child(b)
	return b

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _maze() -> void:
	var maze := game as ThreadMaze
	_clear(board)
	board.columns = maze.cols
	feedback.text = "Дзвінки: %d/%d · Обери сусідню клітинку. В — вихід." % [maze.alarms, maze.max_alarms]
	for y in maze.rows:
		for x in maze.cols:
			var p := Vector2i(x, y)
			var value := "Я" if p == maze.pos else ("В" if p == maze.goal else ("!" if maze.bells.has(p) else "·"))
			var cell := _button(board, value, _move.bind(p), not maze.neighbors(maze.pos).has(p))
			cell.custom_minimum_size = Vector2(44, 44)

func _move(p: Vector2i) -> void:
	var maze := game as ThreadMaze
	maze.move_to(p)
	if not _check():
		_maze()

func _lantern_start() -> void:
	if board != null:
		return
	sequence_label.hide()
	board = GridContainer.new()
	board.columns = 2
	add_child(board)
	var puzzle := game as LanternPuzzle
	for i in puzzle.sequence.size():
		_button(board, "Ліхтар %d" % (i + 1), _light.bind(i))
	feedback.text = "Запали ліхтарі у показаному порядку."

func _light(i: int) -> void:
	var puzzle := game as LanternPuzzle
	puzzle.light(i)
	feedback.text = "Послідовність: %d/%d · помилки: %d" % [puzzle.progress, puzzle.sequence.size(), puzzle.mistakes]
	_check()

func _listen(i: int) -> void:
	var bells := game as BellListener
	var pattern: String = bells.listen(i)
	bell_player.stop()
	bell_player.stream = _bell_phrase(pattern)
	bell_player.play()
	feedback.text = "Дзвін %d: %s" % [i + 1, pattern.replace("x", "● ").replace(".", "○ ")]

func _bell_phrase(pattern: String, frequency: float = 660.0) -> AudioStreamWAV:
	const RATE := 16000
	const STEP := 7200
	var pcm := PackedByteArray()
	pcm.resize(pattern.length() * STEP * 2)
	for beat in pattern.length():
		if pattern[beat] != "x":
			continue
		for sample in STEP:
			var t := float(sample) / RATE
			var envelope := minf(1.0, t * 120.0) * exp(-9.0 * t) * minf(1.0, (STEP - sample) / 200.0)
			var tone := sin(TAU * frequency * t) + 0.35 * sin(TAU * frequency * 2.36 * t)
			pcm.encode_s16((beat * STEP + sample) * 2, roundi(tone * envelope * 9000.0))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = pcm
	return stream

func _pick(i: int) -> void:
	var bells := game as BellListener
	bells.pick(i)
	feedback.text = "Помилки: %d/%d" % [bells.mistakes, bells.max_mistakes]
	_check()

func _start_speed(speed: float) -> void:
	rhythm_speed = speed
	_rhythm_start()

func _rhythm_start() -> void:
	if running or sent:
		return
	if not lane_labels.is_empty():
		return
	var rhythm := game as RhythmGame
	for button in rhythm_start_buttons:
		button.hide()
	var row := HBoxContainer.new()
	add_child(row)
	move_child(stop_button, get_child_count() - 1)
	for i in rhythm.lanes:
		var lane := VBoxContainer.new()
		lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lane)
		var label := Label.new()
		label.custom_minimum_size = Vector2(76, 54)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		lane.add_child(label)
		lane_labels.append(label)
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size.y = 18
		meter.max_value = 1.0
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lane.add_child(meter)
		lane_meters.append(meter)
		var hit_button := _button(lane, "Удар %d" % (i + 1), _hit.bind(i))
		hit_button.custom_minimum_size = Vector2(76, 60)
		lane_buttons.append(hit_button)
		rhythm_tones.append(_bell_phrase("x", 330.0 * pow(1.25, i)))
	elapsed = -3.0 * rhythm_speed
	running = true

func _process(delta: float) -> void:
	if not running or sent:
		return
	var rhythm := game as RhythmGame
	elapsed += delta * rhythm_speed
	rhythm.update(elapsed)
	if _check():
		return
	for i in lane_labels.size():
		var distance := INF
		for note in rhythm.notes:
			if note["state"] == "wait" and int(note["lane"]) == i:
				distance = minf(distance, float(note["t"]) - elapsed)
		var value := "—"
		if distance <= RhythmGame.WINDOW_GOOD and distance >= -RhythmGame.WINDOW_GOOD:
			value = "● ЗАРАЗ"
		elif distance < 1.5:
			value = "%0.1f с\n↓" % (distance / rhythm_speed)
		lane_labels[i].text = value
		var target := distance <= RhythmGame.WINDOW_GOOD and distance >= -RhythmGame.WINDOW_GOOD
		lane_labels[i].modulate = Color("#f5d38c") if target else Color.WHITE
		lane_meters[i].value = clampf(1.0 - distance / 1.5, 0.0, 1.0)
		lane_buttons[i].modulate = Color("#b6e4b4") if target else Color.WHITE
	feedback.text = "Приготуйся · %d" % ceili(-elapsed / rhythm_speed) if elapsed < 0 else "Ритм · серія %d · точність %d%%" % [rhythm.combo, int(rhythm.accuracy() * 100)] + (" · " + last_grade if last_grade != "" else "")

func _unhandled_key_input(event: InputEvent) -> void:
	if running and event is InputEventKey and event.pressed and not event.echo:
		var lane: int = event.keycode - KEY_1
		if lane >= 0 and lane < lane_labels.size():
			# The last note can synchronously remove this control from the tree.
			get_viewport().set_input_as_handled()
			_hit(lane)

func _hit(lane: int) -> void:
	if running and not sent:
		var rhythm := game as RhythmGame
		var grade := rhythm.hit(elapsed, lane)
		last_grade = str({"perfect":"Чудово!", "good":"Влучно", "miss":"Промах"}.get(grade, grade))
		if grade != "miss":
			bell_player.stream = rhythm_tones[lane]
			bell_player.play()
		_check()

func _check() -> bool:
	if game != null and game.finished:
		_complete(game.success, game.score)
		return true
	return false

func _complete(ok: bool, score: float) -> void:
	if sent:
		return
	sent = true
	running = false
	completed.emit(ok, score)
