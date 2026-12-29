extends "res://scripts/level_station.gd"
# ulicka -> tocna tramvaji -> ulice -> pruchod -> nadrazi

const DOG := preload("res://scripts/dog.gd")
const CITY_EXTENSION := 336.0
const TRAIN_SOUND := preload("res://assets/audio/train-running.mp3")
const LEVEL_MUSIC := preload("res://assets/audio/level1.mp3")
const STREET_START_Z := 204.0
const STREET_END_Z := 540.0
const TRAM_TRACK_OFFSET := 1.8

var _layout_z_offset := 0.0
var _departing_train: Node3D
var _track_rail_material: StandardMaterial3D
var _track_sleeper_material: StandardMaterial3D
var _level_music: AudioStreamPlayer

func _ready() -> void:
	_start_level_music()
	_track_rail_material = StandardMaterial3D.new()
	_track_rail_material.albedo_color = Color(0.48, 0.5, 0.52)
	_track_rail_material.metallic = 0.9
	_track_rail_material.roughness = 0.32
	_track_rail_material.albedo_texture = load("res://assets/models/props/rail_track/textures/rail_metallic_mat_baseColor.png") as Texture2D
	_track_rail_material.normal_enabled = true
	_track_rail_material.normal_texture = load("res://assets/models/props/rail_track/textures/rail_metallic_mat_normal.png") as Texture2D
	_track_sleeper_material = StandardMaterial3D.new()
	_track_sleeper_material.albedo_color = Color(0.24, 0.16, 0.09)
	_track_sleeper_material.roughness = 0.88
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

func _start_level_music() -> void:
	var stream := LEVEL_MUSIC.duplicate() as AudioStreamMP3
	stream.loop = true
	_level_music = AudioStreamPlayer.new()
	_level_music.name = "Level1Music"
	_level_music.stream = stream
	_level_music.volume_db = -8.0
	add_child(_level_music)
	_level_music.play()

func box(size: Vector3, at: Vector3, color: Color, solid := true, brick := false, rot := Vector3.ZERO) -> Node3D:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	node.position = at + Vector3(0, 0, _layout_z_offset)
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

func _street_frame(z: float) -> Vector3:
	var progress := clampf((z - STREET_START_Z) / (STREET_END_Z - STREET_START_Z), 0.0, 1.0)
	return Vector3(2.6 * sin(TAU * progress), 2.2 * sin(PI * progress), z)

func _street_tangent(z: float) -> Vector3:
	var before := _street_frame(maxf(z - 0.5, STREET_START_Z))
	var after := _street_frame(minf(z + 0.5, STREET_END_Z))
	var tangent := after - before
	tangent.y = 0.0
	return tangent.normalized()

func _street_point(z: float, lateral := 0.0, y_offset := 0.0) -> Vector3:
	var tangent := _street_tangent(z)
	var side := Vector3(tangent.z, 0.0, -tangent.x)
	return _street_frame(z) + side * lateral + Vector3(0.0, y_offset, 0.0)

func _street_rotation(z0: float, z1: float) -> Vector3:
	var direction := _street_frame(z1) - _street_frame(z0)
	var length := maxf(direction.length(), 0.001)
	return Vector3(-asin(clampf(direction.y / length, -1.0, 1.0)), atan2(direction.x, direction.z), 0.0)

func _street_surface_segment(z0: float, z1: float, lateral: float, width: float, thickness: float, color: Color, solid: bool) -> void:
	var rotation := _street_rotation(z0, z1)
	var direction := _street_frame(z1) - _street_frame(z0)
	var side := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
	var center := (_street_frame(z0) + _street_frame(z1)) * 0.5 + side * lateral
	center.y -= thickness * 0.5
	box(Vector3(width, thickness, direction.length() + 0.1), center, color, solid, false, rotation)

