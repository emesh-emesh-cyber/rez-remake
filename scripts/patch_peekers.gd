@tool
extends SceneTree

func _initialize() -> void:
	var packed := load("res://scenes/level_blockout/LevelStation.tscn") as PackedScene
	if packed == null:
		printerr("LOAD_FAILED")
		quit(1)
		return
	var root := packed.instantiate()
	var spawns := root.get_node_or_null("EnemySpawns")
	var peeker_script := load("res://scripts/enemy_peeker.gd")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.14, 0.18)
	mat.roughness = 0.7

	if spawns:
		for m in spawns.get_children():
			if m is Marker3D and m.get_node_or_null("PeekerBody") == null:
				var body := Node3D.new()
				body.name = "PeekerBody"
				if peeker_script:
					body.set_script(peeker_script)
				var mesh_inst := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.9, 1.7, 0.9)
				mesh_inst.mesh = box
				mesh_inst.material_override = mat
				mesh_inst.position = Vector3(0, 0.85, 0)
				body.add_child(mesh_inst)
				m.add_child(body)

	var set_owners := func(node: Node, owner: Node, fn) -> void:
		for child in node.get_children():
			child.owner = owner
			fn.call(child, owner, fn)
	set_owners.call(root, root, set_owners)

	var out := PackedScene.new()
	out.pack(root)
	ResourceSaver.save(out, "res://scenes/level_blockout/LevelStation.tscn")
	print("PEEKERS_PATCHED")
	quit()
