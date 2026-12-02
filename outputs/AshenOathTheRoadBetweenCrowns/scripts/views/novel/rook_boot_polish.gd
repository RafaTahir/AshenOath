extends SkeletonModifier3D

## Rook tells the left-glove story with his hands after Kael lets him finish.
## The motion's tracks time the reach, wrist turn, buff and spread; the two
## hand targets use his animated shoulders, so his feet stay with the world.
const MOTION := "res://assets/characters/rook_boot_polish.tres"
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")

var game: Node
var actor: Node3D
var driver: Node
var rig: Skeleton3D
var motion: Animation
var hands: Array[Dictionary] = []
var clock := 0.0
var reduced := false
var reach := INF
var head := -1
var smile_track := -1
var listener_track := -1
var smile_offsets: Dictionary[int, Vector3] = {}


static func present(host: Node, source: Node3D) -> void:
	if host.current_zone_id != "greyfen" or not is_instance_valid(source) or not source.is_visible_in_tree(): return
	if source != Cast.registered_actor(host.zone_root, "rook") or source.get("interaction_id") != "rook": return
	if host.story_state.get_flag("novel_heard_rook_boots_and_supper", false) != true or int(host.story_state.get_flag("novel_step_boots_and_supper", 0)) != 1: return
	if not host.input_router.is_gameplay_context() or host.get_tree().paused or host._story_has_active_combat(): return
	if Presence.has_protected_owner(source) or source.has_meta("cast_social_owner") or str(source.get_meta("locomotion_owner", "")) not in ["", "greyfen_life"]: return
	var performer := source.find_child("CharacterAnimationDriver", true, false)
	if performer == null or not performer.is_valid() or performer.dead or performer.distance_suspended or performer.story_dialogue_active or performer.has_active_action(): return
	var body := source.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or not body.is_visible_in_tree() or body.skin == null: return
	var skeleton := performer.get_skeleton() as Skeleton3D
	if skeleton == null or not skeleton.is_ancestor_of(body) or skeleton.has_node("RooksGloveStory"): return
	if not ResourceLoader.exists(MOTION): return
	var clip := load(MOTION) as Animation
	if clip == null: return
	var gesture := new()
	gesture.name = "RooksGloveStory"
	gesture.game = host
	gesture.actor = source
	gesture.driver = performer
	gesture.rig = skeleton
	gesture.motion = clip
	var settings: Node = host.input_router.settings_manager
	gesture.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	if not gesture._fit() or not Presence.claim(source, "work", gesture.get_instance_id()):
		gesture.free()
		return
	source.set_meta("cast_work_cancel", gesture.stop)
	skeleton.add_child(gesture)
	host.input_router.input_context_changed.connect(gesture._context_changed)
	performer.action_started.connect(gesture._action_started)
	source.visibility_changed.connect(gesture._visibility_changed)


