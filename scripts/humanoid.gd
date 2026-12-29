extends RefCounted
# model postavy s animacemi pro civilisty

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
		var src := (load("res://assets/anims/pack/%s.fbx" % anims[key]) as PackedScene).instantiate()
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
