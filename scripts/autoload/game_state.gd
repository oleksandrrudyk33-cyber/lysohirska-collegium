extends Node
## Глобальний стан гри: гроші, пам'ять роду, характеристики, дім.
## Валюта: талан (золото) = 10 місячок (срібло) = 100 дрібок (мідь).
## Усі гроші зберігаються в дрібках, щоб не було дробових значень.

signal money_changed
signal memory_changed

const DRIBKY_PER_MISYACHKA := 10
const DRIBKY_PER_TALAN := 100
const MEMORY_MAX := 100

## Пороги пам'яті (див. docs/DESIGN.md).
const TIER_COLD := 70
const TIER_GAPS := 40
const TIER_FORGET := 15

var dribky: int = 15 * DRIBKY_PER_TALAN  # старт: 15 талан
var memory: int = MEMORY_MAX
var house: String = ""
var stats: Dictionary = {
	"knowledge": 1,
	"courage": 1,
	"cunning": 1,
	"empathy": 1,
}


## Рівні ремесел (id ремесла -> 1..5). Невідоме ремесло = рівень 0 (не вивчене).
var craft_levels: Dictionary = {}


func craft_level(craft_id: String) -> int:
	return craft_levels.get(craft_id, 0)


func practice_craft(craft: Craft) -> int:
	## Практика в слоті: платить за роботу. Зростання рівня ще не реалізоване (TODO).
	var level: int = maxi(1, craft_level(craft.id))
	craft_levels[craft.id] = level
	add_money(craft.income_dribky(level))
	return level


func add_money(amount_dribky: int) -> void:
	dribky += amount_dribky
	money_changed.emit()


func can_afford(amount_dribky: int) -> bool:
	return dribky >= amount_dribky


func spend_money(amount_dribky: int) -> bool:
	if not can_afford(amount_dribky):
		return false
	dribky -= amount_dribky
	money_changed.emit()
	return true


func money_text() -> String:
	var talany: int = dribky / DRIBKY_PER_TALAN
	var rest: int = dribky % DRIBKY_PER_TALAN
	var misyachky: int = rest / DRIBKY_PER_MISYACHKA
	var drib: int = rest % DRIBKY_PER_MISYACHKA
	return "%d т. %d м. %d д." % [talany, misyachky, drib]


func spend_memory(cost: int) -> bool:
	if cost > memory:
		return false
	memory -= cost
	memory_changed.emit()
	return true


func restore_memory(amount: int) -> void:
	memory = mini(MEMORY_MAX, memory + amount)
	memory_changed.emit()


## Що відбувається з героєм при поточному рівні пам'яті.
func memory_tier_text() -> String:
	if memory < TIER_FORGET:
		return "Ти забуваєш вивчені Слова"
	if memory < TIER_GAPS:
		return "У розмовах з'являються пропуски"
	if memory < TIER_COLD:
		return "Знайомі говорять холодніше"
	return "Пам'ять ясна"
