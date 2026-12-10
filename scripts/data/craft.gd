class_name Craft
extends Resource
## Ремесло: заробіток у вільному слоті + предмети для магії.
## Редагується як .tres у data/crafts/.

@export var id: String = ""
@export var display_name: String = ""
@export var product: String = ""
@export var minigame: String = ""
@export var magic_use: String = ""
@export var mentor: String = ""
## Заробіток за слот на рівнях 1 і 5, у талан (проміжні значення інтерполюються).
@export var income_min_talan: int = 3
@export var income_max_talan: int = 8
@export var max_level: int = 5


func income_dribky(level: int) -> int:
	var t := clampf(float(level - 1) / maxf(1.0, float(max_level - 1)), 0.0, 1.0)
	var talany := lerpf(income_min_talan, income_max_talan, t)
	return roundi(talany * GameState.DRIBKY_PER_TALAN)
