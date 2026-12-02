extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")

var rig: Skeleton3D
var driver: Node
var arms: Array[Dictionary] = []
var across := Vector3.ZERO
var forward := Vector3.ZERO
var reach := INF


func fit(animation: Node) -> bool:
	driver = animation
	rig = driver.get_skeleton()
	if not is_instance_valid(rig): return false
	for suffix: String in ["l", "r"]:
		var arm := _arm(suffix)
		if arm.is_empty(): return false
		arms.append(arm)
		var shoulder := IK.world(rig, arm.upper)
		var elbow := IK.world(rig, arm.lower)
		reach = minf(reach, shoulder.distance_to(elbow) + elbow.distance_to(IK.world(rig, arm.hand)))
	across = (IK.world(rig, arms[1].upper) - IK.world(rig, arms[0].upper)).slide(Vector3.UP).normalized()
	forward = driver.get_visible_forward().slide(across).slide(Vector3.UP).normalized()
	return reach > 0.20 and not across.is_zero_approx() and not forward.is_zero_approx()


func _arm(suffix: String) -> Dictionary:
	var upper := rig.find_bone("upperarm_" + suffix)
	var lower := rig.find_bone("lowerarm_" + suffix)
	var hand := rig.find_bone("hand_" + suffix)
	var index := rig.find_bone("index_01_" + suffix)
	var pinky := rig.find_bone("pinky_01_" + suffix)
	var middle := rig.find_bone("middle_01_" + suffix)
	if mini(mini(mini(upper, lower), hand), mini(mini(index, pinky), middle)) < 0: return {}
	var wrist := rig.get_bone_global_rest(hand)
	var local := wrist.affine_inverse()
	var knuckle := local * rig.get_bone_global_rest(middle).origin
	var index_at := local * rig.get_bone_global_rest(index).origin
	var pinky_at := local * rig.get_bone_global_rest(pinky).origin
	var lengthwise := knuckle.normalized()
	var radial := (index_at - pinky_at).slide(lengthwise).normalized()
	if radial.is_zero_approx() or lengthwise.is_zero_approx(): return {}
	var sign_side := -1.0 if suffix == "l" else 1.0
	var frame := Basis(radial, lengthwise, radial.cross(lengthwise))
	var bend_axis := lengthwise.cross(frame.z * sign_side)
	var fingers: Array[Dictionary] = []
	for digit: String in ["index", "middle", "ring", "pinky"]:
		for joint: String in ["01", "02"]:
			var bone := rig.find_bone(digit + "_" + joint + "_" + suffix)
			if bone < 0: continue
			var rest := rig.get_bone_global_rest(bone)
			var axis := (rest.basis.inverse() * wrist.basis * bend_axis).normalized()
			fingers.append({"bone":bone, "digit":digit, "axis":axis, "rest":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion(),
				"angle":0.61 if joint == "01" else 0.88})
	return {"upper":upper, "lower":lower, "hand":hand, "side":sign_side, "frame":frame.inverse(),
		"palm":knuckle.lerp(index_at, 0.30) * 0.88, "fingers":fingers}
