extends Control
## Presentation only. Gameplay mutations go through the autoload API.
const MINI_UI = preload("res://scripts/minigame_ui.gd")
const VISUAL_ASSETS = preload("res://scripts/visual_assets.gd")
const FRIEND_NAMES = {"ruta":"Рута", "hordii":"Гордій", "lukia":"Лукія", "pylypko":"Пилипко", "mokryna":"Мокрина"}
const GOLD := Color("#e2bc78")
const PAPER := Color("#f2e5c9")
const SCENE_NAMES := {"p_frame":"Розповідь кобзаря", "p_well":"Колодязь", "p_gate":"Ворота Колегії", "p_sorting":"Ритуал розподілу", "p_word":"Перше Слово", "p_night":"Перша ніч"}
const ENDINGS := {"true_name":"Справжнє ім'я", "silence":"Мовчання", "return":"Повернення"}
var page: VBoxContainer
var status: Label
var memory_bar: ProgressBar
var notice: Label
var bg: TextureRect
var art = VISUAL_ASSETS.new()
var scene_art: TextureRect
var portrait: TextureRect
var ui_player: AudioStreamPlayer
var music_fade: Tween
var backdrop: ColorRect
var location: Label
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var speaker: Label
var dialogue_text: Label
var actions: VBoxContainer
var dialog_view: VBoxContainer
var hub_view: BoxContainer
var top: BoxContainer
var dialogue_body: BoxContainer
var art_column: BoxContainer
var nav_scroll: ScrollContainer
var section_picker: OptionButton
var page_scroll: ScrollContainer
var calendar_grid: GridContainer
var outer_margin: MarginContainer
var inner_margin: MarginContainer
var nav: VBoxContainer
var tab := "Двір"
var started := false
var credits_requested := false
var ending := ""
var event_offer := ""
var event_slot := ""
var hint_text := ""
var current_bg := ""
var current_music := ""
var auto_signature := ""
var brand: Label

