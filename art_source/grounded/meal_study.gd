extends RefCounted
## Frame both the underside and top of a meal against the skinned hands.
## Read the post-modifier pose before Godot restores the incoming animation.
func study(session) -> void:
	var viewer:SceneTree = session.host
	var rig:Skeleton3D = session.rig
	var driver = session.driver
	var frames := {}
	var record := func() -> void:
		for i in rig.get_bone_count():
			frames[i] = rig.global_transform * rig.get_bone_global_pose(i)
	rig.skeleton_updated.connect(record)
	driver.set_life_activity("eat")
	driver.set_activity_prop("bread")
	await session.tick(32,19)
	var samples := {}
	for index in 8:
		var state := "low" if index<4 else "lift"
		var md = driver.life_modifier
		md.elapsed = .6 if index<4 else 2.74
		await session.tick(3,3)
		var tool:BoneAttachment3D=md.tool
		if not is_instance_valid(tool) or not tool.is_visible_in_tree():
			push_error("No visible meal on "+session.id)
			break
		var item:=tool.get_child(0).get_child(0) as MeshInstance3D
		var offset:Transform3D=frames[tool.bone_idx]*tool.get_child(0).transform*item.transform
		var point:Vector3=offset*item.mesh.get_aabb().get_center()
		var eye: Camera3D = session.eye
		var direction := [Vector3(0.2,.68,1.),Vector3(1.,-.18,.16),Vector3(.23,-.32,1.),Vector3(.66,.14,1.)][index%4] as Vector3
		eye.size=.49 if index%4!=3 else 1.04
		if index%4==3:point=point.lerp(Vector3(0,1.49,0),.57)
		eye.position=point+direction.normalized()*3.
		eye.look_at(point)
		if index%4==0:
			session.describe_grip()
			var palm:Vector3=offset.affine_inverse()*(frames[tool.bone_idx]*md.carry_arms["l" if tool.bone_name==&"hand_l" else "r"].palm)
			samples[state]={"mesh_to_world":str(offset),"palm":str(palm),"grasp":session.report.eating,"bounds":str(item.mesh.get_aabb())}
			_sample_palm(session,frames,offset,state)
		await viewer.process_frame
		await session.capture(index,state+str(index))
	rig.skeleton_updated.disconnect(record)
	session.picture.save_png(viewer.base+"evidence/"+viewer.rendering+"-"+session.id+".png")
	var f:=FileAccess.open(viewer.base+"out/"+viewer.rendering+"-"+session.id+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(samples,"  "))
	f.close()
	if not session.faults.is_empty():push_error(str(session.faults))

func _sample_palm(session,frames:Dictionary,offset:Transform3D,state:String) -> void:
	var rig:Skeleton3D=session.rig
	var path:String=session.host.base+"out/"+session.host.rendering+"-"+session.id+"-"+state+".csv"
	var file:=FileAccess.open(path,FileAccess.WRITE)
	var to_food:=offset.affine_inverse()
	for mesh:MeshInstance3D in session.actor.find_children("*","MeshInstance3D",true,false):
		if not mesh.skin or not mesh.mesh or not mesh.visible:continue
		for s in mesh.mesh.get_surface_count():
			var arrays:=mesh.mesh.surface_get_arrays(s)
			if arrays[Mesh.ARRAY_BONES]==null:continue
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
			var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
			var count:=int(float(bones.size())/vertices.size())
			var bind_poses:={}
			var names:={}
			for i in mesh.skin.get_bind_count():
				var k:=mesh.skin.get_bind_bone(i)
				if k<0:k=rig.find_bone(mesh.skin.get_bind_name(i))
				if k<0:continue
				bind_poses[i]=to_food*frames[k]*mesh.skin.get_bind_pose(i)
				names[i]=str(rig.get_bone_name(k))
			for j in vertices.size():
				var point:=Vector3.ZERO
				var dominant:=""
				var weight:=.0
				for k in count:
					var entry:=j*count+k
					var bone:=bones[entry]
					if not bind_poses.has(bone) or weights[entry]<.0001:continue
					point+=bind_poses[bone]*vertices[j]*weights[entry]
					if weights[entry]>weight:
						weight=weights[entry]
						dominant=names[bone]
				if weight>0 and point.length_squared()<.126:
					file.store_csv_line([str(mesh.name),dominant,str(point.x),str(point.y),str(point.z)])
	file.close()
