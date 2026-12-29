extends Node3D

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const CIVILIAN_SCENE := preload("res://scenes/civilian.tscn")
const WHEELCHAIR_CIVILIAN_SCENE := preload("res://scenes/wheelchair_civilian.tscn")
const CROSSHAIR_SCRIPT := preload("res://scripts/crosshair.gd")

var _player: CharacterBody3D
var _objective: Label
var _status: Label
var _level_complete := false
var _masonry_texture: Texture2D


func _ready() -> void:
	_prepare_geometry()
	_add_lighting()
	_add_hud()
	_spawn_player()
	_spawn_enemies()
	_spawn_civilians()
	_spawn_dog()
	_add_train_goal()
	await get_tree().physics_frame
	preload("res://scripts/props.gd").spawn(self)


func _process(_delta: float) -> void:
	if not _objective or not _status:
		return
	if not _level_complete:
		var remaining := get_tree().get_nodes_in_group("enemy").size()
		_objective.text = "DOSTAŇ SE K VLAKU  |  NEPŘÁTELÉ: %d" % remaining
	if _player and _player.has_method("get_health"):
		_status.text = "ŽIVOTY: %d / %d" % [_player.get_health(), _player.max_health]


func _add_lighting() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.38, 0.43, 0.5)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.57, 0.62)
	environment.ambient_light_energy = 0.8
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)


func _add_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)

	_objective = Label.new()
	_objective.name = "Objective"
	_objective.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_objective.offset_top = 18.0
	_objective.offset_bottom = 54.0
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.text = "DOSTAŇ SE K VLAKU"
	layer.add_child(_objective)

	_status = Label.new()
	_status.name = "PlayerStatus"
	_status.position = Vector2(24, 20)
	_status.text = "ŽIVOTY: 100 / 100"
	layer.add_child(_status)

	var crosshair := Control.new()
	crosshair.name = "Crosshair"
	crosshair.set_script(CROSSHAIR_SCRIPT)
	layer.add_child(crosshair)


func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as CharacterBody3D
	_player.name = "Player"
	_player.position = Vector3(0, 6.9, 9)
	_player.rotation.y = PI
	add_child(_player)


func _spawn_enemies() -> void:
	var markers := get_node_or_null("EnemySpawns")
	if not markers:
		push_error("LevelStation is missing EnemySpawns.")
		return

	for marker in markers.get_children():
		var peeker := marker.get_node_or_null("PeekerBody")
		if peeker:
			peeker.queue_free()

	for index in [0, 1, 2, 5, 6, 7, 8, 9]:
		if index >= markers.get_child_count():
			continue
		var marker := markers.get_child(index) as Marker3D
		if not marker:
			continue
		var enemy := ENEMY_SCENE.instantiate() as CharacterBody3D
		enemy.name = "StationEnemy_%02d" % index
		enemy.position = marker.position + Vector3.UP * 0.7
		add_child(enemy)


func _spawn_civilians() -> void:
	var definitions: Array[Dictionary] = [
		{"name": "CivilianWoman_01", "position": Vector3(15, 6, 11), "presentation": "woman", "color": Color(0.48, 0.22, 0.28)},
		{"name": "CivilianMan_01", "position": Vector3(18, 0, 105), "presentation": "man", "color": Color(0.25, 0.38, 0.48)},
		{"name": "CivilianWoman_02", "position": Vector3(-4, -4, 181), "presentation": "woman", "color": Color(0.55, 0.42, 0.22)},
		{"name": "CivilianMan_02", "position": Vector3(20, 5, 240), "presentation": "man", "color": Color(0.28, 0.42, 0.3)},
	]
	for definition in definitions:
		var civilian := CIVILIAN_SCENE.instantiate() as CharacterBody3D
		civilian.name = definition["name"]
		civilian.position = definition["position"]
		civilian.set("presentation", definition["presentation"])
		civilian.set("outfit_color", definition["color"])
		civilian.set("roam_radius", 6.0)
		add_child(civilian)

	var dancer := CIVILIAN_SCENE.instantiate() as CharacterBody3D
	dancer.name = "Breakdancer"
	dancer.position = Vector3(-9, 0.1, 45)
	dancer.set("presentation", "dancer")
	dancer.set("outfit_color", Color(0.8, 0.5, 0.2))
	add_child(dancer)

	var wheelchair := WHEELCHAIR_CIVILIAN_SCENE.instantiate() as CharacterBody3D
	wheelchair.position = Vector3(14, 0.7, 132) if randf() < 0.5 else Vector3(-14, 0.7, 145)
	add_child(wheelchair)