func _ready() -> void:
	theme = _make_theme()
	backdrop = ColorRect.new()
	backdrop.color = Color("#161d26")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	bg = TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	outer_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 10)
	margin.add_child(shell)
	top = BoxContainer.new()
	shell.add_child(top)
	brand = _label(top, "ЛИСОГІРСЬКА КОЛЕГІЯ", 25)
	brand.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brand.modulate = GOLD
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status = _label(top, "", 16)
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	memory_bar = ProgressBar.new()
	memory_bar.max_value = GameState.MEMORY_MAX
	memory_bar.custom_minimum_size = Vector2(160, 22)
	memory_bar.tooltip_text = "Пороги пам'яті: 70 / 40 / 15"
	top.add_child(memory_bar)
	location = _label(shell, "", 15)
	location.modulate = GOLD
	notice = _label(shell, "", 15)
	notice.modulate = GOLD
	notice.hide()
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(panel)
	var frame := MarginContainer.new()
	inner_margin = frame
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(frame)
	var stack := Control.new()
	frame.add_child(stack)
	hub_view = BoxContainer.new()
	hub_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub_view.add_theme_constant_override("separation", 24)
	stack.add_child(hub_view)
	nav = VBoxContainer.new()
	nav.custom_minimum_size.x = 188
	nav_scroll = ScrollContainer.new()
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.custom_minimum_size.x = 208
	hub_view.add_child(nav_scroll)
	nav_scroll.add_child(nav)
	section_picker = OptionButton.new()
	section_picker.custom_minimum_size.y = 44
	hub_view.add_child(section_picker)
	section_picker.item_selected.connect(func(index: int): _select(section_picker.get_item_text(index)))
	nav.visibility_changed.connect(_layout)
	for title in ["Двір", "Календар", "Журнал", "Квести", "Інвентар", "Друзі", "Магія", "Лавка", "Ремесла", "Збереження"]:
		_button(nav, title, _select.bind(title))
		section_picker.add_item(title)
	var scroll := ScrollContainer.new()
	page_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hub_view.add_child(scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	scroll.add_child(page)
	dialog_view = VBoxContainer.new()
	dialog_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog_view.add_theme_constant_override("separation", 12)
	stack.add_child(dialog_view)
	dialogue_body = BoxContainer.new()
	dialogue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialogue_body.add_theme_constant_override("separation", 22)
	dialog_view.add_child(dialogue_body)
	art_column = BoxContainer.new()
	art_column.vertical = true
	art_column.custom_minimum_size.x = 390
	art_column.add_theme_constant_override("separation", 10)
	dialogue_body.add_child(art_column)
	scene_art = TextureRect.new()
	scene_art.custom_minimum_size = Vector2(390, 218)
	scene_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_column.add_child(scene_art)
	portrait = TextureRect.new()
	portrait.custom_minimum_size.y = 166
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_column.add_child(portrait)
	portrait.hide()
	var text_column := VBoxContainer.new()
	text_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 10)
	dialogue_body.add_child(text_column)
	speaker = _label(text_column, "", 28)
	speaker.modulate = GOLD
	var text_scroll := ScrollContainer.new()
	text_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_column.add_child(text_scroll)
	dialogue_text = _label(text_scroll, "", 22)
	dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var action_scroll := ScrollContainer.new()
	action_scroll.custom_minimum_size.y = 170
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_column.add_child(action_scroll)
	actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_scroll.add_child(actions)
	dialog_view.hide()
	music_player = AudioStreamPlayer.new()
	sfx_player = AudioStreamPlayer.new()
	ui_player = AudioStreamPlayer.new()
	music_player.volume_db = -9.0
	sfx_player.volume_db = -10.0
	ui_player.volume_db = -18.0
	add_child(music_player)
	add_child(sfx_player)
	add_child(ui_player)
	Dialogue.scene_started.connect(_scene_started)
	Dialogue.scene_finished.connect(_scene_finished)
	Dialogue.line_shown.connect(_line)
	Dialogue.choices_shown.connect(_choices)
	Dialogue.name_requested.connect(_name_request)
	Dialogue.minigame_requested.connect(_minigame)
	Dialogue.cue.connect(_cue)
	Dialogue.journal_added.connect(func(_text): _refresh_status())
	Story.game_finished.connect(_finished)
	Calendar.blocked.connect(func(_id): _notify("Спочатку пройди обов'язкову сюжетну сцену."))
	Calendar.slot_changed.connect(_changed)
	GameState.money_changed.connect(_refresh_status)
	GameState.memory_changed.connect(_refresh_status)
	GameState.house_changed.connect(_refresh_status)
	GameState.syllable_changed.connect(_refresh_status)
	Economy.loan_changed.connect(_refresh_status)
	_refresh_status()
	_title_screen()
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if not is_instance_valid(portrait):
		return
	var narrow := size.x < 720
	top.vertical = narrow
	hub_view.vertical = narrow
	nav_scroll.visible = nav.visible and not narrow
	section_picker.visible = nav.visible and narrow
	dialogue_body.vertical = narrow
	art_column.vertical = not narrow
	art_column.custom_minimum_size.x = 0 if narrow else 390
	scene_art.custom_minimum_size = Vector2(0, 115) if narrow else Vector2(390, 218)
	scene_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size = Vector2(90, 100) if narrow else Vector2(0, 166)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if narrow else TextServer.AUTOWRAP_OFF
	for side in ["top", "bottom", "left", "right"]:
		outer_margin.add_theme_constant_override("margin_" + side, 8 if narrow else 22)
		inner_margin.add_theme_constant_override("margin_" + side, 8 if narrow else 18)
	if is_instance_valid(calendar_grid):
		calendar_grid.columns = 5 if narrow else 10

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	t.set_color("font_color", "Label", PAPER)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#293644") if state == "normal" else Color("#4b4b43")
		if state == "disabled":
			box.bg_color = Color("#202832")
		box.set_corner_radius_all(7)
		box.set_border_width_all(1)
		box.border_color = Color("#7c6b50") if state == "focus" else Color("#46505b")
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 9
		box.content_margin_bottom = 9
		t.set_stylebox(state, "Button", box)
		t.set_color("font_color", "Button", PAPER)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.035, 0.055, 0.075, 0.83)
	panel.border_color = Color("#77654e")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(12)
	t.set_stylebox("panel", "PanelContainer", panel)
	return t

