extends SkeletonModifier3D

## The two people from the inspection passage catch their breath on their own feet.
## All timing comes from the existing south-yard shot, including its final held frame.
const Driver = preload("res://scripts/character_animation_driver.gd")
const Presence = preload("res://scripts/character_presence.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")

# Original C11 skin vertex on the upper lip and a point in the linen just
# above her right elbow. Retain the donor skin's inverse binds even on LODs.
const LIP := Vector3(-0.00172591, 1.59626412, 0.09971438)
const LIP_WEIGHTS := {&"Head":0.74364781, &"Face_Jaw":0.13861166, &"neck_01":0.06145697, &"Face_Mouth_R":0.05628357}
const SLEEVE := Vector3(-0.37286314, 1.44090712, -0.02002758)
const SLEEVE_WEIGHTS := {&"upperarm_r":0.93378246, &"lowerarm_r":0.06621756}

var film: Node
var body: Node3D
var driver: Driver
var rig: Skeleton3D
var assembly: MeshInstance3D
var joints: Dictionary = {}
var arms: Array[Dictionary] = []
var lip: Array[Dictionary] = []
var linen: Array[Dictionary] = []
var hand_props: Dictionary = {}
var shoulder_cough := false
var still := false

static func begin(shot: Node, worker: Node3D, reduced: bool) -> void:
	if worker.name not in [&"MillWorkerBody0", &"MillWorkerBody1"] or worker.get_meta("locomotion_owner", "") != "mill_escort": return
	var animation := worker.find_child("CharacterAnimationDriver", true, false) as Driver
	if animation == null or not animation.is_valid(): return
	var cough := worker.name == &"MillWorkerBody1"
	var native := worker.find_child("C11_MotionFittedAssembly" if cough else "C04_MotionFittedAssembly", true, false) as MeshInstance3D
	if native == null or native.skin == null or animation.skeleton != native.get_node_or_null(native.skeleton): return
	var pose := new()
	pose.name = "MillWorkerInCleanAir"
	pose.film = shot
	pose.body = worker
	pose.driver = animation
	pose.rig = animation.skeleton
	pose.assembly = native
	pose.shoulder_cough = cough
	pose.still = reduced
	if pose.rig.has_node(^"MillWorkerInCleanAir") or not pose._fit() or not pose._owns_escort():
		pose.free()
		return
	pose.rig.add_child(pose)
	shot.tree_exiting.connect(pose.retire, CONNECT_ONE_SHOT)

func _fit() -> bool:
	for joint: StringName in [&"spine_01", &"spine_02", &"neck_01", &"Head", &"clavicle_r", &"upperarm_l", &"upperarm_r", &"thigh_l", &"thigh_r", &"calf_l", &"calf_r"]:
		var index := rig.find_bone(joint)
		if index < 0: return false
		joints[joint] = index
	for suffix: String in (["r"] if shoulder_cough else ["l", "r"]):
		var arm := IK.bind_gripping_hand(rig, suffix, 1.0 if suffix == "r" else -1.0)
		if arm.is_empty(): return false
		arms.append(arm)
		var carried: Array[GeometryInstance3D] = []
		for child in rig.get_children():
			var socket := child as BoneAttachment3D
			if socket == null: continue
			if socket.bone_idx != int(arm.hand) and socket.bone_name != StringName("hand_" + suffix): continue
			for item in socket.find_children("*", "GeometryInstance3D", true, false):
				carried.append(item as GeometryInstance3D)
		hand_props[suffix] = carried
	if shoulder_cough:
		lip = _bind_point(LIP, LIP_WEIGHTS)
		linen = _bind_point(SLEEVE, SLEEVE_WEIGHTS)
		return not lip.is_empty() and not linen.is_empty()
	return true

func _bind_point(point: Vector3, weights: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var skin := assembly.skin
	for joint: StringName in weights:
		var index := rig.find_bone(joint)
		if index < 0: return []
		var found := false
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) != joint and not (skin.get_bind_name(i) == &"" and skin.get_bind_bone(i) == index): continue
			result.append({"bone":index, "local":skin.get_bind_pose(i) * point, "weight":weights[joint]})
			found = true
			break
		if not found: return []
	return result

func _point(parts: Array[Dictionary]) -> Vector3:
	var point := Vector3.ZERO
	for part: Dictionary in parts:
		point += (rig.get_bone_global_pose(int(part.bone)) * Vector3(part.local)) * float(part.weight)
	return rig.to_global(point)

func _owns_escort() -> bool:
	return is_instance_valid(film) and film.is_inside_tree() and not film.is_queued_for_deletion() \
		and is_instance_valid(body) and body.is_visible_in_tree() and body.get_meta("locomotion_owner", "") == "mill_escort" \
		and is_instance_valid(driver) and not driver.dead and not driver.distance_suspended and not driver.has_active_action() \
		and not driver.story_dialogue_active and driver.current_speed_mps < 0.08 and not Presence.has_protected_owner(driver.character_root) \
		and is_instance_valid(assembly) and assembly.is_visible_in_tree() and assembly.layers != 0

