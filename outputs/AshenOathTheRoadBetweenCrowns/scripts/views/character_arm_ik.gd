extends RefCounted
## Two-joint arm solve shared by workstation grips, supporting poses and injuries.
## The returned world-space wrist goal is used by contact verification.

# Seat the web of the thumb 26 mm higher on the long leather grip.
# This gives the elbow some room even at the top of an idle breath.
const STAFF_RISE := 0.026

static func world(skeleton: Skeleton3D, bone: int) -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin

static func solve(skeleton: Skeleton3D, arm: Dictionary, goal: Vector3, actor_right: Vector3, wrist_target: Variant, elbow_direction: Vector3, wrist_weight: float) -> Vector3:
	var shoulder := world(skeleton, int(arm.upper))
	var elbow := world(skeleton, int(arm.lower))
	var hand := world(skeleton, int(arm.hand))
	var upper := shoulder.distance_to(elbow)
	var lower := elbow.distance_to(hand)
	if upper < 0.02 or lower < 0.02 or shoulder.distance_squared_to(goal) < 0.0001:
		return Vector3.INF
	var axis := (goal - shoulder).normalized()
	var distance := clampf(shoulder.distance_to(goal), absf(upper - lower) + 0.005, upper + lower - 0.005)
	goal = shoulder + axis * distance
	var along := (upper * upper + distance * distance - lower * lower) / (2.0 * distance)
	var bend := elbow - shoulder - axis * (elbow - shoulder).dot(axis)
	if elbow_direction.length_squared() > 0.0001:
		bend = elbow_direction - axis * elbow_direction.dot(axis)
	if bend.length_squared() < 0.0001:
		bend = actor_right * float(arm.side)
		bend -= axis * bend.dot(axis)
	if bend.length_squared() < 0.0001:
		return Vector3.INF
	var desired_elbow := shoulder + axis * along + bend.normalized() * sqrt(maxf(upper * upper - along * along, 0.0))
	# Propagate the upper-arm rotation analytically into the lower arm. Both
	# joints use one pose snapshot rather than forcing four whole-rig refreshes.
	var frame := skeleton.global_basis.orthonormalized()
	var upper_parent := skeleton.get_bone_parent(int(arm.upper))
	var lower_parent := skeleton.get_bone_parent(int(arm.lower))
	var upper_parent_basis := skeleton.get_bone_global_pose(upper_parent).basis.orthonormalized() if upper_parent >= 0 else Basis.IDENTITY
	var lower_parent_basis := skeleton.get_bone_global_pose(lower_parent).basis.orthonormalized() if lower_parent >= 0 else Basis.IDENTITY
	var hand_parent := skeleton.get_bone_parent(int(arm.hand))
	var hand_parent_basis := skeleton.get_bone_global_pose(hand_parent).basis.orthonormalized() if hand_parent >= 0 else Basis.IDENTITY
	var upper_basis := skeleton.get_bone_global_pose(int(arm.upper)).basis.orthonormalized()
	var lower_basis := skeleton.get_bone_global_pose(int(arm.lower)).basis.orthonormalized()
	var upper_turn := Basis(Quaternion((elbow - shoulder).normalized(), (desired_elbow - shoulder).normalized()))
	var local_turn := frame.inverse() * upper_turn * frame
	skeleton.set_bone_pose_rotation(int(arm.upper), (upper_parent_basis.inverse() * local_turn * upper_basis).orthonormalized().get_rotation_quaternion())
	var moved_elbow := shoulder + upper_turn * (elbow - shoulder)
	var moved_hand := shoulder + upper_turn * (hand - shoulder)
	if moved_hand.distance_squared_to(moved_elbow) < 0.00001 or goal.distance_squared_to(moved_elbow) < 0.00001:
		return Vector3.INF
	var lower_turn := frame.inverse() * Basis(Quaternion((moved_hand - moved_elbow).normalized(), (goal - moved_elbow).normalized())) * frame
	skeleton.set_bone_pose_rotation(int(arm.lower), ((local_turn * lower_parent_basis).inverse() * lower_turn * local_turn * lower_basis).orthonormalized().get_rotation_quaternion())
	if wrist_target is Basis:
		var desired := ((lower_turn * local_turn * hand_parent_basis).inverse() * frame.inverse() * (wrist_target as Basis)).orthonormalized().get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(int(arm.hand), skeleton.get_bone_pose_rotation(int(arm.hand)).slerp(desired, wrist_weight))
	return goal


