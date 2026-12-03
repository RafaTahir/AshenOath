extends "res://palette.gd"

## Both targets are complete, absolute poses of the very same prone boy.
func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://figure.json"))
	var face := ArrayMesh.new()
	face.resource_name = "Oren looking up from the painted crow"
	face.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	face.add_blend_shape("LookUp")
	face.add_blend_shape("Smile")
	var bounds := AABB(Vector3.ZERO,Vector3.ZERO)
	for key: String in data.parts:
		var section: Dictionary = data.parts[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _vectors(section.p)
		arr[Mesh.ARRAY_NORMAL] = _vectors(section.n)
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array(section.i)
		var uv := PackedVector2Array()
		for j in range(0,section.uv.size(),2):
			uv.append(Vector2(section.uv[j],section.uv[j+1]))
		arr[Mesh.ARRAY_TEX_UV] = uv
		if section.has("color"):
			var colors := PackedColorArray()
			for j in range(0,section.color.size(),3):
				colors.append(Color(section.color[j],section.color[j+1],section.color[j+2]))
			arr[Mesh.ARRAY_COLOR] = colors
		var shapes: Array[Array] = []
		for pose: String in ["LookUp","Smile"]:
			var target: Dictionary = data.targets[pose][key]
			var variant := []
			variant.resize(Mesh.ARRAY_MAX)
			variant[Mesh.ARRAY_VERTEX] = _vectors(target.p)
			variant[Mesh.ARRAY_NORMAL] = _vectors(target.n)
			shapes.append(variant)
			for point: Vector3 in variant[Mesh.ARRAY_VERTEX]:
				bounds = bounds.expand(point)
		for point: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			bounds = bounds.expand(point)
		face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,shapes)
		var id := face.get_surface_count()-1
		face.surface_set_name(id,key)
		face.surface_set_material(id,_finish(key))
	face.custom_aabb = bounds.grow(.001)
	for key: String in data.marks:
		var v: Array = data.marks[key]
		face.set_meta(key,Vector3(v[0],v[1],v[2]))
	var err := ResourceSaver.save(face,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Oren under the wagon ",error_string(err),", bounds ",bounds,", actual contacts ",data.marks)
	quit(err)

func _finish(key: String) -> StandardMaterial3D:
	if key == "BrushMouth":
		var mouth := StandardMaterial3D.new()
		mouth.resource_name = "Lip shadow, tongue and incisor edges"
		mouth.vertex_color_use_as_albedo = true
		mouth.vertex_color_is_srgb = true
		mouth.roughness = .58
		mouth.metallic_specular = .33
		return mouth
	if key == "WagonPaint":
		var paint := StandardMaterial3D.new()
		paint.resource_name = "Sella's black cart paint"
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = .54
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		return paint
	if key == "ShoulderJoin":
		var flax := _material("GoodShirt")
		# The old brush insert's linen colours are authored on its vertices.
		# Keep the gathered join close to that faded flax where they meet.
		flax.albedo_color = Color("#aa9e86")
		return flax
	return _material(key)
