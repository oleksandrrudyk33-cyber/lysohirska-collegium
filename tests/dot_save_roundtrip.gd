extends Node

func _ready() -> void:
	var check := false
	if "--write" in OS.get_cmdline_user_args():
		Game.new_game()
		GameState.hero_name = "Соломія"
		GameState.set_flag("hero_female")
		GameState.set_house("verba")
		GameState.dribky = 1950
		GameState.set_counter("orders_vypikannia", 1)
		GameState.give_syllable(1)
		Calendar.day = 3
		Calendar.slot = 1
		check = Game.save_game(37)
	elif Game.has_save(37) and Game.load_game(37):
		check = (
			GameState.hero_name == "Соломія" and GameState.flag("hero_female")
			and GameState.house == "verba" and GameState.dribky == 1950
			and GameState.counter("orders_vypikannia") == 1
			and GameState.syllable_count() == 1 and Calendar.day == 3 and Calendar.slot == 1
		)
	print("Save roundtrip process: ", check)
	get_tree().quit(0 if check else 1)
