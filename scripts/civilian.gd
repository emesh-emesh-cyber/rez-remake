extends CharacterBody3D

@export var presentation: String = "man"
@export var outfit_color: Color = Color(0.2, 0.36, 0.52, 1.0)
@export var hearing_radius: float = 22.0
@export var flee_speed: float = 4.2
@export var roam_radius: float = 8.0

var _origin := Vector3.ZERO
var _target := Vector3.ZERO
var _panic_time := 0.0
var _idle_time := 0.0
var _visuals: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D


func _ready() -> void:
	add_to_group("civilian")
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.3
	_origin = global_position
	_build_visuals()
	_pick_idle_target()
	GameState.gunshot.connect(_on_gunshot)


func _build_visuals() -> void:
	_visuals = Node3D.new()
	_visuals.name = "Visuals"
	add_child(_visuals)

	var outfit := _material(outfit_color)
	var skin := _material(Color(0.72, 0.55, 0.42, 1.0))
	var dark := _material(Color(0.12, 0.13, 0.15, 1.0))
	var body_width := 0.24 if presentation == "woman" else 0.28
	_add_mesh(_visuals, "Torso", _capsule(body_width, 0.92), Vector3(0, 0.98, 0), outfit)
	_add_mesh(_visuals, "Head", _sphere(0.17), Vector3(0, 1.63, 0), skin)

	_left_arm = _limb("LeftArm", Vector3(-0.31, 1.34, 0), 0.1, 0.7, outfit)
	_right_arm = _limb("RightArm", Vector3(0.31, 1.34, 0), 0.1, 0.7, outfit)
	_left_leg = _limb("LeftLeg", Vector3(-0.12, 0.72, 0), 0.11, 0.72, dark)
	_right_leg = _limb("RightLeg", Vector3(0.12, 0.72, 0), 0.11, 0.72, dark)

	if presentation == "woman":
		_add_mesh(_visuals, "Hair", _capsule(0.19, 0.25), Vector3(0, 1.75, -0.02), dark)


func _limb(label: String, at: Vector3, radius: float, height: float, material: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	pivot.position = at
	_visuals.add_child(pivot)
	_add_mesh(pivot, "Mesh", _capsule(radius, height), Vector3(0, -height * 0.5, 0), material)
	return pivot


func _add_mesh(parent: Node3D, label: String, mesh: Mesh, at: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = at
	instance.material_override = material
	parent.add_child(instance)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _on_gunshot(origin: Vector3) -> void:
	var away := global_position - origin
	away.y = 0.0
	if away.length() > hearing_radius:
		return
	if away.length() < 0.1:
		away = Vector3.RIGHT.rotated(Vector3.UP, randf_range(-PI, PI))
	away = away.normalized()
	_target = _bounded_target(global_position + away * randf_range(7.0, 11.0))
	_panic_time = randf_range(3.0, 5.0)


func _bounded_target(point: Vector3) -> Vector3:
	var offset := point - _origin
	offset.y = 0.0
	if offset.length() > roam_radius:
		offset = offset.normalized() * roam_radius
	return _origin + offset


func _pick_idle_target() -> void:
	var offset := Vector3(randf_range(-roam_radius, roam_radius), 0.0, randf_range(-roam_radius, roam_radius))
	_target = _origin + offset
	_idle_time = randf_range(1.0, 3.0)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0

	var moving := false
	var direction := Vector3.ZERO
	if _panic_time > 0.0:
		_panic_time -= delta
		direction = _target - global_position
		direction.y = 0.0
		moving = direction.length() > 0.6
	elif _idle_time > 0.0:
		_idle_time -= delta
		direction = _target - global_position
		direction.y = 0.0
		moving = direction.length() > 1.2
	else:
		_pick_idle_target()

	if moving:
		direction = direction.normalized()
		var speed := flee_speed if _panic_time > 0.0 else 0.65
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), 8.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	move_and_slide()
	var swing := sin(Time.get_ticks_msec() * 0.018) * (0.55 if _panic_time > 0.0 and moving else 0.08)
	_left_arm.rotation.x = swing
	_right_arm.rotation.x = -swing
	_left_leg.rotation.x = -swing
	_right_leg.rotation.x = swing
