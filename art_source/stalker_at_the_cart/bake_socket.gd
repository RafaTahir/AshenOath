extends SceneTree

## Transfer the original face weights onto the ordered binds of the native
## runtime skin. The living model supplies all animation and deformation.
const ACTOR := "res://assets_external/characters_prepared/monsters/9b917237c5f1da73cb1ee634.scn"
const DEST := "res://assets/characters/wychwood_hunters/m02_closed_eye.res"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child("Body_lod0", true, false) as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var slots := {}
	for i in body.skin.get_bind_count():
		var joint := body.skin.get_bind_name(i)
		if joint.is_empty() and body.skin.get_bind_bone(i) >= 0:
			joint = rig.get_bone_name(body.skin.get_bind_bone(i))
		slots[str(joint)] = i
	actor.free()
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The pale seam on the cart Stalker’s left cheek"
	for part: String in ["folds", "hairs"]:
		var sculpt := SurfaceTool.new()
		sculpt.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tissue := StandardMaterial3D.new()
		tissue.resource_name = "Settled eyelids and old pale seam" if part == "folds" else "Moss-dark hair pressed back from the fold"
		tissue.vertex_color_use_as_albedo = true
		tissue.vertex_color_is_srgb = true
		tissue.roughness = .91
		tissue.metallic_specular = .18
		tissue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sculpt.set_material(tissue)
		for triangle: Array in data[part]:
			for raw: Variant in triangle:
				var i := int(raw)
				var bindings := PackedInt32Array()
				for k in 4:
					var bone: String = data.names[int(data.slots[i][k])]
					if float(data.weights[i][k]) > 0.0 and not slots.has(bone):
						push_error("Missing retained Stalker joint: " + bone)
						quit(1)
						return
					bindings.append(int(slots.get(bone, 0)))
				var pigment: Array = data.colors[i]
				sculpt.set_color(Color(pigment[0],pigment[1],pigment[2],pigment[3]))
				sculpt.set_bones(bindings)
				sculpt.set_weights(PackedFloat32Array(data.weights[i]))
				sculpt.set_normal(_vector(data.normals[i]))
				sculpt.add_vertex(_vector(data.points[i]))
		sculpt.index()
		sculpt.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count()-1, "ClosedSocketFolds" if part == "folds" else "SweptCheekNap")
	for key: String in data.marks:
		var record: Dictionary = data.marks[key]
		var contact := {"point":_vector(record.point), "normal":_vector(record.normal), "binds":record.binds}
		mesh.set_meta(key, contact)
		print(key, " ", contact)
	var result := ResourceSaver.save(mesh, DEST, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	quit(result)

func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
