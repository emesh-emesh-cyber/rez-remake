extends CharacterBody3D

@export var npc_name: String = "Pankáč na vozíku"
@export var voice_lines: Array[String] = [
	"Na co čumíš, nalej!",
	"Dneska to hraje na hovno!",
	"Pozor na kolečka, vole!"
]
@export var is_indestructible: bool = false
@export var speed := 1.6
@export var health := 100

const FX := preload("res://scripts/fx.gd")
var dead := false
var target := Vector3.ZERO
var wait := 0.0
var limit := 0.0
var scared := 0.0
var pivot := Node3D.new() # otocny bod na zemi, kvuli prevraceni
var half_width := 0.3

@onready var speech_label: Label3D = $Label3D
@onready var timer: Timer = $Timer

func _ready() -> void:
	_add_wheelchair()
	speech_label.text = ""
	timer.wait_time = randf_range(4.0, 8.0)
	timer.timeout.connect(_say_random_line)
	timer.start()
	_new_target()

func _add_wheelchair() -> void:
	var path := "res://assets/models/wheelchair/scene.gltf"
	if not ResourceLoader.exists(path):
		return
	$MeshInstance3D.visible = false
	pivot.position.y = -position.y
	add_child(pivot)
	var model := (load(path) as PackedScene).instantiate() as Node3D
	pivot.add_child(model)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = (model.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var k := 1.35 / box.size.y # sedici clovek i s vozikem
	model.scale = Vector3.ONE * k
	model.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * k
	half_width = box.size.x * k * 0.5
	var shape := BoxShape3D.new()
	shape.size = box.size * k
	$CollisionShape3D.shape = shape
	$CollisionShape3D.position.y = -position.y + shape.size.y * 0.5
	speech_label.position.y = -position.y + 1.6

func _new_target() -> void:
	target = Vector3(randf_range(-15.0, 15.0), 0.0, randf_range(-16.0, 4.0))
	limit = 10.0

func _physics_process(delta: float) -> void:
	if dead:
		return
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	velocity.x = 0.0
	velocity.z = 0.0
	scared -= delta
	limit -= delta
	var to := target - global_position
	to.y = 0.0
	if wait > 0.0:
		wait -= delta
	elif to.length() < 0.8 or limit <= 0.0 or is_on_wall():
		wait = randf_range(0.3, 2.0)
		_new_target()
	else:
		# vozik zataci a jede jen dopredu
		var turn := angle_difference(rotation.y, atan2(to.x, to.z))
		rotation.y += clampf(turn, -2.5 * delta, 2.5 * delta)
		var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var v := speed * (2.2 if scared > 0.0 else 1.0) * clampf(cos(turn), 0.15, 1.0)
		velocity.x = fwd.x * v
		velocity.z = fwd.z * v
	move_and_slide()

func _say_random_line() -> void:
	if dead or voice_lines.is_empty():
		return
	speech_label.text = voice_lines.pick_random()
	await get_tree().create_timer(2.5).timeout
	if not dead:
		speech_label.text = ""
		timer.wait_time = randf_range(4.0, 8.0)

func take_shot(damage: int, from: Vector3, to: Vector3) -> void:
	if dead:
		return
	var dir := (to - from).normalized()
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = hit.position if hit and hit.collider == self else global_position
	FX.blood(get_tree().current_scene, point, dir, 16)
	take_hit(damage)

func take_hit(damage: int) -> void:
	if dead:
		return
	if not is_indestructible:
		health -= damage
	if health <= 0:
		_die()
		return
	speech_label.text = "Au! Ty kreténe, míř na jiný!"
	scared = 3.0
	wait = 0.0
	_new_target()

func _die() -> void:
	dead = true
	timer.stop()
	speech_label.text = "Kurva... moje kolečka..."
	collision_layer = 0 # mrtvy neblokuje strely ani hrace
	velocity = Vector3.ZERO
	var fall := create_tween().set_parallel(true)
	fall.tween_property(pivot, "rotation:z", PI * 0.5, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(pivot, "position:y", -position.y + half_width, 0.5)
	await get_tree().create_timer(3.0).timeout
	speech_label.text = ""