func _label(parent: Node, value: String, font_size := 19) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _button(parent: Node, title: String, callback: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = title
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 44
	b.disabled = disabled
	b.pressed.connect(_ui_click)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _notify(value: String) -> void:
	notice.text = value
	notice.visible = not value.is_empty()

func _refresh_status() -> void:
	status.text = "%s  |  %s  |  %s  |  %d/7" % ["%s · %d/120" % [Calendar.season_name(), Calendar.day], Calendar.slot_name(), GameState.money_text(), GameState.syllable_count()]
	memory_bar.value = GameState.memory
	memory_bar.tooltip_text = "%s · %d/%d · пороги 70 / 40 / 15" % [GameState.memory_tier_text(), GameState.memory, GameState.memory_cap()]
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#669c84") if GameState.memory >= 70 else (Color("#cfaa63") if GameState.memory >= 40 else (Color("#c97753") if GameState.memory >= 15 else Color("#a95061")))
	fill.set_corner_radius_all(5)
	memory_bar.add_theme_stylebox_override("fill", fill)

func _changed() -> void:
	_refresh_status()
	if started and not Dialogue.is_active() and ending.is_empty():
		_render.call_deferred()

func _title_screen() -> void:
	started = false
	status.hide()
	memory_bar.hide()
	brand.hide()
	_notify("")
	_show_art("title")
	_set_music("kobza_theme")
	hub_view.show()
	dialog_view.hide()
	nav.hide()
	_clear(page)
	location.text = "ПІД ЛИСОЮ ГОРОЮ  ·  ІСТОРІЯ ПРО СЛОВА"
	_label(page, "Лисогірська Колегія", 38).modulate = GOLD
	_label(page, "120 днів. Чотири доми. Сім складів Імені вітру.", 23)
	_label(page, "У глибині землі є школа, де слово має вагу. Увійди, якщо готовий пам'ятати.")
	_button(page, "Нова історія", _confirm_new_game)
	_button(page, "Продовжити подорож", _load_game.bind(Game.AUTO_SLOT), not Game.has_save(Game.AUTO_SLOT))
	_button(page, "Завантажити ручне збереження", _load_game, not Game.has_save())
	_button(page, "Звук: увімкнути / вимкнути", _toggle_sound)
	_illustration(page, "title", 160)

func _confirm_new_game() -> void:
	if not Game.has_save(Game.AUTO_SLOT):
		_new_game()
		return
	var confirm := ConfirmationDialog.new()
	confirm.dialog_text = "Почати нову історію? Автозбереження попередньої подорожі буде замінено. Ручне збереження залишиться."
	confirm.ok_button_text = "Почати"
	confirm.cancel_button_text = "Назад"
	add_child(confirm)
	confirm.confirmed.connect(func():
		confirm.queue_free()
		_new_game())
	confirm.canceled.connect(confirm.queue_free)
	confirm.popup_centered(Vector2i(mini(340, int(size.x) - 24), 180))

func _new_game() -> void:
	Game.new_game()
	_start_hub()

func _load_game(slot: int = 1) -> void:
	if Game.load_game(slot):
		_start_hub()
	else:
		_notify("Не вдалося завантажити збереження.")

var campus_position := Vector3(0,0,12)
var campus_yaw := 0.0
var campus: Node3D

func _walk() -> void:
	if is_instance_valid(campus) or Dialogue.is_active() or not ending.is_empty():
		return
	var world := preload("res://scripts/campus.gd").new()
	campus = world
	world.spawn = campus_position
	world.yaw = campus_yaw
	var mandatory := Story.blocking_scene()
	world.guide = "До брами  ·  " + _scene_title(mandatory) if mandatory != "" else "Оглянь двір або відкрий меню"
	world.entered.connect(_arrive)
	# Keep every ancestor of the 3D geometry visible, including on Godot 4.3.
	for layer in [backdrop, bg, outer_margin]:
		layer.hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world)

func _arrive(section: String) -> void:
	if not is_instance_valid(campus):
		return
	campus_position = campus.hero.position
	campus_yaw = campus.yaw
	campus.process_mode = Node.PROCESS_MODE_DISABLED
	campus.queue_free()
	campus = null
	mouse_filter = Control.MOUSE_FILTER_STOP
	for layer in [backdrop, bg, outer_margin]:
		layer.show()
	if section == "Історія":
		var mandatory := Story.blocking_scene()
		_select("Двір")
		if mandatory != "":
			_begin(mandatory)
	else:
		_select(section)

func _start_hub() -> void:
	campus_position = Vector3(0,0,12)
	campus_yaw = 0.0
	started = true
	status.show()
	memory_bar.show()
	brand.show()
	auto_signature = ""
	ending = Story.finished_ending
	credits_requested = false
	event_slot = ""
	tab = "Двір"
	section_picker.select(0)
	nav.show()
	_refresh_status()
	_render()

func _select(value: String) -> void:
	tab = value
	for i in section_picker.item_count:
		if section_picker.get_item_text(i) == tab:
			section_picker.select(i)
	page_scroll.scroll_vertical = 0
	_render()

func _autosave() -> void:
	if not started or Dialogue.is_active():
		return
	var signature := JSON.stringify(Game.snapshot())
	if signature != auto_signature and Game.save_game(Game.AUTO_SLOT):
		auto_signature = signature

