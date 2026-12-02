extends "res://scripts/views/mira_hand_fit.gd"
## Nessa counts batches of three: she shows yesterday's four rows, then
## takes one whole row away. The held shape is today's nine loaves.

var performance: Node
var preferences: Node
var free_hands: Array[Dictionary] = []
var digits: Array[Dictionary] = []
var thumbs: Array[Dictionary] = []
var started := 0.0
var waiting_for_voice := true


func begin(actor: Node3D, settings: Node) -> bool:
	performance = actor.get_node_or_null("StoryPerformance")
	if not is_instance_valid(performance) or not performance.active or actor.find_child("C11_MotionFittedAssembly", true, false) == null: return false
	var animation: Node = performance.driver
	if not is_instance_valid(animation) or animation.dead or animation.distance_suspended or not animation.story_dialogue_active: return false
	if not fit(animation): return false
	for arm: Dictionary in arms:
		if not _occupied(int(arm.hand)): free_hands.append(arm)
	if free_hands.is_empty(): return false
	for arm: Dictionary in free_hands:
		_prepare_digits(arm)
	preferences = settings
	started = performance.elapsed
	influence = 0.001
	name = "NessaCountsTheShortSack"
	rig.add_child(self)
	return true


func _occupied(hand: int) -> bool:
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name != rig.get_bone_name(hand): continue
		for held: MeshInstance3D in socket.find_children("*", "MeshInstance3D", true, false):
			if held.mesh != null and held.layers != 0 and held.is_visible_in_tree(): return true
	return false


func _prepare_digits(arm: Dictionary) -> void:
	var wrist := rig.get_bone_global_rest(arm.hand)
	var palm_frame := (arm.frame as Basis).inverse()
	var suffix := "_l" if float(arm.side) < 0.0 else "_r"
	for item: Dictionary in arm.fingers:
		var finger := item.duplicate()
		var bone := int(finger.bone)
		var knuckle := str(rig.get_bone_name(bone)).contains("_01_")
		var rest := rig.get_bone_global_rest(bone)
		finger["splay_axis"] = (rest.basis.inverse() * wrist.basis * palm_frame.z).normalized()
		finger["splay"] = float({"index":-0.12, "middle":-0.05, "ring":0.05, "pinky":0.13}[finger.digit]) if knuckle else 0.0
		finger["rows"] = free_hands.size() == 1 or float(arm.side) < 0.0
		digits.append(finger)
	for digit: String in ["index", "middle", "ring", "pinky"]:
		var tip := rig.find_bone(digit + "_03" + suffix)
		if tip < 0: continue
		var local_axis := (rig.get_bone_global_rest(tip).basis.inverse() * wrist.basis * palm_frame.y.cross(palm_frame.z * float(arm.side))).normalized()
		digits.append({"bone":tip, "digit":digit, "axis":local_axis, "rest":rig.get_bone_rest(tip).basis.orthonormalized().get_rotation_quaternion(),
			"angle":0.45, "splay":0.0, "splay_axis":Vector3.UP, "rows":free_hands.size() == 1 or float(arm.side) < 0.0})
	# Keep the thumb across the palm so the hand reads in groups of three.
	var thumb := rig.find_bone("thumb_01" + suffix)
	var next := rig.find_bone("thumb_02" + suffix)
	var middle := rig.find_bone("middle_01" + suffix)
	if mini(thumb, mini(next, middle)) < 0: return
	var base := rig.get_bone_global_rest(thumb)
	var first_segment := (rig.get_bone_global_rest(next).origin - base.origin).normalized()
	var towards := (rig.get_bone_global_rest(middle).origin - base.origin).normalized()
	var fold := Basis(Quaternion(first_segment, towards))
	var goal := (wrist.basis.inverse() * fold * base.basis).orthonormalized().get_rotation_quaternion()
	thumbs.append({"bone":thumb, "pose":rig.get_bone_rest(thumb).basis.orthonormalized().get_rotation_quaternion().slerp(goal, 0.72)})


func retire() -> void:
	active = false
	queue_free()


func _process_modification() -> void:
	if not is_instance_valid(performance) or not performance.active or not is_instance_valid(driver) or driver.dead or driver.distance_suspended or not driver.story_dialogue_active or not rig.is_visible_in_tree():
		retire()
		return
	if waiting_for_voice:
		var delivery: Dictionary = performance.audio_source.get_dialogue_delivery(false) if is_instance_valid(performance.audio_source) else {}
		if delivery.get("pending", false) or delivery.get("paused", false):
			started = performance.elapsed
			return
		waiting_for_voice = false
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	var beat := 2.65 if still else maxf(0.0, float(performance.elapsed) - started)
	if not still and beat >= 5.25:
		active = false
		return
	influence = 1.0 if still else maxf(0.001, smoothstep(0.03, 0.64, beat) * (1.0 - smoothstep(4.52, 5.25, beat)))
	var removed := smoothstep(1.42, 2.30, beat)
	var left := IK.world(rig, arms[0].upper)
	var right := IK.world(rig, arms[1].upper)
	across = (right - left).slide(Vector3.UP).normalized()
	forward = driver.get_visible_forward().slide(across).slide(Vector3.UP).normalized()
	if across.is_zero_approx() or forward.is_zero_approx(): return
	var chest := left.lerp(right, 0.5)
	for arm: Dictionary in free_hands:
		var side := float(arm.side)
		var rows := free_hands.size() == 1 or side < 0.0
		var raised := chest + (forward * 0.58 + across * side * 0.29 - Vector3.UP * (0.08 if rows else 0.16)) * reach
		var up := (Vector3.UP + across * side * 0.16).normalized()
		var palm := (forward - across * side * (0.18 if rows else 0.25)).slide(up).normalized()
		var normal := palm * side
		var wrist := Basis(up.cross(normal), up, normal) * (arm.frame as Basis)
		IK.solve(rig, arm, raised, across, wrist, across * side * 0.68 - Vector3.UP, 1.0)
	for finger: Dictionary in digits:
		var curl := 0.08
		if finger.digit == "pinky": curl = lerpf(0.08, 1.52, removed) if finger.rows else 1.52
		var spread := float(finger.splay) * (1.0 - minf(curl / 1.52, 1.0))
		rig.set_bone_pose_rotation(finger.bone, (finger.rest as Quaternion) * Quaternion(finger.splay_axis, spread) * Quaternion(finger.axis, float(finger.angle) * curl))
	for thumb: Dictionary in thumbs:
		rig.set_bone_pose_rotation(thumb.bone, thumb.pose)
