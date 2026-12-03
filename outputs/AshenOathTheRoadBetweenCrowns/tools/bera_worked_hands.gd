extends RefCounted

## Apply Bera's knuckles before posing either of her authored appearances.
## Both the vertices and centres are expressed in the source mesh's bind space.
static func shape(body: MeshInstance3D, surface_index: int, arrays: Array) -> void:
	if body.mesh.surface_get_name(surface_index) != "Widow_Elna_MI_Peasant": return
	var joints := PackedVector3Array()
	for i in body.skin.get_bind_count():
		var name := String(body.skin.get_bind_name(i)).split("_")
		if name.size() == 3 and name[0] in ["index", "middle", "ring", "pinky"] and name[1] in ["02", "03"] and name[2] in ["l", "r"]:
			joints.append(body.skin.get_bind_pose(i).affine_inverse().origin)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		if absf(vertices[i].x) < .49: continue
		var nearest := INF
		for center in joints:
			nearest = minf(nearest, vertices[i].distance_squared_to(center))
		if nearest < .017 * .017:
			var swelling := .0028 * (1.0 - smoothstep(.006, .017, sqrt(nearest)))
			vertices[i] += normals[i] * swelling
	arrays[Mesh.ARRAY_VERTEX] = vertices