func _build_curved_street() -> void:
	box(Vector3(32.0, 0.5, CITY_EXTENSION), Vector3(0.0, -0.5, (STREET_START_Z + STREET_END_Z) * 0.5), Color(0.18, 0.18, 0.19))
	for segment in range(28):
		var z0 := STREET_START_Z + segment * 12.0
		var z1 := z0 + 12.0
		_street_surface_segment(z0, z1, 0.0, 16.0, 0.5, Color(0.22, 0.22, 0.23), true)
		for side in [-1.0, 1.0]:
			_street_surface_segment(z0, z1, side * 8.5, 0.8, 0.12, Color(0.25, 0.38, 0.2), true)
			_street_surface_segment(z0, z1, side * 9.05, 0.16, 0.22, Color(0.72, 0.69, 0.63), true)
			_street_surface_segment(z0, z1, side * 10.15, 2.0, 0.3, Color(0.59, 0.57, 0.54), true)
			_street_surface_segment(z0, z1, side * 12.45, 2.4, 0.18, Color(0.24, 0.35, 0.19), true)

	for z in range(216, 536, 12):
		var rotation := _street_rotation(z - 1.0, z + 1.0)
		if int((z - 216) / 12) % 2 == 0:
			for side in [-1.0, 1.0]:
				box(Vector3(0.12, 0.025, 3.8), _street_point(z, side * 4.8, 0.015), Color(0.78, 0.77, 0.69), false, false, rotation)

	for crossing_z in [226.0, 514.0]:
		for stripe in range(7):
			var z: float = float(crossing_z) + float(stripe - 3) * 0.9
			box(
				Vector3(11.5, 0.025, 0.48),
				_street_point(z, 0.0, 0.015),
				Color(0.84, 0.83, 0.76),
				false,
				false,
				_street_rotation(z - 1.0, z + 1.0)
			)

	for z in range(214, 538, 6):
		var rotation := _street_rotation(z - 1.0, z + 1.0)
		for side in [-1.0, 1.0]:
			box(Vector3(1.9, 0.02, 0.04), _street_point(z, side * 10.15, 0.01), Color(0.43, 0.41, 0.38), false, false, rotation)

func _ground() -> void:
	slab(-4, 4, 0, 40, Color(0.2, 0.19, 0.17))       # ulicka
	slab(-26, 26, 40, 92, Color(0.36, 0.35, 0.33))   # tocna
	slab(-8, 8, 92, 204, Color(0.22, 0.22, 0.23))    # ulice
	slab(14, 86, 340, 360, Color(0.22, 0.22, 0.23), _street_frame(350.0).y)
	# dlazba a zahony oddeluji pesi prostor od silnice
	for side in [-1.0, 1.0]:
		box(Vector3(2.8, 0.14, 86), Vector3(side * 9.65, 0.07, 139), Color(0.55, 0.53, 0.5), true)
		box(Vector3(0.22, 0.2, 86), Vector3(side * 8.12, 0.1, 139), Color(0.72, 0.72, 0.7), true)
		box(Vector3(2.8, 0.14, 86), Vector3(side * 12.6, 0.07, 139), Color(0.24, 0.35, 0.19), true)
		for z in range(98, 182, 3):
			box(Vector3(2.7, 0.02, 0.06), Vector3(side * 9.65, 0.15, z), Color(0.35, 0.34, 0.32), false)
	_build_curved_street()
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
	wall(14, 22, 96, 340, 12, Color(0.65, 0.5, 0.42))
	wall(14, 22, 360, 518, 12, Color(0.65, 0.5, 0.42))
	wall(14, 22, 538, 540, 12, Color(0.65, 0.5, 0.42))
	wall(-22, -14, 96, 182, 10, Color(0.55, 0.55, 0.6))
	wall(-22, -14, 204, 518, 10, Color(0.55, 0.55, 0.6))
	wall(-22, -14, 538, 540, 10, Color(0.55, 0.55, 0.6))
	wall(-14, 22, 540, 546, 14)
	# Tramvaj odjíždí mezi domy a pokračuje mimo mapu.
	wall(24, 42, 326, 332, 10, Color(0.58, 0.48, 0.4))
	wall(24, 42, 368, 374, 10, Color(0.58, 0.48, 0.4))

