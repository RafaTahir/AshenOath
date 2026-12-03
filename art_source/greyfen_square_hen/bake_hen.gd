extends SceneTree
## Offline native cooker. Each shape uses the same vertices as the standing bird.

func _vectors(f: FileAccess, count: int) -> PackedVector3Array:
	var values := f.get_buffer(count * 12).to_float32_array()
	var result := PackedVector3Array()
	result.resize(count)
	for i in count: result[i] = Vector3(values[i*3], values[i*3+1], values[i*3+2])
	return result

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0], FileAccess.READ)
	var spec: Dictionary = JSON.parse_string(f.get_line())
	var bird := ArrayMesh.new()
	bird.resource_name = "The square's russet hen"
	bird.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for label: String in spec.poses: bird.add_blend_shape(StringName(label))
	for part: Dictionary in spec.parts:
		var count := int(part.vertices)
		var base := []
		base.resize(Mesh.ARRAY_MAX)
		base[Mesh.ARRAY_VERTEX] = _vectors(f, count)
		base[Mesh.ARRAY_NORMAL] = _vectors(f, count)
		var colors := PackedColorArray()
		colors.resize(count)
		var rgb := f.get_buffer(count * 3)
		for i in count: colors[i] = Color8(rgb[3*i], rgb[3*i+1], rgb[3*i+2])
		base[Mesh.ARRAY_COLOR] = colors
		base[Mesh.ARRAY_INDEX] = f.get_buffer(int(part.indices) * 4).to_int32_array()
		var shapes: Array[Array] = []
		for _pose in spec.poses:
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = _vectors(f, count)
			shape[Mesh.ARRAY_NORMAL] = _vectors(f, count)
			shapes.append(shape)
		bird.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, shapes)
		var material := StandardMaterial3D.new()
		material.resource_name = part.name
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = float(part.roughness)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var index := bird.get_surface_count() - 1
		bird.surface_set_material(index, material)
		bird.surface_set_name(index, part.name)
	for id: String in spec.marks:
		var locations := PackedVector3Array()
		for xyz: Array in spec.marks[id]: locations.append(Vector3(xyz[0], xyz[1], xyz[2]))
		bird.set_meta(id, locations)
	var low: Array=spec.bounds[0]
	var high: Array=spec.bounds[1]
	var corner:=Vector3(low[0],low[1],low[2])
	bird.custom_aabb=AABB(corner,Vector3(high[0],high[1],high[2])-corner)
	var error := ResourceSaver.save(bird, args[1], ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK: push_error(error_string(error))
	else: print("Baked square hen: ", spec.total, " native triangles, ",spec.poses.size()," poses, bounds ", bird.get_aabb())
	quit(error)
