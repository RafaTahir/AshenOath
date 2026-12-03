extends "res://bake_water_carrier.gd"
## Author-time-only. Reuse the waiting figure's original materials, including
## the same wood grain, iron roughness and shallow meniscus on its two pails.

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for id: String in ["siv_through_the_gate","siv_spare_pail"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://%s.json"%id))
		var mesh := ArrayMesh.new()
		mesh.resource_name = "Siv going ahead with the fuller pail" if id == "siv_through_the_gate" else "Siv's right pail by the grip"
		for key: String in data.parts:
			var part: Dictionary = data.parts[key]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = _xyz(part.p)
			arrays[Mesh.ARRAY_NORMAL] = _xyz(part.n)
			var uv := PackedVector2Array()
			for i in range(0,part.uv.size(),2):
				uv.append(Vector2(part.uv[i],part.uv[i+1]))
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var index := mesh.get_surface_count()-1
			mesh.surface_set_name(index,key)
			mesh.surface_set_material(index,_material(key))
		for mark: String in data.marks:
			var p: Array = data.marks[mark]
			mesh.set_meta(mark,Vector3(p[0],p[1],p[2]))
		var error := ResourceSaver.save(mesh,folder.path_join(id+".res"),ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
		if error != OK:
			push_error(error_string(error))
			quit(error)
			return
		print("Baked ",id," ",mesh.get_aabb())
	quit()