func _passage() -> void:
	_layout_z_offset = CITY_EXTENSION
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
	for x in [-50.0, -44.0, -38.0]:
		var fixture := place("light_ceiling_lamp_-_15mb", 1.6, Vector3(x, -0.05, 192.0), 0.0, false, false)
		if fixture:
			var glow := OmniLight3D.new()
			glow.position.y = -0.55
			glow.light_color = Color(1.0, 0.84, 0.62)
			glow.light_energy = 1.1
			glow.omni_range = 7.0
			fixture.add_child(glow)
	wall(-74, -14, 180, 182, 6)
	wall(-74, -14, 204, 206, 8)
	_layout_z_offset = 0.0

func _station() -> void:
	_layout_z_offset = CITY_EXTENSION
	slab(-132, -74, 140, 250, Color(0.33, 0.31, 0.28))
	for x in [-80, -92, -104, -116]:   # nastupiste
		box(Vector3(5, 0.04, 100), Vector3(x, 0.02, 195), Color(0.6, 0.6, 0.58), false)
		box(Vector3(0.25, 0.05, 100), Vector3(x - 2.4, 0.03, 195), Color(0.9, 0.75, 0.1), false)
		for z in range(155, 240, 20):
			box(Vector3(0.25, 3.5, 0.25), Vector3(x, 1.75, z), Color(0.2, 0.2, 0.22))
		box(Vector3(5, 0.15, 70), Vector3(x, 3.55, 195), Color(0.3, 0.35, 0.4), false)
	for x in [-86, -98, -110, -122]:
		for z in range(150, 247, 15):
			_add_track_segment(Vector3(x, 0.0, z))
	for z in range(255, 480, 15):
		_add_track_segment(Vector3(-110, 0.0, z))
	wall(-134, -132, 140, 250, 8)
	wall(-132, -74, 138, 140, 6)
	wall(-132, -126, 250, 252, 6)
	wall(-94, -74, 250, 252, 6)
	wall(-76, -74, 140, 180, 5)
	wall(-76, -74, 206, 250, 5)
	var goal := Area3D.new()
	goal.position = Vector3(-116, 1.5, 228 + CITY_EXTENSION)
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
	sign.position = Vector3(-116, 3.0, 228 + CITY_EXTENSION)
	add_child(sign)
	_layout_z_offset = 0.0

func _add_track_segment(at: Vector3, target_length := 15.0, yaw := 0.0, pitch := 0.0) -> void:
	var segment_rotation := Vector3(pitch, yaw, 0.0)
	var segment_position := at + Vector3(0, 0, _layout_z_offset)
	var rail_basis := Basis.from_euler(segment_rotation)
	var sleeper_surface := SurfaceTool.new()
	sleeper_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sleeper_mesh := BoxMesh.new()
	sleeper_mesh.size = Vector3(1.9, 0.14, 0.24)
	var sleeper_count := maxi(1, ceili(target_length / 0.68))
	for sleeper_index in range(sleeper_count):
		var sleeper_z := -target_length * 0.5 + (sleeper_index + 0.5) * target_length / sleeper_count
		sleeper_surface.append_from(sleeper_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, sleeper_z)))
	var sleepers := MeshInstance3D.new()
	sleepers.mesh = sleeper_surface.commit()
	sleepers.material_override = _track_sleeper_material
	sleepers.position = segment_position + rail_basis * Vector3(0.0, 0.07, 0.0)
	sleepers.rotation = segment_rotation
	add_child(sleepers)

	for side in [-0.72, 0.72]:
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.1, 0.18, target_length + 0.04)
		var rail := MeshInstance3D.new()
		rail.mesh = rail_mesh
		rail.material_override = _track_rail_material
		rail.position = segment_position + rail_basis * Vector3(side, 0.21, 0.0)
		rail.rotation = segment_rotation
		add_child(rail)

