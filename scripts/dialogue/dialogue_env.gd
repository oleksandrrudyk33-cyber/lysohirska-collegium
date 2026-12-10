class_name DialogueEnv
extends RefCounted
## Функції, доступні в умовах діалогів: @if flag("x") and trust("ruta") >= 3
## Усе тільки читає стан (GameState/Calendar/Story/Economy).


func flag(key: String) -> bool:
	return GameState.flag(key)


func n(key: String) -> int:
	return GameState.counter(key)


func trust(who: String) -> int:
	return GameState.trust_of(who)


func mem() -> int:
	return GameState.memory


func tier() -> int:
	return GameState.memory_tier()


func syl() -> int:
	return GameState.syllable_count()


func has_syl(i: int) -> bool:
	return GameState.has_syllable(i)


func stolen(i: int) -> bool:
	return GameState.syllables.get(i, "") == "stolen"


func house() -> String:
	return GameState.house


func talan() -> int:
	return GameState.dribky / GameState.DRIBKY_PER_TALAN


func stat(key: String) -> int:
	return int(GameState.stats.get(key, 0))


func done(scene_id: String) -> bool:
	return GameState.done_scenes.has(scene_id)


func season() -> int:
	return Calendar.season_index()


func day() -> int:
	return Calendar.day


func word(id: String) -> bool:
	return GameState.knows_word(id)


func pawned() -> int:
	return GameState.pawned_memories


func debt() -> int:
	return Economy.total_debt_dribky() / GameState.DRIBKY_PER_TALAN


func craft(id: String) -> int:
	return GameState.craft_level(id)


func friends_with(min_trust: int) -> int:
	var c := 0
	for f in GameState.FRIENDS:
		if GameState.trust_of(f) >= min_trust:
			c += 1
	return c


## Місце дому героя в Кубку домів (1..4).
func cup_rank() -> int:
	var st: Array = Story.cup_standings()
	for i in st.size():
		if st[i]["house"] == GameState.house:
			return i + 1
	return 4


func tuition() -> int:
	return Economy.tuition_for(1)


func can_true_name() -> bool:
	return Story.available_endings().has("true_name")
