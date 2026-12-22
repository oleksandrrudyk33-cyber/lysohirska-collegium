extends Node3D
## Courtyard navigation shares the live story, clock and economy through Hub.
signal entered(section: String)
const PLACES = {"Ремесла":Vector3(-5,0,5),"Лавка":Vector3(5,0,5),"Магія":Vector3(-5,0,-3),"Друзі":Vector3(5,0,-3),"Журнал":Vector3(-5,0,-11),"Квести":Vector3(5,0,-11),"Двір":Vector3(0,0,-16)}
const STONE = "686462"
const BRASS = "c6934b"
const OAK = "46291e"
const SLATE = "253b44"
const LIT = "ffc475"
var hero := Node3D.new()
var camera := Camera3D.new()
var legs := []
var mats := {}
var clock := 0.0
var yaw := 0.0
var action := Button.new()
var touch := Vector2.ZERO
var pointer := -1
var origin := Vector2.ZERO
var target := ""
var guide := ""
var spawn := Vector3(0,0,12)
var rng := RandomNumberGenerator.new()
var winter := false

func material(hex: String) -> StandardMaterial3D:
	if mats.has(hex):
		return mats[hex]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = 0.39 if hex in [SLATE,BRASS] else 0.82
	if hex == LIT:
		m.emission_enabled = true
		m.emission = Color("ff9d39")
		m.emission_energy_multiplier = 3
	elif hex == BRASS:
		m.metallic = 0.62
	elif not OS.has_feature("web"):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.065
		var texture := NoiseTexture2D.new()
		texture.width = 128
		texture.height = 128
		texture.seamless = true
		texture.noise = noise
		texture.as_normal_map = true
		texture.bump_strength = 1.6
		m.normal_enabled = true
		m.normal_texture = texture
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.8
	mats[hex] = m
	return m

func piece(parent: Node3D, at: Vector3, mesh: PrimitiveMesh, color: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.material = material(color)
	node.mesh = mesh
	parent.add_child(node)
	node.position = at
	return node

func box(at: Vector3, size: Vector3, color: String, parent: Node3D = self) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return piece(parent,at,shape,color)

func pillar(at: Vector3, bottom: float, top: float, h: float, color: String, parent: Node3D = self) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 16
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = h
	return piece(parent,at,shape,color)

func oval(at: Vector3, size: Vector3, color: String, parent: Node3D) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 10
	var node := piece(parent,at,shape,color)
	node.scale = size
	return node

func lamp(p: Vector3) -> void:
	pillar(p+Vector3.UP*1.24,0.07,0.045,2.48,SLATE)
	pillar(p+Vector3.UP*0.23,0.23,0.12,0.46,STONE)
	pillar(p+Vector3.UP*2.46,0.22,0.14,0.18,BRASS)
	pillar(p+Vector3.UP*2.77,0.14,0.18,0.46,LIT)
	pillar(p+Vector3.UP*3.14,0.29,0.03,0.3,SLATE)
	for i in 4:
		var v := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)
		pillar(p+v*0.16+Vector3.UP*2.76,0.019,0.019,0.5,SLATE)
	var l := OmniLight3D.new()
	l.light_color = Color("ffad59")
	l.light_energy = 4.2
	l.omni_range = 6.4
	add_child(l)
	l.position = p+Vector3.UP*2.74

func tower(x: float,z: float,h: float) -> void:
	var p := Vector3(x,0,z)
	pillar(p+Vector3.UP*h/2,2.42,2.18,h,STONE)
	for level in [0.4,h-0.6,h]:
		pillar(p+Vector3.UP*level,2.55,2.5,0.25,"928778")
	for i in 8:
		var a := i*PI/4
		var v := Vector3.BACK.rotated(Vector3.UP,a)
		for y in [h-2.4,h-6.0]:
			box(p+v*2.28+Vector3.UP*y,Vector3(0.53,1.74,0.14),OAK).rotation.y = a
			box(p+v*2.36+Vector3.UP*y,Vector3(0.34,1.52,0.08),LIT).rotation.y = a
	pillar(p+Vector3.UP*(h+2),2.88,0.72,4,SLATE)
	pillar(p+Vector3.UP*(h+4.48),0.77,0.8,1,OAK)
	oval(p+Vector3.UP*(h+5.45),Vector3(2.25,1.55,2.25),SLATE,self)
	pillar(p+Vector3.UP*(h+6.73),1.05,0.04,2.26,SLATE)
	oval(p+Vector3.UP*(h+7.84),Vector3.ONE*0.43,BRASS,self)
	pillar(p+Vector3.UP*(h+8.4),0.06,0.015,1.2,BRASS)

