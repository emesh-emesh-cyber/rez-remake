extends CharacterBody3D

@export var speed: float = 6.5
@export var crouch_speed: float = 3.0
@export var jump_velocity: float = 6.2
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.003
@export var accel_ground: float = 14.0
@export var decel_ground: float = 18.0
@export var accel_air: float = 4.5

@export var male_y_offset: float = -0.92
@export var male_crouch_y_offset: float = -0.58
@export var female_y_offset: float = -0.92
@export var female_crouch_y_offset: float = -0.58
@export var use_crouch_anims: bool = false
@export var strip_hips_position_tracks: bool = true
@export var anim_blend_time: float = 0.16

@export var pistol_scale: Vector3 = Vector3(0.18, 0.18, 0.18)
@export var shotgun_scale: Vector3 = Vector3(0.22, 0.22, 0.22)
@export var weapon_rotation_deg: Vector3 = Vector3(0, 90, 0)

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var cam: Camera3D = $SpringArm3D/Camera3D
@onready var ray: RayCast3D = $SpringArm3D/Camera3D/RayCast3D
@onready var visuals: Node3D = $Visuals
@onready var gun_mesh: MeshInstance3D = $Visuals/GunMesh

var is_crouching: bool = false
var is_in_cover: bool = false
var cover_normal: Vector3 = Vector3.ZERO
var cover_point: Vector3 = Vector3.ZERO
var current_weapon: int = 1
var fire_cooldown: float = 0.0
var shoot_anim_timer: float = 0.0
var grounded_grace_timer: float = 0.0

var char_model: Node = null
var skeleton: Skeleton3D = null
var hand_attach: BoneAttachment3D = null
var pistol_node: Node3D = null
var shotgun_node: Node3D = null
var muzzle_marker: Marker3D = null

var anim_player: AnimationPlayer = null
var anim_library: AnimationLibrary = null
var loaded_anims: Dictionary = {}
var current_anim_key: String = ""

const PISTOL_SCENE_PATH := "res://assets/models/glock_19_gen_6/scene.gltf"
const SHOTGUN_SCENE_PATH := "res://assets/models/shotgun_with_animation/scene.gltf"

const ANIM_FILES := {
	"idle": "res://assets/anims/idle.fbx",
	"pistol_idle": "res://assets/anims/pistol-idle.fbx",
	"pistol_walk": "res://assets/anims/pistol-walk.fbx",
	"pistol_run": "res://assets/anims/pistol-run.fbx",
	"pistol_strafe": "res://assets/anims/pistol-strafe-both.fbx",
	"pistol_jump": "res://assets/anims/pistol-jump-at-place.fbx",
	"pistol_run_jump": "res://assets/anims/pistol-running-jump.fbx",
	"shoot_pistol": "res://assets/anims/pistol-shooting.fbx",
	"run": "res://assets/anims/rifle-run.fbx",
	"jog": "res://assets/anims/jog-forward.fbx",
	"run_back": "res://assets/anims/backwards-rifle-run.fbx",
	"rifle_start_run": "res://assets/anims/rifle-start-run.fbx",
	"rifle_stop_run": "res://assets/anims/rifle-run-to-stop.fbx",
	"rifle_strafe_left": "res://assets/anims/rifle-strafe-left.fbx",
	"rifle_strafe_right": "res://assets/anims/rifle-strafe-right.fbx",
	"jump": "res://assets/anims/rifle-jump.fbx",
	"crouch_idle": "res://assets/anims/rifle-crouch-idle.fbx",
	"crouch_walk": "res://assets/anims/rifle-crouch-walk.fbx",
	"crouch_strafe_left": "res://assets/anims/rifle-crouch-strafe-left.fbx",
	"crouch_strafe_right": "res://assets/anims/rifle-crouch-strafe-right.fbx",
	"shoot_rifle": "res://assets/anims/rifle-firing.fbx",
	"death": "res://assets/anims/rifle-run-to-dying.fbx",
}

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_snap_length = 0.35
	visuals.scale = Vector3.ONE
	_load_character_model()
	_load_external_animations()
	_attach_weapons_to_hand()
	_update_weapon_visual()

func _is_female() -> bool:
	return GameState.selected_character == "holka"

func _stand_y_offset() -> float:
	return female_y_offset if _is_female() else male_y_offset

func _crouch_y_offset() -> float:
	return female_crouch_y_offset if _is_female() else male_crouch_y_offset

