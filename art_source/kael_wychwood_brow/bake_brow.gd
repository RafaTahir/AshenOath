extends SceneTree

const KEY := "kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const OUT := "res://assets/characters/kaels_wychwood_sweat.res"


func _initialize() -> void:
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(models[KEY].path)).instantiate()
	var body := actor.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	var binds := {}
	for i in body.skin.get_bind_count():
		binds[str(body.skin.get_bind_name(i))] = i
	# Identify the original face surface even when the derivative cooker renames its material.
	var brow_triangle: Array = input.marks.inside
	var representative := _v(brow_triangle[0].p)
	var best_distance := 0.00000025
	var face_index := -1
	for i in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			var distance := vertex.distance_squared_to(representative)
			if distance < best_distance:
				best_distance = distance
				face_index = i
	actor.free()
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Sweat caught above Kael's left brow"
	mesh.set_meta("face_surface", face_index)
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := 0
	for band: Array in input.tracks:
		for v: Dictionary in band:
			var indices := PackedInt32Array([0,0,0,0])
			var weights := PackedFloat32Array([0,0,0,0])
			for i in v.skin.size():
				indices[i] = int(binds[input.joints[int(v.skin[i][0])]])
				weights[i] = float(v.skin[i][1])
			surf.set_bones(indices)
			surf.set_weights(weights)
			surf.set_color(Color(1.,1.,1.,v.coverage))
			surf.set_uv(Vector2(v.uv[0],v.uv[1]))
			surf.set_normal(_v(v.n))
			surf.add_vertex(_v(v.p))
		for row in 12:
			for col in 4:
				var corner := offset + row*5 + col
				for i: int in [0,1,5,1,6,5]: surf.add_index(corner+i)
		offset += band.size()
	surf.commit(mesh)
	for key: String in input.marks:
		var corners := []
		for corner: Dictionary in input.marks[key]:
			var joints := PackedInt32Array()
			var weights := PackedFloat32Array()
			for pair: Array in corner.skin:
				joints.append(int(binds[input.joints[int(pair[0])]]))
				weights.append(float(pair[1])*float(corner.factor))
			corners.append({"point":_v(corner.p),"normal":_v(corner.n),"joints":joints,"weights":weights})
		mesh.set_meta(key,corners)
	var result := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if result != OK: push_error(error_string(result))
	quit(result)


func _v(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])