func _fit() -> bool:
	head = rig.find_bone("Head")
	smile_track = motion.find_track(^".:crooked_smile", Animation.TYPE_VALUE)
	listener_track = motion.find_track(^".:meet_listener", Animation.TYPE_VALUE)
	# Lift the left corner ahead of the right, using his native facial controls.
	var offsets := {"Mouth_L": Vector3(0.0021, 0.0044, 0), "Mouth_R": Vector3(-0.0008, 0.0016, 0),
		"Brow_L": Vector3(0, 0.0021, 0), "LidLower_L": Vector3(0, 0.0006, 0)}
	for control: String in offsets:
		var bone := rig.find_bone("Face_" + control)
		if bone >= 0:
			smile_offsets[bone] = rig.get_bone_rest(bone).basis * Vector3(offsets[control])
	for socket: Node in rig.get_children():
		var attachment := socket as BoneAttachment3D
		if attachment == null or str(attachment.bone_name) not in ["hand_l", "hand_r"]: continue
		for item: Node in attachment.find_children("*", "MeshInstance3D", true, false):
			var held := item as MeshInstance3D
			if held.mesh != null and held.layers != 0 and held.is_visible_in_tree(): return false
	for suffix: String in ["l", "r"]:
		var upper := rig.find_bone("upperarm_" + suffix)
		var lower := rig.find_bone("lowerarm_" + suffix)
		var hand := rig.find_bone("hand_" + suffix)
		var index := rig.find_bone("index_01_" + suffix)
		var middle := rig.find_bone("middle_01_" + suffix)
		var pinky := rig.find_bone("pinky_01_" + suffix)
		if [upper, lower, hand, index, middle, pinky].has(-1): return false
		var wrist := rig.get_bone_global_rest(hand)
		var local := wrist.affine_inverse()
		var palm := local * rig.get_bone_global_rest(middle).origin
		var along := palm.normalized()
		var width := (local * rig.get_bone_global_rest(index).origin - local * rig.get_bone_global_rest(pinky).origin).slide(along).normalized()
		if along.is_zero_approx() or width.is_zero_approx(): return false
		var frame := Basis(width, along, width.cross(along))
		var side := -1.0 if suffix == "l" else 1.0
		var palm_normal := frame.z * side
		var digits: Array[Dictionary] = []
		for finger: String in ["index", "middle", "ring", "pinky"]:
			var bone := rig.find_bone(finger + "_01_" + suffix)
			if bone < 0: return false
			var axes := rig.get_bone_global_rest(bone).basis.inverse() * wrist.basis
			var spread_angle := {"index":-13., "middle":-4., "ring":6., "pinky":17.}
			digits.append({"bone":bone, "rest":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion(),
				"spread":(axes * palm_normal).normalized(), "bend":(axes * along.cross(palm_normal)).normalized(),
				"angle":deg_to_rad(float(spread_angle[finger]) * side)})
		var elbow := IK.world(rig, lower)
		reach = minf(reach, elbow.distance_to(IK.world(rig, upper)) + elbow.distance_to(IK.world(rig, hand)))
		hands.append({"upper":upper, "lower":lower, "hand":hand, "frame":frame.inverse(), "palm":palm * 0.76,
			"side":side, "digits":digits})
	return reach > 0.20


func _process(delta: float) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(driver) or not is_instance_valid(game) or not is_instance_valid(game.player):
		stop()
		return
	if driver.dead or driver.distance_suspended or driver.has_active_action() or driver.story_dialogue_active or not actor.is_visible_in_tree():
		stop()
		return
	if not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(actor) or game.zone_transition_pending or not game.input_router.is_gameplay_context():
		stop()
		return
	if game.player.has_meta("cast_social_owner") or actor.global_position.distance_squared_to(game.player.global_position) > 25.0 or game._story_has_active_combat():
		stop()
		return
	clock += delta
	if clock >= motion.length: stop()


func _process_modification() -> void:
	if not active or not is_instance_valid(driver) or not is_instance_valid(rig): return
	var weight := clampf(float(motion.value_track_interpolate(0, clock)), 0.0, 1.0)
	var between := IK.world(rig, hands[1].upper) - IK.world(rig, hands[0].upper)
	var across := between.slide(Vector3.UP).normalized()
	var forward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	if across.is_zero_approx() or forward.is_zero_approx(): return
	var meet := _finish_the_joke(forward)
	if weight < 0.001: return
	var shoulders := IK.world(rig, hands[0].upper).lerp(IK.world(rig, hands[1].upper), 0.5)
	var turnover := 0.76 if reduced else clampf(float(motion.value_track_interpolate(1, clock)), 0.0, 1.0)
	var stroke := 0.0 if reduced else float(motion.value_track_interpolate(2, clock))
	var fan := 0.88 if reduced else clampf(float(motion.value_track_interpolate(3, clock)), 0.0, 1.0)

	# One cupped hand stands in for the boot. The empty fingers on the other
	# hand turn from being shown to the listener to brushing across its toe.
	var toe := shoulders + (forward * 0.55 - Vector3.UP * 0.39 - across * 0.035) * reach
	var show_hand := shoulders + (across * 0.22 + forward * 0.45 - Vector3.UP * 0.09) * reach
	var sweep_direction := (across * 0.84 + forward * 0.54).normalized()
	var brush := toe + (Vector3.UP * 0.077 + sweep_direction * stroke * 0.13 + forward * 0.02) * reach
	var showing := (Vector3.UP * 0.96 + forward * 0.26 - across * 0.12).normalized()
	var polishing := (-across * 0.71 + forward * 0.67 - Vector3.UP * 0.13).normalized()
	_hand(hands[0], toe, sweep_direction, Vector3.UP + forward * 0.20, across, weight, 0.0, 0.37)
	_hand(hands[1], show_hand.lerp(brush, turnover), showing.lerp(polishing, turnover).normalized(),
		forward.lerp(Vector3.DOWN, turnover), across, weight, fan, 0.06 + 0.11*turnover)
	if head >= 0:
		var parent := rig.get_bone_parent(head)
		if parent >= 0:
			var basis := (rig.global_basis * rig.get_bone_global_pose(parent).basis).orthonormalized()
			var axis := (basis.inverse() * Vector3.UP.cross(forward)).normalized()
			var dip := Quaternion(axis, deg_to_rad(5.5) * turnover * weight * (1.0 - meet))
			rig.set_bone_pose_rotation(head, (dip * rig.get_bone_pose_rotation(head)).normalized())