func _load_character_model() -> void:
	var model_path := "res://assets/models/hrac-holka.fbx" if _is_female() else "res://assets/models/hrac-kluk.fbx"
	if not ResourceLoader.exists(model_path):
		print("CHYBA: Model nenalezen: ", model_path)
		return
	var scene := load(model_path) as PackedScene
	if not scene:
		return
	var inst := scene.instantiate()
	inst.name = "CharModel"
	inst.position = Vector3(0, _stand_y_offset(), 0)
	inst.rotation_degrees = Vector3(0, 180, 0)
	inst.scale = Vector3.ONE
	visuals.add_child(inst)
	char_model = inst
	skeleton = _find_skeleton(inst)

	if visuals.has_node("Body"): visuals.get_node("Body").visible = false
	if visuals.has_node("Mohawk"): visuals.get_node("Mohawk").visible = false

	anim_player = _find_animation_player(inst)
	if not anim_player:
		anim_player = AnimationPlayer.new()
		anim_player.name = "RuntimeAnimPlayer"
		inst.add_child(anim_player)

	anim_library = AnimationLibrary.new()
	var lib_name := "mixamo"
	if not anim_player.has_animation_library(lib_name):
		anim_player.add_animation_library(lib_name, anim_library)

	if skeleton:
		var hand_bones: Array[String] = []
		for i in range(skeleton.get_bone_count()):
			var b := skeleton.get_bone_name(i)
			if "hand" in b.to_lower():
				hand_bones.append(b)
		print("MODEL=", GameState.selected_character, " BONES=", skeleton.get_bone_count(), " HANDS=", hand_bones)

func _attach_weapons_to_hand() -> void:
	if not skeleton:
		print("VAROVANI: Skeleton3D nenalezen, zbrane nepripojeny.")
		return

	var bone_name := _find_right_hand_bone(skeleton)
	if bone_name == "":
		print("VAROVANI: Kost prave ruky nenalezena.")
		return

	hand_attach = BoneAttachment3D.new()
	hand_attach.name = "RightHandAttachment"
	hand_attach.bone_name = bone_name
	skeleton.add_child(hand_attach)

	muzzle_marker = Marker3D.new()
	muzzle_marker.name = "Muzzle"
	muzzle_marker.position = Vector3(0, 0, -0.45)
	hand_attach.add_child(muzzle_marker)

	if ResourceLoader.exists(PISTOL_SCENE_PATH):
		pistol_node = _instantiate_weapon(PISTOL_SCENE_PATH, "PistolModel", pistol_scale)
		if pistol_node:
			hand_attach.add_child(pistol_node)
			print("Pripojena pistole: ", PISTOL_SCENE_PATH)
	else:
		print("VAROVANI: Pistole nenalezena: ", PISTOL_SCENE_PATH)

	if ResourceLoader.exists(SHOTGUN_SCENE_PATH):
		shotgun_node = _instantiate_weapon(SHOTGUN_SCENE_PATH, "ShotgunModel", shotgun_scale)
		if shotgun_node:
			hand_attach.add_child(shotgun_node)
			print("Pripojena brokovnice: ", SHOTGUN_SCENE_PATH)
	else:
		print("VAROVANI: Brokovnice nenalezena: ", SHOTGUN_SCENE_PATH)

func _instantiate_weapon(path: String, node_name: String, sc: Vector3) -> Node3D:
	var packed := load(path) as PackedScene
	if not packed:
		return null
	var inst := packed.instantiate()
	if inst is Node3D:
		var n := inst as Node3D
		n.name = node_name
		n.scale = sc
		n.rotation_degrees = weapon_rotation_deg
		return n
	return null

func _find_right_hand_bone(skel: Skeleton3D) -> String:
	var preferred := [
		"mixamorig:RightHand", "mixamorig1:RightHand", "mixamorig2:RightHand",
		"RightHand", "hand.R", "Hand_R", "R_Hand"
	]
	for p in preferred:
		if skel.find_bone(p) != -1:
			return p
	for i in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(i)
		var low := bname.to_lower()
		if ("right" in low or low.ends_with("_r") or low.ends_with(".r")) and "hand" in low:
			return bname
	return ""

func _load_external_animations() -> void:
	if not anim_player or not anim_library:
		return
	var skel_path := NodePath("")
	if skeleton and char_model:
		skel_path = char_model.get_path_to(skeleton)

	for key in ANIM_FILES.keys():
		var path: String = ANIM_FILES[key]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if not packed:
			continue
		var temp := packed.instantiate()
		var src_player := _find_animation_player(temp)
		if src_player:
			var list := src_player.get_animation_list()
			if list.size() > 0:
				var src_anim := src_player.get_animation(list[0])
				if src_anim:
					var dup := src_anim.duplicate() as Animation
					if skel_path != NodePath(""):
						_remap_and_clean_tracks(dup, skel_path)
					if key in [
						"idle", "pistol_idle", "pistol_walk", "pistol_run", "pistol_strafe",
						"run", "jog", "run_back", "rifle_strafe_left", "rifle_strafe_right",
						"crouch_idle", "crouch_walk", "crouch_strafe_left", "crouch_strafe_right"
					]:
						dup.loop_mode = Animation.LOOP_LINEAR
					else:
						dup.loop_mode = Animation.LOOP_NONE
					anim_library.add_animation(key, dup)
					loaded_anims[key] = "mixamo/" + key
		temp.queue_free()

	if anim_player:
		anim_player.default_blend_time = anim_blend_time

