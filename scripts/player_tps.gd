extends CharacterBody3D
@export var pistol_offset: Vector3 = Vector3(0.03, 0.02, 0.12)
@export var pistol_flip_180: bool = true

@export var speed: float = 6.5
@export var crouch_speed: float = 3.0
@export var jump_velocity: float = 6.2
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.003
@export var accel_ground: float = 14.0
@export var decel_ground: float = 18.0
@export var accel_air: float = 4.5

@export var male_y_offset: float = -0.92
@export var male_crouch_y_offset: float = -0.55
@export var female_y_offset: float = -0.92
@export var female_crouch_y_offset: float = -0.55
@export var use_crouch_anims: bool = true
@export var spectator_mode: bool = false
@export var spectator_speed: float = 12.0
@export var cam_distance: float = 1.85
@export var cam_right_offset: float = 0.65
@export var strip_hips_position_tracks: bool = true
@export var anim_blend_time: float = 0.16

@export var pistol_scale: Vector3 = Vector3(2.441406, 2.441406, 2.441406)
@export var shotgun_scale: Vector3 = Vector3(1.074219, 1.074219, 1.074219)
@export var pistol_rotation_deg: Vector3 = Vector3(0, 90, 0)
@export var pistol_yaw_offset_deg: float = 90.0
@export var shotgun_rotation_deg: Vector3 = Vector3(0, 90, 0)
@export var shotgun_barrel_pitch_deg: float = -90.0
@export var shotgun_roll_180: bool = true
@export var shotgun_offset: Vector3 = Vector3(0.03, 0.04, 0.04)
@export var crouch_cam_y: float = 1.05
@export var stand_cam_y: float = 1.75
@export var max_health: int = 100
@export var fall_damage_threshold: float = 3.0
@export var fall_damage_per_meter: float = 18.0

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
var spectator_cam: Camera3D = null
var health: int = 100
var _spawn_position := Vector3.ZERO
var _fall_peak_y := 0.0
var _tracking_fall := false
var ammo_ui: CanvasLayer
var aim: CanvasLayer
var pistol_audio: AudioStreamPlayer
var shotgun_audio: AudioStreamPlayer
const FX := preload("res://scripts/fx.gd")

const PISTOL_SCENE_PATH := "res://assets/models/weapons/pistol/scene.gltf"
const SHOTGUN_SCENE_PATH := "res://assets/models/weapons/shotgun/scene.gltf"

