extends RefCounted
## One pass of the back of the free left glove along P01's own left brow.
## The existing clearing breath owns the clock, interruption and skeleton.

const IK = preload("res://scripts/views/character_arm_ik.gd")
const MESH := "res://assets/characters/kaels_wychwood_sweat.res"


class SkinPoint:
	var joints := PackedInt32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var weights := PackedFloat32Array()

	func bind(corners: Array, skin: Skin, rig: Skeleton3D) -> bool:
		for corner: Dictionary in corners:
			var slots: PackedInt32Array = corner.joints
			for k in slots.size():
				var slot := slots[k]
				if slot < 0 or slot >= skin.get_bind_count(): return false
				var joint := rig.find_bone(skin.get_bind_name(slot))
				if joint < 0: joint = skin.get_bind_bone(slot)
				if joint < 0: return false
				var inverse := skin.get_bind_pose(slot)
				joints.append(joint)
				points.append(inverse * Vector3(corner.point))
				normals.append(inverse.basis.inverse().transposed() * Vector3(corner.normal))
				weights.append(corner.weights[k])
		return not joints.is_empty()

	func locate(rig: Skeleton3D) -> Transform3D:
		var center := Vector3.ZERO
		var normal := Vector3.ZERO
		for i in joints.size():
			var pose := rig.get_bone_global_pose(joints[i])
			center += (pose * points[i]) * weights[i]
			normal += (pose.basis.inverse().transposed() * normals[i]) * weights[i]
		normal = (rig.global_basis.inverse().transposed() * normal).normalized()
		var up := Vector3.UP if absf(normal.dot(Vector3.UP)) < .96 else Vector3.BACK
		return Transform3D(Basis.looking_at(-normal,up),rig.to_global(center))


var player: CharacterBody3D
var skeleton: Skeleton3D
var arm: Dictionary
var inside := SkinPoint.new()
var temple := SkinPoint.new()
var ridge: Array[SkinPoint] = []
var glove := SkinPoint.new()
var toward_fingers := SkinPoint.new()
var skin_patch: MeshInstance3D
var wet_finish: StandardMaterial3D
var original_tint := Color.WHITE
var cleared := 0.0
var finished := false


static func prepare(kael: CharacterBody3D, skeleton_rig: Skeleton3D, body: MeshInstance3D, held_sword: bool):
	if kael.equipment_loadout.active_weapon not in ["sword","bow"]: return null
	if kael.equipment_loadout.active_weapon == "sword" and kael.equipment_loadout.sword_drawn and not held_sword: return null
	if not ResourceLoader.exists(MESH,"ArrayMesh"): return null
	var wipe := new()
	wipe.player = kael
	wipe.skeleton = skeleton_rig
	if not wipe._hand_is_free(): return null
	wipe.arm = IK.bind_gripping_hand(skeleton_rig,"l",-1.)
	if wipe.arm.is_empty(): return null
	var mesh := load(MESH) as ArrayMesh
	if mesh == null: return null
	for contact: String in ["inside","temple","glove","toward_fingers"]:
		var sample: SkinPoint = wipe.get(contact)
		if not sample.bind(mesh.get_meta(contact,[]),body.skin,skeleton_rig): return null
	wipe.ridge.append(wipe.inside)
	for i in range(1,4):
		var sample := SkinPoint.new()
		if not sample.bind(mesh.get_meta("ridge%d"%i,[]),body.skin,skeleton_rig): return null
		wipe.ridge.append(sample)
	wipe.ridge.append(wipe.temple)
	wipe._mount_sweat(body,mesh)
	return wipe


func _hand_is_free() -> bool:
	var bow_socket := player.bow_attachment as BoneAttachment3D
	if not is_instance_valid(bow_socket) or bow_socket.get_parent() != skeleton or bow_socket.bone_name != &"hand_l": return false
	if player.equipment_loadout.bow_drawn or player.bow_aiming or not is_instance_valid(player.bow_visual) or player.bow_visual.is_visible_in_tree(): return false
	for solver: SkeletonIK3D in [player.guard_arm_ik,player.equipment_left_arm_ik,player.companion_hand_ik,player.beam_left_arm_ik]:
		if is_instance_valid(solver) and solver.is_running() and solver.influence > .001: return false
	for child: Node in skeleton.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or not socket.is_visible_in_tree(): continue
		var joint := String(socket.bone_name)
		if joint != "hand_l" and not (joint.ends_with("_l") and joint.get_slice("_",0) in ["index","middle","ring","pinky","thumb"]): continue
		if _holding_visible_prop(socket): return false
	return true


