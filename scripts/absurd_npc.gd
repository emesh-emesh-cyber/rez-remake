extends CharacterBody3D

@export var npc_name: String = "Pankáč na vozíku"
@export var voice_lines: Array[String] = [
	"Na co čumíš, nalej!",
	"Dneska to hraje na hovno!",
	"Pozor na kolečka, vole!"
]
@export var is_indestructible: bool = true

@onready var speech_label: Label3D = $Label3D
@onready var timer: Timer = $Timer

func _ready() -> void:
	_add_wheelchair()
	speech_label.text = ""
	timer.wait_time = randf_range(4.0, 8.0)
	timer.timeout.connect(_say_random_line)
	timer.start()

func _add_wheelchair() -> void:
	var path := "res://assets/models/wheelchair/scene.gltf"
	if not ResourceLoader.exists(path):
		return
	$MeshInstance3D.visible = false
	var model := (load(path) as PackedScene).instantiate() as Node3D
	add_child(model)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = (model.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var k := 1.35 / box.size.y # sedici clovek i s vozikem
	model.scale = Vector3.ONE * k
	model.position = Vector3(-box.get_center().x * k, -position.y - box.position.y * k, -box.get_center().z * k)
	var shape := BoxShape3D.new()
	shape.size = box.size * k
	$CollisionShape3D.shape = shape
	$CollisionShape3D.position.y = -position.y + shape.size.y * 0.5
	speech_label.position.y = -position.y + 1.6

func _say_random_line() -> void:
	if voice_lines.is_empty():
		return
	speech_label.text = voice_lines.pick_random()
	await get_tree().create_timer(2.5).timeout
	speech_label.text = ""
	timer.wait_time = randf_range(4.0, 8.0)

func take_hit(_damage: int) -> void:
	speech_label.text = "Au! Ty kreténe, míř na jiný!"
