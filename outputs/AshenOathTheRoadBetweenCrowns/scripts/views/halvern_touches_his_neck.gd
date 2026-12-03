extends SkeletonModifier3D

## Halvern's right gauntlet touches his own left neck during the yard account.
## The dialogue page owns this modifier. The paused world's actor stays in place.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const POSE_NAME := &"HalvernTouchesHisNeck"
const CONTACT_IN := 0.94
const CONTACT_OUT := 1.63
const HAND_DOWN := 2.64

var actor: Node3D
var neck: Node3D
var coat: MeshInstance3D
var armour: MeshInstance3D
var rig: Skeleton3D
var talk: Node
var driver: Node
var settings: Node
var arm: Dictionary
var fingers: Array[Dictionary] = []
var left_shoulder := -1
var tip := -1
var middle := -1
var pad_at := Vector3.ZERO
var pad_normal := Vector3.ZERO
var started := 0.0
var span := 0.0
var finger := Vector3.INF
var touched := false
var retired := false

static func begin(person: Node3D, preferences: Node, neck_pin: Node3D) -> Node:
	if not is_instance_valid(person) or person.get("interaction_id") != "halvern": return null
	if not is_instance_valid(neck_pin) or neck_pin.name != &"HalvernNeckMark" or not person.is_ancestor_of(neck_pin): return null
	var performance := person.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or person.get_meta("cast_dialogue_owner", 0) != performance.get_instance_id(): return null
	var animation: Node = performance.driver
	if not is_instance_valid(animation) or not animation.is_valid(): return null
	var skeleton := animation.get_skeleton() as Skeleton3D
	if skeleton == null or not skeleton.can_process(): return null
	var previous = skeleton.get_node_or_null(NodePath(POSE_NAME))
	if previous != null:
		if previous.neck == neck_pin and previous.talk == performance and previous._available(): return previous
		previous.retire()
	var pose := new()
	pose.name = POSE_NAME
	pose.actor = person
	pose.settings = preferences
	pose.neck = neck_pin
	pose.talk = performance
	pose.driver = animation
	pose.rig = skeleton
	pose.started = float(performance.elapsed)
	if not pose._fit() or not pose._available():
		pose.free()
		return null
	pose.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(pose)
	person.tree_exiting.connect(pose.retire, CONNECT_ONE_SHOT)
	neck_pin.tree_exiting.connect(pose.retire, CONNECT_ONE_SHOT)
	return pose

func _fit() -> bool:
	var fit: Dictionary = {}
	for node: Node in actor.find_children("*", "MeshInstance3D", true, false):
		var detail := node as MeshInstance3D
		if detail.mesh == null or not detail.mesh.has_meta("right_index_pad") or not detail.is_visible_in_tree(): continue
		var value: Variant = detail.mesh.get_meta("right_index_pad")
		if value is Dictionary:
			fit = value
			coat = detail
			break
	if fit.get("mesh") != "M04_FittedArmourAssembly" or fit.get("surface") != "M04_PittedIron": return false
	if not fit.get("point") is Vector3 or not fit.get("outward") is Vector3: return false
	var binds: Variant = fit.get("binds")
	if not binds is Array or binds.size() != 1: return false
	var binding: Variant = binds[0]
	if not binding is Array or binding.size() != 2 or binding[0] != "index_03_r" or not is_equal_approx(float(binding[1]), 1.0): return false
	armour = actor.find_child(str(fit.mesh), true, false) as MeshInstance3D
	if armour == null or armour.skin == null or armour.get_node_or_null(armour.skeleton) != rig: return false
	var mesh := armour.mesh as ArrayMesh
	if mesh == null or mesh.surface_find_by_name(str(fit.surface)) < 0: return false
	arm = IK.bind_gripping_hand(rig, "r", 1.0)
	left_shoulder = rig.find_bone("upperarm_l")
	tip = rig.find_bone("index_03_r")
	middle = rig.find_bone("index_02_r")
	if arm.is_empty() or mini(left_shoulder, mini(tip, middle)) < 0: return false
	for i in armour.skin.get_bind_count():
		var bound := armour.skin.get_bind_name(i)
		if bound != &"index_03_r" and not (bound == &"" and armour.skin.get_bind_bone(i) == tip): continue
		var inverse_bind := armour.skin.get_bind_pose(i)
		pad_at = inverse_bind * (fit.point as Vector3)
		pad_normal = (inverse_bind.basis.inverse().transposed() * (fit.outward as Vector3)).normalized()
		break
	if pad_normal.is_zero_approx() or not pad_at.is_finite() or _occupied(): return false
	var wrist_rest := rig.get_bone_global_rest(int(arm.hand)).basis
	var frame: Basis = arm.frame
	for digit: String in ["index", "middle", "ring", "pinky"]:
		for segment in range(1, 4):
			var joint := rig.find_bone("%s_0%d_r" % [digit, segment])
			if joint < 0: return false
			var curl_axis := (rig.get_bone_global_rest(joint).basis.inverse() * wrist_rest * frame.y.cross(frame.z)).normalized()
			var curl := float({"index":0.04, "middle":0.34, "ring":0.44, "pinky":0.53}[digit])
			var neutral := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
			fingers.append({"bone":joint, "rotation":neutral * Quaternion(curl_axis, curl * (0.55 if segment == 3 else 1.0))})
	var elbow := IK.world(rig, int(arm.lower))
	span = elbow.distance_to(IK.world(rig, int(arm.upper))) + elbow.distance_to(IK.world(rig, int(arm.hand)))
	finger = _tip_world() * pad_at
	return span > 0.25 and span < 1.1 and finger.is_finite()

