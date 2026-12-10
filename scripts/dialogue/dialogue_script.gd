class_name DialogueScript
extends RefCounted
## Компілятор текстових діалогів (.dlg) у плоский список інструкцій.
##
## Синтаксис (докладно в docs/DIALOGUE_FORMAT.md):
##   === мітка                     вхід у сцену (попередня сцена тут закінчується)
##   == мітка                      внутрішня мітка (для @goto, результатів мініігор)
##   Імʼя: репліка                 репліка ("Імʼя (нотатка): ..." — нотатка для акторів)
##   ~ Імʼя: інша репліка          запасний варіант, якщо пам'ять < 40 (пропуски)
##   ~1 Імʼя: інша репліка         запасний варіант, якщо пам'ять < 70 (холодніші)
##   *оповідь*                     авторський текст без мовця
##   ? варіант [if умова]          вибір; тіло — з відступом
##   @if умова / @elif / @else     гілки з відступом
##   @команда аргументи            ефекти (див. COMMANDS)
##   # коментар

const COMMANDS := {
	"set": 1, "unset": 1, "add": 2, "trust": 2, "house": 2, "stat": 2,
	"memory": 1, "talan": 1, "dribky": 1, "syllable": 1, "steal": 1,
	"word": 1, "loseword": 0, "craft": 1, "tuition": 1, "pawn": 1,
	"journal": 1, "quest": 2, "cue": 1, "minigame": 1, "name": 0,
	"end": 0, "goto": 1, "call": 1, "ret": 0, "ending": 1, "unlock": 1,
	"item": 2, "decide_house": 0, "time": 0, "sleep": 0, "redeem": 1,
	"flag_if_memory": 3, "paytuition": 1, "sethouse": 1, "forgetname": 0, "relearn": 0, "waive": 1,
}

var path: String = ""
var program: Array = []
var labels: Dictionary = {}
var errors: Array = []

var _entries: Array = []


static func load_file(file_path: String) -> DialogueScript:
	var ds: DialogueScript = load("res://scripts/dialogue/dialogue_script.gd").new()
	ds.path = file_path
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		ds.errors.append("%s: файл не відкрито" % file_path)
		return ds
	ds.compile(f.get_as_text())
	return ds


func compile(source: String) -> void:
	program = []
	labels = {}
	_entries = []
	var lineno := 0
	for raw in source.split("\n"):
		lineno += 1
		var stripped: String = raw.strip_edges(false, true)
		var body: String = stripped.strip_edges()
		if body == "" or body.begins_with("#"):
			continue
		var indent := 0
		for ch in stripped:
			if ch == "\t":
				indent += 4
			elif ch == " ":
				indent += 1
			else:
				break
		_entries.append({"indent": indent, "text": body, "line": lineno})
	_block(0, 0)
	_resolve_check()


func has_label(label: String) -> bool:
	return labels.has(label)


# ---------- компіляція ----------

func _err(entry: Dictionary, msg: String) -> void:
	errors.append("%s:%d: %s" % [path, entry["line"], msg])


func _emit(ins: Dictionary) -> int:
	program.append(ins)
	return program.size() - 1


func _block(start: int, min_indent: int) -> int:
	var i := start
	var n := _entries.size()
	while i < n:
		var e: Dictionary = _entries[i]
		if e["indent"] < min_indent:
			return i
		var text: String = e["text"]
		if text.begins_with("=== "):
			# вхід у сцену: жорстка межа, попередня сцена не «перетікає» у цю
			var entry: String = text.substr(4).strip_edges()
			if labels.has(entry):
				_err(e, "мітка '%s' повторюється" % entry)
			if not program.is_empty():
				_emit({"t": "cmd", "name": "end", "args": "", "line": e["line"]})
			labels[entry] = program.size()
			i += 1
		elif text.begins_with("== "):
			var name: String = text.substr(3).strip_edges()
			if labels.has(name):
				_err(e, "мітка '%s' повторюється" % name)
			labels[name] = program.size()
			i += 1
		elif text.begins_with("?"):
			i = _choice_group(i, e["indent"])
		elif text.begins_with("@if "):
			i = _if_chain(i, e["indent"])
		elif text == "@else" or text.begins_with("@elif "):
			_err(e, "@else/@elif без @if")
			i += 1
		else:
			_simple(e)
			i += 1
	return i


func _body_end(from: int, indent: int) -> int:
	var k := from
	while k < _entries.size() and _entries[k]["indent"] > indent:
		k += 1
	return k


