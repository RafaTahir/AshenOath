extends SceneTree
## Draw from the same native hand, rusted iron and posed finger vertices as wave one.
const ACTOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const ART := "res://assets/characters/wychwood_hunters/"

func _initialize() -> void:
	var figure := (load(ACTOR) as PackedScene).instantiate()
	var original := figure.find_child("M01_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	var iron := load(ART + "m01_wrist_iron.res") as ArrayMesh
	var fingers := load(ART + "m01_extra_knuckles.res") as ArrayMesh
	var broken := load(ART + "m01_split_ring_nail.res") as ArrayMesh
	var cut := iron.get_aabb().end.x + .024
	var skin_slot := int(fingers.get_meta("source_surface"))
	var original_mesh := original.mesh as ArrayMesh
	var idx_bytes: PackedByteArray = fingers.get_meta("retained_indices")
	var count := int(fingers.get_meta("retained_count"))
	var retained := PackedInt32Array()
	var step := int(idx_bytes.size() / count)
	for i in count:
		retained.append(idx_bytes.decode_u16(i * step) if step == 2 else idx_bytes.decode_u32(i * step))
	var parts := {}
	for i in original_mesh.get_surface_count():
		var arrays := original_mesh.surface_get_arrays(i)
		var indices: PackedInt32Array = retained if i == skin_slot else arrays[Mesh.ARRAY_INDEX]
		var part := _surface(arrays, indices, cut)
		if not part.i.is_empty(): parts["hand_%d" % i] = part
	for i in iron.get_surface_count():
		var arrays := iron.surface_get_arrays(i)
		parts["iron_%d" % i] = _surface(arrays, arrays[Mesh.ARRAY_INDEX], INF)
	var horn := broken.surface_get_arrays(0)
	parts.nail = _surface(horn, horn[Mesh.ARRAY_INDEX], INF)
	# The small third drawing keeps the skin below the lifted nail in frame.
	var skin := original_mesh.surface_get_arrays(skin_slot)
	var skin_points: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var fingertip := PackedInt32Array()
	for i in range(0,retained.size(),3):
		var a := skin_points[retained[i]]
		var b := skin_points[retained[i+1]]
		var c := skin_points[retained[i+2]]
		var mid := (a+b+c)/3.
		if mid.x < -.888 and mid.x > -.925 and mid.z > -.082 and mid.z < -.061:
			fingertip.append_array(retained.slice(i,i+3))
	parts.fingertip = _surface(skin, fingertip, INF)
	var base := fingers.surface_get_arrays(0)
	parts.rest = _surface(base, base[Mesh.ARRAY_INDEX], INF)
	var shapes := fingers.surface_get_blend_shape_arrays(0)
	var bent: PackedVector3Array = base[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = base[Mesh.ARRAY_NORMAL].duplicate()
	for i in bent.size():
		for target: int in [1, 3]:
			bent[i] += Vector3(shapes[target][Mesh.ARRAY_VERTEX][i])
			normals[i] += Vector3(shapes[target][Mesh.ARRAY_NORMAL][i])
		normals[i] = normals[i].normalized()
	base[Mesh.ARRAY_VERTEX] = bent
	base[Mesh.ARRAY_NORMAL] = normals
	parts.gather = _surface(base, base[Mesh.ARRAY_INDEX], INF)
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null:
		figure.free()
		quit(1)
		return
	file.store_string(JSON.stringify(parts))
	file.close()
	figure.free()
	quit()

func _surface(arrays: Array, indices: PackedInt32Array, cut: float) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var ids := {}
	var p: Array = []
	var n: Array = []
	var triangles := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var face := indices.slice(i, i + 3)
		if maxf(vertices[face[0]].x, maxf(vertices[face[1]].x, vertices[face[2]].x)) > cut: continue
		for j in face:
			if not ids.has(j):
				ids[j] = p.size()
				var v := vertices[j]
				var normal := normals[j]
				p.append([v.x, v.y, v.z])
				n.append([normal.x, normal.y, normal.z])
			triangles.append(ids[j])
	return {"p": p, "n": n, "i": Array(triangles)}
