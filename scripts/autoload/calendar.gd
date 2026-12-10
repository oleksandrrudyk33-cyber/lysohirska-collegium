extends Node
## Календар: три слоти на день, чотири сезони по 30 днів.

signal slot_changed

enum Slot { MORNING, DAY, EVENING }

const SLOT_NAMES := ["Ранок", "День", "Вечір"]
const SEASONS := ["Осінь", "Зима", "Весна", "Літо"]
const DAYS_PER_SEASON := 30
const SLEEP_MEMORY_RESTORE := 5

var day: int = 1
var slot: int = Slot.MORNING


func advance_slot() -> void:
	slot += 1
	if slot > Slot.EVENING:
		slot = Slot.MORNING
		day += 1
		GameState.restore_memory(SLEEP_MEMORY_RESTORE)
	slot_changed.emit()


func season_name() -> String:
	var index: int = floori(float(day - 1) / DAYS_PER_SEASON) % SEASONS.size()
	return SEASONS[index]


func slot_name() -> String:
	return SLOT_NAMES[slot]
