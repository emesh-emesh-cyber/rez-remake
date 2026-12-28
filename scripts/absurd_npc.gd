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
	speech_label.text = ""
	timer.wait_time = randf_range(4.0, 8.0)
	timer.timeout.connect(_say_random_line)
	timer.start()

func _say_random_line() -> void:
	if voice_lines.is_empty():
		return
	speech_label.text = voice_lines.pick_random()
	await get_tree().create_timer(2.5).timeout
	speech_label.text = ""
	timer.wait_time = randf_range(4.0, 8.0)

func take_hit(_damage: int) -> void:
	speech_label.text = "Au! Ty kreténe, míř na jiný!"
