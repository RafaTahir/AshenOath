extends SceneTree

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://hand.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Anwen releasing one silver piece"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("LetTheEdgeGo")
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(data.p)
	arrays[Mesh.ARRAY_NORMAL] = _vectors(data.n)
	var uv := PackedVector2Array()
	for i in range(0,data.uv.size(),2):
		uv.append(Vector2(data.uv[i],data.uv[i+1]))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var colors := PackedColorArray()
	colors.resize(uv.size())
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(data.indices)
	var release := []
	release.resize(Mesh.ARRAY_MAX)
	release[Mesh.ARRAY_VERTEX] = _vectors(data.dp)
	release[Mesh.ARRAY_NORMAL] = _vectors(data.dn)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[release])
	mesh.surface_set_name(0,"Anwen Hand")
	mesh.set_meta("coin_face",_vectors(data.face)[0])
	var result := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS)
	if result != OK: push_error(error_string(result))
	quit(result)

func _vectors(values: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,values.size(),3):
		out.append(Vector3(values[i],values[i+1],values[i+2]))
	return out