func _street_lane_points(start_z: float, end_z: float, lateral: float, y_offset := 0.08) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var z := start_z
	if start_z < end_z:
		while z < end_z:
			points.append(_street_point(z, lateral, y_offset))
			z += 12.0
	else:
		while z > end_z:
			points.append(_street_point(z, lateral, y_offset))
			z -= 12.0
	points.append(_street_point(end_z, lateral, y_offset))
	return points

func _tram_turn_points(z: float, y_offset := 0.08) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var center := _street_frame(z) + Vector3(0.0, y_offset, 0.0)
	var tangent := _street_tangent(z)
	var side := Vector3(tangent.z, 0.0, -tangent.x)
	for step in range(17):
		var angle := PI * step / 16.0
		points.append(center + side * (TRAM_TRACK_OFFSET * cos(angle)) + tangent * (TRAM_TRACK_OFFSET * sin(angle)))
	return points

func _tram_detour_points(z: float, lateral: float, y_offset := 0.08) -> Array[Vector3]:
	var start := _street_point(z, lateral, y_offset)
	var level := start.y
	return [
		start,
		Vector3(20.0, level, z),
		Vector3(38.0, level, z - 4.0),
		Vector3(58.0, level, z - 4.0),
		Vector3(80.0, level, z),
		Vector3(58.0, level, z + 4.0),
		Vector3(38.0, level, z + 4.0),
		Vector3(20.0, level, z),
		start,
	]

func _add_track_path(points: Array[Vector3]) -> void:
	for index in range(points.size() - 1):
		var start := points[index]
		var end := points[index + 1]
		var direction := end - start
		var horizontal_length := Vector2(direction.x, direction.z).length()
		if horizontal_length < 0.01:
			continue
		var length := direction.length()
		var yaw := atan2(direction.x, direction.z)
		var pitch := -asin(clampf(direction.y / length, -1.0, 1.0))
		_add_track_segment((start + end) * 0.5, length, yaw, pitch)

func _add_tram_tracks() -> void:
	var roundabout_connector: Array[Vector3] = [Vector3(0.0, 0.0, 78.0), Vector3(0.0, 0.0, 92.0)]
	_add_track_path(roundabout_connector)
	for lane in [-1.0, 1.0]:
		var points := _street_lane_points(92.0, STREET_END_Z, lane * TRAM_TRACK_OFFSET, 0.0)
		_add_track_path(points)
		var transition: Array[Vector3] = [
			Vector3(0.0, 0.0, 92.0),
			_street_point(92.0, lane * TRAM_TRACK_OFFSET),
			_street_point(104.0, lane * TRAM_TRACK_OFFSET),
		]
		_add_track_path(transition)
	_add_track_path(_tram_turn_points(STREET_END_Z, 0.0))
	_add_track_path(_tram_detour_points(350.0, -TRAM_TRACK_OFFSET, 0.0))

func _on_train_area_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or _level_complete:
		return
	if not _departing_train:
		push_error("The city level has no departing train.")
		return
	_level_complete = true
	_objective.text = "NASTOUPIL JSI - VLAK ODJÍŽDÍ"
	_objective.modulate = Color(0.35, 1.0, 0.55)
	_player = body as CharacterBody3D
	_player.set_process(false)
	_player.set_process_input(false)
	_player.set_process_unhandled_input(false)
	_player.set_physics_process(false)
	_player.global_position = Vector3(-110, 1.2, CITY_EXTENSION + 208)
	_player.reparent(_departing_train, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_departing_train.get_node("TrainSound").play()
	var departure := create_tween()
	departure.tween_property(_departing_train, "position:z", 210.0, 12.0).set_trans(Tween.TRANS_LINEAR)
	await departure.finished
	_show_victory_menu()

# model na zem, srovnany delsi osou podel Z (vlaky tak sedi na kolejich)
func place(folder: String, length: float, at: Vector3, yaw := 0.0, tree := false, solid := true) -> Node3D:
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
	if solid:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.6, size.y, 0.6) if tree else size
		col.shape = shape
		col.position.y = shape.size.y * 0.5
		body.add_child(col)
	body.position = at + Vector3(0, 0, _layout_z_offset)
	body.rotation_degrees.y = yaw
	return body

