extends RefCounted
## Capture a native skin in the posed skeleton’s world space for standalone character art.

static func capture(body: MeshInstance3D, rig: Skeleton3D, source: Array) -> Array:
	var native_points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var native_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var stride := joints.size() / native_points.size()
	var binds: Array[Transform3D] = []
	var normal_frames: Array[Basis] = []
	for i in body.skin.get_bind_count():
		var bone := rig.find_bone(body.skin.get_bind_name(i))
		if bone < 0: bone = body.skin.get_bind_bone(i)
		var delta := rig.global_transform * rig.get_bone_global_pose(bone) * body.skin.get_bind_pose(i)
		binds.append(delta)
		normal_frames.append(delta.basis.inverse().transposed())
	var points := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in native_points.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for j in stride:
			var slot := i*stride + j
			var w := weights[slot]
			if w <= 0.0: continue
			var bone := joints[slot]
			p += binds[bone] * native_points[i] * w
			n += normal_frames[bone] * native_normals[i] * w
		points.append(p)
		norms.append(n.normalized())
	var arrays := source.duplicate()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	return arrays