func _render() -> void:
	if not started or Dialogue.is_active():
		return
	_autosave()
	if ending != "":
		_show_ending()
		return
	hub_view.show()
	dialog_view.hide()
	nav.show()
	_clear(page)
	_refresh_status()
	location.text = "КОЛЕГІЯ  /  " + tab.to_upper()
	var courtyard := _courtyard_id()
	var view_id: String = str({"Лавка":"lavka", "Магія":"classroom", "Ремесла":"workshop_wax", "Друзі":"dorm", "Журнал":"library_table", "Квести":"library_ledgers", "Інвентар":"dorm", "Календар":"library", "Збереження":"dorm_night"}.get(tab, courtyard))
	_show_art(view_id)
	_set_music(["hub_theme", "winter_theme", "spring_theme", "summer_theme"][Calendar.season_index()])
	var blocked: String = Story.blocking_scene()
	var chapter: Dictionary = Story.current_chapter()
	var title: String = str(chapter.get("title", "Лисогірська Колегія"))
	_label(page, tab, 31)
	_button(page, "Вийти у 3D-двір", _walk)
	if blocked != "":
		_label(page, "Обов'язкова сцена · " + title, 18).modulate = GOLD
		_button(page, "Пройти: " + _scene_title(blocked), _begin.bind(blocked))
		_label(page, "Час не рухається, доки не завершиш цю сцену.", 15)
	match tab:
		"Двір":
			_illustration(page, courtyard, 128)
			if GameState.hero_name != "":
				_character_card(page, _portrait_id("hero"), GameState.hero_name, "Дім " + GameState.house_name())
				if GameState.house != "":
					_label(page, "Знання %d · Відвага %d · Хитрість %d · Співчуття %d" % [GameState.stats["knowledge"], GameState.stats["courage"], GameState.stats["cunning"], GameState.stats["empathy"]], 16).modulate = Color(HOUSE_COLORS[GameState.house])
			_label(page, title, 22)
			_label(page, "Пам'ять %d/%d — %s" % [GameState.memory, GameState.memory_cap(), GameState.memory_tier_text()])
			for id in Story.optional_scenes():
				_button(page, _scene_title(str(id)), _begin.bind(str(id)), blocked != "")
			if blocked == "":
				_tuition_summary()
				_button(page, "Знайти оплачуване замовлення", _select.bind("Ремесла"))
				var key := "%d:%d" % [Calendar.day, Calendar.slot]
				if event_slot != key:
					event_slot = key
					event_offer = Story.roll_event()
				if event_offer != "":
					_button(page, "Несподівана подія", _begin_event)
			_button(page, "Наступний слот", _advance, blocked != "")
			_button(page, "Відпочити до ранку", _sleep, blocked != "")
		"Календар":
			_calendar()
		"Журнал":
			if GameState.journal.is_empty():
				_label(page, "Поки що сторінки порожні.")
			for entry in GameState.journal:
				_label(page, "• " + str(entry))
		"Квести":
			_orders(blocked != "")
			for id in Story.quests:
				var q: Dictionary = Story.quests[id]
				var state: String = Story.quest_state(id)
				if state == "":
					continue
				_label(page, "%s · %s" % [q.get("title", id), {"active":"У процесі", "done":"Завершено", "":"Не відкрито"}.get(state, state)], 21)
				_label(page, str(q.get("desc", "")), 16)
		"Інвентар":
			if GameState.inventory.is_empty():
				_label(page, "Торбинка порожня.")
			for item in GameState.inventory:
				_label(page, "%s × %s" % [_item_name(item), GameState.inventory[item]])
				_button(page, "Продати", _sell.bind(str(item)), blocked != "")
			var words := PackedStringArray()
			for word in GameState.known_words:
				words.append(str(Magic.words.get(word, {}).get("name", word)))
			_label(page, "Відомі Слова: " + ", ".join(words))
		"Друзі":
			_friends(blocked != "")
		"Магія":
			_magic_page(blocked != "")
		"Лавка":
			_pawn_shop(blocked != "")
		"Ремесла":
			_orders(blocked != "")
			_button(page, "Тренувати знаки", _practice_sign, blocked != "")
		"Збереження":
			_label(page, "Автозбереження після кожної завершеної дії.", 16)
			_button(page, "Зберегти у слот 1", _save)
			_button(page, "Завантажити слот 1", _load_game, not Game.has_save())
			_button(page, "Звук: увімкнути / вимкнути", _toggle_sound)

const HOUSE_COLORS := {"verba":"#90c4ab", "vovk":"#e5a5ad", "polyn":"#e9ac7c", "hrim":"#b2c9ff"}
const ITEM_NAMES := {"pysanka":"Писанка", "potion":"Зілля", "rushnyk":"Рушник", "jug":"Глек", "horseshoe":"Підкова", "flute":"Сопілка", "pie":"Пиріжок"}

func _item_name(id: String) -> String:
	return str(ITEM_NAMES.get(id, id))

func _character_card(parent: Node, id: String, name_text: String, subtitle: String) -> void:
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 14)
	parent.add_child(card)
	var photo := TextureRect.new()
	photo.texture = art.portrait(id)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.custom_minimum_size = Vector2(82, 100)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(photo)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(details)
	_label(details, name_text, 23).modulate = GOLD
	_label(details, subtitle, 16)

func _tuition_summary() -> void:
	for date in Calendar.tuition_dates:
		var semester := int(date["semester"])
		if Economy.tuition_status(semester) == "paid":
			continue
		var cost := Economy.tuition_for(semester)
		var due_day := int(date["day"])
		_label(page, "Навчання: %d талан · термін — день %d · бракує %d дрібок" % [cost, due_day, maxi(0, cost * GameState.DRIBKY_PER_TALAN - GameState.dribky)], 16)
		_button(page, "Сплатити навчання", _tuition.bind(semester), not GameState.can_afford(cost * GameState.DRIBKY_PER_TALAN))
		break

