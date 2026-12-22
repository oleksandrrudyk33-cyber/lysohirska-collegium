extends Node
func _ready() -> void:
	var hub = load("res://scenes/hub.tscn").instantiate()
	add_child(hub)
	hub._new_game()
	var before := JSON.stringify(Game.snapshot())
	for key in ["Ремесла","Лавка","Магія","Друзі","Журнал","Квести","Двір"]:
		hub._walk()
		var world = hub.campus
		world.hero.position = world.PLACES[key]
		world._process(0)
		if world.target != key or not world.camera.current:
			push_error("Destination missing: "+key)
			get_tree().quit(1)
			return
		world.interact()
		await get_tree().process_frame
		if hub.tab!=key or not hub.visible or hub.campus!=null:
			push_error("Navigation failed: "+key)
			get_tree().quit(1)
			return
		if key!="Двір" and before!=JSON.stringify(Game.snapshot()):
			push_error("Walking changed game state")
			get_tree().quit(1)
			return
	if not Dialogue.is_active():
		push_error("Gate did not start the prologue")
		get_tree().quit(1)
		return
	hub.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("PASS: 7 campus actions and prologue")
	get_tree().quit()
