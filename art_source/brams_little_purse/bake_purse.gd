extends SceneTree
## Read the maker's metre-scale surfaces and bundle the hide grain once.
func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var a := f.get_buffer(n*12).to_float32_array()
	var out := PackedVector3Array()
	out.resize(n)
	for i in n: out[i] = Vector3(a[i*3], a[i*3+1], a[i*3+2])
	return out

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0], FileAccess.READ)
	var scene: Dictionary = JSON.parse_string(f.get_line())
	var img := Image.load_from_file(args[2])
	img.generate_mipmaps()
	var grain := PortableCompressedTexture2D.new()
	grain.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	for item: Dictionary in scene.items:
		var mesh := ArrayMesh.new()
		mesh.resource_name = item.name
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
		for pose: String in item.poses: mesh.add_blend_shape(pose)
		for part: Dictionary in item.parts:
			var count := int(part.vertices)
			var array := []
			array.resize(Mesh.ARRAY_MAX)
			array[Mesh.ARRAY_VERTEX] = _v3(f, count)
			array[Mesh.ARRAY_NORMAL] = _v3(f, count)
			var rgb := f.get_buffer(count*3)
			var tint := PackedColorArray()
			tint.resize(count)
			for j in count: tint[j] = Color8(rgb[j*3],rgb[j*3+1],rgb[j*3+2])
			array[Mesh.ARRAY_COLOR] = tint
			var flat := f.get_buffer(count*8).to_float32_array()
			var uv := PackedVector2Array()
			uv.resize(count)
			for j in count: uv[j] = Vector2(flat[j*2],flat[j*2+1])
			array[Mesh.ARRAY_TEX_UV] = uv
			array[Mesh.ARRAY_INDEX] = f.get_buffer(int(part.indices)*4).to_int32_array()
			var poses: Array[Array] = []
			for pose: String in item.poses:
				var shape := []
				shape.resize(Mesh.ARRAY_MAX)
				shape[Mesh.ARRAY_VERTEX] = _v3(f, count)
				shape[Mesh.ARRAY_NORMAL] = _v3(f, count)
				poses.append(shape)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,array,poses)
			var mat := StandardMaterial3D.new()
			mat.resource_name = part.name
			mat.roughness = part.roughness
			mat.metallic = part.metal
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			if part.hide: mat.albedo_texture = grain
			var index := mesh.get_surface_count()-1
			mesh.surface_set_material(index, mat)
			mesh.surface_set_name(index, part.name)
		var err := ResourceSaver.save(mesh,args[1]+str(item.file)+".res",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
		if err != OK:
			push_error(error_string(err))
			quit(err)
			return
		print("Baked ", item.name, " ", mesh.get_aabb())
	quit(0)
