extends RefCounted
# prebarvi texturu holky podle casti tela (vysky v klidove poze)

static func apply(model: Node) -> void:
	for body: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		body.layers |= 2 # kvuli nastriku na zadech
		var mat := body.get_active_material(0).duplicate() as StandardMaterial3D
		if not mat or not mat.albedo_texture:
			continue
		var img := mat.albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		var src := img.duplicate() as Image
		var size := Vector2(img.get_size())
		for s in body.mesh.get_surface_count():
			var arr := body.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var top := 0.0
			for p in v:
				top = maxf(top, p.y)
			var k := 1.598 / top # prahy nize jsou v metrech
			for t in range(0, idx.size(), 3):
				var c := (v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0 * k
				var col: Color
				if c.y > 1.44:
					col = Color(0.09, 0.09, 0.1) # helma
				elif c.y > 0.98 and c.y < 1.33 and absf(c.x) < 0.57:
					col = Color(0.11, 0.1, 0.1) # kozena bunda
				elif c.y > 0.34 and c.y <= 0.98 and absf(c.x) < 0.3:
					col = Color(0.42, 0.03, 0.06) # kalhoty
				elif c.y <= 0.34:
					col = Color(0.07, 0.07, 0.07) # boty
				else:
					continue
				_fill(img, src, uv[idx[t]] * size, uv[idx[t + 1]] * size, uv[idx[t + 2]] * size, col)
		img.generate_mipmaps()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.albedo_color.a = 1.0
		mat.roughness = 0.6
		body.set_surface_override_material(0, mat)
	for body: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface_index in range(body.mesh.get_surface_count()):
			var source_material := body.get_active_material(surface_index) as StandardMaterial3D
			if not source_material:
				continue
			var opaque_material := source_material.duplicate() as StandardMaterial3D
			opaque_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			opaque_material.albedo_color.a = 1.0
			body.set_surface_override_material(surface_index, opaque_material)

static func _fill(img: Image, src: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var lo := a.min(b).min(c).floor()
	var hi := a.max(b).max(c).ceil()
	var mid := (a + b + c) / 3.0
	# trojuhelnik mirne zvetsit, aby nezustaly svy
	a += (a - mid).normalized() * 1.5
	b += (b - mid).normalized() * 1.5
	c += (c - mid).normalized() * 1.5
	for y in range(maxi(int(lo.y) - 1, 0), mini(int(hi.y) + 2, img.get_height())):
		for x in range(maxi(int(lo.x) - 1, 0), mini(int(hi.x) + 2, img.get_width())):
			if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
				var shade := 0.45 + src.get_pixel(x, y).get_luminance() * 0.75
				img.set_pixel(x, y, Color(col.r * shade, col.g * shade, col.b * shade))