func _finish_the_joke(forward: Vector3) -> float:
	if smile_track >= 0:
		var smile := clampf(float(motion.value_track_interpolate(smile_track, clock)), 0.0, 1.0)
		for bone: int in smile_offsets:
			rig.set_bone_pose_position(bone, rig.get_bone_pose_position(bone) + smile_offsets[bone] * smile)
	if listener_track < 0 or head < 0 or not is_instance_valid(game.player): return 0.0
	var meet := clampf(float(motion.value_track_interpolate(listener_track, clock)), 0.0, 1.0)
	if meet <= 0.0: return 0.0
	var parent := rig.get_bone_parent(head)
	if parent < 0: return meet
	var player := game.player as Node3D
	var to_kael := (player.global_position - IK.world(rig, head)).slide(Vector3.UP).normalized()
	if to_kael.is_zero_approx(): return meet
	var limit := deg_to_rad(6.0 if reduced else 16.0)
	var yaw := clampf(forward.signed_angle_to(to_kael, Vector3.UP), -limit, limit)
	var frame := (rig.global_basis * rig.get_bone_global_pose(parent).basis).orthonormalized()
	var turn := Quaternion((frame.inverse() * Vector3.UP).normalized(), yaw * meet)
	rig.set_bone_pose_rotation(head, (turn * rig.get_bone_pose_rotation(head)).normalized())
	return meet


func _hand(arm: Dictionary, goal: Vector3, along: Vector3, outward: Vector3, across: Vector3, weight: float, fan: float, curl: float) -> void:
	var side := float(arm.side)
	var palm := outward.slide(along).normalized() * side
	if palm.is_zero_approx(): return
	var wrist := Basis(along.cross(palm), along, palm) * (arm.frame as Basis)
	var scale := (rig.global_basis * rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var target := goal - wrist * (scale * (arm.palm as Vector3))
	var current := IK.world(rig, arm.hand)
	IK.solve(rig, arm, current.lerp(target, weight), across, wrist, across * side * 0.76 + Vector3.DOWN * 0.68, weight)
	for digit: Dictionary in arm.digits:
		var pose := (digit.rest as Quaternion) * Quaternion(digit.spread, float(digit.angle) * fan) * Quaternion(digit.bend, curl)
		var existing := rig.get_bone_pose_rotation(digit.bone)
		rig.set_bone_pose_rotation(digit.bone, existing.slerp(pose, weight))


func _context_changed(context: String) -> void:
	if context != "gameplay": stop()


func _action_started(_action: String) -> void:
	stop()


func _visibility_changed() -> void:
	if not actor.is_visible_in_tree(): stop()


func stop() -> void:
	if not active: return
	active = false
	set_process(false)
	Presence.release(actor, "work", get_instance_id())
	queue_free()


func _exit_tree() -> void:
	Presence.release(actor, "work", get_instance_id())