func _spawn_dog() -> void:
	var blockout_dog := get_node_or_null("DogWanderer")
	if blockout_dog:
		blockout_dog.queue_free()
	var dog_script := load("res://scripts/dog.gd") as Script
	if not dog_script:
		push_warning("Dog script could not be loaded.")
		return
	var dog := CharacterBody3D.new()
	dog.name = "WanderingDog"
	dog.set_script(dog_script)
	dog.position = Vector3(2, 6.1, 3)
	add_child(dog)


func _add_train_goal() -> void:
	var geometry := get_node_or_null("Geometry")
	if geometry:
		for node_name in ["WaterTower_Legs", "WaterTower_Tank", "Goal_Beacon"]:
			var old_goal := geometry.get_node_or_null(node_name)
			if old_goal:
				old_goal.queue_free()

	var train := StaticBody3D.new()
	train.name = "WaitingTrain"
	train.position = Vector3(0, 7, 250)
	add_child(train)

	var train_material := _material(Color(0.18, 0.34, 0.48))
	var window_material := _material(Color(0.08, 0.12, 0.16))
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(12, 4, 22)
	body.mesh = body_mesh
	body.material_override = train_material
	train.add_child(body)

	var train_shape := CollisionShape3D.new()
	var train_box := BoxShape3D.new()
	train_box.size = body_mesh.size
	train_shape.shape = train_box
	train.add_child(train_shape)

	for side in [-1.0, 1.0]:
		for window_index in range(3):
			var window := MeshInstance3D.new()
			var window_mesh := BoxMesh.new()
			window_mesh.size = Vector3(0.12, 1.1, 2.2)
			window.mesh = window_mesh
			window.material_override = window_material
			window.position = Vector3(side * 6.06, 0.65, -6.0 + window_index * 4.5)
			train.add_child(window)

	var goal := Area3D.new()
	goal.name = "TrainBoardingArea"
	goal.position = Vector3(0, 6.5, 235)
	goal.collision_layer = 0
	goal.collision_mask = 1
	var goal_shape := CollisionShape3D.new()
	var goal_box := BoxShape3D.new()
	goal_box.size = Vector3(12, 4, 6)
	goal_shape.shape = goal_box
	goal.add_child(goal_shape)
	goal.body_entered.connect(_on_train_area_entered)
	add_child(goal)


func _prepare_geometry() -> void:
	var geometry := get_node_or_null("Geometry")
	if not geometry:
		push_error("LevelStation is missing Geometry.")
		return

	_masonry_texture = _make_masonry_texture()
	var old_floor := geometry.get_node_or_null("Yard_Ground") as StaticBody3D
	if old_floor:
		old_floor.visible = false
		old_floor.collision_layer = 0
		for child in old_floor.get_children():
			if child is CollisionShape3D:
				child.disabled = true

	_add_floor_piece(geometry, "Yard_Floor_Left", Vector3(26, 2, 140), Vector3(-22, -1, 102))
	_add_floor_piece(geometry, "Yard_Floor_Right", Vector3(26, 2, 140), Vector3(22, -1, 102))
	_add_floor_piece(geometry, "Yard_Floor_Approach", Vector3(18, 2, 117), Vector3(0, -1, 90.5))

	_add_ramp(geometry, "Catwalk_Ramp_Up", Vector3(8, 0.6, 26), Vector3(0, 3.72, 57), -17.9)
	_add_ramp(geometry, "Catwalk_Ramp_Down", Vector3(8, 0.6, 26), Vector3(0, 3.72, 135), 17.9)
	_add_ramp(geometry, "Underpass_Ramp_Down", Vector3(10, 0.6, 20), Vector3(0, -2.29, 159), 11.5)

	var final_ramp := geometry.get_node_or_null("Ramp_Up_Final") as StaticBody3D
	if final_ramp:
		final_ramp.position.y = -0.04
		final_ramp.rotation_degrees.x = -17.5

	var entry_ramp := geometry.get_node_or_null("Ramp_Down_1") as StaticBody3D
	if entry_ramp:
		_add_ramp_rails(geometry, "EntryRamp", entry_ramp.position, 24.0, 10.0, 14.0, 1.0)
	_add_ramp_rails(geometry, "CatwalkRampUp", Vector3(0, 3.72, 57), 26.0, 8.0, -17.9, 0.6)
	_add_ramp_rails(geometry, "CatwalkRampDown", Vector3(0, 3.72, 135), 26.0, 8.0, 17.9, 0.6)
	_add_ramp_rails(geometry, "UnderpassRamp", Vector3(0, -2.29, 159), 20.0, 10.0, 11.5, 0.6)
	if final_ramp:
		_add_ramp_rails(geometry, "FinalRamp", final_ramp.position, 30.0, 14.0, -17.5, 1.0)

	_add_station_boundaries(geometry)
	_texture_existing_walls(geometry)