const ANIM_FILES := {
	"idle": "res://assets/anims/idle.fbx",
	"pistol_idle": "res://assets/anims/pack/p_idle.fbx",
	"pistol_walk": "res://assets/anims/pack/p_walk.fbx",
	"pistol_run": "res://assets/anims/pack/p_run.fbx",
	"pistol_strafe": "res://assets/anims/pack/p_strafe.fbx",
	"pistol_strafe_r": "res://assets/anims/pack/p_strafe2.fbx",
	"pistol_jump": "res://assets/anims/pack/p_jump.fbx",
	"pistol_run_jump": "res://assets/anims/pistol-running-jump.fbx",
	"shoot_pistol": "res://assets/anims/pistol-shooting.fbx",
	"run": "res://assets/anims/rifle-run.fbx",
	"jog": "res://assets/anims/jog-forward.fbx",
	"run_back": "res://assets/anims/pack/p_back.fbx",
	"rifle_start_run": "res://assets/anims/rifle-start-run.fbx",
	"rifle_stop_run": "res://assets/anims/rifle-run-to-stop.fbx",
	"rifle_strafe_left": "res://assets/anims/rifle-strafe-left.fbx",
	"rifle_strafe_right": "res://assets/anims/rifle-strafe-right.fbx",
	"jump": "res://assets/anims/rifle-jump.fbx",
	"crouch_idle": "res://assets/anims/pack/p_kneel.fbx",
	"crouch_walk": "res://assets/anims/rifle-crouch-walk.fbx",
	"crouch_strafe_left": "res://assets/anims/rifle-crouch-strafe-left.fbx",
	"crouch_strafe_right": "res://assets/anims/rifle-crouch-strafe-right.fbx",
	"shoot_rifle": "res://assets/anims/rifle-firing.fbx",
	"death": "res://assets/anims/rifle-run-to-dying.fbx",
}

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	add_to_group("player")
	ammo_ui = preload("res://scripts/ammo.gd").new()
	add_child(ammo_ui)
	aim = preload("res://scripts/aim.gd").new()
	add_child(aim)
	pistol_audio = AudioStreamPlayer.new()
	pistol_audio.stream = FX.shot_sound(0.25, 22.0, 150.0)
	pistol_audio.max_polyphony = 4
	add_child(pistol_audio)
	shotgun_audio = AudioStreamPlayer.new()
	shotgun_audio.stream = FX.shot_sound(0.7, 7.0, 65.0)
	add_child(shotgun_audio)
	health = max_health
	_spawn_position = global_position
	_fall_peak_y = global_position.y
	floor_snap_length = 0.35
	visuals.scale = Vector3.ONE
	_load_character_model()
	_load_external_animations()
	_attach_weapons_to_hand()
	_apply_weapon_transforms()
	# vlastni kopie kapsle, jinak drep meni i kolizi NPC
	$CollisionShape3D.shape = $CollisionShape3D.shape.duplicate()
	_update_weapon_visual()
	if spring_arm:
		if "spring_length" in spring_arm:
			spring_arm.spring_length = cam_distance
		spring_arm.position.x = cam_right_offset

func _is_female() -> bool:
	return GameState.selected_character == "holka"

func _stand_y_offset() -> float:
	return female_y_offset if _is_female() else male_y_offset

func _crouch_y_offset() -> float:
	var v := female_crouch_y_offset if _is_female() else male_crouch_y_offset
	return v if abs(v) > 0.05 else -0.45
func _load_character_model() -> void:
	var model_path := "res://assets/models/characters/player/hrac-holka.fbx" if _is_female() else "res://assets/models/characters/player/hrac-kluk.fbx"
	if not ResourceLoader.exists(model_path):
		print("CHYBA: Model nenalezen: ", model_path)
		return
	var scene := load(model_path) as PackedScene
	if not scene:
		print("CHYBA: Nelze nacist PackedScene: ", model_path)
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
	if not _is_female():
		_apply_punk_leather_jacket()
		_add_back_hedgehog()
		_shave_head()
		_add_punk_mohawk()
	else:
		preload("res://scripts/punk_girl.gd").apply(char_model)
		_add_back_hedgehog()
		_add_punk_mohawk()
		var crest := skeleton.find_child("PunkMohawk", true, false) as Node3D
		if crest:
			crest.scale = Vector3.ONE * 1.2 # posadit na helmu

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
			if "hand" in b.to_lower() or "wrist" in b.to_lower():
				hand_bones.append(b)
		print("MODEL=", GameState.selected_character, " SKEL_PATH=", inst.get_path_to(skeleton), " BONES=", skeleton.get_bone_count(), " HANDS=", hand_bones)
	else:
		print("CHYBA: Skeleton3D nenalezen u ", GameState.selected_character)

