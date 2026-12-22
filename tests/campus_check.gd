extends Node
func _ready() -> void:
	var hub = load("res://scenes/hub.tscn").instantiate()
	add_child(hub)
	hub._new_game()
	var before := JSON.stringify(Game.snapshot())
	for key in ["Ремесла","Лавка","Магія","Друзі","Журнал","Квести","Двір"]:
		hub._walk()
		var world = hub.campus
		if not hub.is_visible_in_tree() or hub.outer_margin.visible or hub.bg.visible or hub.backdrop.visible:
			push_error("Hidden 3D ancestor or overlapping UI")
			get_tree().quit(1)
			return
		var meshes = world.find_children("*","MeshInstance3D",true,false)
		if meshes.size()<1000 or not world.hero.is_visible_in_tree() or not world.camera.is_position_in_frustum(world.hero.position+Vector3.UP):
			push_error("Missing courtyard or hero out of shot")
			get_tree().quit(1)
			return
		if key=="Ремесла":
			var frame := Image.create(64,40,false,Image.FORMAT_RGBA8)
			assert(world._empty_view(frame))
			frame.fill_rect(Rect2i(26,22,12,12),Color.WHITE)
			assert(not world._empty_view(frame))
			world._simple_materials()
			assert(meshes[0].material_override != null)
		world.hero.position = world.PLACES[key]
		world._process(0)
		if world.target != key or not world.camera.current:
			push_error("Destination missing: "+key)
			get_tree().quit(1)
			return
		world.interact()
		await get_tree().process_frame
		if hub.tab!=key or not hub.outer_margin.visible or not hub.visible or hub.campus!=null:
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
