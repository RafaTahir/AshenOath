extends SceneTree
## The carter keeps the materials of his gate model. Only his burial poses
## are new, so the face, work clothes and cap share the same original finish.

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	var model := ArrayMesh.new()
	model.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var poses := ["TouchPeak", "ClearBrow", "Pause", "Clutch"]
	for pose in poses: model.add_blend_shape(pose)
	var bounds := AABB()
	for label: String in data.poses.Wearing:
		var donor: Dictionary = data.poses.Wearing[label]
		var vertices := _vectors(donor.p)
		var normals := _vectors(donor.n)
		var uv := PackedVector2Array()
		for i in range(0, donor.uv.size(), 2): uv.append(Vector2(donor.uv[i], donor.uv[i+1]))
		var base := []
		base.resize(Mesh.ARRAY_MAX)
		base[Mesh.ARRAY_VERTEX] = vertices
		base[Mesh.ARRAY_NORMAL] = normals
		base[Mesh.ARRAY_TEX_UV] = uv
		base[Mesh.ARRAY_INDEX] = PackedInt32Array(donor.i)
		for v in vertices: bounds = bounds.expand(v)
		var blends: Array[Array] = []
		for pose: String in poses:
			var part: Dictionary = data.poses[pose][label]
			var delta := _vectors(part.p)
			var turned := _vectors(part.n)
			for i in delta.size():
				bounds = bounds.expand(delta[i])
				delta[i] -= vertices[i]
				turned[i] -= normals[i]
			var blend := []
			blend.resize(Mesh.ARRAY_MAX)
			blend[Mesh.ARRAY_VERTEX] = delta
			blend[Mesh.ARRAY_NORMAL] = turned
			blends.append(blend)
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, blends)
		model.surface_set_name(model.get_surface_count() - 1, label)
	for pose: String in data.marks:
		var p: Array = data.marks[pose]
		model.set_meta(pose, Vector3(p[0], p[1], p[2]))
	model.custom_aabb = bounds.grow(.01)
	model.resource_name = "The gate carter removes his cap beside Bram and Sella"
	var result := ResourceSaver.save(model, OS.get_cmdline_user_args()[0], ResourceSaver.FLAG_COMPRESS)
	print("Carter's cap: ", error_string(result), ", ", data.marks)
	quit(result)

func _vectors(input: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(0, input.size(), 3): points.append(Vector3(input[i], input[i+1], input[i+2]))
	return points
