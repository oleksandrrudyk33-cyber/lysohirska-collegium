extends Node
## Економіка Колегії: плата за навчання, заробіток ремеслами, лавка Заставника.
##
## Лавка: 5 згадок → 20 талан (4 т. за згадку). Відсоток 10% за кожен сезон.
## Заставлені згадки зменшують стелю пам'яті (GameState.memory_cap()).
## Якщо борг не викуплено за 2 сезони, згадки «продаються» Явору назавжди.

signal tuition_due(semester: int, amount_talan: int)
signal tuition_paid(semester: int)
signal loan_changed
signal loan_sold(memories: int)

const TUITION_BASE := 45
const TUITION_MIN := 30
const TUITION_MAX := 60
const PAWN_TALAN_PER_MEMORY := 4
const INTEREST_PER_SEASON := 0.10
const SELL_AFTER_SEASONS := 2
const PIE_PRICE_DRIBKY := 30
const PIE_MEMORY := 3
const CRAFT_ITEMS := {
	"pysankarstvo": "pysanka", "zillievarinnia": "potion", "tkatstvo": "rushnyk",
	"honcharstvo": "jug", "kovalstvo": "horseshoe", "rizbliarstvo": "flute", "vypikannia": "pie",
}

## Поправка до плати від співбесіди (у талан).
var tuition_modifier: int = 0
var tuition_state: Dictionary = {}  # семестр -> "paid" | "due" | "overdue"
var loans: Array = []  # {memories, principal, season_taken, status}
var season_counter: int = 0
var crafts: Dictionary = {}
var pie_day: int = -1


func _ready() -> void:
	_load_crafts()


func _load_crafts() -> void:
	crafts = {}
	var dir := DirAccess.open("res://data/crafts")
	if dir == null:
		return
	for file in dir.get_files():
		if file.ends_with(".tres"):
			var res: Resource = load("res://data/crafts/" + file)
			if res is Craft:
				crafts[res.id] = res


func reset() -> void:
	tuition_modifier = 0
	tuition_state = {}
	loans = []
	season_counter = 0
	pie_day = -1
	loan_changed.emit()


# ---------- плата ----------

func tuition_for(semester: int) -> int:
	var amount: int = clampi(TUITION_BASE + tuition_modifier, TUITION_MIN, TUITION_MAX)
	if semester >= 2:
		amount = clampi(amount + 5, TUITION_MIN, TUITION_MAX + 5)
	return amount


func tuition_status(semester: int) -> String:
	return tuition_state.get(semester, "")


func pay_tuition(semester: int) -> bool:
	if tuition_status(semester) == "paid":
		return false
	var cost: int = tuition_for(semester) * GameState.DRIBKY_PER_TALAN
	if not GameState.spend_money(cost):
		return false
	tuition_state[semester] = "paid"
	GameState.unset_flag("tuition_overdue")
	tuition_paid.emit(semester)
	return true


func on_new_day() -> void:
	for t in Calendar.tuition_dates:
		var sem: int = int(t["semester"])
		var due_day: int = int(t["day"])
		if Calendar.day == due_day and tuition_status(sem) != "paid":
			tuition_state[sem] = "due"
			GameState.set_flag("tuition_due_%d" % sem)
			tuition_due.emit(sem, tuition_for(sem))
		elif Calendar.day == due_day + 7 and tuition_status(sem) != "paid":
			tuition_state[sem] = "overdue"
			GameState.set_flag("tuition_overdue")


# ---------- лавка ----------

func pawn(memories: int) -> bool:
	memories = clampi(memories, 1, maxi(1, GameState.memory))
	if GameState.memory_cap() - memories < 20:
		return false
	GameState.pawned_memories += memories
	GameState.memory = mini(GameState.memory, GameState.memory_cap())
	GameState.memory_changed.emit()
	var payout: int = memories * PAWN_TALAN_PER_MEMORY * GameState.DRIBKY_PER_TALAN
	loans.append({"memories": memories, "principal": payout, "season_taken": season_counter, "status": "active"})
	GameState.add_money(payout)
	GameState.set_flag("pawned_memory")
	loan_changed.emit()
	return true