func _props() -> void:
	for d in [[-2.8, 9], [2.8, 17], [-2.8, 30]]:
		place("free_dumpster", 2.0, Vector3(d[0], 0, d[1]))
	for i in range(14):   # odpadky v ulicce
		box(Vector3(0.5, 0.25, 0.4), Vector3(3.2 if i % 3 else -3.3, 0.12, 3.0 + i * 2.5), Color(0.08, 0.08, 0.07), false, false, Vector3(0, i, 0.2))
	# Track-pack geometry is extracted once and reused for the tram and train routes.
	for i in range(24):
		var angle := TAU * (i + 0.5) / 24.0
		var radius := 11.75
		_add_track_segment(
			Vector3(-11.75 + cos(angle) * radius, 0.0, 66 + sin(angle) * radius),
			TAU * radius / 24.0,
			-angle
		)
	_add_tram_tracks()
	var tram := place("tatra_t3", 13.0, Vector3(0, 0.08, 66), 0.0, false, false)
	if tram:
		_run_tram_schedule(tram)
	for z in [60, 66, 72]:
		box(Vector3(0.15, 2.6, 0.15), Vector3(21, 1.3, z), Color(0.2, 0.2, 0.22))
	box(Vector3(3, 0.15, 13), Vector3(21.8, 2.65, 66), Color(0.6, 0.15, 0.12), false)
	box(Vector3(0.6, 0.5, 5), Vector3(22.5, 0.25, 66), Color(0.35, 0.22, 0.12))
	for t in [[-20, 48], [20, 48], [-20, 84], [20, 84], [-11.75, 66]]:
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
	# New city block: houses, sidewalk cafe and an ice-cream cart.
	for house in [[-31, 250], [31, 288], [-31, 376], [31, 432], [-31, 488]]:
		place("house_low-poly_v1.02", 12.0, Vector3(house[0], 0, house[1]), 90.0)
	var cart_at := _street_point(262.0, 10.1)
	var cart_yaw := rad_to_deg(_street_rotation(261.0, 263.0).y)
	place("icecream_cart", 2.2, cart_at, cart_yaw)
	var bus_stop_at := _street_point(306.0, -10.0)
	var bus_stop_yaw := rad_to_deg(_street_rotation(305.0, 307.0).y)
	place("bus_stop", 5.0, bus_stop_at, bus_stop_yaw, false, false)
	var tram_stop_at := _street_point(450.0, 10.0)
	var tram_stop_yaw := rad_to_deg(_street_rotation(449.0, 451.0).y)
	place("hnv_tram-stop", 2.6, tram_stop_at, tram_stop_yaw, false, false)
	for table_z in [388.0, 400.0, 412.0]:
		var table_at := _street_point(table_z, -10.0)
		var table_yaw := rad_to_deg(_street_rotation(table_z - 1.0, table_z + 1.0).y)
		place("outdoor_table", 2.0, table_at, table_yaw)
		_add_cafe_chair(_street_point(table_z - 1.6, -10.0, 0.05), table_yaw, Color(0.52, 0.26, 0.12))
		_add_cafe_chair(_street_point(table_z + 1.6, -10.0, 0.05), table_yaw + 180.0, Color(0.2, 0.35, 0.48))
	for tree_index in range(14):
		var tree_z := 220.0 + tree_index * 24.0
		var tree_side := 1.0 if tree_index % 2 == 0 else -1.0
		var tree_point := _street_point(tree_z, tree_side * 12.45)
		place("tree_animate", 4.0, tree_point, 0.0, true, false)
	for lamp_index in range(8):
		var lamp_z := 224.0 + lamp_index * 42.0
		var lamp_side := -1.0 if lamp_index % 2 == 0 else 1.0
		_add_street_lamp(lamp_z, lamp_side)
		_add_street_bin(lamp_z + 18.0, -lamp_side)
	for stairs in [[252.0, -1.0], [326.0, 1.0], [394.0, -1.0], [468.0, 1.0]]:
		_add_side_stairs(stairs[0], stairs[1])
	for car_index in range(4):
		var car_z := 308.0 + car_index * 22.0
		var car_side := -1.0 if car_index % 2 == 0 else 1.0
		var car_at := _street_point(car_z, car_side * 6.2)
		var car_yaw := rad_to_deg(_street_rotation(car_z - 1.0, car_z + 1.0).y)
		place("burned-out_cars", 4.6, car_at, car_yaw + (90.0 if car_side < 0.0 else 270.0))
	# Station rail assets and parked trains.
	_layout_z_offset = CITY_EXTENSION
	place("br52_steam_locomotive_animation", 22.0, Vector3(-86, 0.1, 168))
	place("wagon_with_hatches", 14.0, Vector3(-98, 0.1, 215))
	place("tank__wagon_btpn_indian_train_oil_tank", 14.0, Vector3(-98, 0.1, 198))
	place("train_car_56_mb", 22.0, Vector3(-122, 0.1, 226))
	_departing_train = Node3D.new()
	_departing_train.name = "DepartingTrain"
	add_child(_departing_train)
	var train_sound := AudioStreamPlayer3D.new()
	train_sound.name = "TrainSound"
	train_sound.stream = TRAIN_SOUND
	train_sound.position = Vector3(-110, 2.0, CITY_EXTENSION + 208)
	train_sound.unit_size = 18.0
	train_sound.max_distance = 90.0
	_departing_train.add_child(train_sound)
	for carriage in [
	place("train_car_56_mb", 22.0, Vector3(-110, 0.1, 154)),
	place("train_car_56_mb", 22.0, Vector3(-110, 0.1, 180)),
	place("generic_passenger_car_pack", 22.0, Vector3(-110, 0.1, 206)),
	place("the_polar_express__personal_3d_project", 24.0, Vector3(-110, 0.1, 232)),
	]:
		if carriage:
			carriage.reparent(_departing_train, true)
	_layout_z_offset = 0.0

