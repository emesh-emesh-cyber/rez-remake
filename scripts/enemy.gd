extends CharacterBody3D

@export var max_health: int = 100
@export var move_speed: float = 2.2
@export var attack_range: float = 9.0
@export var attack_damage: int = 8
@export var detection_range: float = 16.0
@export var gravity: float = 18.0
@export var model_tint: Color = Color.WHITE

var health: int
var player: Node3D = null
var character_model: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_library: AnimationLibrary
var loaded_anims: Dictionary = {}
var current_anim: String = ""
var is_dead: bool = false
var alerted := false
var home := Vector3.INF
var stroll := Vector3.ZERO
var pause := 1.0
var fire_time := 0.0
var shot_audio: AudioStreamPlayer3D
var alert_audio: AudioStreamPlayer3D
var footstep_audio: AudioStreamPlayer3D
var has_seen_player := false
var _walking_stream: AudioStreamMP3
var _running_stream: AudioStreamMP3
const FX := preload("res://scripts/fx.gd")
const HUMANOID := preload("res://scripts/humanoid.gd")
const PISTOL_SHOT := preload("res://assets/audio/pistol-shot.mp3")
const WALKING_SOUND := preload("res://assets/audio/walking.mp3")
const RUNNING_SOUND := preload("res://assets/audio/running.mp3")
const ENEMY_HEY_SOUND := preload("res://assets/audio/enemy-hey.mp3")
# zona: [kosti za sebou], polomer, nasobic poskozeni
const ZONES := {
	"HLAVA": [["Head", "HeadTop_End"], 0.13, 4.0],
	"TRUP": [["Hips", "Spine2"], 0.19, 1.0],
	"LEVA RUKA": [["LeftArm", "LeftForeArm", "LeftHand"], 0.08, 0.5],
	"PRAVA RUKA": [["RightArm", "RightForeArm", "RightHand"], 0.08, 0.5],
	"LEVA NOHA": [["LeftUpLeg", "LeftLeg", "LeftFoot"], 0.11, 0.6],
	"PRAVA NOHA": [["RightUpLeg", "RightLeg", "RightFoot"], 0.11, 0.6],
}

@onready var health_label: Label3D = $HealthLabel
@onready var attack_timer: Timer = $AttackTimer

