extends CharacterBody3D

@export var speed: float = 6.5
@export var crouch_speed: float = 3.0
@export var mouse_sensitivity: float = 0.003

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var ray: RayCast3D = $SpringArm3D/Camera3D/RayCast3D
@onready var mesh: Node3D = $Visuals

var is_crouching: bool = false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x, -1.0, 0.5)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		_shoot()

func _physics_process(_delta: float) -> void:
	# Krytí / skrčení klávesou C
	if Input.is_key_pressed(KEY_C):
		is_crouching = true
		mesh.scale.y = 0.6
		spring_arm.position.y = 1.1
	else:
		is_crouching = false
		mesh.scale.y = 1.0
		spring_arm.position.y = 1.7

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1

	var cur_speed := crouch_speed if is_crouching else speed
	var dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	velocity.x = dir.x * cur_speed
	velocity.z = dir.z * cur_speed
	move_and_slide()

func _shoot() -> void:
	if ray.is_colliding():
		var target := ray.get_collider()
		if target and target.has_method("take_hit"):
			target.take_hit(10)
