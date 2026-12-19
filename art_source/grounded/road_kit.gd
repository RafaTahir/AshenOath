extends RefCounted

## Calibrate the fit of the actual game loadout in the same animation pose.
## This file is outside the export. No saved item or pose is substituted.
func study(viewer: SceneTree) -> void:
	var player:CharacterBody3D=viewer.game.player
	await viewer.stage(Vector3(0,.17,7.8))
	viewer.paused=true
	var eye:=Camera3D.new()
	eye.fov=36.
	viewer.root.add_child(eye)
	eye.make_current()
	var anchor:Node3D=player.sheathed_sword_visual
	var local:=player.global_transform.affine_inverse()
	viewer.note(["mount",local*anchor.global_transform,player.equipment_loadout.is_drawn()])
	var rig:Skeleton3D=player.animation_driver.get_skeleton()
	var rig_space:=local*rig.global_transform
	for joint:String in ["spine_01","spine_03","upperarm_l","upperarm_r","neck_01","head","thigh_l","pelvis"]:
		var index:=rig.find_bone(joint)
		if index>=0:viewer.note([joint,(rig_space*rig.get_bone_global_pose(index)).origin])
	for held:Node3D in [anchor,player.bow_quiver_visual,player.bow_back_visual]:
		for part:MeshInstance3D in held.find_children("*","MeshInstance3D",true,false):
			if not part.is_visible_in_tree() or not part.mesh: continue
			var tr:=anchor.global_transform.affine_inverse()*part.global_transform
			var base:Node3D=held
			if held==anchor:
				base=part
				while base.get_parent()!=anchor:base=base.get_parent()
			var item:=base.global_transform.affine_inverse()*part.global_transform
			var extents:=item*part.get_aabb()
			var sample:=FileAccess.open(viewer.base+"out/"+viewer.label+"-"+str(base.name)+"-"+str(part.name)+".bin",FileAccess.WRITE)
			var triangles:=FileAccess.open(viewer.base+"out/"+viewer.label+"-"+str(base.name)+"-"+str(part.name)+".faces",FileAccess.WRITE)
			var offset:=0
			for i in part.mesh.get_surface_count():
				var mat:=part.get_active_material(i)
				if mat is StandardMaterial3D:viewer.note(["layer",part.name,i,mat.resource_name,mat.albedo_color,mat.albedo_texture!=null,mat.metallic,mat.roughness])
				var faces:PackedInt32Array=part.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
				for j in faces.size():faces[j]+=offset
				triangles.store_buffer(faces.to_byte_array())
				var pts:PackedVector3Array=part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				offset+=pts.size()
				sample.store_buffer((tr*pts).to_byte_array())
			triangles.close()
			sample.close()
			viewer.note([part.name,base.name,extents,tr*part.get_aabb(),local*part.global_transform*part.get_aabb()])
			if part.name=="ScabbardBody":viewer.note(["toe",base.name,local*base.global_position,local*base.to_global(Vector3(0,-.855,0))])
	# Camera positions are hero-local, independent of the direction of travel.
	for pair:Array in [["rear",Vector3(0,1.39,2.32)],["side",Vector3(2.44,1.43,.04)],["high",Vector3(-.5,3.44,.99)],["rake",Vector3(-1.71,1.52,1.7)],["knot",Vector3(.91,1.13,-1.06)]]:
		eye.global_position=player.to_global(pair[1])
		eye.look_at(player.to_global(Vector3(.15,.90,-.07) if pair[0]=="knot" else Vector3(0,1.28,.12)))
		await viewer.frames(2)
		await viewer.shot(pair[0])
	eye.queue_free()
	viewer.paused=false
	await viewer.frames(3)
