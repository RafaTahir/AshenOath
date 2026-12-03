extends SceneTree

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://garment.json"))
	var shirt := ORMMaterial3D.new()
	shirt.resource_name = "Dark riveted field mail"
	shirt.albedo_texture = _texture("iron")
	shirt.orm_texture = _texture("orm")
	shirt.normal_enabled = true
	shirt.normal_texture = _texture("relief",true)
	shirt.normal_scale = .73
	shirt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var facing := StandardMaterial3D.new()
	facing.resource_name = "Use the actual coat wool"
	facing.albedo_color = Color("#626c71")
	facing.roughness = .89
	var edge := StandardMaterial3D.new()
	edge.resource_name = "Turned iron links"
	edge.albedo_color = Color("#73746f")
	edge.metallic = .65
	edge.roughness = .55
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Captain Senn's plain coat over mail"
	mesh.set_meta("c07_bones",PackedStringArray(data.bones))
	for i in data.parts.size():
		var cut: Dictionary = data.parts[i]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _v3(cut.p)
		arrays[Mesh.ARRAY_NORMAL] = _v3(cut.n)
		arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array(cut.tan)
		var uv := PackedVector2Array()
		for j in range(0,cut.uv.size(),2): uv.append(Vector2(cut.uv[j],cut.uv[j+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(cut.j)
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(cut.w)
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(cut.i)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_name(i,["Mail beneath the coat","Turned coat wool","Linked collar edge"][i])
		mesh.surface_set_material(i,[shirt,facing,edge][i])
	var output := OS.get_cmdline_user_args()[0]
	var error := ResourceSaver.save(mesh,output,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Cooked C07 mail and facings: ", FileAccess.open(output,FileAccess.READ).get_length(), " bytes")
	quit(error)


func _v3(numbers: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in range(0,numbers.size(),3): result.append(Vector3(numbers[i],numbers[i+1],numbers[i+2]))
	return result

func _texture(key: String, normal_map := false) -> PortableCompressedTexture2D:
	var pixels := Image.load_from_file("res://"+key+".png")
	pixels.generate_mipmaps(normal_map)
	var texture := PortableCompressedTexture2D.new()
	texture.resource_name = key
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(pixels,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,normal_map,.88)
	return texture
