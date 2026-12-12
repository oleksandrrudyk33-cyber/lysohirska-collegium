extends Node
const PlaythroughBot := preload("res://tests/bot.gd")
## Запуск: godot --headless --path . res://tests/test_main.tscn
## Перевіряє компіляцію всіх діалогів, посилання сцен, ядро й проходження ботом.

var failures: Array = []
var checks := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_dialogue_compile()
	_test_story_refs()
	_test_core()
	_test_late_flute_quest()
	_test_dialogue_features()
	_test_minigames()
	_test_bot_runs()
	_test_completionist()
	_test_fuzz()
	print("--- перевірок: %d, помилок: %d" % [checks, failures.size()])
	for f in failures:
		print("FAIL: ", f)
	get_tree().quit(1 if failures.size() > 0 else 0)


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func _test_dialogue_compile() -> void:
	var dir := DirAccess.open("res://data/dialogues")
	for file in dir.get_files():
		if file.ends_with(".dlg"):
			var ds := DialogueScript.load_file("res://data/dialogues/" + file)
			ok(ds.errors.is_empty(), "компіляція %s: %s" % [file, str(ds.errors)])
			print("%s: %d інструкцій, %d міток" % [file, ds.program.size(), ds.labels.size()])


func _test_story_refs() -> void:
	for ev in Story.events:
		var eds := Dialogue.script_for(Story.DIALOGUE_DIR + ev["file"] + ".dlg")
		ok(eds.has_label(ev["label"]), "подія %s: немає мітки" % ev["id"])
	for b in Social.beats:
		var bds := Dialogue.script_for("res://data/dialogues/social_%s.dlg" % b["friend"])
		ok(bds.has_label(b["label"]), "бейт %s: немає мітки %s" % [b["id"], b["label"]])
	var dir := DirAccess.open("res://data/dialogues")
	for file in dir.get_files():
		if not file.ends_with(".dlg"):
			continue
		var ds := Dialogue.script_for("res://data/dialogues/" + file)
		for ins in ds.program:
			if ins["t"] == "cmd" and ins["name"] == "call":
				var parts: PackedStringArray = ins["args"].split(" ", false)
				if parts.size() == 2:
					var other := Dialogue.script_for("res://data/dialogues/%s.dlg" % parts[0])
					ok(other.has_label(parts[1]), "%s: @call %s не існує" % [file, ins["args"]])
			elif ins["t"] == "cmd" and ins["name"] == "quest" and ins["args"].begins_with("start"):
				var qid: String = ins["args"].split(" ", false)[1]
				ok(Story.quests.has(qid), "%s: невідомий квест %s" % [file, qid])
			elif ins["t"] == "cmd" and ins["name"] == "minigame":
				var mname: String = ins["args"].split(" ", false)[0]
				ok(mname in ["sign", "rhythm", "thread_maze", "lanterns", "bells"], "%s: невідома мініігра %s" % [file, mname])
				if mname == "rhythm":
					for tok in ins["args"].split(" ", false):
						if tok.begins_with("chart="):
							ok(RhythmGame.from_chart(tok.substr(6)) != null, "%s: немає чарту %s" % [file, tok])
	for id in Story.scene_order:
		var s: Dictionary = Story.scenes[id]
		var path: String = Story.DIALOGUE_DIR + s["file"] + ".dlg"
		var ds := Dialogue.script_for(path)
		ok(ds.has_label(s["label"]), "сцена %s: немає мітки %s у %s" % [id, s["label"], path])
		if s.has("after"):
			ok(Story.scenes.has(s["after"]), "сцена %s: after=%s не існує" % [id, s["after"]])