func _choice_group(i: int, indent: int) -> int:
	var opts: Array = []
	var j := i
	while j < _entries.size() and _entries[j]["indent"] == indent and _entries[j]["text"].begins_with("?"):
		var t: String = _entries[j]["text"].substr(1).strip_edges()
		var cond := ""
		var m := RegEx.create_from_string("^(.*?)\\s*\\[if (.+)\\]$").search(t)
		if m:
			t = m.get_string(1)
			cond = m.get_string(2)
		var end_k := _body_end(j + 1, indent)
		opts.append({"text": t, "cond": cond, "body": j + 1, "body_end": end_k, "entry": _entries[j]})
		j = end_k
	var choice_ins := {"t": "choice", "opts": [], "line": _entries[i]["line"]}
	_emit(choice_ins)
	var jumps: Array = []
	for o in opts:
		var ip := program.size()
		choice_ins["opts"].append({"text": o["text"], "cond": o["cond"], "ip": ip})
		if o["body"] < o["body_end"]:
			_block(o["body"], _entries[o["body"]]["indent"])
		jumps.append(_emit({"t": "jump", "ip": -1}))
	for jp in jumps:
		program[jp]["ip"] = program.size()
	return j


func _if_chain(i: int, indent: int) -> int:
	var jumps: Array = []
	var cur := i
	var pending_jz := -1
	while cur < _entries.size() and _entries[cur]["indent"] == indent:
		var e: Dictionary = _entries[cur]
		var text: String = e["text"]
		var is_if := text.begins_with("@if ") or text.begins_with("@elif ")
		var is_else := text == "@else"
		if cur != i and not (is_if or is_else):
			break
		if cur != i and text.begins_with("@if "):
			break
		if pending_jz >= 0:
			jumps.append(_emit({"t": "jump", "ip": -1}))
			program[pending_jz]["ip"] = program.size()
			pending_jz = -1
		var body_end := _body_end(cur + 1, indent)
		if is_else:
			if cur + 1 < body_end:
				_block(cur + 1, _entries[cur + 1]["indent"])
			cur = body_end
			break
		var cond: String = text.substr(text.find(" ") + 1).strip_edges()
		pending_jz = _emit({"t": "jz", "cond": cond, "ip": -1, "line": e["line"]})
		if cur + 1 < body_end:
			_block(cur + 1, _entries[cur + 1]["indent"])
		cur = body_end
	if pending_jz >= 0:
		program[pending_jz]["ip"] = program.size()
	for jp in jumps:
		program[jp]["ip"] = program.size()
	return cur


func _simple(e: Dictionary) -> void:
	var text: String = e["text"]
	if text.begins_with("@"):
		var sp := text.find(" ")
		var name := text.substr(1) if sp < 0 else text.substr(1, sp - 1)
		var args := "" if sp < 0 else text.substr(sp + 1).strip_edges()
		if not COMMANDS.has(name):
			_err(e, "невідома команда @%s" % name)
			return
		_emit({"t": "cmd", "name": name, "args": args, "line": e["line"]})
		return
	if text.begins_with("~"):
		var tier := 2
		var rest := text.substr(1)
		if rest.begins_with("1"):
			tier = 1
			rest = rest.substr(1)
		var parsed := _parse_line(rest.strip_edges())
		if parsed.is_empty() or program.is_empty() or program[-1]["t"] != "line":
			_err(e, "запасна репліка без основної")
			return
		program[-1]["fb"][tier] = parsed
		return
	if text.length() > 1 and text.begins_with("*") and text.ends_with("*"):
		_emit({"t": "narr", "text": text.substr(1, text.length() - 2), "line": e["line"]})
		return
	var parsed2 := _parse_line(text)
	if parsed2.is_empty():
		_err(e, "не вдалося розібрати: %s" % text.left(50))
		return
	parsed2["t"] = "line"
	parsed2["fb"] = {}
	parsed2["line"] = e["line"]
	_emit(parsed2)


func _parse_line(text: String) -> Dictionary:
	var colon := text.find(": ")
	if colon <= 0 or colon > 48:
		return {}
	var head := text.left(colon).strip_edges()
	var body := text.substr(colon + 2).strip_edges()
	var note := ""
	var m := RegEx.create_from_string("^(.*?)\\s*\\((.+)\\)$").search(head)
	if m:
		head = m.get_string(1)
		note = m.get_string(2)
	return {"who": head, "text": body, "note": note}


func _resolve_check() -> void:
	for ins in program:
		if ins["t"] == "cmd":
			var name: String = ins["name"]
			var args: String = ins["args"]
			var need: int = COMMANDS[name]
			var count := 0 if args == "" else args.split(" ", false).size()
			if name != "journal" and name != "cue" and name != "minigame" and count < need:
				errors.append("%s:%d: @%s: замало аргументів" % [path, ins["line"], name])
			if name == "goto" and not labels.has(args):
				errors.append("%s:%d: @goto невідомої мітки '%s'" % [path, ins["line"], args])
		elif ins["t"] == "jump" and ins["ip"] < 0:
			errors.append("%s: внутрішня помилка: непроставлений перехід" % path)
