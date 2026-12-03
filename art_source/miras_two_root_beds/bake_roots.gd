extends SceneTree

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://roots.json"))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.resource_name = "Dry skin and pale earth"
	material.roughness = 0.93
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	surface.set_material(material)
	for i in data.vertices.size():
		var color: Array = data.colors[i]
		surface.set_color(Color(color[0],color[1],color[2]))
		surface.add_vertex(_vec(data.vertices[i]))
	for face: Array in data.triangles:
		for i: int in face: surface.add_index(i)
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.resource_name = "Two roots from the upper bed"
	for key: String in data.marks:
		if key.ends_with("_weights"):
			var bindings: Array[Dictionary] = []
			for row: Dictionary in data.marks[key]:
				bindings.append({"bone":StringName(row.bone),"weight":row.weight,"pos":_vec(row.pos),"out":_vec(row.out),"distal":_vec(row.distal)})
			mesh.set_meta(key,bindings)
		else:
			mesh.set_meta(key,_vec(data.marks[key]))
	quit(ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS))

func _vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])