const CHARACTER_SCENE := "res://assets/models/characters/player/hrac-kluk.fbx"
const ANIMATIONS := {
	"idle": "res://assets/anims/pack/e_idle.fbx",
	"run": "res://assets/anims/pack/e_run.fbx",
	"death": "res://assets/anims/pack/e_death.fbx",
	"fire": "res://assets/anims/pack/e_fire.fbx",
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
	shot_audio = AudioStreamPlayer3D.new()
	shot_audio.stream = PISTOL_SHOT
	shot_audio.position.y = 0.5
	add_child(shot_audio)
	alert_audio = AudioStreamPlayer3D.new()
	alert_audio.name = "AlertVoice"
	alert_audio.stream = ENEMY_HEY_SOUND
	alert_audio.position.y = 1.1
	alert_audio.unit_size = 10.0
	alert_audio.max_distance = 28.0
	alert_audio.volume_db = -5.0
	add_child(alert_audio)
	_walking_stream = WALKING_SOUND.duplicate() as AudioStreamMP3
	_walking_stream.loop = true
	_running_stream = RUNNING_SOUND.duplicate() as AudioStreamMP3
	_running_stream.loop = true
	footstep_audio = AudioStreamPlayer3D.new()
	footstep_audio.name = "Footsteps"
	footstep_audio.unit_size = 7.0
	footstep_audio.max_distance = 17.0
	footstep_audio.volume_db = -10.0
	add_child(footstep_audio)
	_attach_shotgun()
	GameState.gunshot.connect(_on_gunshot)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = 0.0
		else:
			velocity.y -= gravity * delta
		move_and_slide()
		footstep_audio.stop()
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	if not has_seen_player and _can_see_player(distance):
		has_seen_player = true
		alert_audio.play()
	if not alerted:
		alerted = has_seen_player or _can_hear_player(distance)
		_wander(delta)
		return

	if distance > 5.5:
		var direction := to_player.normalized()
		velocity.x = lerp(velocity.x, direction.x * move_speed, clamp(6.0 * delta, 0.0, 1.0))
		velocity.z = lerp(velocity.z, direction.z * move_speed, clamp(6.0 * delta, 0.0, 1.0))
	else:
		velocity.x = lerp(velocity.x, 0.0, clamp(8.0 * delta, 0.0, 1.0))
		velocity.z = lerp(velocity.z, 0.0, clamp(8.0 * delta, 0.0, 1.0))

	if to_player.length() > 0.1:
		look_at(global_position + to_player, Vector3.UP)

	move_and_slide()
	_update_footsteps()
	fire_time -= delta
	if fire_time <= 0.0:
		_play_animation("run" if Vector2(velocity.x, velocity.z).length() > 0.25 else "idle")


func _attack() -> void:
	if is_dead or not alerted or not is_instance_valid(player):
		return

	var origin := global_position + Vector3.UP * 0.4
	var destination: Vector3 = player.get_node("CollisionShape3D").global_position
	var distance := origin.distance_to(destination)
	if distance > attack_range:
		return

	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [self]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not (result and result.collider == player):
		return # nevidi na hrace, nestrili do zdi
	shot_audio.play()
	fire_time = 0.5
	current_anim = ""
	_play_animation("fire")
	GameState.gunshot.emit(origin)
	# brokovnice: zblizka boli hodne, na dalku malo
	player.take_damage(roundi(lerpf(24.0, 3.0, clampf((distance - 3.0) / 11.0, 0.0, 1.0))))


func take_shot(damage: int, from: Vector3, to: Vector3) -> void:
	if is_dead:
		return
	if not skeleton:
		take_hit(damage)
		return
	var best := ""
	var best_gap := 0.0
	var point := Vector3.ZERO
	for zone: String in ZONES:
		var bones: Array = ZONES[zone][0]
		for i in range(bones.size() - 1):
			var a := _bone_pos(bones[i])
			var b := _bone_pos(bones[i + 1])
			var near := Geometry3D.get_closest_points_between_segments(from, to, a, b)
			var gap: float = near[0].distance_to(near[1]) - ZONES[zone][1]
			if gap < best_gap:
				best = zone
				best_gap = gap
				point = near[0]
	if best == "":
		return # kulka proletela vedle tela
	var mult: float = ZONES[best][2]
	FX.blood(get_tree().current_scene, point, (to - from).normalized(), 40 if best == "HLAVA" else 16)
	if "NOHA" in best:
		move_speed = maxf(move_speed * 0.7, 0.6)
	take_hit(int(damage * mult))
	health_label.text += "  " + best


func _wander(delta: float) -> void:
	# pomalu se toula kolem sveho mista
	if home == Vector3.INF:
		home = global_position
		stroll = home
	var to := stroll - global_position
	to.y = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	if to.length() > 0.4 and not is_on_wall():
		velocity.x = to.normalized().x * 0.8
		velocity.z = to.normalized().z * 0.8
		look_at(global_position + to, Vector3.UP)
	else:
		pause -= delta
		if pause <= 0.0:
			pause = randf_range(2.0, 5.0)
			stroll = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	move_and_slide()
	_update_footsteps()
	_play_animation("run" if Vector2(velocity.x, velocity.z).length() > 0.1 else "idle")


func _can_hear_player(distance: float) -> bool:
	var v: float = player.velocity.length()
	var hear := 2.5 if player.is_crouching else (11.0 if v > 4.0 else (6.0 if v > 0.5 else 2.0))
	return distance < hear


func _can_see_player(distance: float) -> bool:
	var eye := global_position + Vector3.UP * 0.7
	var aim_at: Vector3 = player.get_node("CollisionShape3D").global_position
	if eye.distance_to(aim_at) > 24.0 or (-global_basis.z).angle_to(aim_at - eye) > deg_to_rad(55.0):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, aim_at)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit and hit.collider == player


func _update_footsteps() -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal_speed < 0.2:
		footstep_audio.stop()
		return
	var sample := _running_stream if horizontal_speed > 1.2 else _walking_stream
	if footstep_audio.stream != sample:
		footstep_audio.stop()
		footstep_audio.stream = sample
	if not footstep_audio.playing:
		footstep_audio.play()


