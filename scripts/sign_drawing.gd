extends Control
## Урок знаків: малюй мишкою знак «коло», щоб скласти закляття `Зв'яжи`.

const SPELL_PATH := "res://data/spells/zviazhy_vohon.tres"

var spell: Spell
var points := PackedVector2Array()
var drawing := false
var result: Label


func _ready() -> void:
	spell = load(SPELL_PATH)
	var title := Label.new()
	title.position = Vector2(16, 12)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = "Закляття: %s\nНамалюй знак «%s» (затисни ліву кнопку миші)" % [spell.title(), spell.sign]
	add_child(title)
	result = Label.new()
	result.position = Vector2(16, 90)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(result)
	var back := Button.new()
	back.text = "Назад на двір"
	back.position = Vector2(16, 590)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/hub.tscn"))
	add_child(back)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drawing = true
			points = PackedVector2Array([event.position])
		elif drawing:
			drawing = false
			_finish()
		queue_redraw()
	elif event is InputEventMouseMotion and drawing:
		points.append(event.position)
		queue_redraw()


func _draw() -> void:
	if points.size() > 1:
		draw_polyline(points, Color(0.9, 0.8, 0.4), 4.0, true)


func _finish() -> void:
	var recognized := SignRecognizer.recognize(points)
	var sign_name: String = recognized["name"]
	var percent := int(float(recognized["score"]) * 100.0)
	if sign_name == "":
		result.text = "Знак не розпізнано (%d%%). Спробуй ще раз." % percent
	elif sign_name != spell.sign:
		result.text = "Це знак «%s», а потрібен «%s»." % [sign_name, spell.sign]
	elif GameState.spend_memory(spell.memory_cost):
		result.text = "Спрацювало! %s\nПам'ять: %d (−%d)" % [spell.description, GameState.memory, spell.memory_cost]
	else:
		result.text = "Пам'яті замало, щоб вимовити Слово."
