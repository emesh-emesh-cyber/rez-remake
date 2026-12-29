extends "res://scripts/level_station.gd"
# ulicka -> tocna tramvaji -> ulice -> pruchod -> nadrazi

const DOG := preload("res://scripts/dog.gd")

func _ready() -> void:
	_masonry_texture = _make_masonry_texture()
	_add_lighting()
	_add_hud()
	_ground()
	_buildings()
	_passage()
	_station()
	await get_tree().physics_frame
	_props()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_people()

func box(size: Vector3, at: Vector3, color: Color, solid := true, brick := false, rot := Vector3.ZERO) -> Node3D:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	node.position = at
	node.rotation = rot
	add_child(node)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = _masonry_material(color) if brick else _material(color)
	node.add_child(mesh)
	if solid:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		node.add_child(col)
	return node

# obdelnik podlahy zadany rohy
func slab(x0: float, x1: float, z0: float, z1: float, color: Color, y := 0.0) -> void:
	box(Vector3(x1 - x0, 0.5, z1 - z0), Vector3((x0 + x1) * 0.5, y - 0.25, (z0 + z1) * 0.5), color)

func wall(x0: float, x1: float, z0: float, z1: float, h: float, color := Color(0.6, 0.52, 0.45)) -> void:
	box(Vector3(x1 - x0, h, z1 - z0), Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), color, true, true)
	# okna na obou dlouhych stranach
	if h < 6.0:
		return
	var along_z := z1 - z0 > x1 - x0
	var length := z1 - z0 if along_z else x1 - x0
	for i in range(int(length / 4.0)):
		for row in range(int((h - 2.0) / 3.0)):
			var p := (z0 if along_z else x0) + 2.0 + i * 4.0
			var size := Vector3((x1 - x0) + 0.1, 1.5, 1.2) if along_z else Vector3(1.2, 1.5, (z1 - z0) + 0.1)
			var at := Vector3((x0 + x1) * 0.5, 2.8 + row * 3.0, p) if along_z else Vector3(p, 2.8 + row * 3.0, (z0 + z1) * 0.5)
			box(size, at, Color(0.1, 0.14, 0.18), false)

func _ground() -> void:
	slab(-4, 4, 0, 40, Color(0.2, 0.19, 0.17))       # ulicka
	slab(-26, 26, 40, 92, Color(0.36, 0.35, 0.33))   # tocna
	slab(-14, 14, 92, 204, Color(0.22, 0.22, 0.23))  # ulice
	# chodniky po stranach
	for side in [-1.0, 1.0]:
		box(Vector3(5.5, 0.04, 86), Vector3(side * 11.25, 0.02, 139), Color(0.55, 0.53, 0.5), false)
		box(Vector3(0.3, 0.14, 86), Vector3(side * 8.4, 0.07, 139), Color(0.72, 0.72, 0.7), false)
		for z in range(98, 182, 3):
			box(Vector3(5.5, 0.01, 0.06), Vector3(side * 11.25, 0.045, z), Color(0.35, 0.34, 0.32), false)
	for z in range(96, 182, 6):
		box(Vector3(0.2, 0.02, 3.0), Vector3(0, 0.01, z), Color(0.85, 0.85, 0.8), false)

func _buildings() -> void:
	wall(-10, -4, -3, 40, 10, Color(0.45, 0.36, 0.3))
	wall(4, 10, -3, 40, 12, Color(0.5, 0.42, 0.36))
	wall(-4, 4, -3, 0, 8)
	wall(-32, -4, 36, 40, 9)
	wall(4, 32, 36, 40, 11)
	wall(-32, -26, 40, 92, 10, Color(0.65, 0.55, 0.4))
	wall(26, 32, 40, 92, 12, Color(0.55, 0.6, 0.55))
	wall(-26, -6, 92, 96, 9)   # jediny vychod z tocny je mezi temito domy
	wall(6, 26, 92, 96, 9)
	wall(14, 22, 96, 204, 12, Color(0.65, 0.5, 0.42))
	wall(-22, -14, 96, 182, 10, Color(0.55, 0.55, 0.6))
	wall(-14, 22, 204, 210, 14)

func _passage() -> void:
	var stone := Color(0.4, 0.4, 0.4)
	# stred: rampa dolu, podchod, rampa nahoru
	box(Vector3(Vector2(20, 4).length(), 0.5, 8), Vector3(-24, -2.25, 192), stone, true, false, Vector3(0, 0, atan2(4, 20)))
	slab(-54, -34, 188, 196, stone, -4.0)
	box(Vector3(Vector2(20, 4).length(), 0.5, 8), Vector3(-64, -2.25, 192), stone, true, false, Vector3(0, 0, -atan2(4, 20)))
	# lavky po stranach a strop podchodu: tudy se chodi nad pruchodem
	slab(-74, -14, 182, 188, Color(0.3, 0.3, 0.32))
	slab(-74, -14, 196, 204, Color(0.3, 0.3, 0.32))
	slab(-54, -34, 188, 196, Color(0.3, 0.3, 0.32))
	for z in [187.8, 196.2]:
		box(Vector3(60, 4.5, 0.4), Vector3(-44, -2.75, z), stone, true, true)
		for x in [-24, -64]:
			box(Vector3(20, 1.0, 0.25), Vector3(x, 0.5, z), Color(0.2, 0.3, 0.35))
	wall(-74, -14, 180, 182, 6)
	wall(-74, -14, 204, 206, 8)