func _add_cafe_chair(at: Vector3, yaw_degrees: float, color: Color) -> void:
	var yaw := deg_to_rad(yaw_degrees)
	var rotation := Vector3(0.0, yaw, 0.0)
	box(Vector3(0.72, 0.14, 0.72), at + Vector3(0.0, 0.48, 0.0), color, false, false, rotation)
	box(Vector3(0.72, 0.72, 0.12), at + Vector3(0.0, 0.88, -0.3), color.darkened(0.12), false, false, rotation)
	for x in [-0.27, 0.27]:
		for z in [-0.27, 0.27]:
			box(Vector3(0.1, 0.46, 0.1), at + Vector3(x, 0.23, z), Color(0.12, 0.12, 0.11), false, false, rotation)

func _add_street_lamp(z: float, side: float) -> void:
	var at := _street_point(z, side * 10.75)
	var yaw := rad_to_deg(_street_rotation(z - 1.0, z + 1.0).y)
	var lamp := place("street_lamp", 4.8, at, yaw, false, false)
	if lamp:
		var glow := OmniLight3D.new()
		glow.position.y = 4.1
		glow.light_color = Color(1.0, 0.82, 0.56)
		glow.light_energy = 1.2
		glow.omni_range = 8.0
		lamp.add_child(glow)

func _add_street_bin(z: float, side: float) -> void:
	var at := _street_point(z, side * 10.85)
	place("station_trash_can", 1.25, at, 0.0, false, false)

