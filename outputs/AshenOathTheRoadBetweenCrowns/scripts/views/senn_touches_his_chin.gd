extends SkeletonModifier3D

## One touch of the clean patch before the captain speaks of his account.
## His speaking jaw and fingertip are sampled from C07's current skinned pose.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const ShavingNick = preload("res://scripts/views/senn_shaving_nick.gd")
const LABEL := &"SennTouchesHisChin"
const ARRIVAL := 0.87
const LIFT_OFF := 1.53
const REST := 2.40

var captain: Node3D
var settings: Node
var talk: Node
var driver: Node
var body: MeshInstance3D
var rig: Skeleton3D
var chin: Marker3D
var pulp: Marker3D
var arm: Dictionary
var curls: Array[Dictionary] = []
var other_shoulder := -1
var index_middle := -1
var upper_length := 0.0
var lower_length := 0.0
var started := 0.0
var touching := false
var retired := false


static func begin(actor: Node3D, preferences: Node, chin_mark: Marker3D, index_pad: Marker3D) -> Node:
	if not is_instance_valid(actor) or actor.get("interaction_id") != "captain_senn": return null
	if not is_instance_valid(chin_mark) or not is_instance_valid(index_pad): return null
	if not actor.is_ancestor_of(chin_mark) or not actor.is_ancestor_of(index_pad): return null
	if ShavingNick.marker(actor) != chin_mark or ShavingNick.index_pad(actor) != index_pad: return null
	var conversation := actor.get_node_or_null(^"StoryPerformance")
	if conversation == null or not conversation.active or conversation.actor != actor: return null
	var animation: Node = conversation.driver
	if not is_instance_valid(animation) or not animation.is_valid(): return null
	var skeleton := animation.get_skeleton() as Skeleton3D
	var native := actor.find_child("C07_MotionFittedAssembly", true, false) as MeshInstance3D
	if skeleton == null or native == null or native.skin == null or native.get_node_or_null(native.skeleton) != skeleton: return null
	var previous = skeleton.get_node_or_null(NodePath(LABEL))
	if previous != null:
		if previous.chin == chin_mark and previous.pulp == index_pad and previous._owns_page(): return previous
		previous.retire()
	var view := new()
	view.name = LABEL
	view.captain = actor
	view.settings = preferences
	view.talk = conversation
	view.driver = animation
	view.rig = skeleton
	view.body = native
	view.chin = chin_mark
	view.pulp = index_pad
	view.started = float(conversation.elapsed)
	if not view._fit() or not view._owns_page() or view._hand_busy():
		view.free()
		return null
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(view)
	# His crooked little finger keeps its original additive bend, even while
	# the index is extended. Its owner remains in the same animation lane.
	var healed := skeleton.get_node_or_null(^"SennHealedLittleFinger")
	if healed != null: skeleton.move_child(view, healed.get_index())
	actor.tree_exiting.connect(view.retire, CONNECT_ONE_SHOT)
	return view


func _fit() -> bool:
	arm = IK.bind_gripping_hand(rig, "r", 1.0)
	other_shoulder = rig.find_bone(&"upperarm_l")
	index_middle = rig.find_bone(&"index_02_r")
	if arm.is_empty() or mini(other_shoulder, index_middle) < 0: return false
	var wrist_rest := rig.get_bone_global_rest(int(arm.hand)).basis
	var frame: Basis = arm.frame
	var axis := wrist_rest * frame.y.cross(frame.z)
	for digit: String in ["index","middle","ring","pinky"]:
		var bend := float({"index":0.075, "middle":0.52, "ring":0.62, "pinky":0.56}[digit])
		for segment in range(1, 4):
			if digit == "pinky" and segment != 1: continue
			var joint := rig.find_bone("%s_0%d_r" % [digit, segment])
			if joint < 0: return false
			var local_axis := (rig.get_bone_global_rest(joint).basis.inverse() * axis).normalized()
			var neutral := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
			curls.append({"joint":joint, "pose":neutral * Quaternion(local_axis, bend * (0.64 if segment == 3 else 1.0))})
	var elbow := IK.world(rig, int(arm.lower))
	upper_length = elbow.distance_to(IK.world(rig, int(arm.upper)))
	lower_length = elbow.distance_to(IK.world(rig, int(arm.hand)))
	return upper_length > 0.08 and lower_length > 0.08


func _owns_page() -> bool:
	return not retired and is_instance_valid(captain) and captain.is_inside_tree() and captain.is_visible_in_tree() \
			and not captain.is_queued_for_deletion() and is_instance_valid(talk) and talk.active and talk.actor == captain \
			and float(talk.elapsed) >= started and captain.get_meta("cast_dialogue_owner", 0) == talk.get_instance_id() \
			and not captain.has_meta("cast_work_owner") and not captain.has_meta("cast_cinematic_owner") and not captain.has_meta("cast_social_owner") \
			and is_instance_valid(driver) and driver == talk.driver and driver.story_dialogue_active and not driver.dead \
			and not driver.distance_suspended and not driver.has_active_action() and is_instance_valid(rig) and rig.can_process() \
			and is_instance_valid(body) and body.layers != 0 and body.is_visible_in_tree() \
			and is_instance_valid(chin) and chin.is_visible_in_tree() and is_instance_valid(pulp) and pulp.is_visible_in_tree()