func _add_floor_piece(parent: Node3D, node_name: String, size: Vector3, at: Vector3) -> void:
	var floor := StaticBody3D.new()
	floor.name = node_name
	floor.position = at
	parent.add_child(floor)
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = _material(Color(0.72, 0.70, 0.66))
	floor.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	floor.add_child(collision)


func _add_ramp(parent: Node3D, node_name: String, size: Vector3, at: Vector3, pitch: float) -> void:
	var ramp := StaticBody3D.new()
	ramp.name = node_name
	ramp.position = at
	ramp.rotation_degrees.x = pitch
	parent.add_child(ramp)
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = _material(Color(0.72, 0.54, 0.22))
	ramp.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	ramp.add_child(collision)


func _add_ramp_rails(parent: Node3D, prefix: String, center: Vector3, length: float, width: float, pitch: float, thickness: float) -> void:
	var rail_height := 1.35
	for side in [-1.0, 1.0]:
		var rail := StaticBody3D.new()
		rail.name = "%s_Rail_%s" % [prefix, "L" if side < 0.0 else "R"]
		rail.position = Vector3(center.x + side * (width * 0.5 - 0.18), center.y, center.z)
		rail.rotation_degrees.x = pitch
		parent.add_child(rail)

		var size := Vector3(0.36, rail_height, length)
		var mesh := BoxMesh.new()
		mesh.size = size
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.position.y = thickness * 0.5 + rail_height * 0.5
		visual.material_override = _material(Color(0.2, 0.3, 0.36))
		rail.add_child(visual)

		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = visual.position
		rail.add_child(collision)


func _add_station_boundaries(geometry: Node3D) -> void:
	var masonry := _masonry_material(Color(0.74, 0.69, 0.6))
	var rail_material := _material(Color(0.22, 0.3, 0.35))

	for side in [-1.0, 1.0]:
		var side_name := "West" if side < 0.0 else "East"
		_add_barrier(geometry, "Garage_%s_Guard" % side_name, Vector3(1.2, 3.0, 36.0), Vector3(side * 21.4, 7.5, 0), masonry)
		_add_barrier(geometry, "Yard_%s_Guard" % side_name, Vector3(1.4, 3.0, 140.0), Vector3(side * 34.3, 1.5, 102), masonry)
		_add_barrier(geometry, "Catwalk_%s_Rail" % side_name, Vector3(0.5, 1.35, 52.0), Vector3(side * 3.72, 8.68, 96), rail_material)
		_add_barrier(geometry, "Hill_%s_Guard" % side_name, Vector3(0.8, 2.5, 46.0), Vector3(side * 26.4, 6.25, 248), masonry)

		_add_barrier(geometry, "Garage_Front_%s" % side_name, Vector3(16.0, 3.0, 1.2), Vector3(side * 13.0, 7.5, 18), masonry)
		_add_barrier(geometry, "Yard_Entrance_%s" % side_name, Vector3(29.5, 3.0, 1.2), Vector3(side * 20.25, 1.5, 32), masonry)
		_add_barrier(geometry, "Yard_Underpass_%s" % side_name, Vector3(26.0, 3.0, 1.2), Vector3(side * 22.0, 1.5, 172), masonry)
		_add_barrier(geometry, "Hill_Entry_%s" % side_name, Vector3(20.0, 2.5, 1.0), Vector3(side * 17.0, 6.25, 225), masonry)

	_add_barrier(geometry, "Garage_Back_Guard", Vector3(44.0, 3.0, 1.2), Vector3(0, 7.5, -18), masonry)
	_add_barrier(geometry, "Hill_Back_Guard", Vector3(54.0, 2.5, 0.8), Vector3(0, 6.25, 271), masonry)

	for z in [48.0, 82.0, 116.0, 150.0]:
		_add_city_backdrop(geometry, -1.0, z, 12.0 if int(z) % 2 == 0 else 16.0)
		_add_city_backdrop(geometry, 1.0, z + 8.0, 14.0 if int(z) % 2 == 0 else 11.0)