func _add_punk_mohawk() -> void:
	if not skeleton:
		return
	var head_bone := _find_head_bone(skeleton)
	if head_bone.is_empty():
		push_warning("Head bone not found; punk mohawk was skipped.")
		return

	var attachment := BoneAttachment3D.new()
	attachment.name = "PunkMohawkAttachment"
	attachment.bone_name = head_bone
	attachment.bone_idx = skeleton.find_bone(head_bone)
	skeleton.add_child(attachment)

	var crest := Node3D.new()
	crest.name = "PunkMohawk"
	attachment.add_child(crest)

	var hair_material := StandardMaterial3D.new()
	hair_material.albedo_color = Color(0.95, 0.06, 0.48)
	hair_material.roughness = 0.8

	# vyska lebky podle kosti, hroty po oblouku od cela k zatylku
	var top := skeleton.find_bone(head_bone + "Top_End")
	var h := skeleton.get_bone_rest(top).origin.length() if top >= 0 else 0.19
	var r := h * 0.55
	var center := Vector3(0.0, h - r - 0.03, 0.01)
	var count := 15
	for i in range(count):
		var t := float(i) / (count - 1)
		var angle := deg_to_rad(lerpf(55.0, -105.0, t))
		var spike_len := r * (0.45 + 0.4 * sin(PI * t))
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = r * 0.22
		mesh.height = spike_len
		mesh.radial_segments = 8
		var spike := MeshInstance3D.new()
		spike.mesh = mesh
		spike.material_override = hair_material
		var out := Vector3(0.0, cos(angle), sin(angle))
		spike.position = center + out * (r + spike_len * 0.5)
		spike.rotation.x = angle
		spike.scale.x = 0.45
		crest.add_child(spike)

func _shave_head() -> void:
	# vlasy namalovane v texture kuze prekryje barvou pleti
	var body: MeshInstance3D
	for m: MeshInstance3D in char_model.find_children("*", "MeshInstance3D", true, false):
		if m.name.ends_with("Body"):
			body = m
	var head := skeleton.find_bone("mixamorig_Head") if skeleton else -1
	if not body or head < 0:
		return
	var mat := body.get_active_material(0).duplicate() as StandardMaterial3D
	var img := mat.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var h := skeleton.get_bone_global_rest(head).origin
	var size := Vector2(img.get_size())
	var arr := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var skin := Color(0, 0, 0)
	var samples := 0
	var scalp := []
	for t in range(0, idx.size(), 3):
		var c := (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0 - h
		var uv := [uvs[idx[t]] * size, uvs[idx[t + 1]] * size, uvs[idx[t + 2]] * size]
		if c.y > 0.115 or (c.y > 0.02 and c.z < 0.035):
			scalp.append(uv)
		elif c.y > 0.09 and c.z > 0.08:
			var mid: Vector2 = (uv[0] + uv[1] + uv[2]) / 3.0
			var px := img.get_pixelv(Vector2i(mid))
			if px.get_luminance() > 0.3:
				skin += px
				samples += 1
	if samples == 0:
		return
	skin /= samples
	skin.a = 1.0
	for uv in scalp:
		var lo: Vector2 = uv[0].min(uv[1]).min(uv[2]) - Vector2(2, 2)
		var hi: Vector2 = uv[0].max(uv[1]).max(uv[2]) + Vector2(2, 2)
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, img.get_height())):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, img.get_width())):
				img.set_pixel(x, y, skin)
	img.generate_mipmaps()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	body.set_surface_override_material(0, mat)

func _add_back_hedgehog() -> void:
	for m: MeshInstance3D in char_model.find_children("*", "MeshInstance3D", true, false):
		if m.name.ends_with("Hair"):
			m.visible = false
		elif m.name.ends_with("Suit"):
			m.layers |= 2 # nastrik se promita jen na bundu
	var bone := -1
	for i in range(skeleton.get_bone_count() if skeleton else 0):
		if skeleton.get_bone_name(i).ends_with("_Spine2"):
			bone = i
	if bone < 0:
		return
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128">'
	svg += '<path fill="#e8e8e8" d="M20 96L8 80L22 78L10 60L27 62L20 42L38 50L36 30L52 44L60 50Q70 46 88 60L116 82Q118 90 108 92Q94 108 70 108Q40 108 20 96Z"/>'
	svg += '<path fill="#ff1a9d" d="M38 46L30 10L49 32L51 4L63 32L75 6L76 37L98 18L86 52L66 48Z"/>'
	svg += '<circle fill="#111" cx="82" cy="74" r="6"/><circle fill="#111" cx="113" cy="85" r="7"/>'
	svg += '<path stroke="#111" stroke-width="5" d="M70 61L93 69"/>'
	svg += '<path stroke="#e8e8e8" stroke-width="4" stroke-linecap="round" d="M34 106v16M62 110v10M90 102v14"/></svg>'
	var img := Image.new()
	img.load_svg_from_string(svg, 4.0)
	img.generate_mipmaps()

	var attach := BoneAttachment3D.new()
	attach.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(attach)
	var decal := Decal.new()
	decal.texture_albedo = ImageTexture.create_from_image(img)
	decal.size = Vector3(0.3, 0.22, 0.3) * (Vector3(0.8, 1.0, 0.8) if _is_female() else Vector3.ONE)
	decal.cull_mask = 2
	var want := Transform3D(Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN), skeleton.get_bone_global_rest(bone).origin + Vector3(0.0, -0.06 if _is_female() else -0.02, -0.09 if _is_female() else -0.155))
	decal.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * want
	attach.add_child(decal)

