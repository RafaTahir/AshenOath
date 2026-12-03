extends SceneTree

func _initialize() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://hands.json"))
	var earth := StandardMaterial3D.new()
	earth.resource_name = "Loam caught under a working nail"
	earth.vertex_color_use_as_albedo = true
	earth.vertex_color_is_srgb = true
	earth.roughness = .97
	var hands := Resource.new()
	hands.resource_name = "Mira's fingers after lifting fever roots"
	for side: String in source:
		var hand: Dictionary = source[side]
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var pigment := PackedColorArray()
		var slots := PackedInt32Array()
		var weights := PackedFloat32Array()
		for corner: Array in hand.corners:
			p.append(read_vec(corner[0]))
			n.append(read_vec(corner[1]))
			slots.append_array(PackedInt32Array(corner[2]))
			weights.append_array(PackedFloat32Array(corner[3]))
			pigment.append(Color("#291d16").lerp(Color("#65523b"), float(corner[4])))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = p
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = pigment
		arrays[Mesh.ARRAY_BONES] = slots
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(hand.indices)
		var mesh := ArrayMesh.new()
		mesh.resource_name = "Upper bed soil, " + ("left" if side == "l" else "right")
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, earth)
		mesh.set_meta(&"finger_binds", PackedStringArray(hand.palette))
		hands.set_meta(StringName("hand_" + side), mesh)
		print(mesh.resource_name, ": ", p.size(), " fitted corners")
	var error := ResourceSaver.save(hands, OS.get_cmdline_user_args()[0],
		ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	quit(error)

func read_vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