func _add_barrier(parent: Node3D, node_name: String, size: Vector3, at: Vector3, material: Material) -> void:
	var barrier := StaticBody3D.new()
	barrier.name = node_name
	barrier.position = at
	parent.add_child(barrier)

	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	barrier.add_child(visual)

	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	barrier.add_child(collision)


func _add_city_backdrop(parent: Node3D, side: float, z: float, height: float) -> void:
	var building := Node3D.new()
	building.name = "CityBackdrop_%s_%d" % ["West" if side < 0.0 else "East", int(z)]
	building.position = Vector3(side * 45.0, height * 0.5, z)
	parent.add_child(building)

	var facade := MeshInstance3D.new()
	var building_mesh := BoxMesh.new()
	building_mesh.size = Vector3(18.0, height, 24.0)
	facade.mesh = building_mesh
	facade.material_override = _masonry_material(Color(0.72, 0.67, 0.58))
	building.add_child(facade)

	var window_material := _material(Color(0.08, 0.13, 0.17))
	for row in range(2):
		for column in range(3):
			var window := MeshInstance3D.new()
			var window_mesh := BoxMesh.new()
			window_mesh.size = Vector3(0.12, 1.5, 2.4)
			window.mesh = window_mesh
			window.material_override = window_material
			window.position = Vector3(
				-side * 9.02,
				-height * 0.5 + 3.0 + row * 3.7,
				-7.0 + column * 7.0
			)
			building.add_child(window)


func _texture_existing_walls(geometry: Node3D) -> void:
	for node_name in ["Garage_0", "Garage_1", "Garage_2", "Garage_3", "Underpass_Wall_L", "Underpass_Wall_R", "Underpass_Ceiling"]:
		var wall := geometry.get_node_or_null(node_name)
		if not wall:
			continue
		for child in wall.get_children():
			if child is MeshInstance3D:
				child.material_override = _masonry_material(Color(0.72, 0.66, 0.56))


func _make_masonry_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 917
	noise.frequency = 0.12
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		var row_offset := 16 if int(y / 16) % 2 == 1 else 0
		for x in range(64):
			var joint := y % 16 < 2 or (x + row_offset) % 32 < 2
			var value := 0.62 + noise.get_noise_2d(x, y) * 0.16
			if joint:
				value *= 0.55
			image.set_pixel(x, y, Color(value, value, value, 1))
	return ImageTexture.create_from_image(image)


func _masonry_material(color: Color) -> StandardMaterial3D:
	var material := _material(color)
	material.albedo_texture = _masonry_texture
	material.uv1_scale = Vector3(5, 5, 1)
	return material


func _on_train_area_entered(body: Node3D) -> void:
	if _level_complete or not body.is_in_group("player"):
		return
	var remaining := get_tree().get_nodes_in_group("enemy").size()
	if remaining > 0:
		_objective.text = "ODRAZ NEPŘÁTELE, NEŽ NASTOUPÍŠ"
		return
	_level_complete = true
	_objective.text = "DOSTAL JSI SE K VLAKU"
	_objective.modulate = Color(0.35, 1.0, 0.55)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	return material
