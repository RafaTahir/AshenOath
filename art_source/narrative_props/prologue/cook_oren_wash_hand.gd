extends SceneTree
## Bake the posed hand, its painted nail and the original linen cuff.

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://hand.json"))
	var mesh := ArrayMesh.new()
	var poses: Dictionary = {}
	if FileAccess.file_exists("res://thumb.json"):
		poses = JSON.parse_string(FileAccess.get_file_as_string("res://thumb.json"))
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
		for pose_name: String in poses:
			mesh.add_blend_shape(pose_name)
	for name: String in data:
		var surface: Dictionary = data[name]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vectors(surface.pos)
		arrays[Mesh.ARRAY_NORMAL] = vectors(surface.norm)
		arrays[Mesh.ARRAY_COLOR] = vertex_colours(surface.color)
		var uv := PackedVector2Array()
		for i in range(0, surface.uv.size(), 2):
			uv.append(Vector2(surface.uv[i], surface.uv[i + 1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(surface.idx)
		var shapes: Array[Array] = []
		for pose_name: String in poses:
			var shape: Array = []
			shape.resize(Mesh.ARRAY_MAX)
			var delta: Dictionary = poses[pose_name].get(name, {})
			if delta.is_empty():
				var zero := PackedVector3Array()
				zero.resize(arrays[Mesh.ARRAY_VERTEX].size())
				shape[Mesh.ARRAY_VERTEX] = zero
				shape[Mesh.ARRAY_NORMAL] = zero
			else:
				shape[Mesh.ARRAY_VERTEX] = vectors(delta.pos)
				shape[Mesh.ARRAY_NORMAL] = vectors(delta.norm)
			shapes.append(shape)
		if name == "wet_paint" and not poses.is_empty():
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			mesh.set_meta("clean_rim", centre(points))
			for pose_index in shapes.size():
				var delta: PackedVector3Array = shapes[pose_index][Mesh.ARRAY_VERTEX]
				mesh.set_meta(mesh.get_blend_shape_name(pose_index), centre(points) + centre(delta))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		var index := mesh.get_surface_count() - 1
		mesh.surface_set_name(index, name.capitalize())
		mesh.surface_set_material(index, make_material(name))

	var destination := OS.get_cmdline_user_args()[0]
	var error := ResourceSaver.save(mesh, destination, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Oren's hand with ", mesh.get_surface_count(), " surfaces to ", destination)
	quit(int(error))

func centre(points: PackedVector3Array) -> Vector3:
	var total := Vector3.ZERO
	for point in points: total += point
	return total / points.size()

func vectors(components: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in range(0, components.size(), 3):
		result.append(Vector3(components[i], components[i + 1], components[i + 2]))
	return result

func vertex_colours(components: Array) -> PackedColorArray:
	var result := PackedColorArray()
	for i in range(0, components.size(), 3):
		result.append(Color(components[i], components[i + 1], components[i + 2]))
	return result

func make_material(name: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = name.capitalize()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.94
	match name:
		"skin":
			material.roughness = 0.59
		"nail":
			material.roughness = 0.43
		"wet_paint":
			material.roughness = 0.24
		"turned_flax":
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var image_path := ""
	if name == "skin":
		image_path = "res://skin.png"
	elif name == "turned_flax":
		image_path = "res://linen.png"
	if not image_path.is_empty():
		var image := Image.load_from_file(image_path)
		image.convert(Image.FORMAT_L8)
		image.generate_mipmaps()
		material.albedo_texture = ImageTexture.create_from_image(image)
	return material
