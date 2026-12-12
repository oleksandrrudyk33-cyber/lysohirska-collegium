extends Control
## Reusable drawing surface for sign minigames. Recognizer owns classification.
signal completed(success: bool, score: float)
var points := PackedVector2Array()
var drawing := false
var expected := "kolo"
var display_name := "коло"
var result: Label
var submit: Button
var standalone := false
var confidence := 0.0
var matched := false

func _ready() -> void:
	custom_minimum_size = Vector2(0, 240)
	mouse_filter = Control.MOUSE_FILTER_STOP
	result = Label.new()
	result.position = Vector2(12, 6)
	result.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	result.offset_left = 12
	result.offset_right = -8
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.text = "Намалюй знак: " + display_name
	add_child(result)
	submit = Button.new()
	submit.text = "Підтвердити знак"
	submit.position = Vector2(12, 196)
	submit.custom_minimum_size.y = 40
	submit.disabled = true
	submit.pressed.connect(_submit)
	add_child(submit)
	if get_parent() == get_tree().root:
		standalone = true
		var back := Button.new()
		back.text = "Назад"
		back.position = Vector2(220, 196)
		back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/hub.tscn"))
		add_child(back)

func setup(shape: String) -> void:
	expected = shape
	display_name = str(Magic.sign_names.get(shape, shape))
	result.text = "Намалюй знак: " + display_name

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.position.y >= 32 and event.position.y < 190:
			_begin(event.position)
		elif not event.pressed and drawing:
			_end()
	elif event is InputEventMouseMotion and drawing:
		_append(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed and event.position.y >= 32 and event.position.y < 190:
			_begin(event.position)
		elif not event.pressed and drawing:
			_end()
	elif event is InputEventScreenDrag and drawing:
		_append(event.position)

func _begin(p: Vector2) -> void:
	drawing = true
	points = PackedVector2Array([p])
	submit.disabled = true
	queue_redraw()

func _append(p: Vector2) -> void:
	if points.size() < 2048 and points[-1].distance_to(p) > 1.0:
		points.append(p)
	queue_redraw()

func _end() -> void:
	drawing = false
	var recognized: Dictionary = SignRecognizer.recognize(points)
	confidence = float(recognized["score"])
	matched = str(recognized["name"]) == display_name
	result.text = "%s · %d%%. Повтори або підтвердь." % [str(recognized["name"]) if recognized["name"] != "" else "Не розпізнано", int(confidence * 100)]
	submit.disabled = false
	queue_redraw()

func _submit() -> void:
	if standalone:
		if matched:
			var cast: Dictionary = Magic.cast("zviazhy", expected, "vohon")
			result.text = str(cast.get("text", "")) if cast.get("ok", false) else "Закляття недоступне: " + str(cast.get("reason", ""))
	else:
		completed.emit(matched, confidence)

func _draw() -> void:
	draw_rect(Rect2(0, 32, size.x, 158), Color("#222e38"))
	draw_rect(Rect2(0, 32, size.x, 158), Color("#7c6b50"), false, 1.0)
	var guide := PackedVector2Array()
	var center := Vector2(size.x * 0.5, 111)
	var radius := minf(size.x * 0.35, 58.0)
	for i in 65:
		var t := float(i) / 64.0
		match expected:
			"kolo": guide.append(center + Vector2(cos(t * TAU), sin(t * TAU)) * radius)
			"promin": guide.append(center + Vector2(lerpf(-radius, radius, t), lerpf(radius, -radius, t)))
			"khvylia": guide.append(center + Vector2(lerpf(-radius * 1.4, radius * 1.4, t), sin(t * TAU) * 27.0))
	if guide.size() > 1:
		draw_polyline(guide, Color(0.7, 0.75, 0.73, 0.25), 2.0, true)
	if points.size() > 1:
		draw_polyline(points, Color("#e2bc78"), 4.0, true)
