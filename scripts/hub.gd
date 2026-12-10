extends Control
## Presentation only. Gameplay mutations go through the autoload API.
const FRIEND_NAMES = {"ruta":"Рута", "hordii":"Гордій", "lukia":"Лукія", "pylypko":"Пилипко", "mokryna":"Мокрина"}
const GOLD := Color("#e2bc78")
const PAPER := Color("#f2e5c9")
const SCENE_NAMES := {"p_frame":"Розповідь кобзаря", "p_well":"Колодязь", "p_gate":"Ворота Колегії", "p_sorting":"Ритуал розподілу", "p_word":"Перше Слово", "p_night":"Перша ніч"}
const ENDINGS := {"true_name":"Справжнє ім'я", "silence":"Мовчання", "return":"Повернення"}
var dialogue: Variant
var page: VBoxContainer
var status: Label
var memory_bar: ProgressBar
var notice: Label
var bg: TextureRect
var backdrop: ColorRect
var location: Label
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var speaker: Label
var dialogue_text: Label
var actions: VBoxContainer
var dialog_view: VBoxContainer
var hub_view: HBoxContainer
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

func _ready() -> void:
	dialogue = get_node("/root/Dialogue")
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
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 10)
	margin.add_child(shell)
	var top := HBoxContainer.new()
	shell.add_child(top)
	var brand := _label(top, "ЛИСОГІРСЬКА КОЛЕГІЯ", 25)
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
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
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(panel)
	var frame := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(frame)
	var stack := Control.new()
	frame.add_child(stack)
	hub_view = HBoxContainer.new()
	hub_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub_view.add_theme_constant_override("separation", 24)
	stack.add_child(hub_view)
	nav = VBoxContainer.new()
	nav.custom_minimum_size.x = 188
	hub_view.add_child(nav)
	for title in ["Двір", "Календар", "Журнал", "Квести", "Інвентар", "Друзі", "Магія", "Лавка", "Ремесла", "Збереження"]:
		_button(nav, title, _select.bind(title))
	var scroll := ScrollContainer.new()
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
	speaker = _label(dialog_view, "", 30)
	speaker.modulate = GOLD
	var text_scroll := ScrollContainer.new()
	text_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog_view.add_child(text_scroll)
	dialogue_text = _label(text_scroll, "", 25)
	dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var action_scroll := ScrollContainer.new()
	action_scroll.custom_minimum_size.y = 210
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog_view.add_child(action_scroll)
	actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_scroll.add_child(actions)
	dialog_view.hide()
	music_player = AudioStreamPlayer.new()
	sfx_player = AudioStreamPlayer.new()
	add_child(music_player)
	add_child(sfx_player)
	dialogue.scene_started.connect(_scene_started)
	dialogue.scene_finished.connect(_scene_finished)
	dialogue.line_shown.connect(_line)
	dialogue.choices_shown.connect(_choices)
	dialogue.name_requested.connect(_name_request)
	dialogue.minigame_requested.connect(_minigame)
	dialogue.cue.connect(_cue)
	dialogue.journal_added.connect(func(_text): _refresh_status())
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
	panel.bg_color = Color(0.07, 0.10, 0.14, 0.93)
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
	b.custom_minimum_size.y = 44
	b.disabled = disabled
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _notify(value: String) -> void:
	notice.text = value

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
	if started and not dialogue.is_active() and ending.is_empty():
		_render.call_deferred()

func _title_screen() -> void:
	started = false
	music_player.stop()
	current_music = ""
	bg.texture = load("res://assets/backgrounds/placeholder.svg") as Texture2D
	bg.modulate = Color(1, 1, 1, 0.8)
	hub_view.show()
	dialog_view.hide()
	nav.hide()
	_clear(page)
	location.text = "ПІД ЛИСОЮ ГОРОЮ  ·  ІСТОРІЯ ПРО СЛОВА"
	_label(page, "Лисогірська Колегія", 44)
	_label(page, "120 днів. Чотири доми. Сім складів Імені вітру.", 23)
	_label(page, "У глибині землі є школа, де слово має вагу. Увійди, якщо готовий пам'ятати.")
	_button(page, "Нова історія", _new_game)
	_button(page, "Продовжити зі збереження", _load_game, not Game.has_save())

func _new_game() -> void:
	Game.new_game()
	_start_hub()

func _load_game() -> void:
	if Game.load_game():
		_start_hub()
	else:
		_notify("Не вдалося завантажити збереження.")

func _start_hub() -> void:
	started = true
	ending = Story.finished_ending
	credits_requested = false
	event_slot = ""
	tab = "Двір"
	nav.show()
	_refresh_status()
	_render()

func _select(value: String) -> void:
	tab = value
	_render()