func _holding_visible_prop(parent: Node) -> bool:
	for child: Node in parent.get_children():
		var spatial := child as Node3D
		if spatial != null and not spatial.visible: continue
		var visual := child as GeometryInstance3D
		if visual != null and visual.layers != 0: return true
		if _holding_visible_prop(child): return true
	return false


func _mount_sweat(body: MeshInstance3D, mesh: ArrayMesh) -> void:
	var index := int(mesh.get_meta("face_surface",-1))
	if index < 0 or index >= body.mesh.get_surface_count(): return
	var face := body.get_active_material(index) as StandardMaterial3D
	if face == null or face.albedo_texture == null: return
	wet_finish = StandardMaterial3D.new()
	wet_finish.resource_name = "Perspiration on the left brow"
	wet_finish.albedo_texture = face.albedo_texture
	original_tint = face.albedo_color * Color(.972,.979,.981,.78)
	wet_finish.albedo_color = original_tint
	wet_finish.vertex_color_use_as_albedo = true
	wet_finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet_finish.roughness = .18
	wet_finish.metallic_specular = .69
	skin_patch = MeshInstance3D.new()
	skin_patch.name = "KaelsDampBrow"
	skin_patch.mesh = mesh
	skin_patch.skin = body.skin
	skin_patch.layers = body.layers
	skin_patch.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	skin_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin_patch.material_override = wet_finish
	body.add_child(skin_patch)
	skin_patch.skeleton = skin_patch.get_path_to(skeleton)


func apply(elapsed: float) -> void:
	if finished: return
	if not _hand_is_free():
		finish()
		return
	var amount := smoothstep(.06,.76,elapsed) * (1.-smoothstep(1.34,2.04,elapsed))
	if amount <= .0001: return
	var stroke := smoothstep(.81,1.31,elapsed)
	var start := inside.locate(skeleton)
	var end := temple.locate(skeleton)
	# Follow the convex brow around the socket, sampling the actual forehead
	# ridge inland of the hair. A straight chord would pass through the temple.
	var segment := mini(floori(stroke*4.),3)
	var along := stroke*4.-float(segment)
	var a := start if segment == 0 else ridge[segment].locate(skeleton)
	var b := end if segment == 3 else ridge[segment+1].locate(skeleton)
	var outward := a.basis.z.slerp(b.basis.z,along).normalized()
	var skin_at := a.origin.lerp(b.origin,along)
	var hand := glove.locate(skeleton)
	var fingers := hand.origin.direction_to(toward_fingers.locate(skeleton).origin).slide(hand.basis.z).normalized()
	var across := end.origin.direction_to(start.origin)
	var brow_line := (across+Vector3.UP*.25).slide(outward).normalized()
	if fingers.is_zero_approx() or brow_line.is_zero_approx(): return
	var original := (skeleton.global_transform * skeleton.get_bone_global_pose(int(arm.hand))).orthonormalized()
	var from := Basis(fingers.cross(hand.basis.z),fingers,hand.basis.z)
	var to := Basis(brow_line.cross(-outward),brow_line,-outward)
	var turned := original.basis.slerp(to * from.transposed() * original.basis,amount)
	var elbow_side := -across
	var clearance := 4.*amount*(1.-amount)
	var destination := hand.origin.lerp(skin_at+outward*.0016,amount) + (outward*.13+elbow_side*.055)*clearance
	var local_back := original.basis.inverse()*(hand.origin-original.origin)
	var wrist := destination-turned*local_back
	var shoulder := IK.world(skeleton,int(arm.upper))
	var base_pole := IK.world(skeleton,int(arm.lower))-shoulder
	var pole := base_pole.lerp((elbow_side*.67+outward*.35-Vector3.UP*.45)*base_pole.length(),amount)
	if not IK.solve(skeleton,arm,wrist,-elbow_side,turned,pole,1.).is_finite(): return
	if wet_finish != null and stroke > cleared and glove.locate(skeleton).origin.distance_to(skin_at) < .010:
		cleared = stroke
		var remaining := original_tint
		remaining.a *= 1.-smoothstep(.12,.94,cleared)
		wet_finish.albedo_color = remaining


func finish() -> void:
	if finished: return
	finished = true
	if is_instance_valid(skin_patch):
		skin_patch.hide()
		skin_patch.queue_free()
