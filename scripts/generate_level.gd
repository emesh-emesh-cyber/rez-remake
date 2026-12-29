@tool
extends SceneTree

func _initialize() -> void:
	var root := Node3D.new()
	root.name = "LevelStation"
	root.set_script(load("res://scripts/level_station.gd"))

	var colors := {
		"ground": Color(0.72, 0.70, 0.66),
		"train": Color(0.24, 0.36, 0.52),
		"building": Color(0.66, 0.39, 0.27),
		"ramp": Color(0.86, 0.67, 0.16),
		"cover": Color(0.42, 0.27, 0.16),
		"spawn": Color(0.62, 0.14, 0.18),
		"dog": Color(0.95, 0.62, 0.25),
		"goal": Color(0.14, 0.74, 0.60),
	}

	var mats := {}
	for key in colors.keys():
		var m := StandardMaterial3D.new()
		m.albedo_color = colors[key]
		m.roughness = 0.85
		mats[key] = m

	var env_node := Node3D.new()
	env_node.name = "Geometry"
	root.add_child(env_node)

	var add_box := func(parent: Node3D, n: String, size: Vector3, pos: Vector3, mat_key: String, rot_deg := Vector3.ZERO) -> StaticBody3D:
		var body := StaticBody3D.new()
		body.name = n
		body.position = pos
		body.rotation_degrees = rot_deg
		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mesh_inst.mesh = box
		mesh_inst.material_override = mats[mat_key]
		body.add_child(mesh_inst)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)
		return body

	add_box.call(env_node, "Garages_Base", Vector3(44, 2, 36), Vector3(0, 5, 0), "ground")
	for i in range(4):
		add_box.call(env_node, "Garage_%d" % i, Vector3(7, 5, 10), Vector3(-15 + i * 9, 8.5, -11), "building")
	add_box.call(env_node, "Ramp_Down_1", Vector3(10, 1, 24), Vector3(0, 2.5, 28), "ramp", Vector3(14, 0, 0))

	add_box.call(env_node, "Yard_Ground", Vector3(70, 2, 140), Vector3(0, -1, 102), "ground")
	for i in range(5):
		var z := 58.0 + i * 19.0
		var x := -16.0 if i % 2 == 0 else 14.0
		add_box.call(env_node, "Wagon_%d" % i, Vector3(6.5, 5.5, 15), Vector3(x, 2.75, z), "train")
		add_box.call(env_node, "Cover_%d" % i, Vector3(4.5, 1.4, 2.2), Vector3(x + (5.5 if x < 0 else -5.5), 0.7, z + 3.0), "cover")
	add_box.call(env_node, "Catwalk_Upper", Vector3(8, 1, 52), Vector3(0, 7.5, 96), "ramp")

	add_box.call(env_node, "Underpass_Floor", Vector3(16, 1, 34), Vector3(0, -4.5, 182), "ground")
	add_box.call(env_node, "Underpass_Ceiling", Vector3(18, 1.5, 34), Vector3(0, 2.5, 182), "building")
	add_box.call(env_node, "Underpass_Wall_L", Vector3(1.5, 7, 34), Vector3(-8.5, -1, 182), "building")
	add_box.call(env_node, "Underpass_Wall_R", Vector3(1.5, 7, 34), Vector3(8.5, -1, 182), "building")

	add_box.call(env_node, "Ramp_Up_Final", Vector3(14, 1, 30), Vector3(0, -1.2, 212), "ramp", Vector3(-12, 0, 0))
	add_box.call(env_node, "WaterTower_Hill", Vector3(54, 2, 46), Vector3(0, 4, 248), "ground")
	add_box.call(env_node, "WaterTower_Legs", Vector3(8, 10, 8), Vector3(0, 10, 256), "building")
	add_box.call(env_node, "WaterTower_Tank", Vector3(12, 9, 12), Vector3(0, 19, 256), "train")
	add_box.call(env_node, "Goal_Beacon", Vector3(4, 12, 4), Vector3(14, 11, 246), "goal")

	var spawns := Node3D.new()
	spawns.name = "EnemySpawns"
	root.add_child(spawns)
	var peek_coords := [
		Vector3(-9, 6.2, -5), Vector3(10, 6.2, 6), Vector3(-10, 0.2, 66),
		Vector3(8, 0.2, 85), Vector3(-9, 0.2, 112), Vector3(0, 8.2, 96),
		Vector3(-5, -3.8, 176), Vector3(5, -3.8, 190), Vector3(-12, 5.2, 238), Vector3(12, 5.2, 252)
	]
	for i in range(peek_coords.size()):
		var m := Marker3D.new()
		m.name = "Peek_%d" % i
		m.position = peek_coords[i]
		m.set_meta("peek_height", 1.8)
		spawns.add_child(m)

	var dog_points := Node3D.new()
	dog_points.name = "DogWanderPoints"
	root.add_child(dog_points)
	var dog_coords := [
		Vector3(0, 6.3, 4), Vector3(-6, 0.3, 72), Vector3(6, 0.3, 118),
		Vector3(0, -3.7, 182), Vector3(4, 5.3, 242)
	]
	for i in range(dog_coords.size()):
		var m := Marker3D.new()
		m.name = "DogPt_%d" % i
		m.position = dog_coords[i]
		dog_points.add_child(m)

	var dog := CharacterBody3D.new()
	dog.name = "DogWanderer"
	dog.position = dog_coords[0]
	var dog_script := load("res://scripts/dog_wanderer.gd")
	if dog_script:
		dog.set_script(dog_script)
	var dog_mesh := MeshInstance3D.new()
	var dog_box := BoxMesh.new()
	dog_box.size = Vector3(1.1, 0.7, 0.5)
	dog_mesh.mesh = dog_box
	dog_mesh.material_override = mats["dog"]
	dog.add_child(dog_mesh)
	root.add_child(dog)

	var set_owners := func(node: Node, owner: Node, fn) -> void:
		for child in node.get_children():
			child.owner = owner
			fn.call(child, owner, fn)
	set_owners.call(root, root, set_owners)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		printerr("PACK_FAILED: ", err)
		quit(1)
		return
	err = ResourceSaver.save(packed, "res://scenes/level_blockout/LevelStation.tscn")
	if err != OK:
		printerr("SAVE_FAILED: ", err)
		quit(1)
		return
	print("SAVED_OK")
	quit()
