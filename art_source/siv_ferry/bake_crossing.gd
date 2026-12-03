extends "res://carrier_bake.gd"

func _initialize() -> void:
	var directory: String = OS.get_cmdline_user_args()[0]
	var body := _assembly("Waiting", ["CareLow","CareHigh"])
	body.resource_name = "Siv on the Open Road"
	var result := ResourceSaver.save(body,directory.path_join("siv_at_the_ferry.res"),ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		var pole := _assembly("Pole", [])
		pole.resource_name = "Siv’s ash carrying pole"
		result = ResourceSaver.save(pole,directory.path_join("siv_shoulder_yoke.res"),ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	quit(result)

func _assembly(source: String, shapes: Array) -> ArrayMesh:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://"+source+".json"))
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var poses: Array[Dictionary] = []
	for key: String in shapes:
		mesh.add_blend_shape(key)
		poses.append(JSON.parse_string(FileAccess.get_file_as_string("res://"+key+".json")))
	for surface: String in content:
		var original: Dictionary = content[surface]
		var rest := _xyz(original.p)
		var normal := _xyz(original.n)
		var uv := PackedVector2Array()
		for i in range(0,original.uv.size(),2):
			uv.append(Vector2(original.uv[i],original.uv[i+1]))
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = rest
		data[Mesh.ARRAY_NORMAL] = normal
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_INDEX] = PackedInt32Array(original.i)
		var blend_targets: Array = []
		for pose: Dictionary in poses:
			var moved := _xyz(pose[surface].p)
			var shifted := _xyz(pose[surface].n)
			for i in rest.size():
				moved[i] -= rest[i]
				shifted[i] -= normal[i]
			var delta := []
			delta.resize(Mesh.ARRAY_MAX)
			delta[Mesh.ARRAY_VERTEX] = moved
			delta[Mesh.ARRAY_NORMAL] = shifted
			blend_targets.append(delta)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,blend_targets)
		mesh.surface_set_name(mesh.get_surface_count()-1,surface)
		mesh.surface_set_material(mesh.get_surface_count()-1,_material(surface))
	return mesh