func _on_gunshot(origin: Vector3) -> void:
	if not is_dead and global_position.distance_to(origin) < 30.0:
		alerted = true


func _attach_shotgun() -> void:
	var path := "res://assets/models/weapons/shotgun/scene.gltf"
	if not skeleton or not ResourceLoader.exists(path):
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "mixamorig_RightHand"
	skeleton.add_child(hand)
	var gun := (load(path) as PackedScene).instantiate() as Node3D
	hand.add_child(gun)
	var src := preload("res://scripts/player_tps.gd").new() # stejne usazeni jako mel hrac
	gun.scale = src.shotgun_scale
	gun.position = src.shotgun_offset
	gun.rotation_degrees = src.shotgun_rotation_deg
	gun.rotate_object_local(Vector3.RIGHT, deg_to_rad(src.shotgun_barrel_pitch_deg))
	if src.shotgun_roll_180:
		gun.rotate_object_local(Vector3.FORWARD, PI)
	src.free()
	for flash: Node3D in gun.find_children("Clar*", "", true, false):
		flash.visible = false


func _bone_pos(bone: String) -> Vector3:
	var i := skeleton.find_bone("mixamorig_" + bone)
	if i < 0:
		return global_position
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin


func take_hit(damage: int) -> void:
	if is_dead:
		return
	alerted = true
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
	HUMANOID.shave_head(character_model, skeleton)
	_apply_skinhead_appearance(character_model)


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
				_remap_animation(animation, skeleton_path, target_prefix, source_skeleton)
				animation.loop_mode = Animation.LOOP_LINEAR if key in ["idle", "run"] else Animation.LOOP_NONE
				anim_library.add_animation(key, animation)
				loaded_anims[key] = "level_enemy/" + key
		source_scene.free()


func _remap_animation(animation: Animation, skeleton_path: NodePath, target_prefix: String, source_skeleton: Skeleton3D) -> void:
	var remove_tracks: Array[int] = []
	for track_index in range(animation.get_track_count()):
		var track_path := animation.track_get_path(track_index)
		var bone_name := track_path.get_concatenated_subnames()
		if animation.track_get_type(track_index) == Animation.TYPE_POSITION_3D and (
			bone_name.is_empty() or "hips" in bone_name.to_lower()
		):
			# zachovat jen vysku boku, jinak telo pada ve vzduchu
			var src := source_skeleton.find_bone(bone_name)
			var dst := skeleton.find_bone(target_prefix + "Hips")
			if src < 0 or dst < 0:
				remove_tracks.append(track_index)
				continue
			var rest := skeleton.get_bone_rest(dst).origin
			var ratio := rest.y / source_skeleton.get_bone_rest(src).origin.y
			for k in range(animation.track_get_key_count(track_index)):
				var v: Vector3 = animation.track_get_key_value(track_index, k)
				animation.track_set_key_value(track_index, k, Vector3(rest.x, v.y * ratio, rest.z))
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

func _apply_skinhead_appearance(model: Node) -> void:
	for mesh_instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part_name := mesh_instance.name.to_lower()
		if "hair" in part_name:
			mesh_instance.visible = false
			continue

		var outfit_tint: Color
		if "suit" in part_name:
			outfit_tint = Color(0.11, 0.12, 0.14)
		elif "shirt" in part_name:
			outfit_tint = Color(0.2, 0.21, 0.22)
		elif "pants" in part_name:
			outfit_tint = Color(0.28, 0.4, 0.64)
		elif "belt" in part_name:
			outfit_tint = Color(0.07, 0.06, 0.05)
		elif "shoes" in part_name:
			outfit_tint = Color(0.055, 0.055, 0.06)
			mesh_instance.scale *= Vector3(1.15, 2.1, 1.3)
		else:
			continue

		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index)
			if source_material is StandardMaterial3D:
				var outfit_material := source_material.duplicate() as StandardMaterial3D
				outfit_material.albedo_color *= outfit_tint
				outfit_material.roughness = 0.72
				mesh_instance.set_surface_override_material(surface_index, outfit_material)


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