func _occupied() -> bool:
	for node: Node in rig.get_children():
		var socket := node as BoneAttachment3D
		if socket == null or not socket.is_visible_in_tree(): continue
		if socket.bone_name != &"hand_r" and socket.bone_idx != int(arm.hand): continue
		for child: Node in socket.find_children("*", "GeometryInstance3D", true, false):
			var item := child as GeometryInstance3D
			if item.layers != 0 and item.is_visible_in_tree(): return true
	return false

func _available() -> bool:
	if retired or not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree(): return false
	if not is_instance_valid(talk) or not talk.active or talk.actor != actor or talk.driver != driver: return false
	if actor.get_meta("cast_dialogue_owner", 0) != talk.get_instance_id() or float(talk.elapsed) < started: return false
	if actor.has_meta("cast_work_owner") or actor.has_meta("cast_social_owner") or actor.has_meta("cast_cinematic_owner"): return false
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or not driver.story_dialogue_active: return false
	return is_instance_valid(neck) and neck.is_visible_in_tree() and is_instance_valid(coat) and coat.is_visible_in_tree() and coat.layers != 0 \
			and is_instance_valid(armour) and armour.is_visible_in_tree() and armour.layers != 0 and is_instance_valid(rig)

func _tip_world() -> Transform3D:
	return rig.global_transform * rig.get_bone_global_pose(tip)

func _process_modification() -> void:
	if not _available() or _occupied():
		retire()
		return
	var time := maxf(0.0, float(talk.elapsed) - started)
	var still: bool = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	var weight := 1.0 if still else smoothstep(0.04, CONTACT_IN, time) * (1.0 - smoothstep(CONTACT_OUT, HAND_DOWN, time))
	touched = false
	finger = _tip_world() * pad_at
	if weight <= 0.0001: return
	var shoulder := IK.world(rig, int(arm.upper))
	var right := (shoulder - IK.world(rig, left_shoulder)).slide(Vector3.UP).normalized()
	var front := (driver.get_visible_forward() as Vector3).slide(Vector3.UP).slide(right).normalized()
	var outward := neck.global_basis.z.normalized()
	if front.is_zero_approx() or right.is_zero_approx() or outward.is_zero_approx(): return
	for digit: Dictionary in fingers:
		var current := rig.get_bone_pose_rotation(int(digit.bone))
		rig.set_bone_pose_rotation(int(digit.bone), current.slerp(digit.rotation, weight))
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(arm.hand))
	var fingertip := _tip_world()
	finger = fingertip * pad_at
	var skin_normal := (fingertip.basis.inverse().transposed() * pad_normal).normalized()
	var down_finger := IK.world(rig, middle).direction_to(finger).slide(skin_normal).normalized()
	var along := (Vector3.UP * 0.76 - right * 0.31 - front * 0.10).slide(outward).normalized()
	if down_finger.is_zero_approx() or along.is_zero_approx(): return
	# Align the actual plated pad flat against the oblique neck mark. The
	# index stays long and the other three fingers fold clear of his jaw.
	var source := Basis(down_finger.cross(skin_normal), down_finger, skin_normal)
	var target := Basis(along.cross(-outward), along, -outward)
	var original := wrist.basis.orthonormalized()
	var turned := original.slerp(target * source.transposed() * original, weight)
	var contact := neck.global_position + outward * 0.001
	# Both legs and his body stay under their existing owner. Carry the
	# gauntlet forward of his breastplate before crossing to his left side.
	var arc := (front * 0.19 + right * 0.035 + outward * 0.045) * span
	var pad_goal := finger.lerp(contact, weight) + arc * (4.0 * weight * (1.0 - weight))
	var wrist_goal := pad_goal - turned * (original.transposed() * (finger - wrist.origin))
	if shoulder.distance_to(wrist_goal) > span + 0.015:
		return
	var unposed := IK.world(rig, int(arm.lower)) - shoulder
	var elbow := unposed.normalized().lerp((right * 0.72 - Vector3.UP * 0.85 + front * 0.29).normalized(), weight)
	if not IK.solve(rig, arm, wrist_goal, right, turned, elbow, 1.0).is_finite(): return
	finger = _tip_world() * pad_at
	touched = weight > 0.99 and finger.distance_squared_to(neck.global_position) <= 0.010 * 0.010

func contact_point() -> Vector3:
	return Vector3.INF if retired else finger

func at_contact() -> bool:
	return not retired and touched

func retire() -> void:
	if retired: return
	retired = true
	touched = false
	active = false
	if get_parent() != null: name = &"RetiringHalvernTouch"
	queue_free()
