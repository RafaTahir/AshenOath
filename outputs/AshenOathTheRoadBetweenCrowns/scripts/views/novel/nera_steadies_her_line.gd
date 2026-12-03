extends SkeletonModifier3D

## Nera steadies one turn of her own good hemp while she explains the lift.
## Her free end, relief load, partner and stance remain with the field.
const Line = preload("res://scripts/views/neras_spare_line.gd")
const Hand = preload("res://scripts/views/novel/nera_rope_hand_fit.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const DetailFrame = preload("res://scripts/views/dialogue_detail_frame.gd")
const Lip = preload("res://scripts/views/nera_lower_lip_scar.gd")
const NAME := &"NeraSteadiesHerLine"

var nera: Node3D
var talk: Node
var driver: Node
var model: MeshInstance3D
var rig: Skeleton3D
var first: Marker3D
var second: Marker3D
var arm: Dictionary
var other := -1
var span := 0.
var local_centre := Vector3.ZERO
var hand_frame := Basis.IDENTITY
var finger_ids := PackedInt32Array()
var finger_pose: Array[Quaternion] = []
var pad_joints := PackedInt32Array()
var local_pads := PackedVector3Array()
var reduced := false
var elapsed := 0.
var contact := false
var retired := false


static func begin(person: Node3D, settings: Node) -> Node:
	if not is_instance_valid(person) or not person.is_visible_in_tree(): return null
	var owner := person.get_node_or_null("StoryPerformance")
	if owner == null or not owner.active or owner.actor != person or person.get_meta("cast_dialogue_owner", 0) != owner.get_instance_id(): return null
	var body := person.find_child("C12_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.layers == 0 or not body.is_visible_in_tree(): return null
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not is_instance_valid(owner.driver) or skeleton != owner.driver.get_skeleton(): return null
	var old = skeleton.get_node_or_null(NodePath(NAME))
	if old != null:
		if old.nera == person and old._available(): return old
		old.retire()
	var near_pad := Line.marker(person)
	var far_pad := Line.marker(person, true)
	if near_pad == null or far_pad == null: return null
	var present := new()
	present.name = NAME
	present.nera = person
	present.talk = owner
	present.driver = owner.driver
	present.model = body
	present.rig = skeleton
	present.first = near_pad
	present.second = far_pad
	present.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	if not present._fit() or not present._available() or present._goal().is_empty():
		present.free()
		return null
	present.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(present)
	person.tree_exiting.connect(present.retire, CONNECT_ONE_SHOT)
	return present


func _slot(joint: int) -> int:
	var label := rig.get_bone_name(joint)
	for i in model.skin.get_bind_count():
		var key := model.skin.get_bind_name(i)
		if key == label or (key == &"" and model.skin.get_bind_bone(i) == joint): return i
	return -1


func _fit() -> bool:
	arm = IK.bind_gripping_hand(rig, "l", -1.)
	other = rig.find_bone(&"upperarm_r")
	if arm.is_empty() or other < 0: return false
	var wrist_slot := _slot(int(arm.hand))
	if wrist_slot < 0: return false
	var bind := model.skin.get_bind_pose(wrist_slot)
	local_centre = bind * Hand.CENTRE
	hand_frame = bind.basis.orthonormalized() * Basis(Hand.ACROSS, Hand.BACK.cross(Hand.ACROSS), Hand.BACK)
	for label: StringName in Hand.FINGER_TURNS:
		var bone := rig.find_bone(label)
		if bone < 0: return false
		var vector: Vector3 = Hand.FINGER_TURNS[label]
		var bend := Quaternion(vector.normalized(), vector.length()) if not vector.is_zero_approx() else Quaternion.IDENTITY
		_add_finger(bone, bend)
	var wrist := rig.get_bone_global_rest(int(arm.hand)).basis
	var axes: Basis = arm.frame
	var natural_flex := wrist * axes.y.cross(-axes.z)
	for digit: String in ["index", "pinky"]:
		for i in range(1, 4):
			var bone := rig.find_bone("%s_0%d_l" % [digit, i])
			if bone < 0: return false
			var axis := (rig.get_bone_global_rest(bone).basis.inverse() * natural_flex).normalized()
			var amount := (.075 if digit == "index" else .32) * (.57 if i == 3 else 1.)
			_add_finger(bone, Quaternion(axis, amount))
	for label: StringName in [&"middle_03_l", &"ring_03_l"]:
		var joint := rig.find_bone(label)
		var slot := _slot(joint) if joint >= 0 else -1
		if slot < 0: return false
		pad_joints.append(joint)
		local_pads.append(model.skin.get_bind_pose(slot) * (Hand.DISTAL_PADS[label] as Vector3))
	var elbow := IK.world(rig, int(arm.lower))
	span = elbow.distance_to(IK.world(rig, int(arm.upper))) + elbow.distance_to(IK.world(rig, int(arm.hand)))
	return span > .25 and span < 1.05


func _add_finger(bone: int, bend: Quaternion) -> void:
	finger_ids.append(bone)
	finger_pose.append((rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion() * bend).normalized())


func _free_hand() -> bool:
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or not socket.is_visible_in_tree(): continue
		if socket.bone_name != &"hand_l" and socket.bone_idx != int(arm.hand): continue
		for raw: Node in socket.find_children("*", "GeometryInstance3D", true, false):
			var held := raw as GeometryInstance3D
			if held.layers != 0 and held.is_visible_in_tree(): return false
	return true


func _available() -> bool:
	return not retired and is_instance_valid(nera) and nera.is_visible_in_tree() and not nera.is_queued_for_deletion() \
			and is_instance_valid(first) and is_instance_valid(second) and first.is_visible_in_tree() and second.is_visible_in_tree() \
			and is_instance_valid(talk) and talk.active and talk.actor == nera and nera.get_meta("cast_dialogue_owner", 0) == talk.get_instance_id() \
			and not nera.has_meta("cast_work_owner") and not nera.has_meta("cast_social_owner") and not nera.has_meta("cast_cinematic_owner") \
			and is_instance_valid(driver) and not driver.dead and not driver.distance_suspended and driver.story_dialogue_active \
			and not driver.has_active_action() and model.layers != 0 and model.is_visible_in_tree() and _free_hand()


func _goal() -> Dictionary:
	var a := Line.sample(first)
	var b := Line.sample(second)
	var along := a.origin.direction_to(b.origin)
	var outward := (a.basis.z + b.basis.z).slide(along).normalized()
	if along.is_zero_approx() or outward.is_zero_approx(): return {}
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(arm.hand))
	var basis := Basis(along, outward.cross(along), outward) * hand_frame.transposed()
	var middle := (a.origin + b.origin) * .5
	var to := middle - basis * (wrist.basis.get_scale().abs() * local_centre)
	if IK.world(rig, int(arm.upper)).distance_to(to) > span - .005: return {}
	return {"to":to, "basis":basis, "wrist":wrist, "first":a.origin, "second":b.origin, "outward":outward}


func _process(delta: float) -> void:
	if not _available():
		retire()
		return
	if reduced: return
	if elapsed >= 2.75:
		# The normal reading view may remain open indefinitely after her hand
		# has come down. The page owner still holds the camera and lease.
		active = false
		set_process(false)
		return
	var audio: Node = talk.audio_source
	var delivery: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if delivery.get("paused", false) or delivery.get("pending", false): return
	elapsed = minf(2.75, elapsed + delta)


func _process_modification() -> void:
	contact = false
	if not _available(): return
	var amount := 1. if reduced else smoothstep(.035, .96, elapsed) * (1. - smoothstep(1.97, 2.72, elapsed))
	if amount < .0001: return
	var aim := _goal()
	if aim.is_empty(): return
	var wrist: Transform3D = aim.wrist
	var shoulder := IK.world(rig, int(arm.upper))
	var right := shoulder.direction_to(IK.world(rig, other)).slide(Vector3.UP).normalized()
	var pole := shoulder.direction_to(IK.world(rig, int(arm.lower))).lerp((-right * .73 - Vector3.UP * .68).normalized(), amount)
	# The hand approaches from outside the jacket; it never hooks the load.
	var target := wrist.origin.lerp(aim.to as Vector3, amount) + (aim.outward as Vector3) * (.063 * sin(PI * amount))
	var basis := wrist.basis.orthonormalized().slerp(aim.basis as Basis, amount)
	if not IK.solve(rig, arm, target, right, basis, pole, 1.).is_finite(): return
	for i in finger_ids.size():
		var joint := finger_ids[i]
		rig.set_bone_pose_rotation(joint, rig.get_bone_pose_rotation(joint).slerp(finger_pose[i], amount))
	if amount >= .999:
		var middle := rig.to_global(rig.get_bone_global_pose(pad_joints[0]) * local_pads[0])
		var ring := rig.to_global(rig.get_bone_global_pose(pad_joints[1]) * local_pads[1])
		contact = middle.distance_squared_to(aim.first as Vector3) < .000018 and ring.distance_squared_to(aim.second as Vector3) < .000018


func compose(camera: Node, person: Node3D, host: Node, show_sleeve := false) -> Dictionary:
	if not _available() or person != nera or not is_instance_valid(host) or not host.zone_root.is_ancestor_of(nera): return {}
	var aim := _goal()
	if aim.is_empty(): return {}
	var coil := ((aim.first as Vector3) + (aim.second as Vector3)) * .5
	var clearance := {}
	if is_instance_valid(host.player): clearance[host.player] = .23
	if show_sleeve:
		var darn := Line.sleeve_marker(nera)
		if is_instance_valid(darn):
			# The page starts while the hand is still coming up. Include the
			# repaired forearm and the rope together from that first frame.
			var mend := Line.sample(darn)
			var center := mend.origin.lerp(coil,.46)
			var facing: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
			var view := (facing*.72+mend.basis.z*.54).normalized()
			var reach := (coil-mend.origin).slide(Vector3.UP).length()
			var size := Vector2(maxf(.13,reach*.56+.065),maxf(.095,absf(coil.y-mend.origin.y)*.57+.07))
			var framed := DetailFrame.compose(host,camera,center,view,size,.49,"nera_coat_%d"%nera.get_instance_id(),clearance)
			if not framed.is_empty(): return framed
	var lip := Lip.marker(nera)
	var jaw := rig.find_bone(&"Face_Jaw")
	if lip == null and jaw < 0: return {}
	var mouth := lip.global_position if lip != null else IK.world(rig, jaw)
	var shoulder := IK.world(rig, int(arm.upper))
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var left := (shoulder - IK.world(rig, other)).slide(Vector3.UP).normalized()
	var focus := coil.lerp(mouth, .50) + left * .032
	var half_height := maxf(.20, absf(mouth.y - coil.y) * .50 + .105)
	var half_width := maxf(.255, absf((shoulder - focus).dot(left)) + .085)
	return DetailFrame.compose(host, camera, focus, (front + left * .22).normalized(),
			Vector2(half_width, half_height), .78, "nera_hemp_%d" % nera.get_instance_id(), clearance, left)


func at_contact() -> bool:
	return contact and not retired


func retire() -> void:
	if retired: return
	retired = true
	contact = false
	active = false
	set_process(false)
	if get_parent() != null: name = &"RetiringNerasHempGrip"
	queue_free()