func _test_bot_runs() -> void:
	var strategies := {
		"true_name": ["Показати лист Берегині", "Я не віддам склади", "Я викуплю твій голос", "Так, пограємо"],
		"silence": ["Показати лист Берегині", "Я не вимовлю", "Я викуплю твій голос", "Заставити п'ять"],
		"return": ["Віддати склади", "Заставити п'ять", "Піти до лавки"],
	}
	for name in strategies:
		var bot := PlaythroughBot.new()
		var ending := bot.run(strategies[name])
		print("[%s] кінцівка=%s, сцен=%d, реплік=%d, день=%d, пам'ять=%d, склади=%d" % [name, ending, bot.scenes_played.size(), bot.lines_total, Calendar.day, GameState.memory, GameState.syllable_count()])
		ok(ending != "" and not ending.begins_with("ERROR"), "бот %s не дійшов до кінцівки: %s %s" % [name, ending, str(bot.log)])


func _fresh() -> void:
	Game.new_game()
	Dialogue.auto_minigame = true


func _skip_prologue() -> void:
	for id in ["p_frame", "p_well", "p_gate", "p_sorting", "p_word", "p_night"]:
		GameState.done_scenes[id] = 1


func _test_late_flute_quest() -> void:
	_fresh()
	# Arrange a returned player at the point when Ruta first asks about her flute.
	Calendar.day = 36
	Calendar.slot = Calendar.Slot.DAY
	for id in Story.scenes:
		var scene: Dictionary = Story.scenes[id]
		if scene["mandatory"] and int(scene["day"]) < Calendar.day:
			GameState.done_scenes[id] = scene["day"]
	GameState.add_trust("ruta", 2)
	var choose_first := func(_options: Array) -> int: return 0
	ok(GameState.craft_level("rizbliarstvo") < 2, "До прохання Рути різьбярство ще не вивчено")
	ok(Story.is_available("q_flute_1") and Story.begin("q_flute_1"), "Рута просить сопілку навіть без навички")
	Dialogue.drive(choose_first)
	ok(Story.quest_state("ruta_flute") == "active" and not GameState.flag("flute_promised"), "Без обіцянки квест залишається активним")
	for _i in 4:
		Economy.work("rizbliarstvo")
		Calendar.advance_slot()
	ok(not Story.is_available("q_flute_2"), "Виготовлення сопілки ще закрите на першому рівні")
	Economy.work("rizbliarstvo")
	Calendar.advance_slot()
	ok(Story.is_available("q_flute_2") and Story.begin("q_flute_2"), "Після навчання можна виготовити сопілку без давньої обіцянки")
	Dialogue.drive(choose_first)
	ok(Story.is_available("q_flute_3") and Story.begin("q_flute_3"), "Нову сопілку можна віднести Руті")
	Dialogue.drive(choose_first)
	ok(Story.quest_state("ruta_flute") == "done", "Квест Рути завершено після пізнього навчання")