func building(p: Vector3) -> void:
	var side := signf(p.x)
	var wall := p+Vector3.RIGHT*side*7.7
	box(wall+Vector3.UP*3,Vector3(6,6,7.97),"9b8970")
	for y in [0.32,3.37,5.94]:
		box(wall+Vector3.UP*y,Vector3(6.36,0.32,8),STONE)
	for s in [-1,1]:
		box(wall+Vector3(s*1.65,7.2,0),Vector3(4.5,0.22,8),SLATE).rotation.z = -s*0.65
	var face := p+Vector3.RIGHT*side*4.7
	box(face+Vector3.UP*1.48,Vector3(0.16,2.96,1.75),OAK)
	for i in 9:
		box(face+Vector3(-side*0.1,1.45,(i-4)*0.18),Vector3(0.08,2.84,0.15),"69412a")
	for z in [-2.65,2.65,0]:
		for y in [1.96,4.68]:
			if z==0 and y<3: continue
			var w := face+Vector3(-side*0.12,y,z)
			box(w,Vector3(0.2,1.85,1.3),OAK)
			for i in [-1,1]:
				for j in [-1,1]:
					box(w+Vector3(-side*0.11,i*0.39,j*0.26),Vector3(0.05,0.71,0.43),LIT)
	for z in [-3.91,3.91,-1.15,1.15]:
		pillar(face+Vector3(-side*0.22,3,z),0.24,0.18,6,STONE)

func avatar() -> void:
	add_child(hero)
	hero.position = spawn
	var female := bool(GameState.flag("hero_female"))
	for s in [-1,1]:
		var leg := Node3D.new()
		hero.add_child(leg)
		leg.position = Vector3(s*0.115,0.84,0)
		legs.append(leg)
		pillar(Vector3(0,-0.36,0),0.076,0.105,0.72,"26222a",leg)
		oval(Vector3(0,-0.75,-0.045),Vector3(0.18,0.17,0.34),OAK,leg)
		pillar(Vector3(0,-0.55,0),0.085,0.095,0.34,OAK,leg)
		oval(Vector3(s*0.245,1.19,0),Vector3(0.18,0.62,0.22),"202f46",hero).rotation.z = s*0.12
		oval(Vector3(s*0.28,0.87,0),Vector3(0.115,0.19,0.14),OAK,hero)
	oval(Vector3(0,1.19,0),Vector3(0.53,0.75,0.39),"243951",hero)
	oval(Vector3(0,1.66,0),Vector3(0.315,0.405,0.34),"c48d68",hero)
	oval(Vector3(0,1.736,0.036),Vector3(0.345,0.32,0.365),"40251b",hero)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_material(material("1e3453"))
	for row in 22:
		for col in 36:
			for ij in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
				var u: float = (col+ij.x)/18.0-1
				var v: float = (row+ij.y)/22.0
				var fold := sin(u*17+v*0.6)*0.028+0.012*sin(33*u)
				cloth.set_uv(Vector2(u,v))
				cloth.add_vertex(Vector3(u*(0.27+0.17*v),1.48-v*(1.14-0.08*u*u+fold),0.245+0.18*v-0.21*u*u+fold))
	cloth.generate_normals()
	var cloak := MeshInstance3D.new()
	cloak.mesh = cloth.commit()
	material("1e3453").cull_mode = BaseMaterial3D.CULL_DISABLED
	hero.add_child(cloak)
	oval(Vector3(0,1.445,0.075),Vector3(0.65,0.26,0.58),"73312c",hero)
	oval(Vector3(0,1.34,0.24),Vector3(0.48,0.4,0.24),"68292b",hero)
	for s in [-1,1]:
		box(Vector3(s*0.05,1.02,0.365),Vector3(0.022,0.158,0.022),BRASS,hero).rotation.z = s*0.72
		box(Vector3(s*0.05,0.9,0.365),Vector3(0.022,0.158,0.022),BRASS,hero).rotation.z = -s*0.72
	if female:
		for i in 8:
			oval(Vector3(0.025*sin(i*2),1.65-0.066*i,0.23+0.022*i),Vector3(0.145-i*0.01,0.15,0.12),"623622",hero)

