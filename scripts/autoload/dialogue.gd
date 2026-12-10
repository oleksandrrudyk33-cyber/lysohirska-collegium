extends Node
## Виконавець діалогів. Не містить візуалу: UI підписується на сигнали
## і викликає advance()/choose()/submit_minigame()/submit_name().
##
## Потік: start() -> сигнал line_shown -> advance() -> ... -> choices_shown -> choose(i)
##   -> ... -> scene_finished. Побічні ефекти (@set, @trust ...) виконуються в runner.

signal scene_started(scene_id: String)
signal scene_finished(scene_id: String)
signal line_shown(line: Dictionary)
signal choices_shown(options: Array)
signal cue(name: String, args: String)
signal minigame_requested(name: String, params: Dictionary)
signal name_requested
signal ending_reached(ending_id: String)
signal journal_added(text: String)

const CHARACTERS_PATH := "res://data/characters.json"
const MAX_STEPS := 20000

enum Wait { NONE, ADVANCE, CHOICE, MINIGAME, NAME }

var characters: Dictionary = {}
var env := DialogueEnv.new()
var active: bool = false
var waiting: int = Wait.NONE
var scene_id: String = ""
var current: DialogueScript
var ip: int = 0
var stack: Array = []
var history: Array = []
var _scripts: Dictionary = {}
var _exprs: Dictionary = {}
var _pending_choices: Array = []
var _pending_minigame: Dictionary = {}
var last_ending: String = ""
## Лише для тестів/ботів: якщо задано, мініігри розв'язуються без UI.
var auto_minigame: Variant = null