func _test_core() -> void:
	_fresh()
	# гроші
	ok(GameState.dribky == 1500, "старт 15 талан")
	GameState.add_talan(3)
	ok(GameState.money_text() == "18 т. 0 м. 0 д.", "money_text: " + GameState.money_text())
	# довіра має межі
	for i in 10:
		GameState.add_trust("ruta", 1)
	ok(GameState.trust_of("ruta") == GameState.TRUST_MAX, "довіра обмежена")
	# пам'ять і пороги
	GameState.memory = 69
	ok(GameState.memory_tier() == 1, "поріг 70")
	GameState.memory = 39
	ok(GameState.memory_tier() == 2, "поріг 40")
	GameState.memory = 14
	ok(GameState.memory_tier() == 3, "поріг 15")
	# застава
	_fresh()
	ok(Economy.pawn(5), "застава 5")
	ok(GameState.dribky == 1500 + 2000, "застава дає 20 талан")
	ok(GameState.memory == 95 and GameState.memory_cap() == 95, "стеля пам'яті після застави")
	Economy.on_new_season()
	ok(Economy.total_debt_dribky() == 2000 + 200, "відсоток 10%% за сезон: %d" % Economy.total_debt_dribky())
	ok(Economy.redeem(0), "викуп")
	ok(GameState.memory_cap() == 100 and Economy.total_debt_dribky() == 0, "стеля відновлена")
	_fresh()
	Economy.pawn(5)
	Economy.on_new_season()
	Economy.on_new_season()
	ok(GameState.counter("sold_memories") == 5 and GameState.flag("memories_sold"), "борг продано за 2 сезони")
	ok(GameState.memory_cap() == 95, "продані згадки не повертаються")
	# плата
	_fresh()
	Economy.tuition_modifier = -50
	ok(Economy.tuition_for(1) == 30, "мінімум плати")
	Economy.tuition_modifier = 50
	ok(Economy.tuition_for(1) == 60, "максимум плати")
	# ремесла
	_fresh()
	var r: Dictionary = Economy.work("pysankarstvo")
	ok(r["ok"] and r["earned"] == 300, "писанкарство рівень 1 = 3 талан: %s" % str(r))
	for i in 20:
		Economy.work("pysankarstvo")
	ok(GameState.craft_level("pysankarstvo") >= 3, "рівень ремесла росте")
	# календар
	_fresh()
	_skip_prologue()
	var d0 := Calendar.day
	ok(Calendar.advance_slot() and Calendar.slot == 1, "слот")
	GameState.memory = 50
	Calendar.sleep()
	ok(Calendar.day == d0 + 1 and GameState.memory == 55, "сон +5 пам'яті")
	ok(Calendar.season_name() == "Осінь", "осінь")
	Calendar.day = 31
	ok(Calendar.season_name() == "Зима", "зима на 31 день")
	# блокування обов'язковою сценою
	_fresh()
	ok(Story.blocking_scene() == "p_frame", "пролог блокує час")
	ok(not Calendar.advance_slot(), "advance_slot заблоковано")
	# збереження
	_fresh()
	GameState.set_flag("x")
	GameState.give_syllable(3)
	GameState.add_trust("lukia", 2)
	GameState.hero_name = "Орися"
	Economy.pawn(5)
	Calendar.day = 42
	var snap := Game.snapshot()
	var text := JSON.stringify(snap)
	_fresh()
	ok(Game.restore(JSON.parse_string(text)), "restore")
	ok(GameState.flag("x") and GameState.has_syllable(3) and GameState.trust_of("lukia") == 2, "стан після restore")
	ok(GameState.hero_name == "Орися" and Calendar.day == 42 and Economy.loans.size() == 1, "календар і позики після restore")
	ok(Game.save_game(9) and Game.load_game(9), "save/load файлом")
	# магія
	_fresh()
	ok(Magic.cast("zviazhy")["reason"] == "unknown_word", "невідоме слово")
	GameState.learn_word("zviazhy")
	ok(Magic.cast("zviazhy")["cost"] == 1 and GameState.memory == 99, "слово = 1 згадка")
	ok(Magic.cast("zviazhy", "kolo", "vohon")["reason"] == "bad_sign", "знак не вивчено")
	GameState.set_flag("sign_kolo")
	GameState.set_flag("element_vohon")
	var res: Dictionary = Magic.cast("zviazhy", "kolo", "vohon")
	ok(res["ok"] and res["cost"] == 3 and res["spell"] != null, "повне закляття = 3")
	ok(Magic.cast("zviazhy", "kolo")["reason"] == "incomplete", "неповне закляття")
	ok(Magic.cast("zviazhy", "", "", "Ім'я")["cost"] == 10, "справжнє ім'я = 10")
	ok(Magic.cast("zviazhy", "", "", "", true)["cost"] == 25, "ритуал = 25")
	GameState.memory = 20
	ok(Magic.cast("zviazhy", "", "", "", true)["reason"] == "no_memory", "не вистачає згадок")
	GameState.memory = 10
	ok(Magic.cast("zviazhy")["reason"] == "forgotten" and GameState.lost_words.has("zviazhy"), "забування Слова на межі 15")
	GameState.set_flag("kupala_free")
	GameState.learn_word("zviazhy")
	GameState.memory = 80
	ok(Magic.cast("zviazhy")["cost"] == 0 and GameState.memory == 80, "Купала: безкоштовно")
	# склади
	_fresh()
	GameState.give_syllable(1)
	GameState.steal_syllable(2)
	GameState.give_syllable(2)
	ok(GameState.syllable_count() == 1 and GameState.stolen_count() == 1, "вкрадений склад не повертається")