func _ready() -> void:
	rng.seed = 3311
	winter = Calendar.season_index()==1
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(["466b95","367399","142443"][Calendar.slot])
	sky.sky_horizon_color = Color(["ebc098","c2d7e3","ab7b77"][Calendar.slot])
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9aafcf")
	env.ambient_light_energy = [0.68,0.84,0.43][Calendar.slot]
	env.fog_enabled = true
	env.fog_density = 0.014
	env.fog_light_color = Color(["bba9a3","9cbbcb","576681"][Calendar.slot])
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment = env
	camera.fov = 66
	add_child(camera)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-29,-42,0)
	sun.light_color = Color("ffdaab")
	sun.light_energy = [1.65,2.1,0.22][Calendar.slot]
	sun.shadow_enabled = not OS.has_feature("web")
	sun.directional_shadow_max_distance = 38
	add_child(sun)
	box(Vector3(0,-0.18,0),Vector3(100,0.3,100),"d0dbe0" if winter else "394738")
	for i in range(-21,21):
		for j in range(-5,5):
			var p := Vector3(j*0.76+0.38+(i%2)*0.32,0,i*0.92)
			box(p,Vector3(0.749,rng.randf_range(0.06,0.09),0.91),["686565","565862","74706a","666567"][rng.randi()%4])
	for s in [-1,1]:
		tower(s*5,-20,12)
		tower(s*12,-26,15)
		for z in [-11,-3,5]:
			building(Vector3(s*3.45,0,z))
		for z in [-14,-7,1,9]:
			lamp(Vector3(3.8*s,0,z))
		for i in 26:
			var p := Vector3(s*rng.randf_range(5,17),0,rng.randf_range(10,23))
			var h := rng.randf_range(5,14)
			pillar(p+Vector3.UP*h/2,0.27,0.06,h,OAK)
			for j in 6:
				pillar(p+Vector3.UP*h*(0.35+0.108*j),h*(0.19-0.019*j),0.01,h*0.32,"c3ced0" if winter else "1c3933")
	tower(0,-29,19)
	box(Vector3(0,5,-20),Vector3(30,10,3),STONE)
	box(Vector3(0,3,-18.4),Vector3(5,6,0.32),OAK)
	for i in 21:
		box(Vector3((i-10)*0.232,3,-18.19),Vector3(0.215,6,0.1),"633c27")
	for y in [0.6,3.2,5.6]:
		box(Vector3(0,y,-18.1),Vector3(4.94,0.12,0.12),BRASS)
	for i in 19:
		var a := PI*i/18
		box(Vector3(cos(a)*2.77,5.97+sin(a)*2.77,-18.15),Vector3(0.65,0.46,0.85),"a6957e").rotation.z = a
	for key in PLACES:
		var label := Label3D.new()
		label.text = "Брама  ·  Історія" if key=="Двір" else str(key)
		label.position = PLACES[key]+Vector3.UP*2.75
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 46
		label.pixel_size = 0.009
		label.modulate = Color("ffe1a6")
		add_child(label)
	avatar()
	var hud := CanvasLayer.new()
	add_child(hud)
	var menu := Button.new()
	menu.text = " ☰   Меню "
	hud.add_child(menu)
	menu.position = Vector2(14,14)
	menu.pressed.connect(func(): entered.emit("Двір"))
	hud.add_child(action)
	action.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action.grow_horizontal = Control.GROW_DIRECTION_BOTH
	action.offset_left = -135
	action.offset_right = 135
	action.offset_top = -82
	action.offset_bottom = -24
	action.pressed.connect(interact)
	var note := Label.new()
	hud.add_child(note)
	note.position = Vector2(14,75)
	note.text = "День %d  ·  %s\n%s\nРух — WASD або ліва частина екрана
