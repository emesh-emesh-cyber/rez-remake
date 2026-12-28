extends CharacterBody3D

@export var speed: float = 6.5
@export var crouch_speed: float = 3.0
@export var jump_velocity: float = 6.2
@export var gravity: float = 16.0
@export var mouse_sensitivity: float = 0.003

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var cam: Camera3D = $SpringArm3D/Camera3D
@onready var ray: RayCast3D = $SpringArm3D/Camera3D/RayCast3D
@onready var visuals: Node3D = $Visuals
@onready var gun_mesh: MeshInstance3D = $Visuals/GunMesh

var is_crouching: bool = false
var is_in_cover: bool = false
var cover_normal: Vector3 = Vector3.ZERO
var cover_point: Vector3 = Vector3.ZERO
var current_weapon: int = 1
var fire_cooldown: float = 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_load_character_model()
	_update_weapon_visual()

func _load_character_model() -> void:
	var model_path := "res://assets/models/hrac-kluk.fbx"
	if GameState.selected_character == "holka":
		model_path = "res://assets/models/hrac-holka.fbx"
	if ResourceLoader.exists(model_path):
		var scene := load(model_path) as PackedScene
		if scene:
			var inst := scene.instantiate()
			inst.name = "CharModel"
			inst.position = Vector3(0, -0.9, 0)
			inst.rotation_degrees = Vector3(0, 180, 0)
			visuals.add_child(inst)
			if visuals.has_node("Body"): visuals.get_node("Body").visible = false
			if visuals.has_node("Mohawk"): visuals.get_node("Mohawk").visible = false
	else:
		print("CHYBA: Model nenalezen na ceste: ", model_path)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x, -1.0, 0.55)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_set_weapon(1)
		elif event.keycode == KEY_2:
			_set_weapon(2)
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_weapon(2 if current_weapon == 1 else 1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_shoot()

func _set_weapon(w: int) -> void:
	current_weapon = w
	_update_weapon_visual()

func _update_weapon_visual() -> void:
	if not gun_mesh:
		return
	if current_weapon == 1:
		gun_mesh.scale = Vector3(0.12, 0.16, 0.45)
	else:
		gun_mesh.scale = Vector3(0.22, 0.22, 0.85)

func _physics_process(delta: float) -> void:
	fire_cooldown = max(0.0, fire_cooldown - delta)

	var wants_cover := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if wants_cover and not is_in_cover:
		_try_enter_cover()
	elif not wants_cover and is_in_cover:
		is_in_cover = false

	is_crouching = Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C) or is_in_cover

	var target_visual_y := 0.58 if is_crouching else 1.0
	var target_cam_y := 1.15 if is_crouching else 1.75
	visuals.scale.y = lerp(visuals.scale.y, target_visual_y, 14.0 * delta)
	spring_arm.position.y = lerp(spring_arm.position.y, target_cam_y, 14.0 * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_key_pressed(KEY_SPACE) and not is_in_cover:
		velocity.y = jump_velocity

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1

	var dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if is_in_cover:
		var tangent := Vector3(-cover_normal.z, 0, cover_normal.x).normalized()
		var move_side := dir.dot(tangent)
		velocity.x = tangent.x * move_side * crouch_speed
		velocity.z = tangent.z * move_side * crouch_speed
		var to_wall := cover_point - global_position
		to_wall.y = 0
		if to_wall.length() > 0.65:
			velocity.x += to_wall.normalized().x * 2.5
			velocity.z += to_wall.normalized().z * 2.5
	else:
		var cur_speed := crouch_speed if is_crouching else speed
		velocity.x = dir.x * cur_speed
		velocity.z = dir.z * cur_speed

	move_and_slide()

func _try_enter_cover() -> void:
	var space := get_world_3d().direct_space_state
	var dirs := [
		-global_transform.basis.z,
		global_transform.basis.z,
		-global_transform.basis.x,
		global_transform.basis.x
	]
	for d in dirs:
		var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0, 0.5, 0),
			global_position + Vector3(0, 0.5, 0) + d * 1.6
		)
		query.exclude = [self]
		var res := space.intersect_ray(query)
		if res and res.collider and res.collider.is_in_group("cover"):
			is_in_cover = true
			cover_normal = res.normal
			cover_point = res.position
			return

func _shoot() -> void:
	if fire_cooldown > 0.0:
		return
	var pellets := 1 if current_weapon == 1 else 6
	var damage := 25 if current_weapon == 1 else 12
	fire_cooldown = 0.22 if current_weapon == 1 else 0.75

	var base_dir := -ray.global_transform.basis.z
	for i in range(pellets):
		var spread := 0.0 if current_weapon == 1 else 0.05
		var shot_dir := (base_dir + Vector3(
			randf_range(-spread, spread),
			randf_range(-spread, spread),
			randf_range(-spread, spread)
		)).normalized()
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(
			cam.global_position,
			cam.global_position + shot_dir * 80.0
		)
		query.exclude = [self]
		var res := space.intersect_ray(query)
		if res and res.collider and res.collider.has_method("take_hit"):
			res.collider.take_hit(damage)
