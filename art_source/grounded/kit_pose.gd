extends RefCounted
## Offline only. Freeze the final modifier matrices at the skeleton signal.
## Resolve skin and morphs later, out of the physics and render callbacks.
var rig: Skeleton3D
var hero: CharacterBody3D
var viewer: SceneTree
var anchor: Node3D
var plate: Array[Transform3D] = []
var surfaces: Array[Dictionary] = []
var bodies := {}
var samples := {}
var path: String
var mark: Callable

func begin(scene: SceneTree) -> void:
	viewer = scene
	hero = scene.game.player
	rig = hero.animation_driver.get_skeleton()
	anchor = hero.sheathed_sword_visual
	path = scene.base + "out/" + scene.label + "-rig"
	mark = func() -> void:
		plate.clear()
		for i in rig.get_bone_count():
			plate.append(rig.global_transform * rig.get_bone_global_pose(i))
	rig.skeleton_updated.connect(mark)
	for mesh: MeshInstance3D in hero.find_children("*","MeshInstance3D",true,false):
		if mesh.skin == null or not mesh.mesh is ArrayMesh or mesh.get_node_or_null(mesh.skeleton) != rig:
			continue
		# Never count equipment as part of Kael's anatomy.
		if not mesh.name in [&"P01_MotionFittedAssembly", &"TravellingCloak", &"GroundedFit"]:
			continue
		_bind(mesh)
	viewer.note(["motion measurements",bodies.keys()])

func _bind(mesh: MeshInstance3D) -> void:
	var skin := mesh.skin
	var joints := PackedInt32Array()
	var binds: Array[Transform3D] = []
	var labels := []
	for i in skin.get_bind_count():
		var k := rig.find_bone(skin.get_bind_name(i))
		if k < 0: k = skin.get_bind_bone(i)
		if k < 0:
			push_error("Joint missing on "+mesh.name)
			return
		joints.append(k)
		binds.append(skin.get_bind_pose(i))
		labels.append(str(rig.get_bone_name(k)))
	for s in mesh.mesh.get_surface_count():
		var part := str(mesh.name)+"-"+str(s)
		var a := mesh.mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_BONES] == null:
			continue
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var names: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var unit := int(float(names.size())/float(points.size()))
		if indices.is_empty():
			for i in points.size(): indices.append(i)
		var shape_data := mesh.mesh.surface_get_blend_shape_arrays(s)
		var f := FileAccess.open(path+"-"+part+".verts",FileAccess.WRITE)
		f.store_buffer(points.to_byte_array())
		f.store_buffer(names.to_byte_array())
		f.store_buffer(weights.to_byte_array())
		f.store_buffer(indices.to_byte_array())
		for shape: Array in shape_data:
			var variant: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
			f.store_buffer(variant.to_byte_array())
		f.close()
		bodies[part] = {"labels":labels,"count":points.size(),"unit":unit,"indices":indices.size(),
			"morphs":shape_data.size(),"relative":mesh.mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE}
		surfaces.append({"name":part,"node":mesh,"binds":binds,"joints":joints})

func sample(label: String) -> void:
	if plate.is_empty():
		push_error("Missing skin matrices at "+label)
		return
	var ref := anchor.global_transform.affine_inverse()
	var grouped := {}
	for row: Dictionary in surfaces:
		var part := row.node as MeshInstance3D
		if not is_instance_valid(part) or not part.is_visible_in_tree() or part.layers == 0:
			continue
		var poses := PackedVector3Array()
		for i in row.joints.size():
			var bone: Transform3D = ref * plate[row.joints[i]] * row.binds[i]
			poses.append_array([bone.basis.x, bone.basis.y, bone.basis.z, bone.origin])
		var f := FileAccess.open(path+"-"+label+"-"+row.name+".joint",FileAccess.WRITE)
		f.store_buffer(poses.to_byte_array())
		f.close()
		var values := []
		for i in bodies[row.name].morphs:
			values.append(part.get_blend_shape_value(i))
		grouped[row.name] = values
	var mount: Node3D = hero.bow_quiver_visual
	samples[label]={"parts":grouped,"quiver":mount.is_visible_in_tree(),"bow":hero.bow_back_visual.is_visible_in_tree(),
		"mount":str(ref*mount.global_transform)}

func finish() -> void:
	rig.skeleton_updated.disconnect(mark)
	mark = Callable()
	if surfaces.is_empty() or samples.is_empty():
		push_error("No carried motion samples")
	var f := FileAccess.open(path+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"bind":bodies,"poses":samples}))
	f.close()
	surfaces.clear()
	viewer.note(["moving surfaces",bodies.keys(),samples.keys()])
