extends "res://palette.gd"
## Offline native figure. Both normalized targets are absolute poses.
func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://wave.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Oren at the back of the departing wagon"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("LiftHand")
	mesh.add_blend_shape("Wave")
	var bounds := AABB(Vector3.ZERO, Vector3.ZERO)
	for key: String in data.parts:
		var part: Dictionary = data.parts[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(part.p)
		arrays[Mesh.ARRAY_NORMAL] = _vectors(part.n)
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2):
			uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		if part.has("color"):
			var colors := PackedColorArray()
			for i in range(0,part.color.size(),3):
				colors.append(Color(part.color[i],part.color[i+1],part.color[i+2]))
			arrays[Mesh.ARRAY_COLOR] = colors
		var poses: Array[Array] = []
		for name_: String in ["LiftHand","Wave"]:
			var target: Dictionary = data.targets[name_][key]
			var moved := []
			moved.resize(Mesh.ARRAY_MAX)
			moved[Mesh.ARRAY_VERTEX] = _vectors(target.p)
			moved[Mesh.ARRAY_NORMAL] = _vectors(target.n)
			poses.append(moved)
			for point: Vector3 in moved[Mesh.ARRAY_VERTEX]:
				bounds = bounds.expand(point)
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			bounds = bounds.expand(point)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, poses)
		var index := mesh.get_surface_count()-1
		mesh.surface_set_name(index,key)
		mesh.surface_set_material(index,_material(key))
	mesh.custom_aabb = bounds.grow(.001)
	for key: String in data.marks:
		var v: Array = data.marks[key]
		mesh.set_meta(key, Vector3(v[0],v[1],v[2]))
	var result := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		print("Oren wagon figure: ",mesh.get_surface_count()," surfaces, bounds ",bounds,", contacts ",data.marks)
	else:
		push_error(error_string(result))
	quit(result)
