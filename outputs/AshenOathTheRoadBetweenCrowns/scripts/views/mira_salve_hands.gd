extends "res://scripts/views/mira_hand_fit.gd"

const SALVE_LINE := "Sella bought salve for Oren's hands. Too much carving. I have one jar she never collected."

var performance: Node
var preferences: Node
var started_at := 0.0
var waiting_for_voice := true
var fingertips := Vector3.ZERO
var thumb_pad := Vector3.ZERO
var resting_joints: Dictionary[int, Quaternion] = {}


static func matches(page: Dictionary) -> bool:
	return page.get("scene_id") == "mira" and page.get("speaker_id") == "mira" and page.get("text") == SALVE_LINE


func begin(actor: Node3D, settings: Node) -> bool:
	performance = actor.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or performance.profile.get("id") != "mira": return false
	var animation: Node = performance.driver
	if not is_instance_valid(animation) or animation.dead or not animation.story_dialogue_active or animation.distance_suspended: return false
	if not fit(animation): return false
	var thumb := rig.find_bone("thumb_02_l")
	if thumb < 0: return false
	var left_wrist := rig.get_bone_global_rest(int(arms[0].hand))
	thumb_pad = left_wrist.affine_inverse() * rig.get_bone_global_rest(thumb).origin
	for digit: String in ["index", "middle"]:
		var middle := rig.find_bone(digit + "_02_r")
		var distal := rig.find_bone(digit + "_03_r")
		if middle < 0 or distal < 0: return false
		var joint := rig.get_bone_global_rest(middle).origin
		var tip := rig.get_bone_global_rest(distal).origin
		var wrist := rig.get_bone_global_rest(int(arms[1].hand))
		fingertips += (wrist.affine_inverse() * (tip + (tip - joint) * 0.72)) * 0.5
	for side: String in ["l", "r"]:
		for joint_name: String in ["thumb_01", "thumb_02", "thumb_03", "index_03", "middle_03"]:
			var joint := rig.find_bone(joint_name + "_" + side)
			if joint >= 0: resting_joints[joint] = rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or str(socket.bone_name) not in ["hand_l", "hand_r"]: continue
		for mesh: MeshInstance3D in socket.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh != null and mesh.layers != 0 and mesh.is_visible_in_tree(): return false
	preferences = settings
	started_at = performance.elapsed
	influence = 0.001
	name = "MiraRemembersOrensHands"
	rig.add_child(self)
	return true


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
			started_at = performance.elapsed
			return
		waiting_for_voice = false
	var seconds := maxf(0.0, float(performance.elapsed) - started_at)
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	if not still and seconds >= 3.5:
		active = false
		return
	var beat := 1.61 if still else seconds
	influence = 1.0 if still else maxf(0.001, smoothstep(0.10, 0.84, beat) * (1.0 - smoothstep(2.55, 3.50, beat)))
	var left: Dictionary = arms[0]
	var right: Dictionary = arms[1]
	var l := IK.world(rig, left.upper)
	var r := IK.world(rig, right.upper)
	across = (r - l).slide(Vector3.UP).normalized()
	forward = driver.get_visible_forward().slide(across).slide(Vector3.UP).normalized()
	if across.is_zero_approx() or forward.is_zero_approx(): return
	# Turn the left palm toward Kael. Two extended fingertips follow the
	# fleshy thumb pad once; the other fingers stay folded out of the way.
	var raised := l.lerp(r, 0.5) + (forward * 0.54 - Vector3.UP * 0.40 - across * 0.11) * reach
	var along := (across * 0.83 + forward * 0.40 + Vector3.UP * 0.24).normalized()
	var palm := (Vector3.UP * 0.76 + forward * 0.65).slide(along).normalized()
	var left_wrist := _wrist(left, along, palm)
	_place_hand(left, raised, left.palm, left_wrist)
	var sweep := smoothstep(1.05, 1.99, beat)
	var lift := (1.0 - smoothstep(0.65, 1.05, beat)) + smoothstep(2.07, 2.54, beat)
	var left_pose := rig.global_transform * rig.get_bone_global_pose(int(left.hand))
	var contact := left_pose * (thumb_pad * 0.46 + Vector3(left.palm) * lerpf(0.18, 0.62, sweep))
	contact += palm * (0.014 + lift * 0.068)
	var working := (-across * 0.68 + forward * 0.24 - Vector3.UP * 0.60).normalized()
	var right_wrist := _wrist(right, working, (-palm).slide(working).normalized())
	_place_hand(right, contact, fingertips, right_wrist)
	for joint: int in resting_joints:
		rig.set_bone_pose_rotation(joint, resting_joints[joint])


func _wrist(arm: Dictionary, along: Vector3, palm: Vector3) -> Basis:
	var z := palm * float(arm.side)
	return Basis(along.cross(z), along, z) * (arm.frame as Basis)


func _place_hand(arm: Dictionary, point: Vector3, local_point: Vector3, wrist: Basis) -> void:
	var scale_at_hand := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var goal := point - wrist * (scale_at_hand * local_point)
	var pole := across * float(arm.side) * 0.58 - Vector3.UP * 0.75
	IK.solve(rig, arm, goal, across, wrist, pole, 1.0)
	for finger: Dictionary in arm.fingers:
		var curl := 0.11 if float(arm.side) < 0 else (0.0 if finger.digit in ["index", "middle"] else 0.68)
		rig.set_bone_pose_rotation(finger.bone, (finger.rest as Quaternion) * Quaternion(finger.axis, float(finger.angle) * curl))
