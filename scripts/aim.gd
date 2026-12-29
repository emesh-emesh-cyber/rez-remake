extends CanvasLayer
# prave tlacitko: mireni z vlastnich oci
var active := false
var t := 0.0
var gun: Node3D
var shade := ColorRect.new()

func _ready() -> void:
	process_physics_priority = 10 # az po hraci
	layer = 0
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float k; void fragment(){ vec2 d=(UV-0.5)*vec2(1.25,1.0); COLOR=vec4(0.0,0.0,0.0,smoothstep(0.28,0.65,length(d))*0.95*k); }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	shade.material = mat
	add_child(shade)
	var dot := ColorRect.new()
	dot.color = Color(1.0, 0.15, 0.1)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -2.0
	dot.offset_top = -2.0
	dot.offset_right = 2.0
	dot.offset_bottom = 2.0
	shade.add_child(dot)
	dot.name = "Dot"

func _physics_process(delta: float) -> void:
	var p := get_parent()
	active = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not p.spectator_enabled_now()
	t = move_toward(t, 1.0 if active else 0.0, delta * 6.0)
	p.spring_arm.spring_length = lerpf(p.cam_distance, 0.0, t)
	p.spring_arm.position.x = lerpf(p.cam_right_offset, 0.0, t)
	var eye: float = 0.15 if p.is_crouching else 0.7
	p.spring_arm.position.y = lerpf(p.spring_arm.position.y, eye, t)
	p.cam.fov = lerpf(75.0, 52.0, t)
	(shade.material as ShaderMaterial).set_shader_parameter("k", t)
	shade.get_node("Dot").visible = t > 0.6
	if not gun and p.pistol_node:
		gun = p.pistol_node.duplicate()
		p.cam.add_child(gun)
		gun.visible = true
		var fit: Transform3D = p.cam.global_transform.affine_inverse() * p.pistol_node.global_transform
		var s := fit.basis.get_scale().x
		# hlaven dopredu (-Z kamery): nejdelsi osa modelu
		var box := AABB()
		var first := true
		for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			m.visible = true
			var part: AABB = (gun.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			box = part if first else box.merge(part)
			first = false
		var axis := box.get_longest_axis_index()
		var b := Basis()
		if axis == 0:
			b = Basis(Vector3.UP, PI * 0.5)
		elif axis == 1:
			b = Basis(Vector3.RIGHT, -PI * 0.5)
		gun.basis = (Basis(Vector3.UP, PI) * b).scaled(Vector3.ONE * s)
		gun.position = Vector3(0.0, -0.17, -0.42) - gun.basis * box.get_center()
	if gun:
		gun.visible = t > 0.6
	if p.char_model:
		p.char_model.visible = t <= 0.6
