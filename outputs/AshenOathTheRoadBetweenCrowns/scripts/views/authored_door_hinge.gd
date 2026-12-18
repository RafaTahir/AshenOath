extends RefCounted

static var _door_meshes: Dictionary = {}

static func open_authored_door(door: MeshInstance3D, leaf_source:ArrayMesh = null) -> void:
	if door.mesh == null or door.mesh.get_surface_count() < 2 or door.has_node("OpenDoorHinge"): return
	var source := door.mesh as ArrayMesh
	if source == null: return
	var materials: Array[Material] = []
	for i in range(source.get_surface_count()):
		materials.append(door.get_active_material(i))
	var key := source.get_rid()
	if not _door_meshes.has(key):
		var frame := ArrayMesh.new()
		var leaf := ArrayMesh.new()
		for i in range(source.get_surface_count()):
			var arrays:=source.surface_get_arrays(i)
			if i==1 and leaf_source!=null:
				# The vestibule has a door, a heraldic plaque and a tiled roof
				# sharing one material. Only move the low door, whose authored
				# geometry is shared exactly with the standalone entry leaf.
				var stationary:=_above_leaf(arrays,leaf_source)
				if stationary.is_empty():return
				frame.add_surface_from_arrays(source.surface_get_primitive_type(i),stationary)
				leaf.add_surface_from_arrays(leaf_source.surface_get_primitive_type(i),leaf_source.surface_get_arrays(1))
			else:
				var mesh:=leaf if i == 1 else frame
				mesh.add_surface_from_arrays(source.surface_get_primitive_type(i),arrays)
		_door_meshes[key] = [frame,leaf]
	var parts: Array = _door_meshes[key]
	for i in materials.size():door.set_surface_override_material(i,null)
	door.mesh = parts[0]
	var surface := 0
	for i in range(materials.size()):
		if i == 1 and leaf_source==null: continue
		door.set_surface_override_material(surface,materials[i]); surface += 1
	var hinge := Node3D.new(); hinge.name = "OpenDoorHinge"
	var leaf := MeshInstance3D.new(); leaf.mesh = parts[1]
	hinge.position.x = leaf.mesh.get_aabb().position.x
	leaf.position.x = -hinge.position.x
	leaf.material_override = materials[1]
	leaf.cast_shadow = door.cast_shadow
	door.add_child(hinge); hinge.add_child(leaf)
	hinge.rotation.y = PI*0.5

static func _above_leaf(arrays:Array,template:ArrayMesh) -> Array:
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indexes:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var kept:=PackedInt32Array()
	for i in range(0,indexes.size(),3):
		if points[indexes[i]].y>3.:
			kept.append(indexes[i])
			kept.append(indexes[i+1])
			kept.append(indexes[i+2])
	var triangles:PackedInt32Array=template.surface_get_arrays(1)[Mesh.ARRAY_INDEX]
	if indexes.size()-kept.size()!=triangles.size() or kept.is_empty():
		push_error("Vargan vestibule no longer matches the fitted oak leaf")
		return []
	arrays[Mesh.ARRAY_INDEX]=kept
	return arrays