func _calendar() -> void:
	_label(page, "%s · день %d із %d · %s" % [Calendar.season_name(), Calendar.day, Calendar.total_days, Calendar.slot_name()])
	_label(page, "Найближчі події", 23).modulate = GOLD
	var schedule: Array = []
	schedule.append_array(Calendar.holidays)
	schedule.append_array(Calendar.tuition_dates)
	schedule.append_array(Calendar.exams)
	schedule.sort_custom(func(a, b): return int(a["day"]) < int(b["day"]))
	var shown := 0
	for event in schedule:
		var day := int(event["day"])
		if day < Calendar.day:
			continue
		var name_text := str(event.get("name", "Подія"))
		if event.has("semester"):
			if Economy.tuition_status(int(event["semester"])) == "paid":
				continue
			name_text += " · %d талан" % Economy.tuition_for(int(event["semester"]))
		_label(page, "%s · %s" % ["Сьогодні" if day == Calendar.day else "День %d (через %d)" % [day, day - Calendar.day], name_text], 16)
		shown += 1
		if shown >= 3:
			break
	if shown == 0:
		_label(page, "Запланованих подій більше немає.", 16)
	_label(page, "Навчальний рік", 23).modulate = GOLD
	var grid := GridContainer.new()
	calendar_grid = grid
	grid.columns = 5 if size.x < 720 else 10
	page.add_child(grid)
	for d in range(1, Calendar.total_days + 1):
		var l := _label(grid, str(d), 16)
		l.custom_minimum_size = Vector2(56, 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate = GOLD if d == Calendar.day else (Color("#839189") if d < Calendar.day else PAPER)
		if d == Calendar.day:
			l.text = "[%d]" % d
	var holiday: Dictionary = Calendar.holiday_today()
	if not holiday.is_empty():
		_label(page, "Свято: " + str(holiday.get("name", holiday.get("id", ""))))
	_label(page, "Кубок чотирьох домів", 23).modulate = GOLD
	for result in Story.cup_standings():
		var house_id := str(result["house"])
		_label(page, "%s · %d очок%s" % [GameState.HOUSE_NAMES[house_id], result["points"], " · твій дім" if house_id == GameState.house else ""], 19).modulate = Color(HOUSE_COLORS[house_id])

func _friends(blocked: bool) -> void:
	for friend in GameState.FRIENDS:
		var id := str(friend)
		_character_card(page, id, str(FRIEND_NAMES.get(id, id)), "Довіра %d/%d" % [GameState.trust_of(id), GameState.TRUST_MAX])
		_button(page, "Провести час", _hang_out.bind(id), blocked or not Social.can_hang_out(id))
		for item in GameState.inventory:
			if int(GameState.inventory[item]) > 0:
				_button(page, "Подарувати " + _item_name(str(item)), _gift.bind(id, str(item)), blocked)

func _hang_out(id: String) -> void:
	if not Social.hang_out(id):
		_notify("Зараз зустріч недоступна.")

func _gift(friend: String, item: String) -> void:
	_notify("Довіра зросла." if Social.gift(friend, item) else "Цей подарунок не збільшив довіру або недоступний.")
	_render()

func _magic_page(blocked: bool) -> void:
	_label(page, "Слова, знаки та стихії")
	_label(page, "Саме Слово — %d згадка; повне закляття — %d згадки." % [Magic.costs.get("word", 1), Magic.costs.get("full", 3)])
	var sign_choice := OptionButton.new()
	sign_choice.add_item("Без знака")
	sign_choice.set_item_metadata(0, "")
	for sign in Magic.signs:
		if GameState.flag("sign_" + str(sign)):
			sign_choice.add_item(str(Magic.sign_names.get(sign, sign)))
			sign_choice.set_item_metadata(sign_choice.item_count - 1, sign)
	page.add_child(sign_choice)
	var element_choice := OptionButton.new()
	element_choice.add_item("Без стихії")
	element_choice.set_item_metadata(0, "")
	for element in Magic.elements:
		if GameState.flag("element_" + str(element)):
			element_choice.add_item(str(Magic.element_names.get(element, element)))
			element_choice.set_item_metadata(element_choice.item_count - 1, element)
	page.add_child(element_choice)
	for word in GameState.known_words:
		var data: Dictionary = Magic.words.get(word, {})
		_button(page, str(data.get("name", word)), _cast.bind(str(word), sign_choice, element_choice), blocked)
	if GameState.known_words.is_empty():
		_label(page, "Ти ще не вивчив жодного Слова.")

func _cast(word: String, sign_choice: OptionButton, element_choice: OptionButton) -> void:
	var sign: String = str(sign_choice.get_item_metadata(sign_choice.selected))
	var element: String = str(element_choice.get_item_metadata(element_choice.selected))
	var result: Dictionary = Magic.cast(word, sign, element)
	if result.get("ok", false):
		_play(ui_player, "sfx", "ui_spell")
	_notify(str(result.get("text", "")) if result.get("ok", false) else "Не вдалося: " + str(result.get("reason", "")))
	_render()

func _pawn_shop(blocked: bool) -> void:
	if not Story.is_available("lavka_hub"):
		_label(page, "Лавка відкриється після знайомства з Корнієм.")
		return
	_label(page, "Застава: %d талани за згадку. Відсотки: %d%% за сезон. Продаж застави через %d сезони." % [Economy.PAWN_TALAN_PER_MEMORY, int(Economy.INTEREST_PER_SEASON * 100), Economy.SELL_AFTER_SEASONS])
	_label(page, "Борг: %d дрібок · 1 талан = 10 місячок = 100 дрібок" % Economy.total_debt_dribky())
	var amount := SpinBox.new()
	amount.min_value = 1
	amount.max_value = maxi(1, GameState.memory)
	amount.step = 1
	page.add_child(amount)
	_button(page, "Заставити згадки", _pawn.bind(amount), blocked)
	for i in Economy.loans.size():
		var loan: Dictionary = Economy.loans[i]
		if loan["status"] != "active":
			continue
		var left: int = Economy.SELL_AFTER_SEASONS - (Economy.season_counter - int(loan["season_taken"]))
		_label(page, "%d згадок · відсотки %d д. · викуп %d д. · залишилось сезонів: %d" % [loan["memories"], Economy.interest_for(loan), Economy.redeem_cost(loan), left])
		_button(page, "Викупити", _redeem.bind(i), blocked)
	for semester in [1, 2, 3, 4]:
		var state: String = Economy.tuition_status(semester)
		if state in ["due", "overdue"]:
			_button(page, "Сплатити за семестр %d — %d т." % [semester, Economy.tuition_for(semester)], _tuition.bind(semester), blocked)

func _pawn(amount: SpinBox) -> void:
	_notify("Заставу прийнято." if Economy.pawn(int(amount.value)) else "Застава недоступна.")
	_render()

func _scene_title(id: String) -> String:
	var info: Dictionary = Story.scene_info(id)
	return str(info.get("title", SCENE_NAMES.get(id, str(info.get("label", id)).replace("_", " ").capitalize())))

func _begin(id: String) -> void:
	if not Story.begin(id):
		_notify("Сцена недоступна.")

func _begin_event() -> void:
	if Story.begin_event(event_offer):
		event_offer = ""

func _advance() -> void:
	Calendar.advance_slot()
	_render()

func _sleep() -> void:
	Calendar.sleep()
	_render()

const WORKSHOP_ART := {"pysankarstvo":"workshop_wax", "honcharstvo":"workshop_clay", "rizbliarstvo":"workshop_carving", "kovalstvo":"forge", "zillievarinnia":"workshop_herbs", "tkatstvo":"workshop_loom", "vypikannia":"kitchen_oven"}

func _orders(blocked: bool) -> void:
	_label(page, "Замовлення майстрів", 23)
	_label(page, "Обери виріб і виконай роботу. Оплата залежить від якості. Одне замовлення займає один слот.", 16)
	for id in Economy.crafts:
		var craft: Craft = Economy.crafts[id]
		var learned := GameState.craft_level(id)
		var level := maxi(1, learned)
		var count := GameState.counter("orders_" + str(id))
		var pay := craft.income_dribky(level)
		var frame := PanelContainer.new()
		page.add_child(frame)
		var margin := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 8)
		frame.add_child(margin)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		margin.add_child(row)
		var thumbnail := TextureRect.new()
		thumbnail.texture = art.background(WORKSHOP_ART[id])
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumbnail.custom_minimum_size = Vector2(88, 100)
		thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(thumbnail)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		_label(details, craft.display_name, 20).modulate = GOLD
		_label(details, craft.product, 16)
		_label(details, "%s · виконано %d" % ["Учень" if learned == 0 else "Рівень %d" % learned, count], 15)
		_button(details, "Взяти роботу · %d–%d д." % [roundi(pay * 0.5), roundi(pay * 1.5)], _craft_preview.bind(id), blocked)
		frame.set_meta("craft_id", id)

