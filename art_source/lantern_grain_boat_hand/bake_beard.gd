extends SceneTree

const CATALOG := "res://data/prepared_actors.json"
const DONOR := "villager_human|res://assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb"
const DEST := "res://assets/characters/lantern_ferrymans_beard.res"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var donor: Node = load(str(catalog[DONOR].path)).instantiate()
	var body := donor.find_child("C06_MotionFittedAssembly", true, false) as MeshInstance3D
	var table := {}
	for i in body.skin.get_bind_count(): table[str(body.skin.get_bind_name(i))] = i
	var slots := PackedInt32Array()
	for bone: String in data.bones: slots.append(int(table.get(bone, -1)))
	var beard := _mesh(data.beard, slots, "Grain-boat hand — coarse forked beard", 0.91)
	var silt := _mesh(data.silt, slots, "Black silt caught in the beard tips", 0.52)
	donor.free()
	if beard == null or silt == null:
		quit(1)
		return
	beard.set_meta(&"hull_silt", silt)
	var err := ResourceSaver.save(beard, DEST, ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		print("Cooked ", DEST, " (", FileAccess.get_file_as_bytes(DEST).size(), " bytes), ", data.beard.verts.size(), " groom vertices and ", data.silt.verts.size(), " silt vertices.")
	else:
		push_error(error_string(err))
	quit(err)

func _mesh(data: Dictionary, slots: PackedInt32Array, title: String, roughness: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in data.verts.size():
		points.append(_v(data.verts[i]))
		normals.append(_v(data.normals[i]))
		var rgb := _v(data.colours[i])
		colours.append(Color(rgb.x, rgb.y, rgb.z))
		for j in 4:
			var slot := slots[int(data.bones[i][j])]
			var weight := float(data.weights[i][j])
			if weight > 0.0 and slot < 0:
				push_error("Missing C06 skin bind in " + title)
				return null
			bones.append(maxi(0, slot))
			weights.append(weight)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(data.indices)
	var material := StandardMaterial3D.new()
	material.resource_name = title
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic_specular = 0.24
	var mesh := ArrayMesh.new()
	mesh.resource_name = title
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh

func _v(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])
