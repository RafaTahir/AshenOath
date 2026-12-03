extends SkeletonModifier3D
## The index contact is the actual pad selected by the retained C05 Harl
## herb-grip author (Native.pad("index")), fully weighted to index_03_r.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const INDEX_SKIN := Vector3(-.81085241, 1.40684772, -.01352217)
var left: Dictionary
var right: Dictionary
var pad := Vector3.ZERO
var index := -1
var head := -1
var chest := -1
var gaze := Vector3.ZERO
var cradle := Vector3.ZERO
var fingertip := Vector3.ZERO
var forward := Vector3.BACK
var effort := 0.0

static func fit(actor: Node3D, rig: Skeleton3D):
	var skin_body := actor.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if skin_body == null or skin_body.skin == null or not skin_body.is_visible_in_tree() or skin_body.get_node_or_null(skin_body.skeleton) != rig: return null
	var bone := rig.find_bone("index_03_r")
	var lhs := IK.bind_gripping_hand(rig, "l", -1.)
	var rhs := IK.bind_gripping_hand(rig, "r", 1.)
	if bone < 0 or lhs.is_empty() or rhs.is_empty(): return null
	for slot in skin_body.skin.get_bind_count():
		var bound := skin_body.skin.get_bind_name(slot)
		if bound != &"index_03_r" and not (bound == &"" and skin_body.skin.get_bind_bone(slot) == bone): continue
		var pose := new()
		pose.name = &"TestingTheBowlRim"
		pose.left = lhs
		pose.right = rhs
		pose.index = bone
		pose.head = rig.find_bone("head")
		pose.chest = rig.find_bone("spine_03")
		pose.pad = skin_body.skin.get_bind_pose(slot) * INDEX_SKIN
		rig.add_child(pose)
		return pose
	return null

func _process_modification() -> void:
	var rig := get_skeleton()
	if rig == null or not active or gaze == Vector3.ZERO: return
	var side := (IK.world(rig, right.upper) - IK.world(rig, left.upper)).slide(Vector3.UP).normalized()
	if side.is_zero_approx(): return
	# She inspects the rim by touch and sight. The small forward inclination
	# also keeps both shoulders above the table while she returns the bowl.
	if chest >= 0:
		_turn(rig, chest, Quaternion(forward.cross(Vector3.UP).normalized(), -.11 - .07 * effort))
	if head >= 0:
		var attention := IK.world(rig, head).direction_to(gaze)
		var yaw := clampf(forward.signed_angle_to(attention.slide(Vector3.UP).normalized(), Vector3.UP), -.36, .36)
		var pitch := clampf(-asin(clampf(attention.y, -1., 1.)), 0., .46)
		_turn(rig, head, Quaternion(Vector3.UP, yaw) * Quaternion(forward.cross(Vector3.UP).normalized(), -pitch))
	IK.wrap_hand(rig, left, cradle, forward, side, forward, .014, .46)
	var along := (forward * .58 - side * .35 - Vector3.UP * .22).normalized()
	var radial := (-side).slide(along).normalized()
	var hand: Basis = Basis(radial, along, radial.cross(along)) * (right.frame as Basis).inverse()
	# Slight flex in the other fingers, then straighten the pointing index.
	IK.close_gripping_fingers(rig, right, fingertip + side * .035, .35)
	for joint: int in [1, 2, 3]:
		var knuckle := rig.find_bone("index_0%d_r" % joint)
		if knuckle >= 0: rig.set_bone_pose_rotation(knuckle, rig.get_bone_rest(knuckle).basis.orthonormalized().get_rotation_quaternion())
	var wrist := rig.get_bone_global_pose(right.hand)
	var pad_at_wrist := wrist.affine_inverse() * (rig.get_bone_global_pose(index) * pad)
	var scale_at_wrist := (rig.global_basis * wrist.basis).get_scale().abs()
	IK.solve(rig, right, fingertip - hand * (scale_at_wrist * pad_at_wrist), side, hand, side * .58 + Vector3.DOWN, 1.)

func _turn(rig: Skeleton3D, bone: int, delta: Quaternion) -> void:
	var parent := rig.get_bone_parent(bone)
	if parent < 0: return
	var axes := (rig.global_basis * rig.get_bone_global_pose(parent).basis).orthonormalized()
	var local := (axes.inverse() * Basis(delta) * axes).get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone, local * rig.get_bone_pose_rotation(bone))
