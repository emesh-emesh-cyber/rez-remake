extends CharacterBody3D
# pes nahodne pobiha po mape

const FX := preload("res://scripts/fx.gd")
const MODEL := "res://assets/models/dog/scene.gltf"
const BARK_SOUND := preload("res://assets/audio/dog-bark.mp3")
@export var speed := 3.0
@export var height := 0.28 # vyska psa v metrech
@export var yaw_fix_deg := 0.0 # kdyz beha bokem nebo pozpatku: 90, -90, 180
var target := Vector3.ZERO
var home := Vector3.ZERO
var wait := 0.0
var limit := 0.0
var model: Node3D
var base_y := 0.0
var health := 60
var dead := false
var scared := 0.0
var bark_in := 4.0
var half_width := 0.08
var pivot := Node3D.new()
var voice := AudioStreamPlayer3D.new()
var bark_sound: AudioStream
var yelp_sound: AudioStreamWAV
var wander_points: Array[Vector3] = []

func _ready() -> void:
	collision_layer = 4 # jde trefit, ale hraci neprekazi
	var shape := CollisionShape3D.new()
	var legs := BoxShape3D.new()
	legs.size = Vector3(0.32, 0.14, 0.42)
	shape.shape = legs
	shape.position.y = 0.07
	add_child(shape)
	model = (load(MODEL) as PackedScene).instantiate()
	add_child(pivot)
	pivot.add_child(model)
	bark_sound = BARK_SOUND
	yelp_sound = _voice_sound(950.0, 600.0, 0.22, 1)
	voice.position.y = 0.2
	voice.unit_size = 8.0
	voice.max_distance = 30.0
	add_child(voice)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = (model.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if not first:
		var k := height / box.size.y
		model.scale *= k
		base_y = -box.position.y * k
		half_width = box.size.x * k * 0.5
	model.position.y = base_y
	model.rotation.y = deg_to_rad(yaw_fix_deg)
	for a: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		var names := a.get_animation_list()
		if not names.is_empty():
			a.get_animation(names[0]).loop_mode = Animation.LOOP_LINEAR
			a.play(names[0])
	var points := get_parent().get_node_or_null("DogWanderPoints")
	if points:
		for marker in points.get_children():
			if marker is Marker3D:
				wander_points.append(marker.global_position)
	home = global_position
	_new_target()
	GameState.gunshot.connect(_on_gunshot)

func _on_gunshot(origin: Vector3) -> void:
	if not dead and global_position.distance_to(origin) < 8.0:
		var away := global_position - origin
		away.y = 0.0
		target = global_position + away.normalized() * 7.0
		scared = 2.5
		limit = 2.5
		wait = 0.0

func _new_target() -> void:
	if wander_points.is_empty():
		target = home + Vector3(randf_range(-10.0, 10.0), 0.0, randf_range(-10.0, 10.0))
		limit = 8.0
	else:
		target = wander_points.pick_random()
		var distance := Vector2(target.x - global_position.x, target.z - global_position.z).length()
		limit = maxf(8.0, distance / maxf(speed, 0.1) + 2.0)

# stekot vyrobeny kodem: klesajici ton s trochou sumu
func _voice_sound(from: float, to: float, length: float, times: int) -> AudioStreamWAV:
	var rate := 22050
	var one := int(rate * length)
	var step := one + int(rate * 0.09)
	var data := PackedByteArray()
	data.resize(step * times * 2)
	for n in range(times):
		var phase := 0.0
		for i in range(one):
			var t := float(i) / one
			phase += TAU * lerpf(from, to, t) / rate
			var v := (sin(phase) + 0.5 * sin(phase * 2.0) + randf_range(-0.35, 0.35)) * sin(PI * t)
			data.encode_s16((n * step + i) * 2, int(clampf(v * 0.6, -1.0, 1.0) * 26000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _say(sound: AudioStream) -> void:
	voice.stream = sound
	voice.pitch_scale = randf_range(0.9, 1.15)
	voice.play()

func take_shot(damage: int, from: Vector3, to: Vector3) -> void:
	if dead:
		return
	health -= damage
	print("PES ZASAH, zivoty=", health)
	var dir := (to - from).normalized()
	FX.blood(get_tree().current_scene, global_position + Vector3.UP * 0.18, dir, 14)
	_say(yelp_sound)
	if health <= 0:
		_die()
		return
	# uteče kousek pryc od strelce
	var away := global_position - from
	away.y = 0.0
	target = global_position + away.normalized() * 7.0
	scared = 2.5
	limit = 2.5
	wait = 0.0

func _die() -> void:
	dead = true
	collision_layer = 0
	velocity = Vector3.ZERO
	for a: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		a.pause()
	var fall := create_tween().set_parallel(true)
	fall.tween_property(pivot, "rotation:z", PI * 0.5, 0.3)
	fall.tween_property(pivot, "position:y", half_width, 0.3)

func _physics_process(delta: float) -> void:
	if dead:
		return
	scared -= delta
	bark_in -= delta
	if bark_in <= 0.0 and not voice.playing:
		bark_in = randf_range(5.0, 12.0) + bark_sound.get_length()
		_say(bark_sound)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	var to := target - global_position
	to.y = 0.0
	limit -= delta
	if wait > 0.0:
		wait -= delta
		velocity.x = 0.0
		velocity.z = 0.0
	elif to.length() < 0.5 or limit <= 0.0 or is_on_wall():
		wait = randf_range(0.0, 1.5)
		_new_target()
	else:
		var dir := to.normalized()
		velocity.x = dir.x * speed * (2.0 if scared > 0.0 else 1.0)
		velocity.z = dir.z * speed * (2.0 if scared > 0.0 else 1.0)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 10.0 * delta)
	move_and_slide()
	# poskakovani pri behu, kdyby model nemel animaci
	var run := Vector2(velocity.x, velocity.z).length() > 0.1
	model.position.y = base_y + (absf(sin(Time.get_ticks_msec() * 0.012)) * 0.07 if run else 0.0)
