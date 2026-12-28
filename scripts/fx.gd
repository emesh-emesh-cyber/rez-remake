extends RefCounted

# zvuk vystrelu vyrobeny kodem, neni potreba zadny soubor
static func shot_sound(length: float, decay: float, thump: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * length) * 2)
	var low := 0.0
	for i in range(int(rate * length)):
		var t := float(i) / rate
		low = lerpf(low, randf_range(-1.0, 1.0), 0.45)
		var v := low * exp(-t * decay) + sin(TAU * thump * t) * exp(-t * decay * 0.6) * 0.6
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 28000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

static func blood(parent: Node, pos: Vector3, dir: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.02
	drop.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.0, 0.0)
	drop.material = mat
	p.mesh = drop
	p.amount = amount
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = dir
	p.spread = 35.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9.8, 0)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(1.2).timeout.connect(p.queue_free)
