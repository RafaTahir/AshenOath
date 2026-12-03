extends "res://palette.gd"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Sella seated beside Oren, turning the edge of his cuff"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Reach")
	mesh.add_blend_shape("TurnCuff")
	var bounds := AABB(Vector3.ZERO,Vector3.ZERO)
	var count := 0
	for key: String in data.poses.Rest:
		var base: Dictionary = data.poses.Rest[key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _vectors(base.p)
		a[Mesh.ARRAY_NORMAL] = _vectors(base.n)
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(base.i)
		var uv := PackedVector2Array()
		for i in range(0,base.uv.size(),2): uv.append(Vector2(base.uv[i],base.uv[i+1]))
		a[Mesh.ARRAY_TEX_UV] = uv
		var shapes: Array[Array] = []
		for target: String in ["Reach","TurnCuff"]:
			var src: Dictionary = data.poses[target][key]
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = _vectors(src.p)
			shape[Mesh.ARRAY_NORMAL] = _vectors(src.n)
			shapes.append(shape)
			for point: Vector3 in shape[Mesh.ARRAY_VERTEX]: bounds = bounds.expand(point)
		for point: Vector3 in a[Mesh.ARRAY_VERTEX]: bounds = bounds.expand(point)
		count += a[Mesh.ARRAY_VERTEX].size()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
		var i := mesh.get_surface_count()-1
		mesh.surface_set_name(i,key)
		mesh.surface_set_material(i,_cloth(key))
	mesh.custom_aabb = bounds.grow(.001)
	for k: String in data.marks:
		var d: Array = data.marks[k]
		mesh.set_meta(k,Vector3(d[0],d[1],d[2]))
	var result := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		print("Sella seated, ",mesh.get_surface_count()," surfaces, ",count," vertices, extent ",bounds,", marks ",data.marks)
	else:
		push_error(error_string(result))
	quit(result)

func _cloth(key: String) -> StandardMaterial3D:
	if key != "cuff_reverse" and key != "cuff_edge": return _material(key)
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = .96
	m.resource_name = "Oren's turned flax · underside" if key == "cuff_reverse" else "Oren's cuff · bound lip"
	m.albedo_color = Color("#b8a788") if key == "cuff_reverse" else Color("#c5b59a")
	if key == "cuff_reverse":
		var image := Image.load_from_file("res://flax.png")
		image.generate_mipmaps()
		var t := PortableCompressedTexture2D.new()
		t.set_keep_compressed_buffer(true)
		t.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		m.albedo_texture = t
	return m