func _process_modification() -> void:
	if not _owns_escort():
		retire()
		return
	var right := (IK.world(rig, int(joints.upperarm_r)) - IK.world(rig, int(joints.upperarm_l))).slide(Vector3.UP).normalized()
	var front := driver.get_visible_forward().slide(right).normalized()
	if right.is_zero_approx() or front.is_zero_approx(): return
	var t := float(film.elapsed)
	if shoulder_cough: _turn_into_sleeve(t, right, front)
	else: _catch_breath(t, right, front)

func _turn_into_sleeve(t: float, right: Vector3, front: Vector3) -> void:
	var close := 1.0 if still else smoothstep(0.04, 0.86, t) * (1.0 - smoothstep(1.95, 3.64, t))
	if close < 0.001: return
	var catch := 0.0 if still else sin(PI * smoothstep(1.05, 1.45, t))
	var pitch := Vector3.UP.cross(front).normalized()
	_turn(int(joints.spine_02), pitch, deg_to_rad(9.0 * close + 7.0 * catch))
	_turn(int(joints.neck_01), pitch, deg_to_rad(15.0 * close + 4.0 * catch))
	_turn(int(joints.Head), Vector3.UP, front.signed_angle_to(right, Vector3.UP) * 0.43 * close)
	var arm: Dictionary = arms[0]
	if not _free_hand(arm): return
	# Raise the shoulder under her turned cheek; fold her forearm across her
	# chest. The elbow-to-wrist segment stays below the face, clear of the nose.
	_turn(int(joints.clavicle_r), Vector3.UP.cross(right).normalized(), deg_to_rad(13.0 * close))
	var mouth := _point(lip)
	var goal := mouth + front * 0.012 + right * 0.012 - Vector3.UP * 0.008
	_aim(int(arm.upper), _point(linen), goal, close)
	var elbow := IK.world(rig, int(arm.lower))
	var lower_direction := (-right * 0.79 - Vector3.UP * 0.45 + front * 0.29).normalized()
	_aim(int(arm.lower), IK.world(rig, int(arm.hand)), elbow + lower_direction * 0.25, close)
	# The original sleeve corner spans the elbow hinge. Finish its small
	# secondary displacement after bending the forearm.
	var follow := smoothstep(0.76, 1.0, close)
	if follow > 0.0: _aim(int(arm.upper), _point(linen), goal, follow)

func _catch_breath(t: float, right: Vector3, front: Vector3) -> void:
	var lean := 0.87 if still else smoothstep(0.04, 1.12, t) * (1.0 - smoothstep(2.42, 4.24, t))
	if lean < 0.001: return
	var pitch := Vector3.UP.cross(front).normalized()
	_turn(int(joints.spine_01), pitch, deg_to_rad(24.0) * lean)
	_turn(int(joints.spine_02), pitch, deg_to_rad(14.0) * lean)
	_turn(int(joints.neck_01), pitch, deg_to_rad(5.0) * lean)
	# A brief brace above his own knees. These are the moving thighs of the
	# existing escort body; the pelvis, boot roots and route remain untouched.
	for arm: Dictionary in arms:
		if not _free_hand(arm): continue
		var side := float(arm.side)
		var suffix := str(arm.suffix)
		var hip := IK.world(rig, int(joints["thigh_" + suffix]))
		var knee := IK.world(rig, int(joints["calf_" + suffix]))
		var hand := IK.world(rig, int(arm.hand))
		var knee_direction := (knee - hip).normalized()
		var normal := (front + right * side * 0.16).slide(knee_direction).normalized()
		var palm_at := hip.lerp(knee, 0.46) + normal * 0.078
		var along := (knee_direction + right * side * 0.12).slide(normal).normalized()
		var palm_face := -normal * side
		var basis := Basis(along.cross(palm_face), along, palm_face) * (arm.frame as Basis).inverse()
		var scale_at_hand := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
		var wanted := palm_at - basis * (scale_at_hand * Vector3(arm.palm))
		var shoulder := IK.world(rig, int(arm.upper))
		var elbow := IK.world(rig, int(arm.lower))
		var rest_pole := shoulder.direction_to(elbow)
		var pole := rest_pole.lerp((right * side * 0.70 + front * 0.12 - Vector3.UP * 0.55).normalized(), lean)
		IK.solve(rig, arm, hand.lerp(wanted, lean), right, basis, pole, lean)

func _free_hand(arm: Dictionary) -> bool:
	for item: GeometryInstance3D in hand_props[arm.suffix]:
		if is_instance_valid(item) and item.layers != 0 and item.is_visible_in_tree(): return false
	return true

func _aim(bone: int, from: Vector3, to: Vector3, weight: float) -> void:
	var pivot := IK.world(rig, bone)
	var first := pivot.direction_to(from)
	var second := pivot.direction_to(to)
	if first.is_zero_approx() or second.is_zero_approx(): return
	var rotation := Quaternion.IDENTITY.slerp(Quaternion(first, second), weight)
	if rotation.get_angle() > 0.0001: _turn(bone, rotation.get_axis(), rotation.get_angle())

func _turn(bone: int, axis: Vector3, angle: float) -> void:
	var parent := rig.get_bone_parent(bone)
	var frame := rig.global_basis
	if parent >= 0: frame *= rig.get_bone_global_pose(parent).basis
	frame = frame.orthonormalized()
	var local := (frame.transposed() * Basis(axis, angle) * frame).get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone, local * rig.get_bone_pose_rotation(bone))

func retire() -> void:
	active = false
	if not is_queued_for_deletion(): queue_free()
