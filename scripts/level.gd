extends Node3D

@onready var objective_label: Label = $HUD/Objective
@onready var player_status_label: Label = $HUD/PlayerStatus


func _ready() -> void:
	if ResourceLoader.exists("res://assets/models/dog/scene.gltf"):
		var dog: CharacterBody3D = preload("res://scripts/dog.gd").new()
		dog.position = Vector3(2, 0.1, 3)
		add_child(dog)
	_update_hud()


func _process(_delta: float) -> void:
	_update_hud()


func _update_hud() -> void:
	if not objective_label or not player_status_label:
		return

	var enemies := get_tree().get_nodes_in_group("enemy")
	var remaining := 0
	for enemy in enemies:
		if is_instance_valid(enemy):
			remaining += 1

	if remaining == 0:
		objective_label.text = "LEVEL 1 SPLNEN - oblast je cista"
		objective_label.modulate = Color(0.35, 1.0, 0.55)
	else:
		objective_label.text = "LEVEL 1 - zbývá nepřátel: %d" % remaining
		objective_label.modulate = Color(1.0, 0.95, 0.55)

	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("get_health"):
		player_status_label.text = "ŽIVOTY: %d / %d" % [player.get_health(), player.max_health]
