class_name Minigames
extends RefCounted
## Фабрика мініігор за назвою з команди діалогу @minigame <назва> [параметри].
## Підтримані: rhythm, thread_maze, lanterns, bells.
## Знаки (малювання) і ремесла (віск, тісто...) мають власні сцени UI.

static func create(name: String, params: Dictionary = {}) -> MiniGame:
	var seed_value := int(params.get("seed", Calendar.day * 31 + 7))
	match name:
		"rhythm":
			return RhythmGame.from_chart(str(params.get("chart", "river_song")))
		"thread_maze":
			return ThreadMaze.generate("thread_maze", seed_value, int(params.get("cols", 5)), int(params.get("rows", 4)), int(params.get("bells", 6)))
		"lanterns":
			return LanternPuzzle.generate("lanterns", seed_value, int(params.get("count", 4)))
		"bells":
			return BellListener.generate("bells", seed_value, int(params.get("count", 10)))
	return null
