extends RefCounted

## Open only the target sash on this instance of the compound village house.
## All other original glass, timber and plaster keep their native geometry.
var shell: MeshInstance3D
var original: ArrayMesh
var cleared: ArrayMesh
var changed := false

static func fit(house: Node3D):
	var actual := house.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if actual==null or not actual.mesh is ArrayMesh: return null
	var owner := new()
	owner.shell = actual
	owner.original = actual.mesh
	owner.cleared = owner._open_glazing()
	return owner if owner.cleared!=null else null

func show_child(available: bool) -> void:
	if not is_instance_valid(shell): return
	if available and shell.mesh==original:
		_swap(cleared)
		changed=true
	elif not available and changed:
		if shell.mesh==cleared: _swap(original)
		changed=false

func _swap(replacement: ArrayMesh) -> void:
	var finishes: Array[Material] = []
	for i in original.get_surface_count(): finishes.append(shell.get_surface_override_material(i))
	shell.mesh=replacement
	for i in finishes.size():
		if finishes[i]!=null: shell.set_surface_override_material(i,finishes[i])

func _open_glazing() -> ArrayMesh:
	var replacement := ArrayMesh.new()
	replacement.resource_name="Fold house with the original kitchen sash open to the room"
	var removed := 0
	for index in original.get_surface_count():
		var arrays := original.surface_get_arrays(index)
		var role := original.surface_get_name(index)
		if role=="glazing":
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var prior: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			var size_ := prior.size() if not prior.is_empty() else points.size()
			for j in range(0,size_,3):
				var a := j if prior.is_empty() else prior[j]
				var b := j+1 if prior.is_empty() else prior[j+1]
				var c := j+2 if prior.is_empty() else prior[j+2]
				var center := (points[a]+points[b]+points[c])/3.0
				# The west street-facing Window_Wide_Flat1 pane on this 
				# particular house is separate from its door and attic glass.
				if absf(center.x+1.42)<.38 and absf(center.z+1.89)<.023 and center.y>.98 and center.y<1.76:
					removed+=1
				else:
					keep.append(a)
					keep.append(b)
					keep.append(c)
			if removed==0 or keep.is_empty(): return null
			arrays[Mesh.ARRAY_INDEX]=keep
		replacement.add_surface_from_arrays(original.surface_get_primitive_type(index),arrays)
		replacement.surface_set_name(index,role)
		replacement.surface_set_material(index,original.surface_get_material(index))
	return replacement if removed>0 else null
