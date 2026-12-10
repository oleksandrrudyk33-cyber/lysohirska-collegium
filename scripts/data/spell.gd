class_name Spell
extends Resource
## Закляття = Слово + Знак + Стихія. Редагується як .tres у data/spells/.

@export var word: String = ""
@export var sign: String = ""
@export var element: String = ""
@export var memory_cost: int = 3
@export_multiline var description: String = ""


func title() -> String:
	return "%s · %s · %s" % [word, sign, element]