func _remap_and_clean_tracks(anim: Animation, skel_path: NodePath) -> void:
	var target_str := String(skel_path)
	var to_remove: Array[int] = []
	for i in range(anim.get_track_count()):
		var p := anim.track_get_path(i)
		var sub := p.get_concatenated_subnames()
		var t_type := anim.track_get_type(i)
		if strip_hips_position_tracks and t_type == Animation.TYPE_POSITION_3D:
			var sub_low := sub.to_lower()
			if "hips" in sub_low or sub_low == "":
				to_remove.append(i)
				continue
		if sub != "":
			anim.track_set_path(i, NodePath(target_str + ":" + sub))
	for i in range(to_remove.size() - 1, -1, -1):
		anim.remove_track(to_remove[i])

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

func _play_first_available(keys: Array, speed_scale: float = 1.0) -> void:
	if not anim_player:
		return
	for key in keys:
		var k := String(key)
		if loaded_anims.has(k):
			var full_name: String = loaded_anims[k]
			if current_anim_key != k or anim_player.current_animation != full_name:
				current_anim_key = k
				anim_player.play(full_name, anim_blend_time)
			anim_player.speed_scale = clamp(speed_scale, 0.5, 1.8)
			return

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x, -1.0, 0.55)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_set_weapon(1)
		elif event.keycode == KEY_2:
			_set_weapon(2)
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_weapon(2 if current_weapon == 1 else 1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_shoot()

func _set_weapon(w: int) -> void:
	current_weapon = w
	_update_weapon_visual()

func _update_weapon_visual() -> void:
	if gun_mesh:
		gun_mesh.visible = false
	if pistol_node:
		pistol_node.visible = (current_weapon == 1)
	if shotgun_node:
		shotgun_node.visible = (current_weapon == 2)

func _physics_process(delta: float) -> void:
	fire_cooldown = max(0.0, fire_cooldown - delta)
	shoot_anim_timer = max(0.0, shoot_anim_timer - delta)

	var wants_cover := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if wants_cover and not is_in_cover:
		_try_enter_cover()
	elif not wants_cover and is_in_cover:
		is_in_cover = false

	is_crouching = Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C) or is_in_cover

	var target_cam_y := 1.18 if is_crouching else 1.75
	spring_arm.position.y = lerp(spring_arm.position.y, target_cam_y, 14.0 * delta)
	if char_model is Node3D:
		var m := char_model as Node3D
		var target_y := _crouch_y_offset() if is_crouching else _stand_y_offset()
		m.position.y = lerp(m.position.y, target_y, 14.0 * delta)

	if is_on_floor():
		grounded_grace_timer = 0.14
	else:
		grounded_grace_timer = max(0.0, grounded_grace_timer - delta)
		velocity.y -= gravity * delta

	if Input.is_key_pressed(KEY_SPACE) and grounded_grace_timer > 0.0 and not is_in_cover:
		velocity.y = jump_velocity
		grounded_grace_timer = 0.0

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1

	var dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var target_vel := Vector3.ZERO

	if is_in_cover:
		var tangent := Vector3(-cover_normal.z, 0, cover_normal.x).normalized()
		var move_side := dir.dot(tangent)
		target_vel = tangent * move_side * crouch_speed
		var to_wall := cover_point - global_position
		to_wall.y = 0
		if to_wall.length() > 0.65:
			target_vel += to_wall.normalized() * 2.5
	else:
		var cur_speed := crouch_speed if is_crouching else speed
		target_vel = dir * cur_speed

	var rate := accel_air
	if is_on_floor():
		rate = accel_ground if target_vel.length() > 0.1 else decel_ground

	velocity.x = lerp(velocity.x, target_vel.x, clamp(rate * delta, 0.0, 1.0))
	velocity.z = lerp(velocity.z, target_vel.z, clamp(rate * delta, 0.0, 1.0))

	move_and_slide()
	_update_animation_state(input_dir)

