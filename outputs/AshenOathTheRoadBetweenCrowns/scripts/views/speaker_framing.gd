extends RefCounted

static func bounds(visual_owner: Node, actor: Node3D) -> AABB:
	var combined := AABB()
	var found := false
	var meshes: Array[Node] = visual_owner.find_children("*", "MeshInstance3D", true, false)
	if visual_owner is MeshInstance3D:
		meshes.push_front(visual_owner)
	for raw in meshes:
		var mesh := raw as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree() or str(mesh.name).to_lower().contains("shadow"):
			continue
		var bounds: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		combined = combined.merge(bounds) if found else bounds
		found = true
	return combined if found else AABB(actor.global_position + Vector3(-0.35, 0, -0.35), Vector3(0.7, 1.7, 0.7))