func _craft_preview(id: String) -> void:
	if Story.blocking_scene() != "":
		return
	var craft: Craft = Economy.crafts[id]
	_clear(page)
	_label(page, craft.display_name, 32)
	_illustration(page, WORKSHOP_ART[id], 124)
	_label(page, "Наставник: " + craft.mentor + " · Виріб: " + craft.product)
	_label(page, craft.minigame + " · 1 слот", 16)
	var workshop = load("res://scripts/craft_workshop.gd").new()
	page.add_child(workshop)
	workshop.finished.connect(func(quality: float): _work(id, quality))
	workshop.cancelled.connect(_render)
	workshop.setup(id)

func _work(id: String, quality: float = 1.0) -> void:
	if Story.blocking_scene() != "":
		return
	var result: Dictionary = Economy.work(id, quality)
	if result.get("ok", false):
		_play(ui_player, "sfx", "ui_success")
		GameState.add_counter("orders_" + id, 1)
		GameState.add_journal("Замовлення виконано: %s (+%d др.)" % [Economy.crafts[id].product, result["earned"]])
		_notify("Зароблено %d дрібок · рівень %d" % [result["earned"], result["level"]])
		Calendar.advance_slot()
	_render()

func _practice_sign() -> void:
	hub_view.hide()
	dialog_view.show()
	portrait.hide()
	speaker.text = "Тренування знаків"
	dialogue_text.text = "Намалюй коло. Це тренування, воно не витрачає пам'ять."
	_clear(actions)
	var mini := MINI_UI.new()
	actions.add_child(mini)
	mini.completed.connect(func(_ok: bool, score: float):
		_notify("Розпізнавання: %d%%" % int(score * 100))
		_clear(actions)
		_render()
	)
	mini.setup("sign", {"shape":"kolo"})

