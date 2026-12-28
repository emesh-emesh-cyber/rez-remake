extends CharacterBody3D

@export var max_health: int = 100
@export var move_speed: float = 2.2
@export var attack_range: float = 9.0
@export var attack_damage: int = 8
@export var detection_range: float = 16.0
@export var gravity: float = 18.0
@export var model_tint: Color = Color(1.0, 0.78, 0.72, 1.0)

var health: int
var player: Node3D = null
var character_model: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_library: AnimationLibrary
var loaded_anims: Dictionary = {}
var current_anim: String = ""
var is_dead: bool = false

@onready var health_label: Label3D = $HealthLabel
@onready var attack_timer: Timer = $AttackTimer

const CHARACTER_SCENE := "res://assets/models/characters/player/hrac-kluk.fbx"
const ANIMATIONS := {
	"idle": "res://assets/anims/idle.fbx",
	"run": "res://assets/anims/rifle-run.fbx",
	"death": "res://assets/anims/rifle-run-to-dying.fbx",
}


func _ready() -> void:
	health = max_health
	add_to_group("enemy")
	$MeshInstance3D.visible = false
	_load_character_model()
	_load_animations()
	player = get_tree().get_first_node_in_group("player")
	_update_health_label()
	attack_timer.wait_time = 1.15
	attack_timer.timeout.connect(_attack)
	attack_timer.start()
	_play_animation("idle")


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = 0.0
		else:
			velocity.y -= gravity * delta
		move_and_slide()
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	if distance <= detection_range and distance > 5.5:
		var direction := to_player.normalized()
		velocity.x = lerp(velocity.x, direction.x * move_speed, clamp(6.0 * delta, 0.0, 1.0))
		velocity.z = lerp(velocity.z, direction.z * move_speed, clamp(6.0 * delta, 0.0, 1.0))
	else:
		velocity.x = lerp(velocity.x, 0.0, clamp(8.0 * delta, 0.0, 1.0))
		velocity.z = lerp(velocity.z, 0.0, clamp(8.0 * delta, 0.0, 1.0))

	if to_player.length() > 0.1:
		look_at(global_position + to_player, Vector3.UP)

	move_and_slide()
	_play_animation("run" if Vector2(velocity.x, velocity.z).length() > 0.25 else "idle")


func _attack() -> void:
	if is_dead or not is_instance_valid(player):
		return

	var origin := global_position + Vector3.UP * 0.8
	var destination := player.global_position + Vector3.UP * 0.7
	var distance := origin.distance_to(destination)
	if distance > attack_range:
		return

	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [self]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result and result.collider and result.collider.has_method("take_damage"):
		result.collider.take_damage(attack_damage)


func take_hit(damage: int) -> void:
	if is_dead:
		return
	health = max(0, health - damage)
	_update_health_label()
	if health == 0:
		is_dead = true
		remove_from_group("enemy")
		health_label.hide()
		attack_timer.stop()
		collision_layer = 0
		velocity.x = 0.0
		velocity.z = 0.0
		_play_animation("death")
		if anim_player and loaded_anims.has("death"):
			await get_tree().create_timer(maxf(anim_player.current_animation_length, 0.1)).timeout
			if is_instance_valid(anim_player):
				anim_player.stop(true)
		_lay_down_corpse()


func _lay_down_corpse() -> void:
	if not is_instance_valid(character_model):
		return
	var fall := create_tween()
	fall.set_parallel(true)
	fall.tween_property(character_model, "rotation:x", PI * 0.5, 0.45)
	fall.tween_property(character_model, "position:y", -0.7, 0.45)