func _hand_busy() -> bool:
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or not socket.is_visible_in_tree(): continue
		if socket.name != &"SennCommandRodSocket" and socket.bone_name != &"hand_r" and socket.bone_idx != int(arm.hand): continue
		for item: Node in socket.find_children("*", "GeometryInstance3D", true, false):
			var held := item as GeometryInstance3D
			if held.layers != 0 and held.is_visible_in_tree(): return true
	return false


func _process_modification_with_delta(_delta: float) -> void:
	touching = false
	if not _owns_page() or _hand_busy():
		retire()
		return
	var time := maxf(0.0, float(talk.elapsed) - started)
	var still := is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	if not still and time >= REST:
		active = false
		return
	var fraction := 1.0 if still else smoothstep(0.02, ARRIVAL, time) * (1.0 - smoothstep(LIFT_OFF, REST, time))
	if fraction < 0.001: return
	var chin_frame := ShavingNick.sample(chin) as Transform3D
	var shoulder := IK.world(rig, int(arm.upper))
	var right := (shoulder - IK.world(rig, other_shoulder)).slide(Vector3.UP).normalized()
	var forward := (driver.get_visible_forward() as Vector3).slide(Vector3.UP).slide(right).normalized()
	var outward := chin_frame.basis.z.normalized()
	if not chin_frame.origin.is_finite() or outward.is_zero_approx() or right.is_zero_approx() or forward.is_zero_approx(): return
	if shoulder.distance_to(chin_frame.origin) > upper_length + lower_length or outward.dot(forward) < 0.18: return
	# A seven-millimetre oblique stroke across the shaved patch. The still
	# composition uses the centre of the patch and never oscillates.
	var along_skin := (right * 0.74 + Vector3.UP * 0.30).slide(outward).normalized()
	var stroke := 0.0 if still else lerpf(-0.0035, 0.0035, smoothstep(ARRIVAL + 0.04, LIFT_OFF - 0.04, time))
	var target := chin_frame.origin + along_skin * stroke + outward * 0.00045
	var original_fingers: Array[Quaternion] = []
	for curl: Dictionary in curls:
		var joint := int(curl.joint)
		var animated := rig.get_bone_pose_rotation(joint)
		original_fingers.append(animated)
		rig.set_bone_pose_rotation(joint, animated.slerp(curl.pose as Quaternion, fraction))
	if not _reach(target, outward, right, forward, fraction):
		for i in curls.size(): rig.set_bone_pose_rotation(int(curls[i].joint), original_fingers[i])


func _reach(target: Vector3, outward: Vector3, right: Vector3, forward: Vector3, fraction: float) -> bool:
	var pad := ShavingNick.sample(pulp) as Transform3D
	var skin_out := pad.basis.z.normalized()
	var along_pad := (pad.origin - IK.world(rig, index_middle)).slide(skin_out).normalized()
	var along_chin := (Vector3.UP * 0.83 - right * 0.35 + forward * 0.07).slide(outward).normalized()
	if not pad.origin.is_finite() or along_pad.is_zero_approx() or along_chin.is_zero_approx(): return false
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(arm.hand))
	var original := wrist.basis.orthonormalized()
	var from := Basis(along_pad.cross(skin_out), along_pad, skin_out)
	var to := Basis(along_chin.cross(-outward), along_chin, -outward)
	var turned := original.slerp(to * from.transposed() * original, fraction)
	var arc := (forward * 0.118 + right * 0.032) * (4.0 * fraction * (1.0 - fraction))
	var tip_goal := pad.origin.lerp(target, fraction) + arc
	var wrist_goal := tip_goal - turned * (original.transposed() * (pad.origin - wrist.origin))
	var shoulder := IK.world(rig, int(arm.upper))
	var reach := shoulder.distance_to(wrist_goal)
	if reach < absf(upper_length - lower_length) + 0.007 or reach > upper_length + lower_length - 0.004: return false
	if fraction > 0.65 and (wrist_goal - shoulder).dot(forward) < 0.025: return false
	var elbow := IK.world(rig, int(arm.lower))
	var pole := shoulder.direction_to(elbow).lerp((right * 0.71 - Vector3.UP * 0.80 + forward * 0.29).normalized(), fraction)
	var upper_pose := rig.get_bone_pose_rotation(int(arm.upper))
	var lower_pose := rig.get_bone_pose_rotation(int(arm.lower))
	var wrist_pose := rig.get_bone_pose_rotation(int(arm.hand))
	var solved := IK.solve(rig, arm, wrist_goal, right, turned, pole, 1.0)
	var actual := ShavingNick.sample(pulp) as Transform3D
	if not solved.is_finite() or not actual.origin.is_finite() or actual.origin.distance_squared_to(tip_goal) > 0.009 * 0.009:
		rig.set_bone_pose_rotation(int(arm.upper), upper_pose)
		rig.set_bone_pose_rotation(int(arm.lower), lower_pose)
		rig.set_bone_pose_rotation(int(arm.hand), wrist_pose)
		return false
	touching = fraction > 0.996 and actual.origin.distance_squared_to(target) < 0.002 * 0.002 \
			and actual.basis.z.normalized().dot(outward) < -0.92
	return true


func at_contact() -> bool:
	return touching and not retired


func retire() -> void:
	if retired: return
	retired = true
	touching = false
	active = false
	if get_parent() != null: name = &"RetiringSennChinTouch"
	queue_free()