static func bind_gripping_hand(rig: Skeleton3D, suffix: String, side: float) -> Dictionary:
	var arm := {"side":side, "suffix":suffix}
	for name: String in ["upperarm", "lowerarm", "hand", "middle_01", "index_01", "pinky_01"]:
		var index := rig.find_bone(name + "_" + suffix)
		if index < 0: return {}
		arm[name] = index
	arm.upper = arm.upperarm
	arm.lower = arm.lowerarm
	var wrist := rig.get_bone_global_rest(arm.hand)
	var local := wrist.affine_inverse()
	var knuckle := local * rig.get_bone_global_rest(arm.middle_01).origin
	var radial := local.basis * (rig.get_bone_global_rest(arm.index_01).origin - rig.get_bone_global_rest(arm.pinky_01).origin)
	var fingers := knuckle.normalized()
	radial = radial.slide(fingers).normalized()
	if radial.is_zero_approx() or fingers.is_zero_approx(): return {}
	arm.frame = Basis(radial, fingers, radial.cross(fingers))
	arm.palm = knuckle * 0.83
	return arm


static func wrap_hand(rig: Skeleton3D, arm: Dictionary, center: Vector3, shaft: Vector3, across: Vector3, front: Vector3, radius: float, curl: float = 1.0) -> Vector3:
	var side := float(arm.side)
	var inward := (-across * side + front * 0.14).slide(shaft).normalized()
	var z := inward * side
	var frame: Basis = arm.frame
	var wrist := Basis(shaft, z.cross(shaft), z) * frame.inverse()
	var scale_at_wrist := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var goal := center - inward * radius - wrist * (scale_at_wrist * Vector3(arm.palm))
	var pole := across * side * 0.60 - Vector3.UP * 0.80
	var solved := solve(rig, arm, goal, across, wrist, pole, 1.0)
	if not solved.is_finite(): return solved
	var held := solved + wrist * (scale_at_wrist * Vector3(arm.palm)) + inward * radius
	close_gripping_fingers(rig, arm, held + shaft * 0.022 - z.cross(shaft) * 0.012 - inward * 0.010, curl)
	return held


## Align the grip along the row of right knuckles. The centre of the
## existing ash staff is 22 mm inside the leather. Leave another 11 mm
## for the pad of the hand. The local Y axis follows the shaft.
static func staff_socket(rig: Skeleton3D) -> Transform3D:
	var arm := bind_gripping_hand(rig, "r", 1.0)
	if arm.is_empty():
		return Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.045, -0.012))
	var inverse := rig.get_bone_global_rest(arm.hand).affine_inverse()
	var index: Vector3 = inverse * rig.get_bone_global_rest(arm.index_01).origin
	var little: Vector3 = inverse * rig.get_bone_global_rest(arm.pinky_01).origin
	var up := little.direction_to(index)
	var pad: Vector3 = arm.frame.z
	var out := pad.cross(up).normalized()
	var center := (index + little) * 0.5 - up * (0.010 + STAFF_RISE) - out * 0.017 + pad * 0.033
	return Transform3D(Basis(out, up, -pad).orthonormalized(), center)


## The wrist can also belong to a previously posed, stationary figure.
static func close_gripping_fingers(rig: Skeleton3D, arm: Dictionary, thumb_contact: Vector3, curl: float, shaft_local: Vector3 = Vector3.ZERO) -> void:
	var frame: Basis = arm.frame
	var curl_axis := frame.y.cross(frame.z * float(arm.side))
	var wrist_rest := rig.get_bone_global_rest(int(arm.hand))
	var on_shaft := not shaft_local.is_zero_approx()
	if on_shaft:
		curl_axis = shaft_local
	for digit: String in ["index", "middle", "ring", "pinky"]:
		var bend := curl
		if on_shaft:
			# The two longest fingers travel further around the same handle.
			match digit:
				"middle": bend *= 1.07
				"ring": bend *= 1.05
				"pinky": bend *= 0.98
		for joint: int in [1, 2, 3]:
			var bone := rig.find_bone("%s_0%d_%s" % [digit, joint, arm.suffix])
			if bone < 0: continue
			var local := (rig.get_bone_global_rest(bone).basis.inverse() * wrist_rest.basis * curl_axis).normalized()
			var angle := 0.91 if joint == 1 else (1.10 if joint == 2 else 0.47)
			rig.set_bone_pose_rotation(bone, rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion() * Quaternion(local, angle * bend))
	_close_thumb(rig, str(arm.suffix), thumb_contact)


static func _close_thumb(rig: Skeleton3D, suffix: String, contact: Vector3) -> void:
	var tip := rig.find_bone("thumb_03_" + suffix)
	if tip < 0: return
	for joint_name: String in ["thumb_01_", "thumb_02_"]:
		var joint := rig.find_bone(joint_name + suffix)
		if joint < 0: return
		var pivot := world(rig, joint)
		var from := pivot.direction_to(world(rig, tip))
		var to := pivot.direction_to(contact)
		if from.is_zero_approx() or to.is_zero_approx(): return
		var turn := Quaternion(from, to)
		var angle := turn.get_angle()
		if angle > 0.50: turn = Quaternion.IDENTITY.slerp(turn, 0.50 / angle)
		var parent := (rig.global_basis * rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis).orthonormalized()
		var local := (parent.inverse() * Basis(turn) * parent).get_rotation_quaternion()
		rig.set_bone_pose_rotation(joint, local * rig.get_bone_pose_rotation(joint))
