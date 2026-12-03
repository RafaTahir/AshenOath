extends SceneTree

func _initialize() -> void:
	var bulk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sheet.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Pell's six arms and a hat on the back of a feed bill"
	var grain := Image.load_from_file("res://grain.png")
	grain.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(grain,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.86)
	for key: String in ["paper","drawing","bill"]:
		_surface(mesh,bulk[key],key,texture)
	var result := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Pell's two-sided feed bill: ",error_string(result))
	quit(result)

func _surface(mesh: ArrayMesh, surface: Dictionary, name: String, grain: Texture2D) -> void:
	var vertices := PackedVector3Array()
	var normal := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	for i in range(0,surface.p.size(),3):
		vertices.append(Vector3(surface.p[i],surface.p[i+1],surface.p[i+2]))
		colors.append(Color(surface.c[i],surface.c[i+1],surface.c[i+2]))
		normal.append(Vector3.ZERO)
	for i in range(0,surface.uv.size(),2):
		uv.append(Vector2(surface.uv[i],surface.uv[i+1]))
	var indices := PackedInt32Array(surface.i)
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var face := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
		normal[a] += face
		normal[b] += face
		normal[c] += face
	for i in normal.size(): normal[i] = normal[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normal
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var index := mesh.get_surface_count()-1
	mesh.surface_set_name(index,name)
	var material := StandardMaterial3D.new()
	material.resource_name = name
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = grain
	material.roughness = .95
	mesh.surface_set_material(index,material)