func _station() -> void:
	slab(-132, -74, 140, 250, Color(0.33, 0.31, 0.28))
	for x in [-80, -92, -104, -116]:   # nastupiste
		box(Vector3(5, 0.04, 100), Vector3(x, 0.02, 195), Color(0.6, 0.6, 0.58), false)
		box(Vector3(0.25, 0.05, 100), Vector3(x - 2.4, 0.03, 195), Color(0.9, 0.75, 0.1), false)
		for z in range(155, 240, 20):
			box(Vector3(0.25, 3.5, 0.25), Vector3(x, 1.75, z), Color(0.2, 0.2, 0.22))
		box(Vector3(5, 0.15, 70), Vector3(x, 3.55, 195), Color(0.3, 0.35, 0.4), false)
	for x in [-86, -98, -110, -122]:   # koleje
		for side in [-0.75, 0.75]:
			box(Vector3(0.12, 0.12, 108), Vector3(x + side, 0.06, 195), Color(0.45, 0.42, 0.4), false)
		for z in range(142, 250, 2):
			box(Vector3(2.4, 0.05, 0.4), Vector3(x, 0.025, z), Color(0.22, 0.16, 0.1), false)
	wall(-134, -132, 140, 250, 8)
	wall(-132, -74, 138, 140, 6)
	wall(-132, -74, 250, 252, 6)
	wall(-76, -74, 140, 180, 5)
	wall(-76, -74, 206, 250, 5)
	var goal := Area3D.new()
	goal.position = Vector3(-116, 1.5, 228)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6, 3, 6)
	col.shape = shape
	goal.add_child(col)
	add_child(goal)
	goal.body_entered.connect(_on_train_area_entered)
	var sign := Label3D.new()
	sign.text = "VLAK DOMŮ ▶"
	sign.font_size = 96
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(-116, 3.0, 228)
	add_child(sign)

func _on_train_area_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or _level_complete:
		return
	_level_complete = true
	_objective.text = "KONEC LEVELU - jedeš!"
	_objective.modulate = Color(0.35, 1.0, 0.55)

# model na zem, srovnany delsi osou podel Z (vlaky tak sedi na kolejich)
func place(folder: String, length: float, at: Vector3, yaw := 0.0, tree := false) -> Node3D:
	var path := "res://assets/models/props/%s/scene.gltf" % folder
	if not ResourceLoader.exists(path):
		return null
	var model := (load(path) as PackedScene).instantiate() as Node3D
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	add_child(body)
	body.add_child(model)
	var bounds := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = (body.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		bounds = part if first else bounds.merge(part)
		first = false
	var k := length / (bounds.size.y if tree else maxf(bounds.size.x, bounds.size.z))
	var turn := PI * 0.5 if bounds.size.x > bounds.size.z and not tree else 0.0
	var pivot := Node3D.new()
	body.add_child(pivot)
	model.reparent(pivot, false)
	model.scale *= k
	model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * k
	pivot.rotation.y = turn
	var size := bounds.size * k
	if turn != 0.0:
		size = Vector3(size.z, size.y, size.x)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, size.y, 0.6) if tree else size
	col.shape = shape
	col.position.y = shape.size.y * 0.5
	body.add_child(col)
	body.position = at
	body.rotation_degrees.y = yaw
	return body

