extends Node
## Integration smoke: exercise the real hub and the dialogue signal flow.
var errors := 0

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var hub = load("res://scenes/hub.tscn").instantiate()
	add_child(hub)
	await get_tree().process_frame
	_check(not hub.started, "Title screen did not open")
	hub._new_game()
	_check(hub.started, "New game was not started")
	_check(Story.blocking_scene() == "p_frame", "Opening scene was not offered")
	_check(not Calendar.advance_slot(), "Mandatory scene did not block calendar")
	for _i in 6:
		var mandatory := Story.blocking_scene()
		_check(mandatory != "", "Prologue scene missing")
		if mandatory == "":
			break
		hub._begin(mandatory)
		var guard := 0
		while Dialogue.is_active() and guard < 100:
			guard += 1
			_check(hub.dialog_view.visible, "Dialogue UI is hidden")
			match Dialogue.waiting:
				Dialogue.Wait.ADVANCE:
					_check(not hub.dialogue_text.text.is_empty(), "Line not rendered")
					Dialogue.advance()
				Dialogue.Wait.CHOICE:
					_check(hub.actions.get_child_count() > 0, "Choice not rendered")
					Dialogue.choose(0)
				Dialogue.Wait.NAME:
					hub._submit_name("Олександр")
				_:
					_check(false, "Unexpected prologue wait")
					break
			await get_tree().process_frame
		_check(guard < 100 and not Dialogue.is_active(), "Prologue did not finish")
		await get_tree().process_frame
	_check(GameState.hero_name == "Олександр", "Name was not stored")
	_check(GameState.house != "", "House was not assigned")
	_check(GameState.syllable_count() >= 1, "First syllable was not collected")
	_check(hub.hub_view.visible, "Hub did not return")
	for tab in ["Календар", "Журнал", "Квести", "Інвентар", "Друзі", "Магія", "Лавка", "Ремесла", "Збереження", "Двір"]:
		hub._select(tab)
		await get_tree().process_frame
		_check(hub.page.get_child_count() > 0, "Empty page: " + tab)
	var mini_script = load("res://scripts/minigame_ui.gd")
	for m in ["rhythm", "thread_maze", "lanterns", "bells", "sign"]:
		var mini = mini_script.new()
		add_child(mini)
		mini.setup(m, {})
		await get_tree().process_frame
		_check(mini.get_child_count() > 0, "Minigame interface failed: " + m)
		mini.queue_free()
		await get_tree().process_frame
	for id in Economy.crafts:
		var workshop = load("res://scripts/craft_workshop.gd").new()
		add_child(workshop)
		workshop.setup(str(id))
		await get_tree().process_frame
		_check(workshop.get_child_count() > 2, "Craft UI not built: " + str(id))
		workshop.queue_free()
		await get_tree().process_frame
	hub.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("UI integration smoke: %d errors" % errors)
	get_tree().quit(errors)