func _find_head_bone(skel: Skeleton3D) -> String:
	for bone_index in range(skel.get_bone_count()):
		var bone_name: String = skel.get_bone_name(bone_index).to_lower()
		if "head" in bone_name and "end" not in bone_name:
			return skel.get_bone_name(bone_index)
	return ""

func _apply_punk_leather_jacket() -> void:
	var leather_texture := load("res://assets/models/characters/player/hrac-kluk-leather.png") as Texture2D
	if not leather_texture or not char_model:
		push_warning("Punk jacket texture could not be loaded.")
		return

	for mesh_instance: MeshInstance3D in char_model.find_children("*", "MeshInstance3D", true, false):
		if not mesh_instance.mesh or "suit" not in mesh_instance.name.to_lower():
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material: Material = mesh_instance.get_active_material(surface_index)
			if source_material is StandardMaterial3D:
				var jacket_material := source_material.duplicate() as StandardMaterial3D
				jacket_material.albedo_texture = leather_texture
				jacket_material.roughness = 0.42
				jacket_material.metallic = 0.0
				mesh_instance.set_surface_override_material(surface_index, jacket_material)

func _attach_weapons_to_hand() -> void:
	if not skeleton:
		print("VAROVANI: Skeleton3D nenalezen, zbrane nepripojeny.")
		return

	var bone_name := _find_right_hand_bone(skeleton)
	if bone_name == "":
		print("VAROVANI: Kost prave ruky nenalezena u ", GameState.selected_character)
		return

	hand_attach = BoneAttachment3D.new()
	hand_attach.name = "RightHandAttachment"
	hand_attach.bone_name = bone_name
	var b_idx := skeleton.find_bone(bone_name)
	if b_idx != -1:
		hand_attach.bone_idx = b_idx
	skeleton.add_child(hand_attach)

	muzzle_marker = Marker3D.new()
	muzzle_marker.name = "Muzzle"
	muzzle_marker.position = Vector3(0, 0, -0.45)
	hand_attach.add_child(muzzle_marker)

	if ResourceLoader.exists(PISTOL_SCENE_PATH):
		pistol_node = _instantiate_weapon(PISTOL_SCENE_PATH, "PistolModel", pistol_scale)
		if pistol_node:
			pistol_node.position = pistol_offset
			pistol_node.rotation_degrees = pistol_rotation_deg
		if pistol_node:
			hand_attach.add_child(pistol_node)
			print("Pripojena pistole na kost ", bone_name, ": ", PISTOL_SCENE_PATH)
	else:
		print("VAROVANI: Pistole nenalezena: ", PISTOL_SCENE_PATH)

	if ResourceLoader.exists(SHOTGUN_SCENE_PATH):
		shotgun_node = _instantiate_weapon(SHOTGUN_SCENE_PATH, "ShotgunModel", shotgun_scale)
		if shotgun_node:
			shotgun_node.position = shotgun_offset
			shotgun_node.rotation_degrees = shotgun_rotation_deg
			shotgun_node.rotate_object_local(Vector3.RIGHT, deg_to_rad(shotgun_barrel_pitch_deg))
			if shotgun_roll_180:
				shotgun_node.rotate_object_local(Vector3.FORWARD, PI)
		if shotgun_node:
			hand_attach.add_child(shotgun_node)
			_apply_weapon_transforms()
			print("Pripojena brokovnice na kost ", bone_name, ": ", SHOTGUN_SCENE_PATH)
		else:
			print("VAROVANI: Brokovnice nenalezena: ", SHOTGUN_SCENE_PATH)

