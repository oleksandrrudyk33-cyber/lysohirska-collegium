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
	_check(hub.bg.texture != null, "Title artwork missing")
	_check(hub.music_player.stream != null, "Title music missing")
	hub.size = Vector2(390, 780)
	hub._layout()
	_check(hub.dialogue_body.vertical and not hub.art_column.vertical, "Portrait layout did not stack the dialogue")
	_assets(hub.art)
	hub._new_game()
	_check(hub.section_picker.visible and not hub.nav_scroll.visible, "Mobile section navigation unavailable")
	_check(hub.started, "New game was not started")
	_check(Story.blocking_scene() == "p_frame", "Opening scene was not offered")
	_check(not Calendar.advance_slot(), "Mandatory scene did not block calendar")
	for _i in 12:
		var mandatory := Story.blocking_scene()
		_check(mandatory != "", "Prologue scene missing")
		if mandatory == "":
			break
		hub._begin(mandatory)
		var guard := 0
		while Dialogue.is_active() and guard < 100:
			guard += 1
			_check(hub.dialog_view.visible, "Dialogue UI is hidden")
			_check(hub.scene_art.texture != null, "Dialogue scene artwork missing")
			match Dialogue.waiting:
				Dialogue.Wait.ADVANCE:
					_check(not hub.dialogue_text.text.is_empty(), "Line not rendered")
					Dialogue.advance()
				Dialogue.Wait.CHOICE:
					_check(hub.actions.get_child_count() > 0, "Choice not rendered")
					var choice := 0
					for option in hub.actions.get_children():
						if option is Button and option.text.contains("була дівчина"):
							choice = option.get_index()
					Dialogue.choose(choice)
				Dialogue.Wait.MINIGAME:
					Dialogue.submit_minigame(true, 1.0)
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
		if m == "rhythm":
			mini._start_speed(0.32)
			_check(mini.lane_buttons.size() == 3 and mini.lane_meters.size() == 3, "Rhythm controls missing")
			var note: Dictionary = mini.game.notes[0]
			mini.elapsed = float(note["t"])
			mini._process(0.0)
			_check(mini.lane_labels[int(note["lane"])].text.contains("ЗАРАЗ"), "Rhythm target cue missing")
			var outcomes: Array[bool] = []
			mini.completed.connect(func(ok: bool, _score: float):
				outcomes.append(ok)
				# Dialogue/workshop listeners can detach the widget during the final key event.
				mini.bell_player.stop()
				mini.bell_player.stream = null
				remove_child(mini))
			for next_note in mini.game.notes:
				mini.elapsed = float(next_note["t"])
				var key := InputEventKey.new()
				key.keycode = KEY_1 + int(next_note["lane"])
				key.pressed = true
				mini._unhandled_key_input(key)
				_check(next_note["state"] == "perfect", "A timed rhythm key was not scored")
			_check(outcomes == [true] and not mini.is_inside_tree(), "Rhythm did not complete exactly once")
			await get_tree().create_timer(0.3).timeout
		mini.queue_free()
		await get_tree().process_frame
	_check(Economy.crafts.size() == 7, "All seven workshops must be loaded")
	_check(GameState.flag("hero_female"), "Female choice did not persist")
	hub._line({"id":"hero", "text":"Тут я."})
	_check(hub.portrait.texture.region == hub.art.portrait("hero_female").region and hub.portrait.texture.atlas == hub.art.portrait("hero_female").atlas, "Incorrect heroine portrait")
	hub._select("Квести")
	var order_button: Button = null
	for child in hub.page.get_children():
		if child.has_meta("craft_id") and child.get_meta("craft_id") == "vypikannia":
			order_button = child.find_children("*", "Button", true, false)[0] as Button
	_check(order_button != null and not order_button.disabled, "Baking order unavailable")
	if order_button != null and not order_button.disabled:
		var balance := GameState.dribky
		order_button.pressed.emit()
		var kitchen = hub.page.get_child(-1)
		for ingredient in kitchen.recipe.duplicate():
			kitchen._select(ingredient)
		_check(GameState.dribky > balance and GameState.counter("orders_vypikannia") == 1, "Completed order failed to pay")
	for craft_id in Economy.crafts:
		if craft_id == "vypikannia":
			continue
		_check(Story.blocking_scene() == "", "Work slot blocked prematurely")
		if Story.blocking_scene() != "":
			break
		var before := GameState.dribky
		hub._craft_preview(craft_id)
		var workshop = hub.page.get_child(-1)
		if not workshop.recipe.is_empty():
			for ingredient in workshop.recipe.duplicate():
				workshop._select(ingredient)
		elif craft_id == "kovalstvo":
			workshop._rhythm_finished(true, 0.8)
		else:
			workshop._drawing_finished(true, 0.8)
		_check(GameState.dribky > before and GameState.counter("orders_" + craft_id) == 1, "Order failed: " + craft_id)
	_check(Game.has_save(Game.AUTO_SLOT), "Automatic checkpoint missing")
	var saved_money := GameState.dribky
	var saved_day := Calendar.day
	GameState.add_money(10)
	_check(Game.load_game(Game.AUTO_SLOT), "Automatic checkpoint failed to load")
	_check(GameState.dribky == saved_money and Calendar.day == saved_day, "Automatic checkpoint restored incorrect progress")
	_check(not Game.restore({"version": 1}), "Malformed save accepted")
	for id in Economy.crafts:
		var workshop = load("res://scripts/craft_workshop.gd").new()
		add_child(workshop)
		workshop.setup(str(id))
		await get_tree().process_frame
		_check(workshop.get_child_count() > 2, "Craft UI not built: " + str(id))
		workshop.queue_free()
		await get_tree().process_frame
	hub.size = Vector2(1152, 648)
	hub._layout()
	_check(not hub.dialogue_body.vertical and hub.nav_scroll.visible, "Wide layout failed to restore")
	for player in [hub.music_player, hub.sfx_player, hub.ui_player]:
		player.stop()
		player.stream = null
	# Give the audio mixer time to release its last playback before engine shutdown.
	await get_tree().create_timer(0.6).timeout
	hub.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	print("UI integration smoke: %d errors" % errors)
	get_tree().quit(errors)

