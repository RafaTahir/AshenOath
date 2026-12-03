extends "res://scripts/views/novel/field_body_pose.gd"
## The fitted poses belong to this gallery tableau. The injured left wrist
## stays with Tor's injury performance while his right hand sets the width.

var grips: Array[Dictionary] = []

func bind(point: ActorMark, animation: AnimationDriver) -> void:
	super.bind(point, animation)
	var stage := point.get_parent().get_parent()
	var fittings := stage.get_meta(&"sill_hands", null) as Resource
	if fittings == null: return
	var smith := point.support == "mill_square"
	var name_of_mesh := "C04_MotionFittedAssembly" if smith else "C12_MotionFittedAssembly"
	var body := animation.character_root.find_child(name_of_mesh, true, false) as MeshInstance3D
	if body == null or body.skin == null or body.get_node_or_null(body.skeleton) != get_skeleton():
		return
	for arm: Dictionary in arms:
		var left := float(arm.side) < 0.0
		if smith and left: continue
		var pose_key := &"square" if smith else (&"far" if left else &"near")
		var edge_name := "TrySquareEdge" if smith else ("SillFarEdge" if left else "SillNearEdge")
		var edge := stage.get_node_or_null(NodePath("Mill/Art/MarkingHorses/" + edge_name)) as Marker3D
		if edge == null or not fittings.has_meta(pose_key): continue
		_bind_hand(body.skin, arm, edge, fittings.get_meta(pose_key))

func _bind_hand(skin: Skin, arm: Dictionary, edge: Marker3D, pose: Dictionary) -> void:
	var rig := get_skeleton()
	var bone := int(arm.hand)
	var name_of_bone := rig.get_bone_name(bone)
	var slot := -1
	for i in skin.get_bind_count():
		var label := skin.get_bind_name(i)
		if label == name_of_bone or (label == &"" and skin.get_bind_bone(i) == bone):
			slot = i
			break
	if slot < 0: return
	var fingers: Dictionary = {}
	for label: StringName in pose.turns:
		var joint := rig.find_bone(label)
		if joint < 0: return
		var turn: Quaternion = pose.turns[label]
		fingers[joint] = rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion() * turn
	var binding := skin.get_bind_pose(slot)
	var edge_from_native: Basis = pose.rest_basis
	var thumb: Vector3 = pose.contacts.thumb
	var wrist: Vector3 = pose.wrist
	grips.append({"arm":arm, "edge":edge, "fingers":fingers, "binding":binding,
		"wrist_basis":edge_from_native * binding.basis.inverse().orthonormalized(),
		"native_basis":edge_from_native, "contact":thumb, "offset":edge_from_native.inverse() * (thumb - wrist)})

func _process_modification() -> void:
	if not is_instance_valid(mark) or not is_instance_valid(driver) or not mark.is_visible_in_tree(): return
	if driver.dead or driver.story_dialogue_active or driver.distance_suspended or driver.has_active_action(): return
	var rig := get_skeleton()
	if rig == null or pelvis < 0: return
	if grips.is_empty():
		super._process_modification()
		return
	var right := mark.global_basis.x.normalized()
	var forward := -mark.global_basis.z.normalized()
	_support(rig, right, forward)
	for grip: Dictionary in grips:
		var edge := grip.edge as Marker3D
		if not is_instance_valid(edge) or not edge.is_visible_in_tree(): continue
		var arm: Dictionary = grip.arm
		var frame := edge.global_basis.orthonormalized()
		var skin_frame: Transform3D = rig.global_transform * rig.get_bone_global_pose(arm.hand) * grip.binding
		var scaled_offset: Vector3 = skin_frame.basis.get_scale().abs() * Vector3(grip.offset)
		var goal: Vector3 = edge.to_global(grip.contact) - frame * Basis(grip.native_basis) * scaled_offset
		var pole := right * float(arm.side) * .64 - Vector3.UP * .38 - forward * .12
		var reached := ArmIK.solve(rig, arm, goal, right, frame * Basis(grip.wrist_basis), pole, 1.0)
		if not reached.is_finite(): continue
		for joint: int in grip.fingers:
			rig.set_bone_pose_rotation(joint, grip.fingers[joint])