func _load_character_model() -> void:
	if not ResourceLoader.exists(CHARACTER_SCENE):
		push_warning("Enemy character model not found: " + CHARACTER_SCENE)
		return
	var packed := load(CHARACTER_SCENE) as PackedScene
	if not packed:
		push_warning("Enemy character model could not be loaded: " + CHARACTER_SCENE)
		return

	character_model = packed.instantiate() as Node3D
	if not character_model:
		push_warning("Enemy character scene has no Node3D root.")
		return
	character_model.name = "CharacterModel"
	character_model.position.y = -0.92
	character_model.rotation.y = PI
	add_child(character_model)
	skeleton = _find_skeleton(character_model)
	if not skeleton:
		push_warning("Enemy character model has no Skeleton3D.")
		return
	_tint_model_textures(character_model)


func _load_animations() -> void:
	if not character_model or not skeleton:
		return

	anim_player = _find_animation_player(character_model)
	if not anim_player:
		anim_player = AnimationPlayer.new()
		anim_player.name = "RuntimeAnimPlayer"
		character_model.add_child(anim_player)

	anim_library = AnimationLibrary.new()
	if anim_player.has_animation_library("level_enemy"):
		anim_player.remove_animation_library("level_enemy")
	anim_player.add_animation_library("level_enemy", anim_library)
	var skeleton_path := character_model.get_path_to(skeleton)
	var target_prefix := _detect_bone_prefix(skeleton)

	for key: String in ANIMATIONS.keys():
		var path: String = ANIMATIONS[key]
		if not ResourceLoader.exists(path):
			push_warning("Enemy animation not found: " + path)
			continue
		var packed := load(path) as PackedScene
		if not packed:
			continue
		var source_scene := packed.instantiate()
		var source_player := _find_animation_player(source_scene)
		var source_skeleton := _find_skeleton(source_scene)
		if source_player and source_skeleton:
			var source_list := source_player.get_animation_list()
			if not source_list.is_empty():
				var source_animation := source_player.get_animation(source_list[0])
				var animation := source_animation.duplicate() as Animation
				_remap_animation(animation, skeleton_path, target_prefix)
				animation.loop_mode = Animation.LOOP_LINEAR if key in ["idle", "run"] else Animation.LOOP_NONE
				anim_library.add_animation(key, animation)
				loaded_anims[key] = "level_enemy/" + key
		source_scene.free()


func _remap_animation(animation: Animation, skeleton_path: NodePath, target_prefix: String) -> void:
	var remove_tracks: Array[int] = []
	for track_index in range(animation.get_track_count()):
		var track_path := animation.track_get_path(track_index)
		var bone_name := track_path.get_concatenated_subnames()
		if animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D and (
			bone_name.is_empty() or "hips" in bone_name.to_lower()
		):
			remove_tracks.append(track_index)
			continue
		if bone_name.is_empty():
			continue
		var separator := bone_name.find("_")
		var mapped_bone: String = target_prefix + bone_name.substr(separator + 1) if separator >= 0 else bone_name
		animation.track_set_path(track_index, NodePath(String(skeleton_path) + ":" + mapped_bone))

	for track_index in range(remove_tracks.size() - 1, -1, -1):
		animation.remove_track(remove_tracks[track_index])


func _play_animation(animation_name: String) -> void:
	if not anim_player or not loaded_anims.has(animation_name):
		return
	if current_anim == animation_name and anim_player.is_playing():
		return
	current_anim = animation_name
	anim_player.play(loaded_anims[animation_name], 0.15)


func _tint_model_textures(model: Node) -> void:
	for mesh_instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material: Material = mesh_instance.get_active_material(surface_index)
			if source_material is StandardMaterial3D:
				var tinted_material := source_material.duplicate() as StandardMaterial3D
				tinted_material.albedo_color *= model_tint
				mesh_instance.set_surface_override_material(surface_index, tinted_material)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _detect_bone_prefix(target_skeleton: Skeleton3D) -> String:
	for bone_index in range(target_skeleton.get_bone_count()):
		var bone_name := target_skeleton.get_bone_name(bone_index)
		var separator := bone_name.find("_")
		if separator >= 0:
			return bone_name.substr(0, separator + 1)
	return ""


func _update_health_label() -> void:
	if health_label:
		health_label.text = "%d / %d" % [health, max_health]