func _assets(art) -> void:
	var counts := [0, 0, 0]
	var manifest: Dictionary = art.manifest
	for id in manifest.get("backgrounds", {}):
		var tex: Texture2D = art.background(str(id))
		_check(tex != null and tex.get_width() > 100 and tex.get_height() > 60, "Background missing: " + str(id))
		counts[0] += 1
	var f := FileAccess.open("res://data/characters.json", FileAccess.READ)
	var characters: Dictionary = JSON.parse_string(f.get_as_text())
	for character in characters.values():
		var id: String = character.get("id", "")
		_check(art.portrait(id) != null, "Character portrait missing: " + id)
	for id in manifest.get("portraits", {}):
		_check(art.portrait(str(id)) != null, "Portrait missing: " + str(id))
		counts[1] += 1
	for folder in ["music", "sfx"]:
		for id in manifest.get(folder, []):
			var stream: AudioStream = art.audio(folder, str(id))
			_check(stream != null and stream.get_length() > 0.05, "Audio missing: " + str(id))
			if stream is AudioStreamWAV:
				_check((stream.loop_mode == AudioStreamWAV.LOOP_FORWARD) == (folder == "music"), "Audio loop mismatch: " + str(id))
				# Ensure the procedural renderer did not accidentally produce silence.
				if not ResourceLoader.exists("res://assets/%s/%s.wav" % [folder, id]):
					var peak := 0
					for i in range(0, stream.data.size() - 1, 64):
						peak = maxi(peak, absi(stream.data.decode_s16(i)))
					_check(peak > 100, "Silent synthesized audio: " + str(id))
			counts[2] += 1
	var dir := DirAccess.open("res://data/dialogues")
	for path in dir.get_files():
		if not path.ends_with(".dlg"):
			continue
		var file := FileAccess.open("res://data/dialogues/" + path, FileAccess.READ)
		for row in file.get_as_text().split("\n"):
			var line := row.strip_edges()
			if line.begins_with("@cue "):
				var parts := line.split(" ", false)
				if parts.size() >= 3:
					var kind: String = parts[1]
					var cue_id: String = parts[2]
					match kind:
						"bg": _check(manifest["backgrounds"].has(cue_id), "Unmapped background " + cue_id)
						"music", "sfx": _check(manifest[kind].has(cue_id), "Unmapped audio " + cue_id)
	print("Media coverage: %d backgrounds, %d portraits, %d audio cues" % counts)