func _test_dialogue_features() -> void:
	_fresh()
	var ds := DialogueScript.new()
	ds.path = "inline"
	ds.compile("""
=== start
Автор: Привіт, {hero}!
~ Автор: …
@set seen
@if flag("seen") and mem() > 50
    Автор: гілка А
@elif flag("zzz")
    Автор: гілка Б
@else
    Автор: гілка В
? перший
    Автор: вибрав перший
? прихований [if flag("nope")]
    Автор: ніколи
? другий
    @add n 5
@call sub
Автор: {г:він|вона} кінець
@end
== sub
Автор: підпрограма
@ret
""")
	ok(ds.errors.is_empty(), "inline-компіляція: " + str(ds.errors))
	Dialogue._scripts["inline"] = ds
	GameState.hero_name = "Тест"
	var texts: Array = []
	var cb := func(line): texts.append(line["text"])
	Dialogue.line_shown.connect(cb)
	var shown_choices: Array = []
	var cb2 := func(opts): shown_choices.append(opts.size())
	Dialogue.choices_shown.connect(cb2)
	Dialogue.start("inline", "start")
	Dialogue.drive(func(o): return 1)
	Dialogue.line_shown.disconnect(cb)
	Dialogue.choices_shown.disconnect(cb2)
	ok(texts[0] == "Привіт, Тест!", "підстановка {hero}: " + str(texts))
	ok(texts[1] == "гілка А", "@if/@elif/@else: " + str(texts))
	ok(shown_choices == [2], "прихований варіант не показано: " + str(shown_choices))
	ok(GameState.counter("n") == 5, "ефект у виборі")
	ok(texts.has("підпрограма"), "@call/@ret")
	ok(texts[-1] == "він кінець", "рід героя за замовчуванням чоловічий: " + str(texts))
	# пропуски в діалозі
	GameState.memory = 30
	texts.clear()
	Dialogue.line_shown.connect(cb)
	Dialogue.start("inline", "start")
	Dialogue.drive(func(o): return 0)
	Dialogue.line_shown.disconnect(cb)
	ok(texts[0] == "…", "запасна репліка при пам'яті < 40: " + str(texts))
	# безіменний і псевдоніми
	GameState.memory = 100
	ok(Dialogue.resolve_speaker("Безіменний")["name"] == "…", "Безіменний мовчить іменем")
	ok(Dialogue.resolve_speaker("Явір")["name"] == "Незнайомець", "Явір невідомий")
	GameState.set_flag("yavir_known")
	ok(Dialogue.resolve_speaker("Явір")["name"] == "Явір", "Явір відкритий")
	GameState.set_flag("mokryna_forgotten")
	ok(Dialogue.resolve_speaker("Мокрина")["name"] == "бібліотекарка", "ім'я Мокрини забуте")
	GameState.set_flag("hero_female")
	ok(Dialogue._gender("{г:він|вона}") == "вона", "жіноча форма")