func _add_side_stairs(z: float, side: float) -> void:
	var yaw := _street_rotation(z - 1.0, z + 1.0).y
	for step in range(5):
		var height := 0.16 + step * 0.18
		var at := _street_point(z, side * (8.85 + step * 0.42))
		box(Vector3(0.42, height, 2.0), at + Vector3(0.0, height * 0.5, 0.0), Color(0.54, 0.52, 0.48), false, false, Vector3(0.0, yaw, 0.0))

func _run_tram_schedule(tram: Node3D) -> void:
	var circle_points: Array[Vector3] = []
	for step in range(1, 49):
		var angle := TAU * step / 48.0
		circle_points.append(Vector3(-11.75 + cos(angle) * 11.75, 0.08, 66 + sin(angle) * 11.75))
	var outbound_points := _street_lane_points(92.0, STREET_END_Z, TRAM_TRACK_OFFSET)
	var turnaround_points := _tram_turn_points(STREET_END_Z)
	var return_to_detour := _street_lane_points(STREET_END_Z, 350.0, -TRAM_TRACK_OFFSET)
	var detour_points := _tram_detour_points(350.0, -TRAM_TRACK_OFFSET)
	var return_points := _street_lane_points(350.0, 92.0, -TRAM_TRACK_OFFSET)
	var return_to_circle: Array[Vector3] = [Vector3(0.0, 0.08, 92.0), Vector3(0.0, 0.08, 66.0)]
	while is_inside_tree() and is_instance_valid(tram):
		await _move_vehicle(tram, circle_points, 5.0)
		await _move_vehicle(tram, outbound_points, 12.0)
		await _move_vehicle(tram, turnaround_points, 5.0)
		await _move_vehicle(tram, return_to_detour, 12.0)
		var detour_out: Array[Vector3] = []
		for point in detour_points.slice(0, 5):
			detour_out.append(point)
		await _move_vehicle(tram, detour_out, 8.0)
		await get_tree().create_timer(7.0).timeout
		var detour_back: Array[Vector3] = []
		for index in range(detour_points.size() - 2, -1, -1):
			detour_back.append(detour_points[index])
		await _move_vehicle(tram, detour_back, 8.0)
		await _move_vehicle(tram, return_points, 12.0)
		await _move_vehicle(tram, return_to_circle, 8.0)
		await get_tree().create_timer(5.0).timeout

func _move_vehicle(vehicle: Node3D, points: Array[Vector3], speed: float) -> void:
	for point in points:
		var direction := point - vehicle.position
		if direction.length() < 0.01:
			continue
		var duration := direction.length() / speed
		var tween := create_tween()
		tween.set_parallel()
		tween.tween_property(vehicle, "position", point, duration).set_trans(Tween.TRANS_LINEAR)
		tween.tween_property(vehicle, "rotation:y", atan2(direction.x, direction.z), duration)
		await tween.finished

func _show_victory_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.78)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(background)
	var menu := VBoxContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.position = Vector2(-190, -100)
	menu.size = Vector2(380, 200)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(menu)
	var title := Label.new()
	title.text = "VYHRÁL JSI!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(title)
	var replay := Button.new()
	replay.text = "Hrát znovu"
	replay.pressed.connect(get_tree().reload_current_scene)
	menu.add_child(replay)
	var quit := Button.new()
	quit.text = "Konec hry"
	quit.pressed.connect(get_tree().quit)
	menu.add_child(quit)

func _civ(kind: String, at: Vector3, color: Color, roam := 5.0, sit_animation := "", ambient_voice := false) -> CharacterBody3D:
	var c := CIVILIAN_SCENE.instantiate() as CharacterBody3D
	c.position = at
	c.set("presentation", kind)
	c.set("outfit_color", color)
	c.set("roam_radius", roam)
	c.set("sitting_animation", sit_animation)
	c.set("ambient_voice", ambient_voice)
	add_child(c)
	return c

