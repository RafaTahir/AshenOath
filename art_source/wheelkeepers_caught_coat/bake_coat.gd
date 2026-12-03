extends SceneTree

func v3(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func _initialize() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://coat.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The wheelkeeper's belted work coat"
	for label: String in source.surfaces:
		var surface: Dictionary = source.surfaces[label]
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for p: Array in surface.p:
			vertices.append(v3(p))
		for c: Array in surface.c:
			colors.append(Color(c[0],c[1],c[2]).srgb_to_linear())
		normals.resize(vertices.size())
		for i in range(0,surface.i.size(),3):
			var a := int(surface.i[i])
			var b := int(surface.i[i+1])
			var c := int(surface.i[i+2])
			var n := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
			for j: int in [a,b,c]:
				normals[j] += n
			indices.append_array(PackedInt32Array([a,c,b]))
		for i in normals.size():
			normals[i] = normals[i].normalized()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = .96 if label == "WheelkeepersWool" else .77
		mat.metallic = .68 if label == "BeltIron" else 0.
		mat.resource_name = label
		mesh.surface_set_name(mesh.get_surface_count()-1,label)
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	for key: String in source.marks:
		mesh.set_meta(key,v3(source.marks[key]))
	var out := OS.get_cmdline_user_args()[0]
	var err := ResourceSaver.save(mesh,out,ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	quit(0 if err == OK else 1)