func _ready() -> void:
	var f := FileAccess.open(CHARACTERS_PATH, FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			characters = parsed


func script_for(path: String) -> DialogueScript:
	if not _scripts.has(path):
		_scripts[path] = DialogueScript.load_file(path)
	return _scripts[path]


func is_active() -> bool:
	return active


## Починає діалог. path — файл .dlg, label — мітка входу.
func start(path: String, label: String = "start", id: String = "") -> bool:
	var ds := script_for(path)
	if not ds.errors.is_empty() or not ds.has_label(label):
		push_error("Діалог %s#%s недоступний: %s" % [path, label, str(ds.errors)])
		return false
	current = ds
	ip = ds.labels[label]
	stack = []
	waiting = Wait.NONE
	active = true
	scene_id = id if id != "" else "%s#%s" % [path.get_file().get_basename(), label]
	scene_started.emit(scene_id)
	_run()
	return true


func advance() -> void:
	if active and waiting == Wait.ADVANCE:
		waiting = Wait.NONE
		_run()


func choose(index: int) -> void:
	if not active or waiting != Wait.CHOICE:
		return
	if index < 0 or index >= _pending_choices.size():
		return
	var opt: Dictionary = _pending_choices[index]
	waiting = Wait.NONE
	ip = opt["ip"]
	_run()


func submit_minigame(success: bool, score: float = 1.0) -> void:
	if not active or waiting != Wait.MINIGAME:
		return
	GameState.set_counter("last_minigame_score", roundi(score * 100))
	GameState.set_flag("minigame_ok", success)
	waiting = Wait.NONE
	var target: String = _pending_minigame["win"] if success else _pending_minigame["lose"]
	if target != "":
		_jump_label(target)
	_run()


func submit_name(text: String) -> void:
	if not active or waiting != Wait.NAME:
		return
	var clean := text.strip_edges()
	GameState.hero_name = clean if clean != "" else "Мандрівник"
	waiting = Wait.NONE
	_run()


func finish() -> void:
	if not active:
		return
	active = false
	waiting = Wait.NONE
	var id := scene_id
	scene_finished.emit(id)


# ---------- виконання ----------

func _run() -> void:
	var steps := 0
	while active and waiting == Wait.NONE:
		steps += 1
		if steps > MAX_STEPS:
			push_error("Діалог зациклився: " + scene_id)
			finish()
			return
		if ip >= current.program.size():
			_return_or_finish()
			continue
		var ins: Dictionary = current.program[ip]
		ip += 1
		match ins["t"]:
			"line":
				_show_line(ins)
			"narr":
				_emit_line({"who": "", "name": "", "id": "narrator", "text": _subst(ins["text"]), "note": "", "narration": true, "gap": false, "nameless": false})
				waiting = Wait.ADVANCE
			"jump":
				ip = ins["ip"]
			"jz":
				if not _eval(ins["cond"]):
					ip = ins["ip"]
			"choice":
				_show_choice(ins)
			"cmd":
				_exec(ins["name"], ins["args"])


func _return_or_finish() -> void:
	if stack.is_empty():
		finish()
	else:
		var frame: Dictionary = stack.pop_back()
		current = frame["script"]
		ip = frame["ip"]


func _show_line(ins: Dictionary) -> void:
	var who: String = ins["who"]
	var text: String = ins["text"]
	var note: String = ins["note"]
	var gap := false
	var tier := GameState.memory_tier()
	var fb: Dictionary = ins["fb"]
	var use_tier := 0
	if tier >= 2 and fb.has(2):
		use_tier = 2
	elif tier >= 1 and fb.has(1):
		use_tier = 1
	if use_tier > 0:
		who = fb[use_tier]["who"]
		text = fb[use_tier]["text"]
		note = fb[use_tier]["note"]
		gap = true
	var ch := resolve_speaker(who)
	_emit_line({"who": who, "name": ch["name"], "id": ch["id"], "text": _subst(text), "note": note, "narration": false, "gap": gap, "nameless": ch["nameless"]})
	waiting = Wait.ADVANCE


func _emit_line(line: Dictionary) -> void:
	history.append(line)
	if history.size() > 200:
		history.pop_front()
	line_shown.emit(line)


func resolve_speaker(who: String) -> Dictionary:
	var def: Dictionary = characters.get(who, {})
	var display: String = def.get("display", who)
	for rule in def.get("alias_if", []):
		if _eval(rule["cond"]):
			display = rule["name"]
	return {
		"id": def.get("id", who.to_lower()),
		"name": _subst(display),
		"nameless": bool(def.get("nameless", false)),
	}


func _subst(text: String) -> String:
	if text.find("{") < 0:
		return text
	var hero := GameState.hero_name if GameState.hero_name != "" else "…"
	text = _gender(text)
	return text.replace("{hero}", hero).replace("{house}", GameState.house_name()).replace("{money}", GameState.money_text()).replace("{tuition}", str(Economy.tuition_for(1))).replace("{debt}", str(Economy.total_debt_dribky() / GameState.DRIBKY_PER_TALAN))


## {г:почув|почула} -> форма за статтю героя (прапор hero_female).
func _gender(text: String) -> String:
	if text.find("{г:") < 0:
		return text
	var female := GameState.flag("hero_female")
	var re := RegEx.create_from_string("\\{г:([^|}]*)\\|([^}]*)\\}")
	var out := text
	for m in re.search_all(text):
		out = out.replace(m.get_string(0), m.get_string(2) if female else m.get_string(1))
	return out


func _show_choice(ins: Dictionary) -> void:
	_pending_choices = []
	var shown: Array = []
	for o in ins["opts"]:
		if o["cond"] == "" or _eval(o["cond"]):
			_pending_choices.append(o)
			shown.append({"index": shown.size(), "text": _subst(o["text"])})
	if _pending_choices.is_empty():
		push_error("Порожній вибір у %s (рядок %s)" % [scene_id, str(ins.get("line", "?"))])
		finish()
		return
	waiting = Wait.CHOICE
	choices_shown.emit(shown)


func _eval(cond: String) -> bool:
	if cond == "":
		return true
	var e: Expression
	if _exprs.has(cond):
		e = _exprs[cond]
	else:
		e = Expression.new()
		if e.parse(cond) != OK:
			push_error("Помилка умови '%s': %s" % [cond, e.get_error_text()])
			return false
		_exprs[cond] = e
	var result: Variant = e.execute([], env, false)
	if e.has_execute_failed():
		push_error("Умова не виконалась: " + cond)
		return false
	return bool(result)


# ---------- команди ----------

func _jump_label(label: String) -> void:
	if current.has_label(label):
		ip = current.labels[label]
	else:
		push_error("Немає мітки '%s' у %s" % [label, current.path])


func _exec(name: String, args: String) -> void:
	var p := args.split(" ", false)
	match name:
		"set":
			if args.find("=") >= 0:
				var kv := args.split("=", false, 1)
				var raw := kv[1].strip_edges()
				GameState.set_flag(kv[0].strip_edges(), int(raw) if raw.is_valid_int() else raw)
			else:
				GameState.set_flag(args)
		"unset":
			GameState.unset_flag(args)
		"add":
			GameState.add_counter(p[0], int(p[1]))
		"trust":
			GameState.add_trust(p[0], int(p[1]))
		"house":
			GameState.add_house_points(p[0], int(p[1]))
		"stat":
			GameState.add_stat(p[0], int(p[1]))
		"memory":
			GameState.change_memory(int(p[0]))
		"talan":
			GameState.add_talan(int(p[0]))
		"dribky":
			GameState.add_money(int(p[0]))
		"syllable":
			GameState.give_syllable(int(p[0]))
		"steal":
			GameState.steal_syllable(int(p[0]))
		"word":
			GameState.learn_word(p[0])
		"loseword":
			var w := GameState.pick_word_to_lose(Calendar.day + GameState.counter("lost_word_roll"))
			if w != "":
				GameState.lose_word(w)
				GameState.set_flag("lost_word")
				GameState.set_flag("lost_word_id", w)
		"craft":
			GameState.learn_craft(p[0])
		"tuition":
			Economy.tuition_modifier += int(p[0])
		"pawn":
			Economy.pawn(int(p[0]))
		"paytuition":
			if not Economy.pay_tuition(int(p[0])):
				GameState.set_flag("tuition_failed")
			else:
				GameState.unset_flag("tuition_failed")
		"waive":
			Economy.tuition_state[int(p[0])] = "paid"
			GameState.unset_flag("tuition_overdue")
		"redeem":
			Economy.redeem_all() if p[0] == "all" else Economy.redeem(int(p[0]))
		"journal":
			GameState.add_journal(args)
			journal_added.emit(args)
		"quest":
			if p[0] == "start":
				Story.start_quest(p[1])
			else:
				Story.finish_quest(p[1])
		"unlock":
			Story.unlock_scene(p[0])
		"item":
			GameState.inventory[p[0]] = maxi(0, int(GameState.inventory.get(p[0], 0)) + int(p[1]))
		"cue":
			cue.emit(p[0], "" if p.size() < 2 else args.substr(p[0].length()).strip_edges())
		"minigame":
			_start_minigame(args)
		"name":
			if auto_minigame != null:
				GameState.hero_name = "Тестовий"
			else:
				waiting = Wait.NAME
				name_requested.emit()
		"relearn":
			var lw: Variant = GameState.flag_value("lost_word_id", "")
			if str(lw) != "" and Magic.relearn(str(lw)):
				GameState.unset_flag("lost_word")
		"forgetname":
			GameState.hero_name = ""
		"sethouse":
			GameState.set_house(p[0])
		"decide_house":
			GameState.set_house(GameState.leading_house())
		"time":
			Calendar.advance_slot()
		"sleep":
			Calendar.sleep()
		"goto":
			_jump_label(args)
		"call":
			var parts := args.split(" ", false)
			stack.append({"script": current, "ip": ip})
			if parts.size() == 1:
				_jump_label(parts[0])
			else:
				var other := script_for("res://data/dialogues/%s.dlg" % parts[0])
				if other.has_label(parts[1]):
					current = other
					ip = other.labels[parts[1]]
				else:
					push_error("@call: немає %s#%s" % [parts[0], parts[1]])
					stack.pop_back()
		"ret":
			_return_or_finish()
		"end":
			finish()
		"ending":
			last_ending = p[0]
			GameState.set_flag("ending_" + p[0])
			ending_reached.emit(p[0])
		"flag_if_memory":
			# @flag_if_memory <поріг> <прапор> : ставить прапор, якщо пам'ять >= порога
			if GameState.memory >= int(p[0]):
				GameState.set_flag(p[1])


## Формат: @minigame назва [ключ=значення ...] -> мітка_перемоги [мітка_поразки]
func _start_minigame(args: String) -> void:
	var arrow := args.find("->")
	var head := args if arrow < 0 else args.left(arrow).strip_edges()
	var tail := "" if arrow < 0 else args.substr(arrow + 2).strip_edges()
	var hp := head.split(" ", false)
	var params := {}
	for i in range(1, hp.size()):
		var kv := hp[i].split("=", false, 1)
		params[kv[0]] = kv[1] if kv.size() > 1 else true
	var tp := tail.split(" ", false)
	_pending_minigame = {"name": hp[0], "win": tp[0] if tp.size() > 0 else "", "lose": tp[1] if tp.size() > 1 else (tp[0] if tp.size() > 0 else "")}
	if auto_minigame != null:
		submit_after_auto()
		return
	waiting = Wait.MINIGAME
	minigame_requested.emit(hp[0], params)


func _auto_ok() -> bool:
	if auto_minigame is Callable:
		return bool(auto_minigame.call())
	return bool(auto_minigame)


func submit_after_auto() -> void:
	var ok := _auto_ok()
	GameState.set_flag("minigame_ok", ok)
	var target: String = _pending_minigame["win"] if ok else _pending_minigame["lose"]
	if target != "":
		_jump_label(target)


# ---------- допоміжне для ботів і тестів ----------

## Проходить діалог без UI. policy(options: Array) -> int — індекс вибору.
func run_auto(path: String, label: String, policy: Callable, id: String = "") -> int:
	if not start(path, label, id):
		return -1
	return drive(policy)


## Доводить уже запущений діалог до кінця. Повертає кількість показаних реплік.
func drive(policy: Callable) -> int:
	var lines := 0
	var guard := 0
	while active and guard < 5000:
		guard += 1
		match waiting:
			Wait.ADVANCE:
				lines += 1
				advance()
			Wait.CHOICE:
				var opts: Array = []
				for i in _pending_choices.size():
					opts.append({"index": i, "text": _pending_choices[i]["text"]})
				choose(clampi(int(policy.call(opts)), 0, opts.size() - 1))
			Wait.MINIGAME:
				submit_minigame(_auto_ok() if auto_minigame != null else true)
			Wait.NAME:
				submit_name("Тестовий")
			_:
				break
	return lines


func _exit_tree() -> void:
	# Release compiled dialogue resources before Godot unloads global script classes.
	current = null
	_scripts.clear()
	_exprs.clear()
	stack.clear()