func _sell(item: String) -> void:
	_notify("Продано." if Economy.sell_item(item) else "Не вдалося продати.")
	_render()

func _redeem(i: int) -> void:
	_notify("Згадки повернено." if Economy.redeem(i) else "Бракує грошей.")
	_render()

func _tuition(semester: int) -> void:
	_notify("Сплачено." if Economy.pay_tuition(semester) else "Не вдалося сплатити.")
	_render()

func _save() -> void:
	_notify("Гру збережено." if Game.save_game() else "Збереження недоступне.")
	_render()

func _scene_started(id: String) -> void:
	hub_view.hide()
	dialog_view.show()
	location.text = "ІСТОРІЯ  /  " + _scene_title(id)
	speaker.text = ""
	_notify("")
	portrait.hide()
	dialogue_text.text = ""
	hint_text = ""
	_clear(actions)

func _scene_finished(id: String) -> void:
	_clear(actions)
	_render.call_deferred()
	if id == "epilogue" and credits_requested:
		_credits.call_deferred()

func _line(line: Dictionary) -> void:
	_clear(actions)
	speaker.text = "ОПОВІДЬ" if line.get("narration", false) else str(line.get("name", line.get("who", "")))
	portrait.texture = art.portrait(_portrait_id(str(line.get("id", "")))) if not line.get("narration", false) else null
	portrait.visible = portrait.texture != null
	dialogue_text.text = str(line.get("text", ""))
	var note: String = str(line.get("note", ""))
	if note != "":
		dialogue_text.text = "(" + note + ")\n" + dialogue_text.text
	if line.get("gap", false):
		speaker.text += " · уривки пам'яті"
	_button(actions, "Далі", Dialogue.advance)

func _choices(options: Array) -> void:
	_clear(actions)
	for option in options:
		_button(actions, str(option["text"]), Dialogue.choose.bind(int(option["index"])))

const SUGGESTED_NAMES := ["Мирон", "Оляна", "Тарас", "Соломія", "Захар", "Яринка"]

func _portrait_id(id: String) -> String:
	return "hero_female" if id == "hero" and GameState.flag("hero_female") else id

func _name_request() -> void:
	_clear(actions)
	portrait.texture = art.portrait(_portrait_id("hero"))
	portrait.show()
	speaker.text = "Твоє ім’я"
	_label(actions, "Як тебе звати?")
	var field := LineEdit.new()
	field.placeholder_text = "Ім'я героя"
	field.max_length = 40
	field.virtual_keyboard_enabled = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	field.custom_minimum_size.y = 52
	actions.add_child(field)
	field.text_submitted.connect(_submit_name)
	field.focus_entered.connect(func():
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			DisplayServer.virtual_keyboard_show(field.text))
	_button(actions, "Підтвердити", func(): _submit_name(field.text))
	# Запасні шляхи для планшета/телефона, де екранна клавіатура не з'являється.
	if OS.has_feature("web"):
		_button(actions, "Ввести через вікно браузера", func():
			var typed = JavaScriptBridge.eval("window.prompt('Як тебе звати?', '')", true)
			if typed != null and str(typed).strip_edges() != "":
				field.text = str(typed).strip_edges()
				_submit_name(field.text))
	_label(actions, "Або обери ім'я:", 16)
	var row := HFlowContainer.new()
	actions.add_child(row)
	for n in SUGGESTED_NAMES:
		_button(row, n, _submit_name.bind(n))
	_button(actions, "Лишити «Мандрівник»", _submit_name.bind("Мандрівник"))
	if not OS.has_feature("web") or not DisplayServer.is_touchscreen_available():
		field.grab_focus()

func _submit_name(value: String) -> void:
	if not value.strip_edges().is_empty():
		Dialogue.submit_name(value.strip_edges())