func _props() -> void:
	for d in [[-2.8, 9], [2.8, 17], [-2.8, 30]]:
		place("free_dumpster", 2.0, Vector3(d[0], 0, d[1]))
	for i in range(14):   # odpadky v ulicce
		box(Vector3(0.5, 0.25, 0.4), Vector3(3.2 if i % 3 else -3.3, 0.12, 3.0 + i * 2.5), Color(0.08, 0.08, 0.07), false, false, Vector3(0, i, 0.2))
	# tocna: kolejovy okruh, tramvaj, zastavka
	for r in [11.0, 12.5]:
		for i in range(48):
			var a := TAU * i / 48.0
			box(Vector3(0.12, 0.08, r * TAU / 48.0 + 0.05), Vector3(cos(a) * r, 0.04, 66 + sin(a) * r), Color(0.5, 0.46, 0.42), false, false, Vector3(0, -a, 0))
	place("tatra_t3", 13.0, Vector3(-11.75, 0.08, 66))
	for z in [60, 66, 72]:
		box(Vector3(0.15, 2.6, 0.15), Vector3(21, 1.3, z), Color(0.2, 0.2, 0.22))
	box(Vector3(3, 0.15, 13), Vector3(21.8, 2.65, 66), Color(0.6, 0.15, 0.12), false)
	box(Vector3(0.6, 0.5, 5), Vector3(22.5, 0.25, 66), Color(0.35, 0.22, 0.12))
	for t in [[-20, 48], [20, 48], [-20, 84], [20, 84], [0, 66]]:
		place("tree_animate", 4.5, Vector3(t[0], 0, t[1]), 0.0, true)
	# ulice: auta jako kryt
	var cars := ["bronco_car_animation_red", "dirty_car_061220", "police_car_-_belgian_vw_transporter"]
	var parked := [[-1, 102], [-1, 110], [-1, 127], [-1, 144], [-1, 153], [-1, 172],
		[1, 106], [1, 120], [1, 129], [1, 147], [1, 164], [1, 173]]
	for i in parked.size():
		var side: int = parked[i][0]
		place(cars[i % 3], 4.6, Vector3(side * 6.6, 0, parked[i][1]), 0.0 if side > 0 else 180.0)
	for i in range(5):
		place("tree_animate", 4.5, Vector3(12.2 if i % 2 else -12.2, 0, 102 + i * 18), i * 70.0, true)
	place("honda_cb500x", 2.1, Vector3(11, 0, 130), 15)
	place("honda_cb500x", 2.1, Vector3(-11, 0, 160), -20)
	place("carbon-frame-bike", 1.8, Vector3(12.8, 0, 148))
	place("carbon-frame-bike", 1.8, Vector3(-12.8, 0, 118), 10)
	place("free_dumpster", 2.0, Vector3(11.5, 0, 172))
	# nadrazi: vlaky na kolejich
	place("train_car_56_mb", 22.0, Vector3(-86, 0.1, 168))
	place("wagon_with_hatches", 14.0, Vector3(-98, 0.1, 215))
	place("tank__wagon_btpn_indian_train_oil_tank", 14.0, Vector3(-98, 0.1, 198))
	place("train_car_56_mb", 22.0, Vector3(-122, 0.1, 226))
	var leaving := place("train_car_56_mb", 22.0, Vector3(-110, 0.1, 155))
	if leaving:
		var tw := leaving.create_tween().set_loops()
		tw.tween_property(leaving, "position:z", 236.0, 25.0).set_delay(4.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(leaving, "position:z", 155.0, 25.0).set_delay(8.0).set_trans(Tween.TRANS_SINE)

func _civ(kind: String, at: Vector3, color: Color, roam := 5.0) -> CharacterBody3D:
	var c := CIVILIAN_SCENE.instantiate() as CharacterBody3D
	c.position = at
	c.set("presentation", kind)
	c.set("outfit_color", color)
	c.set("roam_radius", roam)
	add_child(c)
	return c

func _people() -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.name = "Player"
	_player.position = Vector3(0, 0.95, 3)
	_player.rotation.y = PI
	add_child(_player)
	for p in [[2, 32], [-2, 38], [-16, 78], [14, 82], [4, 118], [-6, 132], [9, 144], [-9, 154], [2, 165], [-5, 176], [8, 186], [-60, 184], [-92, 185], [-104, 225]]:
		var e := ENEMY_SCENE.instantiate()
		e.position = Vector3(p[0], 0.95, p[1])
		add_child(e)
	var colors := [Color(0.5, 0.2, 0.3), Color(0.2, 0.35, 0.5), Color(0.5, 0.45, 0.2), Color(0.25, 0.45, 0.3)]
	var spots := [[20, 62], [20, 69], [18, 74], [-18, 56], [11, 110], [-11, 126], [11, 158], [-80, 200], [-92, 170]]
	for i in spots.size():
		_civ("woman" if i % 2 == 0 else "man", Vector3(spots[i][0], 0.1, spots[i][1]), colors[i % 4], 3.0)
	# bezdomovec opreny o zed
	var bum := _civ("man", Vector3(-3.4, 0.05, 22), Color(0.25, 0.2, 0.14), 0.0)
	bum.set_physics_process(false)
	bum.rotation = Vector3(0, PI * 0.5, 0)
	bum.get_node("Visuals").rotation.x = -0.25
	var anim: AnimationPlayer = bum._anim
	anim.get_animation_library("h").add_animation("sit", _sit_pose(anim.get_animation("h/idle")))
	anim.play("h/sit")
	_civ("dancer", Vector3(-14, 0.1, 76), Color(0.8, 0.5, 0.2), 1.0)
	var w := WHEELCHAIR_CIVILIAN_SCENE.instantiate()
	w.position = Vector3(3, 0.7, 150)
	add_child(w)
	var dog := DOG.new()
	dog.position = Vector3(-3, 0.1, 108)
	add_child(dog)

# sed na zemi: nohy dopredu, boky dole
func _sit_pose(idle: Animation) -> Animation:
	var a := idle.duplicate() as Animation
	for t in a.get_track_count():
		var bone := String(a.track_get_path(t))
		for k in a.track_get_key_count(t):
			var v = a.track_get_key_value(t, k)
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and bone.ends_with("Hips"):
				a.track_set_key_value(t, k, Vector3(v.x, 0.14, v.z))
			elif a.track_get_type(t) == Animation.TYPE_ROTATION_3D and bone.ends_with("UpLeg"):
				a.track_set_key_value(t, k, Quaternion(Vector3.RIGHT, -PI * 0.5) * v)
	return a
