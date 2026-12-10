extends VBoxContainer
## Skill practice is presentation-only. Economy receives the result, not a second economy.
signal finished(quality: float)
signal cancelled
var recipe: Array = []
var step := 0
var attempts := 0
var info: Label
var progress: Label
var done := false

func setup(id: String) -> void:
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(info)
	progress = Label.new()
	add_child(progress)
	match id:
		"pysankarstvo":
			_draw_sign("kolo", "Проведи воском замкнений візерунок.")
		"honcharstvo":
			_draw_sign("kolo", "Проведи рівне коло — край майбутнього глека.")
		"rizbliarstvo":
			_draw_sign("khvylia", "Виріж плавну хвилясту лінію по дереву.")
		"kovalstvo":
			info.text = "Куй у ритмі: удар, пауза, удар."
			var rhythm = load("res://scripts/minigame_ui.gd").new()
			add_child(rhythm)
			rhythm.completed.connect(_rhythm_finished)
			rhythm.setup("rhythm", {"chart":"gopak"})
		"zillievarinnia":
			_recipe(["Липа", "Полин", "М'ята", "Вода"], ["Вода", "Липа", "М'ята", "Полин", "Вода"], "Змішуй трави у визначеному порядку.")
		"tkatstvo":
			_recipe(["Червона", "Чорна", "Біла"], ["Біла", "Червона", "Чорна", "Червона", "Біла", "Чорна"], "Підбирай нитки за візерунком.")
		"vypikannia":
			_recipe(["Борошно", "Вода", "Дріжджі", "Сіль", "Вимісити"], ["Борошно", "Вода", "Дріжджі", "Сіль", "Вимісити"], "Замішуй тісто за рецептом.")
		_:
			info.text = "Заверши роботу."
			_button("Завершити", func(): _complete(1.0))
	_button("Скасувати роботу", _cancel)

func _button(title: String, action: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 44
	b.pressed.connect(action)
	add_child(b)

func _draw_sign(shape: String, instruction: String) -> void:
	info.text = instruction
	var drawing = load("res://scripts/sign_drawing.gd").new()
	add_child(drawing)
	drawing.completed.connect(_drawing_finished)
	drawing.setup(shape)

func _drawing_finished(ok: bool, confidence: float) -> void:
	_complete(0.5 + confidence if ok else 0.5)

func _rhythm_finished(ok: bool, score: float) -> void:
	if not ok and score == 0.0:
		_cancel()
	else:
		_complete(0.5 + score)

func _recipe(options: Array, pattern: Array, instruction: String) -> void:
	recipe = pattern
	info.text = instruction + "\nЗразок: " + " → ".join(PackedStringArray(recipe))
	progress.text = "Крок 1/%d" % recipe.size()
	for option in options:
		_button(str(option), _select.bind(str(option)))

func _select(value: String) -> void:
	if done:
		return
	attempts += 1
	if value != recipe[step]:
		progress.text = "Не та дія. Спробуй крок %d/%d." % [step + 1, recipe.size()]
		return
	step += 1
	if step >= recipe.size():
		_complete(0.5 + float(recipe.size()) / attempts)
	else:
		progress.text = "Добре! Крок %d/%d" % [step + 1, recipe.size()]

func _complete(quality: float) -> void:
	if not done:
		done = true
		finished.emit(quality)

func _cancel() -> void:
	if not done:
		done = true
		cancelled.emit()