func _minigame(name: String, params: Dictionary) -> void:
	_clear(actions)
	if hint_text != "":
		_label(actions, hint_text, 16)
	var mini := MINI_UI.new()
	actions.add_child(mini)
	mini.completed.connect(func(ok: bool, score: float):
		if ok:
			_play(ui_player, "sfx", "ui_success")
		Dialogue.submit_minigame(ok, score)
	)
	mini.setup(name, params)

func _cue(name: String, args: String) -> void:
	match name:
		"bg":
			_show_art(args)
			location.text = "ІСТОРІЯ  /  " + art.location_name(args)
		"music":
			_set_music(args)
		"sfx":
			_play(sfx_player, "sfx", args)
		"fade_out":
			var tween := create_tween().set_parallel(true)
			tween.tween_property(bg, "modulate:a", 0.0, 0.25)
			tween.tween_property(scene_art, "modulate:a", 0.0, 0.25)
			tween.chain().tween_property(bg, "modulate:a", 0.80, 0.45)
			tween.parallel().tween_property(scene_art, "modulate:a", 1.0, 0.45)
		"credits":
			credits_requested = true
		"minigame_hint":
			hint_text = args
			_notify(args)
		"ui_notice", "party_join":
			_notify(args)

func _courtyard_id() -> String:
	match Calendar.season_index():
		1: return "yard_snow"
		2: return "yard_spring_morning" if Calendar.slot == 0 else "yard_spring"
		3: return "yard_summer_morning" if Calendar.slot == 0 else "yard_summer"
	return "yard_dusk" if Calendar.slot == 2 else "yard"

func _show_art(id: String) -> void:
	if current_bg == id and bg.texture != null:
		return
	current_bg = id
	var texture: Texture2D = art.background(id)
	if texture == null:
		texture = art.background("title")
	bg.texture = texture
	bg.modulate = art.tint(id)
	bg.modulate.a = 0.80
	if scene_art != null:
		scene_art.texture = texture
		scene_art.modulate = art.tint(id)

func _illustration(parent: Node, id: String, height: int) -> void:
	var view := TextureRect.new()
	view.texture = art.background(id)
	view.modulate = art.tint(id)
	view.custom_minimum_size.y = height
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)

func _set_music(id: String) -> void:
	if id == current_music and music_player.playing:
		return
	current_music = id
	if music_fade != null and music_fade.is_valid():
		music_fade.kill()
	_play(music_player, "music", id)
	music_player.volume_db = -22.0
	music_fade = create_tween()
	music_fade.tween_property(music_player, "volume_db", -9.0, 0.50)

func _toggle_sound() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, not AudioServer.is_bus_mute(bus))
	_notify("Звук вимкнено." if AudioServer.is_bus_mute(bus) else "Звук увімкнено.")

func _ui_click() -> void:
	if ui_player != null:
		_play(ui_player, "sfx", "ui_click")

func _play(player: AudioStreamPlayer, folder: String, id: String) -> void:
	var stream: AudioStream = art.audio(folder, id)
	if stream != null:
		player.stop()
		player.stream = stream
		player.play()

func _finished(id: String) -> void:
	ending = id
	if not Dialogue.is_active():
		_render()

func _show_ending() -> void:
	dialog_view.hide()
	hub_view.show()
	nav.hide()
	_clear(page)
	location.text = "КІНЕЦЬ ІСТОРІЇ"
	_show_art("barrow_vision" if ending == "true_name" else ("well_ghost" if ending == "silence" else "river_dawn"))
	_set_music("final_theme" if ending == "true_name" else "final_choice")
	_label(page, str(ENDINGS.get(ending, ending)), 44).modulate = GOLD
	_label(page, "Зібрано складів: %d/7 · Пам'ять: %d" % [GameState.syllable_count(), GameState.memory])
	_illustration(page, current_bg, 145)
	if not credits_requested:
		_button(page, "Епілог · Корчма «Три вітри»", _epilogue)
	else:
		_label(page, "Історія завершена. Дякуємо, що слухали вітер.")
	_button(page, "Титри", _credits)
	_button(page, "До заставки", _title_screen)

func _epilogue() -> void:
	var path := "res://data/dialogues/epilogue.dlg"
	var preview: DialogueScript = Dialogue.script_for(path)
	if preview.errors.is_empty() and preview.has_label("tavern"):
		Dialogue.start(path, "tavern", "epilogue")
	else:
		_notify("Епілог недоступний.")

func _credits() -> void:
	_clear(page)
	_label(page, "Лисогірська Колегія", 38)
	_label(page, "Оригінальна історія за мотивами українського фольклору.\nСюжет · Рушій · Візуальний шар\nДякуємо за подорож.")
	_button(page, "До заставки", _title_screen)

func _exit_tree() -> void:
	if music_fade != null and music_fade.is_valid():
		music_fade.kill()
	for player in [music_player, sfx_player, ui_player]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
