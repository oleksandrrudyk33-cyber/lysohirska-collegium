extends Node2D
## Двір Колегії: ходіння (стрілки), час (Пробіл), ремесло (R), урок знаків (E).

const SPEED := 180.0
const CRAFT_PATH := "res://data/crafts/pysankarstvo.tres"

var player: CharacterBody2D
var hud: Label
var hint: Label


func _ready() -> void:
	var yard := ColorRect.new()
	yard.color = Color(0.12, 0.14, 0.11)
	yard.size = Vector2(1152, 648)
	add_child(yard)

	player = CharacterBody2D.new()
	player.position = Vector2(576, 340)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	player.add_child(shape)
	var body := Polygon2D.new()
	var outline := PackedVector2Array()
	for i in range(16):
		outline.append(Vector2.RIGHT.rotated(TAU * i / 16.0) * 12.0)
	body.polygon = outline
	body.color = Color(0.85, 0.75, 0.45)
	player.add_child(body)
	add_child(player)

	var layer := CanvasLayer.new()
	hud = Label.new()
	hud.position = Vector2(16, 12)
	layer.add_child(hud)
	hint = Label.new()
	hint.position = Vector2(16, 600)
	hint.text = "Стрілки — ходити · Пробіл — наступний слот · R — ремесло · E — урок знаків"
	layer.add_child(hint)
	add_child(layer)

	GameState.money_changed.connect(_refresh)
	GameState.memory_changed.connect(_refresh)
	Calendar.slot_changed.connect(_refresh)
	_refresh()


func _physics_process(_delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	player.velocity = dir * SPEED
	player.move_and_slide()
	player.position = player.position.clamp(Vector2(12, 12), Vector2(1140, 636))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		Calendar.advance_slot()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			get_tree().change_scene_to_file("res://scenes/sign_drawing.tscn")
		elif event.keycode == KEY_R:
			_practice_craft()


func _practice_craft() -> void:
	var craft: Craft = load(CRAFT_PATH)
	GameState.practice_craft(craft)
	Calendar.advance_slot()


func _refresh() -> void:
	hud.text = "%s, день %d · %s\nГроші: %s\nПам'ять: %d/%d — %s" % [
		Calendar.season_name(),
		Calendar.day,
		Calendar.slot_name(),
		GameState.money_text(),
		GameState.memory,
		GameState.MEMORY_MAX,
		GameState.memory_tier_text(),
	]
