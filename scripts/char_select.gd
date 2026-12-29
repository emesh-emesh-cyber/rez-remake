extends Control

func _on_kluk_pressed() -> void:
	GameState.selected_character = "kluk"
	get_tree().change_scene_to_file("res://scenes/LevelCity.tscn")

func _on_holka_pressed() -> void:
	GameState.selected_character = "holka"
	get_tree().change_scene_to_file("res://scenes/LevelCity.tscn")
