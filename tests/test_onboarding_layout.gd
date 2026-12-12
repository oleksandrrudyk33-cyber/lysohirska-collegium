extends Node
## Follow the real choice flow and catch name buttons hidden by the action panel.
var errors := 0

func _ready() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		errors += 1
		push_error(message)
	return ok

func _button(node: Node, caption: String) -> Button:
	for child in node.get_children():
		if child is Button and child.text == caption:
			return child
		var found := _button(child, caption)
		if found:
			return found
	return null

func _press(node: Node, caption: String) -> bool:
	var found := _button(node, caption)
	if not _check(found != null, "Missing button: " + caption):
		return false
	found.pressed.emit()
	return true

func _tappable(hub, caption: String) -> bool:
	var found := _button(hub.actions, caption)
	if not _check(found != null, "Missing name control: " + caption):
		return false
	var bounds: Rect2 = found.get_global_rect()
	var clip: Rect2 = hub.action_scroll.get_global_rect()
	return _check(clip.encloses(bounds) and bounds.size.y >= 44.0 and get_viewport().get_visible_rect().encloses(bounds),
		"Name control clipped or too small: %s (%s not in %s)" % [caption, bounds, clip])

func _heroine_portrait(hub) -> bool:
	var expected: AtlasTexture = hub.art.portrait("hero_female")
	var shown: AtlasTexture = hub.portrait.texture
	return hub.portrait.visible and shown != null and shown.atlas == expected.atlas and shown.region == expected.region

func _run() -> void:
	get_window().size = Vector2i(390, 844) if "--phone" in OS.get_cmdline_user_args() else Vector2i(1152, 648)
	await get_tree().process_frame
	var hub = load("res://scenes/hub.tscn").instantiate()
	add_child(hub)
	await get_tree().process_frame
	_press(hub.page, "Нова історія")
	# A previous run may already have an autosave. Confirm the UI prompt.
	for child in hub.get_children():
		if child is ConfirmationDialog:
			child.confirmed.emit()
			break
	if not Dialogue.is_active():
		_press(hub.page, "Пройти: Розповідь кобзаря")
	var picked := false
	for _step in range(24):
		if Dialogue.waiting == Dialogue.Wait.NAME:
			break
		match Dialogue.waiting:
			Dialogue.Wait.ADVANCE:
				_press(hub.actions, "Далі")
			Dialogue.Wait.CHOICE:
				if _button(hub.actions, "Це була дівчина."):
					picked = _press(hub.actions, "Це була дівчина.")
					_check(_heroine_portrait(hub), "Heroine portrait did not appear immediately on selection")
				else:
					_press(hub.actions, "Розкажи.")
			_:
				_check(false, "Unexpected opening state")
				break
		await get_tree().process_frame
	_check(picked and GameState.flag("hero_female"), "Female choice did not persist")
	if _check(Dialogue.waiting == Dialogue.Wait.NAME, "Name prompt not reached"):
		await get_tree().process_frame
		await get_tree().process_frame
		_check(_heroine_portrait(hub), "Heroine portrait not shown while choosing a name")
		for caption in ["Мирон", "Оляна", "Тарас", "Соломія", "Захар", "Яринка", "Своє ім’я"]:
			_tappable(hub, caption)
		if _press(hub.actions, "Своє ім’я"):
			await get_tree().process_frame
			await get_tree().process_frame
			_check(hub.actions.get_child(0) is LineEdit, "Manual name field unavailable")
			for caption in ["Підтвердити", "Список імен", "Мандрівник"]:
				_tappable(hub, caption)
			_press(hub.actions, "Список імен")
		await get_tree().process_frame
		_press(hub.actions, "Соломія")
		_check(GameState.hero_name == "Соломія", "Suggested name did not persist")
	for player in [hub.music_player, hub.sfx_player, hub.ui_player]:
		player.stop()
		player.stream = null
	await get_tree().create_timer(0.7).timeout
	print("Onboarding layout: %d errors" % errors)
	get_tree().quit(errors)