func _instantiate_weapon(path: String, node_name: String, sc: Vector3) -> Node3D:
	var packed := load(path) as PackedScene
	if not packed:
		print("CHYBA: Nelze nacist zbran PackedScene: ", path)
		return null
	var inst := packed.instantiate()
	if inst is Node3D:
		var n := inst as Node3D
		n.name = node_name
		n.scale = sc
		n.rotation_degrees = pistol_rotation_deg if node_name == "PistolModel" else shotgun_rotation_deg
		var mesh_count := _count_meshes(n)
		print("WEAPON_MESHES ", node_name, ": ", mesh_count)
		if mesh_count == 0:
			var dbg := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.15, 0.25, 0.8)
			dbg.mesh = box
			n.add_child(dbg)
		return n
	return null

func _count_meshes(node: Node) -> int:
	var c := 1 if node is MeshInstance3D else 0
	for ch in node.get_children():
		c += _count_meshes(ch)
	return c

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
		if ("right" in low or low.ends_with("_r") or low.ends_with(".r")) and ("hand" in low or "wrist" in low):
			return bname
	return ""

func _load_external_animations() -> void:
	if not anim_player or not anim_library:
		return
	var skel_path := NodePath("")
	if skeleton and char_model:
		skel_path = char_model.get_path_to(skeleton)

	var sample_printed := false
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
					if not sample_printed and _is_female():
						sample_printed = true
						var tracks: Array[String] = []
						for ti in range(min(6, src_anim.get_track_count())):
							tracks.append(String(src_anim.track_get_path(ti)))
						print("HOLKA SAMPLE TRACKS (", key, "): ", tracks)
					var dup := src_anim.duplicate() as Animation
					if skel_path != NodePath(""):
						_remap_and_clean_tracks(dup, skel_path, _find_skeleton(temp))
					if key in [
						"idle", "pistol_idle", "pistol_walk", "pistol_run", "pistol_strafe", "pistol_strafe_r",
						"run", "jog", "run_back", "rifle_strafe_left", "rifle_strafe_right",
						"crouch_idle", "crouch_walk", "crouch_strafe_left", "crouch_strafe_right"
					]:
						dup.loop_mode = Animation.LOOP_LINEAR
					else:
						dup.loop_mode = Animation.LOOP_NONE
					anim_library.add_animation(key, dup)
					loaded_anims[key] = "mixamo/" + key
		temp.queue_free()

	print("LOADED_ANIMS (", GameState.selected_character, "): ", loaded_anims.size())

func _detect_bone_prefix(skel: Skeleton3D) -> String:
	if not skel:
		return ""
	for i in range(skel.get_bone_count()):
		var b := skel.get_bone_name(i)
		var idx := b.find("_")
		if idx != -1:
			return b.substr(0, idx + 1)
	return ""

func _remap_and_clean_tracks(anim: Animation, skel_path: NodePath, src_skel: Skeleton3D) -> void:
	var target_str := String(skel_path)
	var target_prefix := _detect_bone_prefix(skeleton)
	var to_remove: Array[int] = []
	for i in range(anim.get_track_count()):
		var p := anim.track_get_path(i)
		var sub := p.get_concatenated_subnames()
		var t_type := anim.track_get_type(i)
		if strip_hips_position_tracks and t_type == Animation.TYPE_POSITION_3D:
			var sub_low := sub.to_lower()
			if "hips" in sub_low and src_skel and _retarget_hips_height(anim, i, sub, src_skel):
				pass # zustava jen vyska, vodorovny posun je pryc
			elif "hips" in sub_low or sub_low == "":
				to_remove.append(i)
				continue
		if sub != "":
			var mapped_sub := sub
			if target_prefix != "":
				var b_idx := mapped_sub.find("_")
				if b_idx != -1:
					mapped_sub = target_prefix + mapped_sub.substr(b_idx + 1)
			anim.track_set_path(i, NodePath(target_str + ":" + mapped_sub))
	for i in range(to_remove.size() - 1, -1, -1):
		anim.remove_track(to_remove[i])

