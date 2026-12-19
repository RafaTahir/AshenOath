extends RefCounted

const Life = preload("res://scripts/character_life_modifier.gd")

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

## The bounds of a person with a long staff, a tray or a workbench do not
## describe the face. Resolve a stable pair of eyes once, on the cut. Never
## attach the camera to a talking or blinking bone.
static func portrait(subject:Node3D, axis:Vector3, across:Vector3, player_speaks:bool) -> Dictionary:
	if not is_instance_valid(subject) or not subject.is_visible_in_tree():return {}
	var best:=INF
	var eyes:=Vector3.ZERO
	for bone_set:Skeleton3D in subject.find_children("*","Skeleton3D",true,false):
		if not bone_set.is_visible_in_tree():continue
		var left:=bone_set.find_bone(&"Face_Eye_L")
		var right:=bone_set.find_bone(&"Face_Eye_R")
		if left<0 or right<0:continue
		var a:Vector3=bone_set.to_global(bone_set.get_bone_global_pose(left).origin)
		var b:Vector3=bone_set.to_global(bone_set.get_bone_global_pose(right).origin)
		var spacing:=a.distance_to(b)
		if spacing<.032 or spacing>.105:continue
		var candidate:Vector3=(a+b)*.5
		# Godot restores the pre-modifier poses after skinning. A seated
		# listener is still visibly sitting when the conversation freezes.
		var pose:=bone_set.get_node_or_null("CharacterLifePose") as Life
		if pose!=null:candidate+=pose.seat_shift
		var delta:=candidate-subject.global_position
		var lateral:=Vector2(delta.x,delta.z).length()
		if not candidate.is_finite() or delta.y<.58 or delta.y>2.43 or lateral>1.53 or lateral>=best:continue
		best=lateral
		eyes=candidate
	if not is_finite(best):return {}
	# Leave headroom and keep the mouth clear of the lower caption strip.
	var focus:=eyes-Vector3.UP*.158
	var angle:=axis if player_speaks else -axis
	return {"focus":focus,"desired":focus+angle*1.58+across*.51+Vector3.UP*.225,"fov":37.5}

static func close_up(subject:Node3D, axis:Vector3, across:Vector3, player_speaks:bool, frame:AABB) -> Dictionary:
	var close:=portrait(subject,axis,across,player_speaks)
	if not close.is_empty():return close
	var focus:=subject.global_position+Vector3.UP*1.30 if player_speaks else frame.position+frame.size*Vector3(.5,.72,.5)
	var view_axis:=axis if player_speaks else -axis
	var distance_to_face:=maxf(2.65,frame.size.y*1.5)
	return {"focus":focus,"desired":focus+view_axis*distance_to_face+across*.90+Vector3.UP*.4,"fov":51.}

## Project the live joints at a cut. Bind-pose bounds can include two scales
## on a skinned giant or splayed wings the animal is currently folding.
static func action(subject:Node3D, frame:AABB, forward:Vector3) -> Dictionary:
	var bounds:=frame
	for rig:Skeleton3D in subject.find_children("*","Skeleton3D",true,false):
		if not rig.is_visible_in_tree() or rig.get_bone_count()<4:continue
		var span:=AABB()
		var first:=true
		for i in rig.get_bone_count():
			if rig.get_bone_parent(i)<0:continue
			var point:=rig.to_global(rig.get_bone_global_pose(i).origin)
			if not point.is_finite():continue
			span=AABB(point,Vector3.ZERO) if first else span.expand(point)
			first=false
		if span.size.y>.22 and span.get_longest_axis_size()<12.:
			bounds=span.grow(clampf(span.size.y*.10,.13,.5))
			break
	var focus:=bounds.position+bounds.size*Vector3(.5,.54,.5)
	var along:=forward.normalized()
	var across:=subject.global_basis.x.normalized()
	var half_depth:=bounds.size.dot(along.abs())*.5
	var width:=bounds.size.dot(across.abs())
	var range_to_body:=clampf(maxf(bounds.size.y*1.07,width*.68)+half_depth*.6,1.83,7.85)
	var angle:=(along+across*.51).normalized()
	# A low, long creature can fill the whole lens even when its
	# shoulder fits. Clear the front of the body before orbit testing.
	# Otherwise the wall check can reject the requested shot and leave
	# the camera against its flank, particularly beside the old hearth.
	if half_depth>bounds.size.y*.78:
		var margin:=clampf(1.26*bounds.size.y,1.21,1.52)
		var extent:=bounds.size*.5+Vector3.ONE*margin
		var leave_x:=extent.x/maxf(.001,absf(angle.x))
		var leave_z:=extent.z/maxf(.001,absf(angle.z))
		range_to_body=clampf(maxf(range_to_body,minf(leave_x,leave_z)),1.83,7.85)
	var rise:=clampf(range_to_body*.12,.27,.68)
	return {"focus":focus,"desired":focus+angle*range_to_body+Vector3.UP*rise}