func _test_minigames() -> void:
	_fresh()
	for seed_value in range(1, 60):
		var m := ThreadMaze.generate("t", seed_value)
		ok(not m.safe_path().is_empty(), "лабіринт %d розв'язний" % seed_value)
		m.auto_solve()
		ok(m.finished and m.success and m.alarms == 0, "лабіринт %d проходиться без тривог" % seed_value)
	var m2 := ThreadMaze.generate("t", 5)
	ok(m2.move_to(Vector2i(3, 3)) == "illegal", "стрибати не можна")
	var l := LanternPuzzle.generate("l", 3)
	ok(l.light(l.sequence[0]) == "ok", "ліхтар: правильна нота")
	var wrong: int = (l.sequence[1] + 1) % 4
	if wrong == l.sequence[1]:
		wrong = 0
	l.light(l.sequence[0] if l.progress == 0 else wrong)
	var l2 := LanternPuzzle.generate("l", 4)
	l2.auto_solve()
	ok(l2.finished and l2.success, "ліхтарі автопроходження")
	var b := BellListener.generate("b", 11)
	var distinct := {}
	for r in b.rhythms:
		distinct[r] = true
	ok(distinct.size() == 2, "дзвони: рівно два ритми")
	ok(b.rhythms.count(b.rhythms[b.odd]) == 1, "дзвони: один фальшивий")
	b.pick((b.odd + 1) % 10)
	b.pick((b.odd + 2) % 10)
	b.pick((b.odd + 3) % 10)
	ok(b.finished and not b.success, "три помилки — поразка")
	var r := RhythmGame.from_chart("river_song")
	ok(r != null and r.notes.size() > 5, "ритм: чарт завантажено")
	var first: Dictionary = r.notes[0]
	ok(r.hit(first["t"], first["lane"]) == "perfect", "ритм: влучення")
	ok(r.hit(first["t"], first["lane"]) == "miss", "ритм: повторний натиск у ту саму ноту")
	r.update(1000.0)
	ok(r.finished and not r.success, "ритм: пропущені ноти = поразка")
	for chart in ["sopilka_pokrova", "river_song", "carol", "gopak", "final_recital", "fire_rescue"]:
		var g := RhythmGame.from_chart(chart)
		ok(g != null, "чарт " + chart)
		if g:
			g.auto_solve()
			ok(g.success, "чарт %s автопроходиться" % chart)


func _test_fuzz() -> void:
	var counts := {}
	for seed_value in range(1, 31):
		var bot := PlaythroughBot.new()
		bot.rng = RandomNumberGenerator.new()
		bot.rng.seed = seed_value
		bot.do_social = seed_value % 2 == 0
		bot.do_lessons = seed_value % 3 == 0
		var ending := bot.run([])
		counts[ending] = int(counts.get(ending, 0)) + 1
		ok(ending in ["true_name", "silence", "return"], "фаз %d: кінцівка '%s' (сцен %d, день %d)" % [seed_value, ending, bot.scenes_played.size(), Calendar.day])
	print("[fuzz] розподіл кінцівок: ", counts)


func _test_completionist() -> void:
	var bot := PlaythroughBot.new()
	bot.do_social = true
	bot.do_lessons = true
	bot.do_events = true
	bot.rotate_crafts = true
	var ending := bot.run(["Показати лист Берегині", "Я не віддам склади", "Я викуплю твій голос", "Так, пограємо", "Допомогти", "Зробити", "Я зроблю нову", "Верба", "Піду", "Відшукати", "Прийняти"])
	var done_q := 0
	for q in Story.quests:
		if Story.quest_state(q) == "done":
			done_q += 1
	var socials := 0
	for b in Social.beats:
		if Social.is_done(b["id"]):
			socials += 1
	print("[completionist] кінцівка=%s сцен=%d подій=%d реплік=%d соц.бейтів=%d/25 квестів завершено=%d/%d довіра=%s" % [ending, bot.scenes_played.size(), bot.events_played.size(), bot.lines_total, socials, done_q, Story.quests.size(), str(GameState.trust)])
	ok(ending == "true_name", "комплітіоніст отримує справжню кінцівку: " + ending)
	ok(bot.scenes_played.size() > 70, "комплітіоніст зіграв багато сцен: %d" % bot.scenes_played.size())
	ok(socials >= 15, "бейти стосунків проходяться: %d" % socials)