Огляд — миша або права частина екрана" % [Calendar.day,["Ранок","День","Вечір"][Calendar.slot],guide]
	note.add_theme_font_size_override("font_size",14)
	note.add_theme_constant_override("outline_size",5)
	_process(0)
	if OS.has_feature("web"):
		_check_render()

# A sky with no meshes has no horizontal detail below the horizon.
func _check_render() -> void:
	await get_tree().create_timer(1.4).timeout
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	if frame == null or frame.is_empty():
		return
	frame.resize(64,40,Image.INTERPOLATE_BILINEAR)
	if _empty_view(frame):
		_simple_materials()

func _empty_view(frame: Image) -> bool:
	var hits := 0
	for y in range(21,35):
		var ref := frame.get_pixel(6,y)
		for x in range(7,59):
			var col := frame.get_pixel(x,y)
			if absf(col.r-ref.r)+absf(col.g-ref.g)+absf(col.b-ref.b)>0.105:
				hits += 1
	return hits<18

func _simple_materials() -> void:
	camera.environment.fog_enabled = false
	for obj in find_children("*","MeshInstance3D",true,false):
		var src = obj.mesh.surface_get_material(0)
		if src is StandardMaterial3D:
			var plain := StandardMaterial3D.new()
			plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			plain.albedo_color = src.albedo_color
			plain.cull_mode = BaseMaterial3D.CULL_DISABLED
			obj.material_override = plain
			obj.visible = true

func interact() -> void:
	if target!="":
		entered.emit("Історія" if target=="Двір" else target)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and not e.pressed and pointer==e.index:
		pointer = -1
		touch = Vector2.ZERO

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_E: interact()
		if e.keycode==KEY_ESCAPE: entered.emit("Двір")
	if e is InputEventScreenTouch:
		if e.pressed and e.position.x<get_viewport().get_visible_rect().size.x/2:
			pointer = e.index
			origin = e.position
		elif not e.pressed and pointer==e.index:
			pointer = -1
			touch = Vector2.ZERO
	if e is InputEventScreenDrag:
		if e.index==pointer: touch = ((e.position-origin)/65).limit_length()
		else: yaw -= e.relative.x*0.005
	if e is InputEventMouseMotion and e.device!=-1 and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= e.relative.x*0.005

func _process(dt: float) -> void:
	var axes := Input.get_vector("ui_left","ui_right","ui_up","ui_down")+touch
	axes.x += float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	axes.y += float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var motion := Vector3(axes.x,0,axes.y).limit_length().rotated(Vector3.UP,yaw)
	var step := motion*minf(dt,0.08)*(6.1 if Input.is_key_pressed(KEY_SHIFT) else 3.55)
	var p := hero.position+step
	p.x = clampf(p.x,-5.75,5.75)
	p.z = clampf(p.z,-16.6,13)
	for s in [-1,1]:
		for z in [-14,-7,1,9]:
			var base := Vector3(s*3.8,0,z)
			if p.distance_to(base)<0.54: p = base+(p-base).normalized()*0.54
	hero.position = p
	if motion.length()>0.01:
		clock += step.length()*3.3
		hero.rotation.y = lerp_angle(hero.rotation.y,atan2(-motion.x,-motion.z),minf(1,dt*12))
	for i in 2:
		legs[i].rotation.x = sin(clock+i*PI)*0.48*motion.length()
	var back := Vector3.BACK.rotated(Vector3.UP,yaw)
	var dist := 4.25
	if absf(back.x)>0.001: dist = minf(dist,(signf(back.x)*7.38-p.x)/back.x)
	if back.z<0: dist = minf(dist,(-17.7-p.z)/back.z)
	camera.position = p+back*dist+Vector3.UP*2.46
	camera.look_at(p-back*2.2+Vector3.UP*1.96)
	target = ""
	for key in PLACES:
		if p.distance_to(PLACES[key])<2.35: target = key
	action.visible = target!=""
	action.text = "E   ·   "+("Історія" if target=="Двір" else target)
