extends RefCounted
# rozmisteni modelu po stanici: [slozka, delka v m (stromy vyska), x, z, natoceni]

const LIST := [
	["bronco_car_animation_red", 4.5, -18, 48, 30], ["dirty_car_061220", 4.3, 19, 62, -70],
	["police_car_-_belgian_vw_transporter", 5.0, -22, 78, 100], ["honda_cb500x", 2.1, 13, 50, 20],
	["carbon-frame-bike", 1.8, -12, 66, 80], ["free_dumpster", 2.0, 27, 80, 0],
	["free_dumpster", 2.0, -28, 110, 90], ["tatra_t3", 14.0, 22, 108, 0],
	["train_car_56_mb", 16.0, -20, 138, 0], ["wagon_with_hatches", 12.0, 18, 140, 0],
	["tank__wagon_btpn_indian_train_oil_tank", 12.0, 18, 156, 0], ["house_low-poly_v1.02", 10.0, -27, 60, 90],
	["tree_animate", 6.0, 30, 45, 0], ["tree_animate", 7.0, -31, 95, 40], ["tree_animate", 6.0, 31, 125, 90],
]

static func spawn(level: Node3D) -> void:
	var space := level.get_world_3d().direct_space_state
	for d: Array in LIST:
		var path := "res://assets/models/props/%s/scene.gltf" % d[0]
		if not ResourceLoader.exists(path):
			continue
		var model := (load(path) as PackedScene).instantiate() as Node3D
		var body := StaticBody3D.new()
		level.add_child(body)
		body.add_child(model)
		var box := AABB()
		var first := true
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var part: AABB = (body.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			box = part if first else box.merge(part)
			first = false
		var tree: bool = d[0] == "tree_animate"
		var k: float = d[1] / (box.size.y if tree else maxf(box.size.x, box.size.z))
		model.scale *= k
		model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.6, box.size.y * k, 0.6) if tree else box.size * k
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = shape.size.y * 0.5
		body.add_child(col)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(d[2], 4, d[3]), Vector3(d[2], -12, d[3]))
		var hit := space.intersect_ray(ray)
		body.position = Vector3(d[2], hit.position.y if hit else 0.0, d[3])
		body.rotation_degrees.y = d[4]