func _retarget_hips_height(anim: Animation, track: int, bone: String, src_skel: Skeleton3D) -> bool:
	var src := src_skel.find_bone(bone)
	var dst := -1
	for i in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(i).ends_with("Hips"):
			dst = i
			break
	if src == -1 or dst == -1:
		return false
	var src_rest := src_skel.get_bone_rest(src).origin
	var dst_rest := skeleton.get_bone_rest(dst).origin
	if abs(src_rest.y) < 0.001:
		return false
	var ratio := dst_rest.y / src_rest.y
	for k in range(anim.track_get_key_count(track)):
		var v: Vector3 = anim.track_get_key_value(track, k)
		anim.track_set_key_value(track, k, Vector3(dst_rest.x, v.y * ratio, dst_rest.z))
	return true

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
			if current_anim_key != k:
				current_anim_key = k
				anim_player.play(full_name, anim_blend_time)
			anim_player.speed_scale = clamp(speed_scale, 0.5, 1.8)
			return

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if spectator_mode and spectator_cam:
			spectator_cam.rotation.y -= event.relative.x * mouse_sensitivity
			spectator_cam.rotation.x = clamp(spectator_cam.rotation.x - event.relative.y * mouse_sensitivity, -1.45, 1.45)
			return
		rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotate_x(-event.relative.y * mouse_sensitivity * (0.6 if aim.active else 1.0))
		spring_arm.rotation.x = clamp(spring_arm.rotation.x, -1.0, 0.55)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_set_weapon(1)
		elif event.keycode == KEY_2:
			_set_weapon(2)
		elif event.keycode == KEY_F5:
			_toggle_spectator_mode()
		elif event.keycode == KEY_J:
			_turn_pistol(Vector3.RIGHT)
		elif event.keycode == KEY_K:
			_turn_pistol(Vector3.UP)
		elif event.keycode == KEY_M:
			_turn_pistol(Vector3.BACK)
		elif event.keycode == KEY_F6:
			pistol_scale *= 0.8
			shotgun_scale *= 0.8
			_apply_weapon_runtime_scale()
		elif event.keycode == KEY_F7:
			pistol_scale *= 1.25
			shotgun_scale *= 1.25
			_apply_weapon_runtime_scale()
		elif event.keycode == KEY_F8 and anim_player:
			print("ANIMS=", anim_player.get_animation_list())
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_weapon(2 if current_weapon == 1 else 1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_shoot()

@export var pistol_fix_deg: Vector3 = Vector3(0.0, 0.0, -180.0)

func _turn_pistol(axis: Vector3) -> void:
	var q := Basis(axis, PI / 2.0) * Basis.from_euler(pistol_fix_deg * PI / 180.0)
	pistol_fix_deg = (q.get_euler() * 180.0 / PI).round()
	_apply_weapon_transforms()
	print("PISTOLE_OTOCENI=", pistol_fix_deg)

func _apply_weapon_transforms() -> void:
	if pistol_node:
		pistol_node.scale = pistol_scale
		pistol_node.position = pistol_offset
		pistol_node.rotation_degrees = pistol_rotation_deg
		pistol_node.rotate_object_local(Vector3.RIGHT, deg_to_rad(-90.0))
		if abs(pistol_yaw_offset_deg) > 0.001:
			pistol_node.rotate_object_local(Vector3.UP, deg_to_rad(pistol_yaw_offset_deg))
		if pistol_flip_180:
			pistol_node.rotate_object_local(Vector3.UP, PI)
		if pistol_fix_deg != Vector3.ZERO:
			pistol_node.basis = Basis.from_euler(pistol_fix_deg * PI / 180.0) * pistol_node.basis
		_fit_pistol()
	if shotgun_node:
		shotgun_node.scale = shotgun_scale
		shotgun_node.position = shotgun_offset
		shotgun_node.rotation_degrees = shotgun_rotation_deg
		shotgun_node.rotate_object_local(Vector3.RIGHT, deg_to_rad(shotgun_barrel_pitch_deg))
		if shotgun_roll_180:
			shotgun_node.rotate_object_local(Vector3.FORWARD, PI)

func _fit_pistol() -> void:
	# velikost a stred pistole podle skutecnych rozmeru modelu
	var box := AABB()
	var first := true
	var inv := pistol_node.global_transform.affine_inverse()
	for m in pistol_node.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = (inv * m.global_transform) * m.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if first:
		return
	var longest := box.get_longest_axis_size() * pistol_node.global_transform.basis.get_scale().x
	var wanted := 0.22 * pistol_scale.x / 2.441406 # delka v metrech, F6/F7 ji meni
	pistol_node.scale *= wanted / longest
	pistol_node.position -= pistol_node.transform.basis * box.get_center()

func _apply_weapon_runtime_scale() -> void:
	_apply_weapon_transforms()
	print("WEAPON_SCALE pistol=", pistol_scale, " shotgun=", shotgun_scale)
func _toggle_spectator_mode() -> void:
	spectator_mode = not spectator_mode
	if spectator_mode:
		if not spectator_cam:
			spectator_cam = Camera3D.new()
			spectator_cam.name = "SpectatorCamera"
			get_tree().current_scene.add_child(spectator_cam)
		spectator_cam.global_position = cam.global_position
		spectator_cam.rotation_order = EULER_ORDER_YXZ
		spectator_cam.rotation = Vector3(-0.65, 0.0, 0.0)
		spectator_cam.current = true
		if visuals:
			visuals.visible = true
	else:
		pass
		if spectator_cam and is_instance_valid(spectator_cam):
			spectator_cam.current = false
			spectator_cam.queue_free()
			spectator_cam = null
		if cam:
			cam.current = true
	print("SPECTATOR=", spectator_mode)

func _set_weapon(w: int) -> void:
	current_weapon = 1 # hrac ma jen pistoli
	_update_weapon_visual()

func _update_weapon_visual() -> void:
	if gun_mesh:
		gun_mesh.visible = false
	if pistol_node:
		var show_p := (current_weapon == 1)
		pistol_node.visible = show_p
		if show_p:
			_force_visible_recursive(pistol_node)
	if shotgun_node:
		var show_s := (current_weapon == 2)
		shotgun_node.visible = show_s
		if show_s:
			_force_visible_recursive(shotgun_node)

func _force_visible_recursive(node: Node) -> void:
	if node is CanvasItem or node is Node3D:
		node.set("visible", not String(node.name).begins_with("Clar"))
	for ch in node.get_children():
		_force_visible_recursive(ch)

func _physics_process(delta: float) -> void:
	if spectator_mode and spectator_cam:
		var spec_dir := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): spec_dir.z -= 1.0
		if Input.is_key_pressed(KEY_S): spec_dir.z += 1.0
		if Input.is_key_pressed(KEY_A): spec_dir.x -= 1.0
		if Input.is_key_pressed(KEY_D): spec_dir.x += 1.0
		if Input.is_key_pressed(KEY_O): spec_dir.y += 1.0
		if Input.is_key_pressed(KEY_L): spec_dir.y -= 1.0
		var mult := 2.0 if Input.is_key_pressed(KEY_CTRL) else 1.0
		if spec_dir.length() > 0.001:
			spectator_cam.global_position += spec_dir.normalized() * spectator_speed * mult * delta
		return

	fire_cooldown = max(0.0, fire_cooldown - delta)
	shoot_anim_timer = max(0.0, shoot_anim_timer - delta)

	var prev_crouch := is_crouching
	var want_crouch := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)
	if is_crouching and not want_crouch and test_move(global_transform, Vector3.UP * 0.65):
		want_crouch = true # nad hlavou neni misto
	if want_crouch != is_crouching:
		is_crouching = want_crouch
		print("CROUCH=", is_crouching)
	if is_crouching != prev_crouch:
		print("CROUCH=", is_crouching, " target_y=", (_crouch_y_offset() if is_crouching else _stand_y_offset()))

	var target_cam_y := crouch_cam_y if is_crouching else stand_cam_y
	spring_arm.position.y = lerp(spring_arm.position.y, target_cam_y, 14.0 * delta)
	var col := $CollisionShape3D as CollisionShape3D
	var cap := col.shape as CapsuleShape3D
	cap.height = lerp(cap.height, 1.15 if is_crouching else 1.8, 14.0 * delta)
	col.position.y = (cap.height - 1.8) * 0.5 # spodek kapsle zustava na zemi
	if char_model is Node3D:
		(char_model as Node3D).position.y = _stand_y_offset()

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
		var cur_speed := (crouch_speed if is_crouching else speed) * (0.5 if aim.active else 1.0)
		target_vel = dir * cur_speed

	var rate := accel_air
	if is_on_floor():
		rate = accel_ground if target_vel.length() > 0.1 else decel_ground

	velocity.x = lerp(velocity.x, target_vel.x, clamp(rate * delta, 0.0, 1.0))
	velocity.z = lerp(velocity.z, target_vel.z, clamp(rate * delta, 0.0, 1.0))

	move_and_slide()
	_update_fall_damage()
	if hand_attach and skeleton:
		var b_idx := skeleton.find_bone(hand_attach.bone_name)
		if b_idx != -1:
			hand_attach.bone_idx = b_idx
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
				_play_first_available(["pistol_strafe_r" if input_dir.x > 0.0 else "pistol_strafe", "pistol_walk"], clamp(horiz_speed / speed, 0.75, 1.35))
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
			global_position + Vector3(0, -0.4, 0),
			global_position + Vector3(0, -0.4, 0) + d * 1.6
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
	if not ammo_ui.try_fire(current_weapon):
		return
	var pellets := 1 if current_weapon == 1 else 8
	fire_cooldown = 0.22 if current_weapon == 1 else 0.75
	shoot_anim_timer = 0.25
	(pistol_audio if current_weapon == 1 else shotgun_audio).play()
	GameState.gunshot.emit(cam.global_position)

	var base_dir := -ray.global_transform.basis.z
	for i in range(pellets):
		var spread := 0.0 if aim.active else 0.025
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
		var damage: int = ammo_ui.damage(current_weapon, global_position.distance_to(res.position)) if res else 0
		if aim.active:
			damage = roundi(damage * 1.35)
		if res and res.collider and res.collider.has_method("take_shot"):
			res.collider.take_shot(damage, cam.global_position, cam.global_position + shot_dir * 80.0)
		elif res and res.collider and res.collider.has_method("take_hit"):
			res.collider.take_hit(damage)


func take_damage(damage: int) -> void:
	health = max(0, health - damage)
	if health == 0:
		global_position = _spawn_position
		velocity = Vector3.ZERO
		health = max_health


func _update_fall_damage() -> void:
	if is_on_floor():
		if _tracking_fall:
			var drop := _fall_peak_y - global_position.y
			_tracking_fall = false
			if drop > fall_damage_threshold:
				take_damage(ceili((drop - fall_damage_threshold) * fall_damage_per_meter))
	else:
		if not _tracking_fall:
			_tracking_fall = true
			_fall_peak_y = global_position.y
		else:
			_fall_peak_y = maxf(_fall_peak_y, global_position.y)


func get_health() -> int:
	return health

func spectator_enabled_now() -> bool:
	return spectator_mode