func _render() -> void:
	if not started or dialogue.is_active():
		return
	if ending != "":
		_show_ending()
		return
	hub_view.show()
	dialog_view.hide()
	nav.show()
	_clear(page)
	_refresh_status()
	location.text = "КОЛЕГІЯ  /  " + tab.to_upper()
	var blocked: String = Story.blocking_scene()
	var chapter: Dictionary = Story.current_chapter()
	var title: String = str(chapter.get("title", "Лисогірська Колегія"))
	_label(page, tab, 31)
	if blocked != "":
		_label(page, "Обов'язкова сцена · " + title, 18).modulate = GOLD
		_button(page, "Пройти: " + _scene_title(blocked), _begin.bind(blocked))
		_label(page, "Час не рухається, доки не завершиш цю сцену.", 15)
	match tab:
		"Двір":
			_label(page, "%s · Дім %s" % [GameState.hero_name if GameState.hero_name != "" else "Вступник", GameState.house_name()])
			_label(page, title, 22)
			_label(page, "Пам'ять %d/%d — %s" % [GameState.memory, GameState.memory_cap(), GameState.memory_tier_text()])
			for id in Story.optional_scenes():
				_button(page, _scene_title(str(id)), _begin.bind(str(id)), blocked != "")
			if blocked == "":
				var key := "%d:%d" % [Calendar.day, Calendar.slot]
				if event_slot != key:
					event_slot = key
					event_offer = Story.roll_event()
				if event_offer != "":
					_button(page, "Несподівана подія", _begin_event)
			_button(page, "Наступний слот →", _advance, blocked != "")
			_button(page, "Відпочити до ранку", _sleep, blocked != "")
		"Календар":
			_calendar()
		"Журнал":
			if GameState.journal.is_empty():
				_label(page, "Поки що сторінки порожні.")
			for entry in GameState.journal:
				_label(page, "• " + str(entry))
		"Квести":
			for id in Story.quests:
				var q: Dictionary = Story.quests[id]
				var state: String = Story.quest_state(id)
				_label(page, "%s · %s" % [q.get("title", id), {"active":"У процесі", "done":"Завершено", "":"Не відкрито"}.get(state, state)], 21)
				_label(page, str(q.get("desc", "")), 16)
		"Інвентар":
			if GameState.inventory.is_empty():
				_label(page, "Торбинка порожня.")
			for item in GameState.inventory:
				_label(page, "%s × %s" % [item, GameState.inventory[item]])
				_button(page, "Продати", _sell.bind(str(item)), blocked != "")
			_label(page, "Відомі Слова: " + ", ".join(PackedStringArray(GameState.known_words)))
		"Друзі":
			_friends(blocked != "")
		"Магія":
			_magic_page(blocked != "")
		"Лавка":
			_pawn_shop(blocked != "")
		"Ремесла":
			for id in Economy.crafts:
				if GameState.craft_level(str(id)) > 0:
					var craft: Craft = Economy.crafts[id]
					_button(page, "%s · рівень %d" % [craft.display_name, GameState.craft_level(str(id))], _craft_preview.bind(str(id)), blocked != "")
			_label(page, "Ремесла відкриваються під час навчання.")
			_button(page, "Тренувати знаки", _practice_sign, blocked != "")
		"Збереження":
			_button(page, "Зберегти у слот 1", _save)
			_button(page, "Завантажити слот 1", _load_game, not Game.has_save())

