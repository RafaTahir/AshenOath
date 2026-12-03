extends SceneTree
const BOY := "res://assets/narrative_props/prologue/oren_waves_from_the_wagon.res"
const OUTPUT := "res://assets/narrative_props/prologue/oren_under_anwens_shawl.res"

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("child.json")))
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	var donor := load(BOY) as ArrayMesh
	var finishes := {}
	# Each existing surface keeps its own sampler. Shallow duplication keeps
	# the existing shared skin, iris, patterned cloth and flax map paths.
	for i in donor.get_surface_count():
		var mat := donor.surface_get_material(i).duplicate(false)
		finishes[donor.surface_get_name(i)] = mat
	var wool := PortableCompressedTexture2D.new()
	var image := Image.load_from_file(folder.path_join("yellowweave.png"))
	image.generate_mipmaps()
	wool.set_keep_compressed_buffer(true)
	wool.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.82)
	for key: String in ["ShawlWool","OchreSelvedge","BoundEdge"]:
		var mat := StandardMaterial3D.new()
		mat.resource_name = {"ShawlWool":"Anwen's brown wool","OchreSelvedge":"Ochre selvedge","BoundEdge":"Bound wool edge"}[key]
		mat.albedo_color = Color({"ShawlWool":"#76533e","OchreSelvedge":"#b49657","BoundEdge":"#9c804c"}[key])
		mat.roughness = .94 if key == "OchreSelvedge" else .96
		mat.albedo_texture = wool
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		finishes[key] = mat
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Oren, keeping close beneath Anwen's shawl"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"HoldClose")
	mesh.add_blend_shape(&"Shiver")
	var bounds := AABB()
	for key: String in data.parts:
		var part: Dictionary = data.parts[key]
		var arrays := _shape(part)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		if part.has("color"):
			var colours := PackedColorArray()
			for c: Vector3 in _vectors(part.color): colours.append(Color(c.x,c.y,c.z))
			arrays[Mesh.ARRAY_COLOR] = colours
		var hold := _shape(data.targets.HoldClose[key])
		var shake := _shape(data.targets.Shiver[key])
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			var h: Vector3 = hold[Mesh.ARRAY_VERTEX][i]
			var s: Vector3 = shake[Mesh.ARRAY_VERTEX][i]
			bounds = bounds.expand(p).expand(p+h).expand(p+s).expand(p+h+s)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[hold,shake])
		var i := mesh.get_surface_count()-1
		mesh.surface_set_name(i,key)
		mesh.surface_set_material(i,finishes[key])
	mesh.custom_aabb = bounds.grow(.001)
	for key: String in data.marks:
		var v: Array = data.marks[key]
		mesh.set_meta(key,Vector3(v[0],v[1],v[2]))
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err == OK: print("Cooked ",OUTPUT," ",FileAccess.get_size(OUTPUT)," bytes. ",data.marks)
	else: push_error(error_string(err))
	quit(err)

func _shape(part: Dictionary) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(part.p)
	arrays[Mesh.ARRAY_NORMAL] = _vectors(part.n)
	return arrays

func _vectors(values: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,values.size(),3): out.append(Vector3(values[i],values[i+1],values[i+2]))
	return out