func _people() -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.name = "Player"
	_player.position = Vector3(0, 0.95, 3)
	_player.rotation.y = PI
	add_child(_player)
	for p in [
		[2, 32], [-2, 38], [4, 78], [14, 82], [4, 118], [-6, 132],
		[9, 144], [-9, 154], [2, 165], [-5, 176], [8, 186],
		[5, 246], [-7, 284], [8, 328], [-6, 384], [7, 432], [-4, 480],
		[-60, 184 + CITY_EXTENSION], [-92, 185 + CITY_EXTENSION], [-104, 225 + CITY_EXTENSION],
	]:
		var e := ENEMY_SCENE.instantiate()
		var position := Vector3(p[0], 0.95, p[1])
		if p[1] >= STREET_START_Z and p[1] < STREET_END_Z and absf(p[0]) < 14.0:
			var street := _street_frame(p[1])
			position.x += street.x
			position.y += street.y
		e.position = position
		add_child(e)
	var colors := [Color(0.5, 0.2, 0.3), Color(0.2, 0.35, 0.5), Color(0.5, 0.45, 0.2), Color(0.25, 0.45, 0.3)]
	var spots := [
		[20, 62], [20, 69], [18, 74], [2, 56], [11, 110], [-11, 126], [11, 158],
		[-80, 200 + CITY_EXTENSION], [-92, 170 + CITY_EXTENSION],
	]
	for i in spots.size():
		_civ("woman" if i % 2 == 0 else "man", Vector3(spots[i][0], 0.1, spots[i][1]), colors[i % 4], 3.0)
	_civ("woman", _street_point(262.0, 8.8, 0.1), Color(0.78, 0.38, 0.22), 0.25)
	_civ("man", _street_point(260.0, 10.15, 0.1), Color(0.22, 0.38, 0.55), 0.7)
	_civ("woman", _street_point(264.0, 10.15, 0.1), Color(0.6, 0.28, 0.48), 0.7)
	_civ("man", _street_point(386.4, -10.0, 0.1), Color(0.28, 0.4, 0.31), 0.6, "res://assets/anims/sitting/sitting-talking.fbx", true)
	_civ("woman", _street_point(389.6, -10.0, 0.1), Color(0.66, 0.4, 0.18), 0.6, "res://assets/anims/sitting/sitting-laughing.fbx", true)
	_civ("woman", _street_point(398.4, -10.0, 0.1), Color(0.55, 0.32, 0.42), 0.6, "res://assets/anims/sitting/sitting-rubbing-arm.fbx", true)
	_civ("man", _street_point(401.6, -10.0, 0.1), Color(0.24, 0.38, 0.52), 0.6, "res://assets/anims/sitting/sitting-talking.fbx", true)
	var street_life := [222.0, 296.0, 332.0, 360.0, 438.0, 486.0, 520.0]
	for index in range(street_life.size()):
		var side := -1.0 if index % 2 == 0 else 1.0
		var point := _street_point(street_life[index], side * 10.0, 0.1)
		_civ("woman" if index % 2 == 0 else "man", point, colors[index % colors.size()], 1.6)
	# bezdomovec opreny o zed
	var bum := _civ("man", Vector3(-3.4, 0.05, 22), Color(0.25, 0.2, 0.14), 0.0, "res://assets/anims/sitting/sitting-homeless.fbx")
	bum.set_physics_process(false)
	bum.rotation = Vector3(0, PI * 0.5, 0)
	var anim: AnimationPlayer = bum._anim
	anim.play("h/sit")
	_civ("dancer", Vector3(17, 0.1, 76), Color(0.8, 0.5, 0.2), 1.0)
	var w := WHEELCHAIR_CIVILIAN_SCENE.instantiate()
	w.position = Vector3(3, 0.7, 150)
	add_child(w)
	var dog := DOG.new()
	dog.position = Vector3(-3, 0.1, 108)
	add_child(dog)