func _update_animation_state(input_dir: Vector2) -> void:
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var moving := horiz_speed > 0.35

	if shoot_anim_timer > 0.0:
		if current_weapon == 1:
			_play_first_available(["shoot_pistol", "shoot_rifle"], 1.15)
		else:
			_play_first_available(["shoot_rifle", "shoot_pistol"], 1.15)
		return

	if grounded_grace_timer <= 0.0 and not is_on_floor():
		if current_weapon == 1:
			var j_keys := ["pistol_run_jump", "pistol_jump", "jump"] if moving else ["pistol_jump", "jump"]
			_play_first_available(j_keys, 1.0)
		else:
			_play_first_available(["jump", "pistol_jump"], 1.0)
		return

	if is_crouching or is_in_cover:
		if use_crouch_anims:
			if moving:
				if abs(input_dir.x) > 0.5 and abs(input_dir.y) < 0.35:
					var s_keys := ["crouch_strafe_left", "crouch_walk"] if input_dir.x < 0 else ["crouch_strafe_right", "crouch_walk"]
					_play_first_available(s_keys, clamp(horiz_speed / crouch_speed, 0.7, 1.3))
				else:
					_play_first_available(["crouch_walk", "pistol_walk"], clamp(horiz_speed / crouch_speed, 0.7, 1.3))
			else:
				_play_first_available(["crouch_idle", "pistol_idle", "idle"], 1.0)
		else:
			if moving:
				_play_first_available(["pistol_walk", "jog", "run"], clamp(horiz_speed / crouch_speed, 0.65, 1.1))
			else:
				_play_first_available(["pistol_idle", "idle"], 1.0)
		return

	if moving:
		if current_weapon == 1:
			if abs(input_dir.x) > 0.5 and abs(input_dir.y) < 0.3:
				_play_first_available(["pistol_strafe", "pistol_walk", "pistol_run"], clamp(horiz_speed / speed, 0.75, 1.35))
			elif input_dir.y > 0.1:
				_play_first_available(["run_back", "pistol_walk"], clamp(horiz_speed / speed, 0.75, 1.35))
			elif horiz_speed > speed * 0.65:
				_play_first_available(["pistol_run", "pistol_walk", "run"], clamp(horiz_speed / speed, 0.8, 1.35))
			else:
				_play_first_available(["pistol_walk", "pistol_run", "jog"], clamp(horiz_speed / speed, 0.75, 1.3))
		else:
			if abs(input_dir.x) > 0.5 and abs(input_dir.y) < 0.35:
				var r_strafe := ["rifle_strafe_left", "run"] if input_dir.x < 0 else ["rifle_strafe_right", "run"]
				_play_first_available(r_strafe, clamp(horiz_speed / speed, 0.75, 1.35))
			elif input_dir.y > 0.1:
				_play_first_available(["run_back", "run"], clamp(horiz_speed / speed, 0.75, 1.35))
			else:
				_play_first_available(["run", "jog", "pistol_run"], clamp(horiz_speed / speed, 0.8, 1.35))
	else:
		if current_weapon == 1:
			_play_first_available(["pistol_idle", "idle"], 1.0)
		else:
			_play_first_available(["idle", "pistol_idle"], 1.0)

func _try_enter_cover() -> void:
	var space := get_world_3d().direct_space_state
	var dirs := [
		-global_transform.basis.z,
		global_transform.basis.z,
		-global_transform.basis.x,
		global_transform.basis.x
	]
	for d in dirs:
		var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0, 0.5, 0),
			global_position + Vector3(0, 0.5, 0) + d * 1.6
		)
		query.exclude = [self]
		var res := space.intersect_ray(query)
		if res and res.collider and res.collider.is_in_group("cover"):
			is_in_cover = true
			cover_normal = res.normal
			cover_point = res.position
			return

func _shoot() -> void:
	if fire_cooldown > 0.0:
		return
	var pellets := 1 if current_weapon == 1 else 6
	var damage := 25 if current_weapon == 1 else 12
	fire_cooldown = 0.22 if current_weapon == 1 else 0.75
	shoot_anim_timer = 0.25

	var base_dir := -ray.global_transform.basis.z
	for i in range(pellets):
		var spread := 0.0 if current_weapon == 1 else 0.05
		var shot_dir := (base_dir + Vector3(
			randf_range(-spread, spread),
			randf_range(-spread, spread),
			randf_range(-spread, spread)
		)).normalized()
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(
			cam.global_position,
			cam.global_position + shot_dir * 80.0
		)
		query.exclude = [self]
		var res := space.intersect_ray(query)
		if res and res.collider and res.collider.has_method("take_hit"):
			res.collider.take_hit(damage)
