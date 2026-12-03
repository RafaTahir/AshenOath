extends SceneTree
## Offline native bake. The standing figure already owns the eye and skin maps.

const SHAPES := ["BellAbove", "MothersHand", "ShieldEyes"]


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gaze.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Oren looking for the bell rope"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for key: String in SHAPES:
		mesh.add_blend_shape(key)
	for key: String in ["WarmEyes", "Brows", "UpperLids"]:
		var rest: Dictionary = data.Keeper[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var p := _vectors(rest.p)
		var n := _vectors(rest.n)
		arrays[Mesh.ARRAY_VERTEX] = p
		arrays[Mesh.ARRAY_NORMAL] = n
		var colors := PackedColorArray()
		if key == "UpperLids":
			colors.resize(p.size())
			colors.fill(Color.WHITE)
			arrays[Mesh.ARRAY_COLOR] = colors
		var uv := PackedVector2Array()
		for i in range(0, rest.uv.size(), 2):
			uv.append(Vector2(rest.uv[i], rest.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(rest.i)
		var poses: Array[Array] = []
		for shape: String in SHAPES:
			var delta := []
			delta.resize(Mesh.ARRAY_MAX)
			var part: Dictionary = data[shape][key]
			delta[Mesh.ARRAY_VERTEX] = _displacement(_vectors(part.p), p)
			delta[Mesh.ARRAY_NORMAL] = _displacement(_vectors(part.n), n)
			poses.append(delta)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, poses)
		mesh.surface_set_name(mesh.get_surface_count()-1, key)
	var code := ResourceSaver.save(mesh, OS.get_cmdline_user_args()[0], ResourceSaver.FLAG_COMPRESS)
	if code != OK:
		push_error(error_string(code))
	quit(code)


func _vectors(values: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, values.size(), 3):
		out.append(Vector3(values[i], values[i+1], values[i+2]))
	return out


func _displacement(target: PackedVector3Array, rest: PackedVector3Array) -> PackedVector3Array:
	for i in target.size():
		target[i] -= rest[i]
	return target