func interest_for(loan: Dictionary) -> int:
	var seasons: int = season_counter - int(loan["season_taken"])
	return roundi(loan["principal"] * INTEREST_PER_SEASON * seasons)


func redeem_cost(loan: Dictionary) -> int:
	return int(loan["principal"]) + interest_for(loan)


func total_debt_dribky() -> int:
	var total := 0
	for l in loans:
		if l["status"] == "active":
			total += redeem_cost(l)
	return total


func active_loans() -> Array:
	return loans.filter(func(l): return l["status"] == "active")


## Викупити позику за індексом у списку loans.
func redeem(index: int) -> bool:
	if index < 0 or index >= loans.size():
		return false
	var loan: Dictionary = loans[index]
	if loan["status"] != "active":
		return false
	if not GameState.spend_money(redeem_cost(loan)):
		return false
	loan["status"] = "redeemed"
	GameState.pawned_memories -= int(loan["memories"])
	GameState.restore_memory(int(loan["memories"]))
	loan_changed.emit()
	return true


func redeem_all() -> bool:
	var ok := true
	for i in loans.size():
		if loans[i]["status"] == "active":
			ok = redeem(i) and ok
	return ok


func on_new_season() -> void:
	season_counter += 1
	for l in loans:
		if l["status"] == "active" and season_counter - int(l["season_taken"]) >= SELL_AFTER_SEASONS:
			l["status"] = "sold"
			GameState.add_counter("sold_memories", int(l["memories"]))
			GameState.set_flag("memories_sold")
			loan_sold.emit(int(l["memories"]))
	loan_changed.emit()


# ---------- ремесла ----------

## Слот ремесла: прибуток + досвід; рухає час. quality — з мініігри (0.5..1.5).
func work(craft_id: String, quality: float = 1.0) -> Dictionary:
	if not crafts.has(craft_id):
		return {"ok": false, "reason": "unknown_craft"}
	var craft: Craft = crafts[craft_id]
	var before: int = GameState.craft_level(craft_id)
	var money_before: int = GameState.dribky
	var level: int = GameState.practice_craft(craft, quality)
	var item := ""
	if quality >= 1.0 and CRAFT_ITEMS.has(craft_id):
		item = CRAFT_ITEMS[craft_id]
		GameState.inventory[item] = int(GameState.inventory.get(item, 0)) + 1
	return {"ok": true, "earned": GameState.dribky - money_before, "level": level, "leveled_up": level > before and before > 0, "item": item}


## Продати предмет на ярмарку за ціну ремесла рівня 1 (середня ціна).
func sell_item(item: String) -> bool:
	if int(GameState.inventory.get(item, 0)) < 1:
		return false
	GameState.inventory[item] -= 1
	GameState.add_money(150)
	return true


func buy_pie() -> bool:
	if pie_day == Calendar.day:
		return false
	if not GameState.spend_money(PIE_PRICE_DRIBKY):
		return false
	pie_day = Calendar.day
	GameState.restore_memory(PIE_MEMORY)
	return true


func to_dict() -> Dictionary:
	return {"tuition_modifier": tuition_modifier, "tuition_state": tuition_state.duplicate(), "loans": loans.duplicate(true), "season_counter": season_counter, "pie_day": pie_day}


func from_dict(d: Dictionary) -> void:
	reset()
	tuition_modifier = int(d.get("tuition_modifier", 0))
	tuition_state = {}
	for k in d.get("tuition_state", {}):
		tuition_state[int(k)] = d["tuition_state"][k]
	loans = d.get("loans", []).duplicate(true)
	season_counter = int(d.get("season_counter", 0))
	pie_day = int(d.get("pie_day", -1))
	loan_changed.emit()