func _calendar() -> void:
	_label(page, "%s · день %d із %d · %s" % [Calendar.season_name(), Calendar.day, Calendar.total_days, Calendar.slot_name()])
	var grid := GridContainer.new()
	grid.columns = 10
	page.add_child(grid)
	for d in range(1, Calendar.total_days + 1):
		var l := _label(grid, str(d), 16)
		l.custom_minimum_size = Vector2(56, 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate = GOLD if d == Calendar.day else (Color("#839189") if d < Calendar.day else PAPER)
	var holiday: Dictionary = Calendar.holiday_today()
	if not holiday.is_empty():
		_label(page, "Свято: " + str(holiday.get("name", holiday.get("id", ""))))
	_label(page, "Ранок  ·  День  ·  Вечір")

func _friends(blocked: bool) -> void:
	for friend in GameState.FRIENDS:
		var id := str(friend)
		_label(page, "%s · Довіра %d/%d" % [FRIEND_NAMES.get(id, id), GameState.trust_of(id), GameState.TRUST_MAX], 21)
		_button(page, "Провести час", _hang_out.bind(id), blocked or not Social.can_hang_out(id))
		for item in GameState.inventory:
			if int(GameState.inventory[item]) > 0:
				_button(page, "Подарувати " + str(item), _gift.bind(id, str(item)), blocked)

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

func _craft_preview(id: String) -> void:
	var craft: Craft = Economy.crafts[id]
	_clear(page)
	_label(page, craft.display_name, 32)
	_label(page, craft.minigame, 22)
	_label(page, "Наставник: " + craft.mentor + " · Виріб: " + craft.product)
	if id == "pysankarstvo":
		var sign_ui = load("res://scripts/minigame_ui.gd").new()
		page.add_child(sign_ui)
		sign_ui.completed.connect(func(ok: bool, _score: float):
			if ok:
				_work(id)
			else:
				_notify("Роботу не завершено.")
				_render()
		)
		sign_ui.setup("sign", {"shape":"kolo"})
	else:
		_label(page, "Підготуй матеріали та заверши роботу. Якість: звичайна.")
		_button(page, "Працювати один слот", _work.bind(id))
	_button(page, "Повернутися", _render)

func _work(id: String) -> void:
	if Story.blocking_scene() != "":
		return
	var result: Dictionary = Economy.work(id)
	if result.get("ok", false):
		_notify("Зароблено %d дрібок · рівень %d" % [result["earned"], result["level"]])
		Calendar.advance_slot()
	_render()

func _practice_sign() -> void:
	hub_view.hide()
	dialog_view.show()
	speaker.text = "Тренування знаків"
	dialogue_text.text = "Намалюй коло. Це тренування, воно не витрачає пам'ять."
	_clear(actions)
	var mini = load("res://scripts/minigame_ui.gd").new()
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
	dialogue_text.text = str(line.get("text", ""))
	var note: String = str(line.get("note", ""))
	if note != "":
		dialogue_text.text = "(" + note + ")\n" + dialogue_text.text
	if line.get("gap", false):
		speaker.text += " · уривки пам'яті"
	_button(actions, "Далі →", dialogue.advance)

func _choices(options: Array) -> void:
	_clear(actions)
	for option in options:
		_button(actions, str(option["text"]), dialogue.choose.bind(int(option["index"])))

func _name_request() -> void:
	_clear(actions)
	_label(actions, "Як тебе звати?")
	var field := LineEdit.new()
	field.placeholder_text = "Ім'я героя"
	field.max_length = 40
	actions.add_child(field)
	_button(actions, "Підтвердити", func(): _submit_name(field.text))
	field.text_submitted.connect(_submit_name)
	field.grab_focus()

func _submit_name(value: String) -> void:
	if not value.strip_edges().is_empty():
		dialogue.submit_name(value.strip_edges())

func _minigame(name: String, params: Dictionary) -> void:
	_clear(actions)
	if hint_text != "":
		_label(actions, hint_text, 16)
	var mini = load("res://scripts/minigame_ui.gd").new()
	actions.add_child(mini)
	mini.completed.connect(dialogue.submit_minigame)
	mini.setup(name, params)

func _cue(name: String, args: String) -> void:
	match name:
		"bg":
			current_bg = args
			bg.texture = _asset("backgrounds", args, ["webp", "png", "jpg", "svg"]) as Texture2D
			if bg.texture == null:
				bg.texture = load("res://assets/backgrounds/placeholder.svg") as Texture2D
			bg.modulate = Color(1, 1, 1, 0.6)
			backdrop.color = Color.from_hsv(float(posmod(args.hash(), 360)) / 360.0, 0.30, 0.20)
			location.text = "ІСТОРІЯ  /  " + args.replace("_", " ").capitalize()
		"music":
			if args != current_music:
				current_music = args
				_play(music_player, "music", args)
		"sfx":
			_play(sfx_player, "sfx", args)
		"fade_out":
			var tween := create_tween()
			tween.tween_property(bg, "modulate:a", 0.0, 0.25)
			tween.tween_property(bg, "modulate:a", 0.6, 0.45)
		"credits":
			credits_requested = true
		"minigame_hint":
			hint_text = args
			_notify(args)
		"ui_notice", "party_join":
			_notify(args)

func _asset(folder: String, id: String, extensions: Array) -> Resource:
	for ext in extensions:
		var path := "res://assets/%s/%s.%s" % [folder, id, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null

func _play(player: AudioStreamPlayer, folder: String, id: String) -> void:
	player.stop()
	player.stream = _asset(folder, id, ["ogg", "wav", "mp3"]) as AudioStream
	if player.stream != null:
		player.play()

func _finished(id: String) -> void:
	ending = id
	if not dialogue.is_active():
		_show_ending()

func _show_ending() -> void:
	dialog_view.hide()
	hub_view.show()
	nav.hide()
	_clear(page)
	location.text = "КІНЕЦЬ ІСТОРІЇ"
	_label(page, str(ENDINGS.get(ending, ending)), 44).modulate = GOLD
	_label(page, "Зібрано складів: %d/7 · Пам'ять: %d" % [GameState.syllable_count(), GameState.memory])
	if not credits_requested:
		_button(page, "Епілог · Корчма «Три вітри»", _epilogue)
	else:
		_label(page, "Історія завершена. Дякуємо, що слухали вітер.")
	_button(page, "Титри", _credits)
	_button(page, "До заставки", _title_screen)

func _epilogue() -> void:
	var path := "res://data/dialogues/epilogue.dlg"
	var preview = dialogue.script_for(path)
	if preview.errors.is_empty() and preview.has_label("tavern"):
		dialogue.start(path, "tavern", "epilogue")
	else:
		_notify("Епілог недоступний.")

func _credits() -> void:
	_clear(page)
	_label(page, "Лисогірська Колегія", 38)
	_label(page, "Оригінальна історія за мотивами українського фольклору.\nСюжет · Рушій · Візуальний шар\nДякуємо за подорож.")
	_button(page, "До заставки", _title_screen)
