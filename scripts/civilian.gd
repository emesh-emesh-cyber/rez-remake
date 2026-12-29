extends CharacterBody3D

@export var presentation: String = "man"
@export var outfit_color: Color = Color(0.2, 0.36, 0.52, 1.0)
@export var hearing_radius: float = 8.0
@export var flee_speed: float = 4.2
@export var roam_radius: float = 8.0
@export var sitting_animation: String = ""
@export var ambient_voice: bool = false

var _origin := Vector3.ZERO
var _target := Vector3.ZERO
var _panic_time := 0.0
var health := 50
var dead := false
var _idle_time := 0.0
var _visuals: Node3D
var _anim: AnimationPlayer
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _footstep_audio: AudioStreamPlayer3D
var _voice_audio: AudioStreamPlayer3D
var _scream_audio: AudioStreamPlayer3D
var _speech_delay := 0.0
var _walking_stream: AudioStreamMP3
var _running_stream: AudioStreamMP3
const WALKING_SOUND := preload("res://assets/audio/walking.mp3")
const RUNNING_SOUND := preload("res://assets/audio/running.mp3")
const MALE_TALKING_SOUND := preload("res://assets/audio/people-talking.mp3")
const FEMALE_TALKING_SOUND := preload("res://assets/audio/female-babble.mp3")
const MALE_SCREAM_SOUND := preload("res://assets/audio/male-scream.mp3")
const FEMALE_SCREAM_SOUND := preload("res://assets/audio/female-scream.mp3")


func _ready() -> void:
	add_to_group("civilian")
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.3
	_origin = global_position
	_build_visuals()
	_pick_idle_target()
	_walking_stream = WALKING_SOUND.duplicate() as AudioStreamMP3
	_walking_stream.loop = true
	_running_stream = RUNNING_SOUND.duplicate() as AudioStreamMP3
	_running_stream.loop = true
	_footstep_audio = AudioStreamPlayer3D.new()
	_footstep_audio.name = "Footsteps"
	_footstep_audio.unit_size = 7.0
	_footstep_audio.max_distance = 16.0
	_footstep_audio.volume_db = -11.0
	add_child(_footstep_audio)
	_scream_audio = AudioStreamPlayer3D.new()
	_scream_audio.name = "Scream"
	_scream_audio.stream = FEMALE_SCREAM_SOUND if presentation == "woman" else MALE_SCREAM_SOUND
	_scream_audio.unit_size = 9.0
	_scream_audio.max_distance = 24.0
	_scream_audio.volume_db = -5.0
	add_child(_scream_audio)
	if ambient_voice:
		_voice_audio = AudioStreamPlayer3D.new()
		_voice_audio.name = "AmbientVoice"
		_voice_audio.stream = FEMALE_TALKING_SOUND if presentation == "woman" else MALE_TALKING_SOUND
		_voice_audio.unit_size = 7.0
		_voice_audio.max_distance = 17.0
		_voice_audio.volume_db = -12.0
		add_child(_voice_audio)
		_speech_delay = randf_range(8.0, 22.0)
	GameState.gunshot.connect(_on_gunshot)


func _build_visuals() -> void:
	var female := presentation == "woman"
	var g := "f" if female else "m"
	var anims := {"idle": g + "_idle", "walk": g + "_walk", "run": g + "_run"}
	if not sitting_animation.is_empty():
		anims["sit"] = sitting_animation
	if presentation == "dancer":
		anims = {"idle": "dance", "walk": "dance", "run": "m_run"}
		if not sitting_animation.is_empty():
			anims["sit"] = sitting_animation
	_anim = preload("res://scripts/humanoid.gd").build(self, female, outfit_color.lightened(0.5), anims)
	_visuals = _anim.get_parent() if _anim.get_parent().name == "Visuals" else get_node("Visuals")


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


func take_shot(damage: int, from: Vector3, to: Vector3) -> void:
	if dead:
		return
	preload("res://scripts/fx.gd").blood(get_tree().current_scene, global_position + Vector3.UP, (to - from).normalized(), 16)
	health -= damage
	if not _scream_audio.playing:
		_scream_audio.play()
	_on_gunshot(global_position + (from - global_position).limit_length(2.0))
	if health <= 0:
		dead = true
		collision_layer = 0
		_anim.pause()
		create_tween().tween_property(_visuals, "rotation:x", -PI * 0.5, 0.4)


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
	if dead:
		return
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
	elif sitting_animation.is_empty():
		if _idle_time > 0.0:
			_idle_time -= delta
			direction = _target - global_position
			direction.y = 0.0
			moving = direction.length() > 1.2
		else:
			_pick_idle_target()

	if presentation == "dancer" and _panic_time <= 0.0:
		moving = false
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
	_update_footsteps()
	_update_ambient_voice(delta)
	var clip := "idle"
	if not sitting_animation.is_empty() and _panic_time <= 0.0:
		clip = "sit"
	elif moving:
		clip = "run" if _panic_time > 0.0 else "walk"
	if _anim.current_animation != "h/" + clip:
		_anim.play("h/" + clip, 0.2)


func _update_footsteps() -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal_speed < 0.35:
		_footstep_audio.stop()
		return
	var sample := _running_stream if _panic_time > 0.0 else _walking_stream
	if _footstep_audio.stream != sample:
		_footstep_audio.stop()
		_footstep_audio.stream = sample
	if not _footstep_audio.playing:
		_footstep_audio.play()


func _update_ambient_voice(delta: float) -> void:
	if not ambient_voice or _voice_audio == null:
		return
	if _voice_audio.playing:
		return
	_speech_delay -= delta
	if _speech_delay <= 0.0:
		_voice_audio.play()
		_speech_delay = randf_range(35.0, 60.0)
