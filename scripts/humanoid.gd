extends RefCounted
# model postavy s animacemi pro civilisty

static var _shaved_head_textures: Dictionary = {}


static func shave_head(model: Node, skeleton: Skeleton3D) -> void:
	var body: MeshInstance3D
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.ends_with("Body"):
			body = mesh
	var head := skeleton.find_bone("mixamorig_Head") if skeleton else -1
	if not body or head < 0:
		return

	var source_material := body.get_active_material(0)
	if not source_material is StandardMaterial3D:
		return
	var material := source_material.duplicate() as StandardMaterial3D
	if not material.albedo_texture:
		return
	var texture_key := material.albedo_texture.resource_path
	if texture_key != "" and _shaved_head_textures.has(texture_key):
		material.albedo_texture = _shaved_head_textures[texture_key] as Texture2D
		body.set_surface_override_material(0, material)
		return

	var image := material.albedo_texture.get_image()
	if not image:
		return
	if image.is_compressed():
		image.decompress()
	var head_position := skeleton.get_bone_global_rest(head).origin
	var image_size := Vector2(image.get_size())
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var skin_color := Color(0, 0, 0)
	var samples := 0
	var scalp_regions: Array = []
	for triangle in range(0, indices.size(), 3):
		var center := (vertices[indices[triangle]] + vertices[indices[triangle + 1]] + vertices[indices[triangle + 2]]) / 3.0 - head_position
		var triangle_uvs := [
			uvs[indices[triangle]] * image_size,
			uvs[indices[triangle + 1]] * image_size,
			uvs[indices[triangle + 2]] * image_size,
		]
		if center.y > 0.115 or (center.y > 0.02 and center.z < 0.035):
			scalp_regions.append(triangle_uvs)
		elif center.y > 0.09 and center.z > 0.08:
			var middle: Vector2 = (triangle_uvs[0] + triangle_uvs[1] + triangle_uvs[2]) / 3.0
			var pixel := image.get_pixelv(Vector2i(middle))
			if pixel.get_luminance() > 0.3:
				skin_color += pixel
				samples += 1
	if samples == 0:
		return
	skin_color = skin_color / samples
	skin_color.a = 1.0
	for triangle_uvs: Array in scalp_regions:
		var low: Vector2 = triangle_uvs[0].min(triangle_uvs[1]).min(triangle_uvs[2]) - Vector2(2, 2)
		var high: Vector2 = triangle_uvs[0].max(triangle_uvs[1]).max(triangle_uvs[2]) + Vector2(2, 2)
		for y in range(maxi(int(low.y), 0), mini(int(high.y) + 1, image.get_height())):
			for x in range(maxi(int(low.x), 0), mini(int(high.x) + 1, image.get_width())):
				image.set_pixel(x, y, skin_color)
	image.generate_mipmaps()
	material.albedo_texture = ImageTexture.create_from_image(image)
	body.set_surface_override_material(0, material)
	if texture_key != "":
		_shaved_head_textures[texture_key] = material.albedo_texture


static func build(parent: Node3D, female: bool, tint: Color, anims: Dictionary) -> AnimationPlayer:
	var path := "res://assets/models/characters/player/hrac-%s.fbx" % ("holka" if female else "kluk")
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Visuals"
	parent.add_child(model)
	var helper = load("res://scripts/enemy.gd").new()
	var skel: Skeleton3D = helper._find_skeleton(model)
	helper.skeleton = skel
	helper.model_tint = tint
	helper._tint_model_textures(model)
	var player: AnimationPlayer = helper._find_animation_player(model)
	if not player:
		player = AnimationPlayer.new()
		model.add_child(player)
	var lib := AnimationLibrary.new()
	for key: String in anims:
		var animation_path := String(anims[key])
		if not animation_path.begins_with("res://"):
			animation_path = "res://assets/anims/pack/%s.fbx" % animation_path
		var src := (load(animation_path) as PackedScene).instantiate()
		var sp: AnimationPlayer = helper._find_animation_player(src)
		var anim := sp.get_animation(sp.get_animation_list()[0]).duplicate() as Animation
		helper._remap_animation(anim, model.get_path_to(skel), helper._detect_bone_prefix(skel), helper._find_skeleton(src))
		anim.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(key, anim)
		src.free()
	helper.free()
	player.add_animation_library("h", lib)
	player.play("h/idle")
	return player
