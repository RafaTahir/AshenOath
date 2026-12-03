extends SkeletonModifier3D
## A temporary finish on P01's story_offer. Only the rig moves; both planted
## boots, the character controller and the companion retain their own ground.

const IK = preload("res://scripts/views/character_arm_ik.gd")
const Jaw = preload("res://scripts/views/bracken_jaw_hollow.gd")
# The exposed pad of P01's regular-skin index finger, just short of the tip.
# These are its native bind-space vertex and two weights in Kael_MI_Regular_Male.
const PAD := Vector3(-.8872667, 1.4380275, -.03561734)
const PAD_JOINTS := [&"index_03_r", &"index_04_leaf_r"]
const PAD_WEIGHTS := [0.97343, 0.02657]

var actor: CharacterBody3D
var companion: Node3D
var game: Node
var rig: Skeleton3D
var touch: Marker3D
var stroke: Marker3D
var seconds := 0.0
var grounded := Vector3.ZERO
var front := Vector3.FORWARD
var right := Vector3.RIGHT
var size_ratio := 1.0
var reach := 0.0
var arm: Dictionary
var hip := -1
var spine := PackedInt32Array()
var legs: Array[Dictionary] = []
var fingers: Array[Dictionary] = []
var pad_bones := PackedInt32Array()
var pad_points := PackedVector3Array()
var finger := Vector3.INF
var still_offer := Vector3.INF
var accepted_at := -1.0
var touched := false
var food := false
var ended := false

static func begin(player: CharacterBody3D, bracken: Node3D, duration: float, food_target: Marker3D = null) -> Node:
	if not is_instance_valid(player) or not is_instance_valid(bracken) or duration <= 0.: return null
	var driver: Node = player.animation_driver
	if not is_instance_valid(driver) or not is_instance_valid(driver.character_root): return null
	var body := driver.character_root.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	var skeleton := driver.get_skeleton() as Skeleton3D
	if body == null or body.skin == null or skeleton == null or body.get_node_or_null(body.skeleton) != skeleton: return null
	var pose := new()
	pose.actor = player
	pose.companion = bracken
	pose.game = bracken.game
	pose.rig = skeleton
	pose.seconds = duration
	pose.food = food_target != null
	pose.touch = food_target
	pose.grounded = player.global_position
	if not pose._available() or not pose._fit(body):
		pose.free()
		return null
	pose.name = &"KaelOffersHisHand"
	skeleton.add_child(pose)
	bracken.tree_exiting.connect(pose.retire, CONNECT_ONE_SHOT)
	if is_instance_valid(player.input_source):
		player.input_source.input_context_changed.connect(pose._context_changed)
	return pose

func _fit(body: MeshInstance3D) -> bool:
	arm = IK.bind_gripping_hand(rig, "r", 1.0)
	if arm.is_empty(): return false
	for name_key: String in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01"]:
		var joint := rig.find_bone(name_key)
		if joint < 0: return false
		spine.append(joint)
	hip = spine[0]
	var other := rig.find_bone("upperarm_l")
	if other < 0: return false
	right = (IK.world(rig, arm.upper) - IK.world(rig, other)).slide(Vector3.UP).normalized()
	front = (companion.global_position - grounded).slide(Vector3.UP).normalized()
	if right.is_zero_approx() or front.is_zero_approx() or absf(right.dot(front)) > .48: return false
	right = right.slide(front).normalized()
	var elbow := IK.world(rig, arm.lower)
	reach = elbow.distance_to(IK.world(rig, arm.upper)) + elbow.distance_to(IK.world(rig, arm.hand))
	size_ratio = reach / .4914
	for side: String in ["r", "l"]:
		var leg := {"side": 1.0 if side == "r" else -1.0}
		for part: String in ["thigh", "calf", "foot"]:
			var joint := rig.find_bone(part+"_"+side)
			if joint < 0: return false
			leg[part] = joint
		var boot := rig.global_transform * rig.get_bone_global_pose(leg.foot)
		leg.merge({"upper":leg.thigh, "lower":leg.calf, "hand":leg.foot,
				"ankle":boot.origin, "basis":boot.basis.orthonormalized()})
		legs.append(leg)
	for pad_name: StringName in PAD_JOINTS:
		var joint := rig.find_bone(pad_name)
		if joint < 0: return false
		for bind in body.skin.get_bind_count():
			if body.skin.get_bind_name(bind) == pad_name or (body.skin.get_bind_name(bind) == &"" and body.skin.get_bind_bone(bind) == joint):
				pad_bones.append(joint)
				pad_points.append(body.skin.get_bind_pose(bind) * PAD)
				break
	if pad_points.size() != 2: return false
	var hand_rest := rig.get_bone_global_rest(arm.hand).basis
	var axes: Basis = arm.frame
	for digit: String in ["thumb", "index", "middle", "ring", "pinky"]:
		for n in range(1, 4):
			var joint := rig.find_bone("%s_0%d_r" % [digit, n])
			if joint < 0: return false
			var axis := (rig.get_bone_global_rest(joint).basis.inverse() * hand_rest * axes.y.cross(axes.z)).normalized()
			var bend := float({"thumb":.04,"index":.045,"middle":.07,"ring":.18,"pinky":.24}[digit])
			var neutral := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()
			fingers.append({"bone":joint, "soft":neutral * Quaternion(axis, bend*(.6 if n == 3 else 1.))})
	if food:
		stroke = touch
	else:
		touch = Jaw.marker(companion)
		stroke = Jaw.marker(companion, true)
	if touch == null or stroke == null: return false
	var offset := touch.global_position - grounded
	# An animal behind his ankle or on the far side of a ledge is outside
	# this planted crouch. Leave the underlying offer animation in charge.
	var depth := offset.dot(front) / size_ratio
	if depth < .11 or depth > .66 or absf(offset.dot(right)) > .30*size_ratio or offset.y < .085*size_ratio or offset.y > .44*size_ratio: return false
	finger = _pad()
	return true

func _available() -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(companion) or not is_instance_valid(game): return false
	if not actor.is_inside_tree() or actor.is_queued_for_deletion() or not companion.is_inside_tree() or companion.is_queued_for_deletion(): return false
	if game.zone_root != companion.get_parent() or game.player != actor or game.zone_transition_pending or actor.get_tree().paused: return false
	var required := "feed" if food else "pet"
	if actor.companion_gesture_kind != required or not companion.adopted or companion.care_kind != required or not companion.care_started or not companion.threats.is_empty(): return false
	if not actor.can_control or actor.transition_locked or actor.health_component.dead or not actor.is_on_floor(): return false
	if not is_instance_valid(actor.input_source) or not actor.input_source.is_gameplay_context(): return false
	if actor.locomotion_velocity.length_squared() > .02 or grounded.distance_squared_to(actor.global_position) > .01: return false
	if actor.equipment_loadout.is_drawn() or actor.equipment_loadout.is_transitioning() or actor.dodge_time > 0. or actor.hurt_react_time > 0. or actor.attack_anim_time > 0. or actor.beam_cast_state != "": return false
	var driver: Node = actor.animation_driver
	return is_instance_valid(driver) and not driver.dead and not driver.story_dialogue_active and not driver.distance_suspended and (not driver.has_active_action() or driver.current_state == "story_offer")

func _process_modification() -> void:
	if ended: return
	if not _available() or not is_instance_valid(touch) or not is_instance_valid(stroke) or not touch.is_visible_in_tree():
		retire()
		return
	var t := clampf(float(companion.care_elapsed) / seconds, 0., 1.)
	var crouch := smoothstep(0., .30, t) * (1.-smoothstep(.85, 1., t))
	var hand := smoothstep(.04, .30, t) * (1.-smoothstep(.84, .98, t))
	var preferences: Node = actor.input_source.settings_manager
	var quiet: bool = companion.care_watching or (is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false)))
	var rub := 0.0
	if not food and not quiet and accepted_at >= 0. and accepted_at < .64:
		rub = smoothstep(maxf(.48, accepted_at), .76, t)
	var outward := touch.global_basis.z.lerp(stroke.global_basis.z, rub).normalized()
	var surface := touch.global_position.lerp(stroke.global_position, rub)
	if not food and quiet and accepted_at >= 0. and t >= .53:
		if not still_offer.is_finite(): still_offer = surface
		surface = still_offer
	var wait := (1.-smoothstep(.29, .45, t)) + smoothstep(.80, .91, t)
	var goal := surface + wait * (outward * .049 + right * .015 - front * .021) * size_ratio
	var palm := Vector3.UP if food else Vector3.UP.lerp(-outward, .53).normalized()
	var along := (front*.94 - right*.36).slide(palm).normalized()
	var wrist := Basis(along.cross(palm), along, palm) * Basis(arm.frame).inverse()
	if crouch < .0001 and hand < .0001:
		finger = _pad()
		touched = false
		return
	var feet_before: Array[Transform3D] = []
	for leg in legs: feet_before.append(rig.global_transform * rig.get_bone_global_pose(leg.hand))
	_crouch(crouch)
	for item in fingers:
		var start := rig.get_bone_pose_rotation(item.bone)
		rig.set_bone_pose_rotation(item.bone, start.slerp(item.soft, hand))
	# Measure the actual pad after the fingers relax. Its offset has to be
	# rotated with the wrist; a wrist or even a distal-bone origin misses.
	var hand_world := rig.global_transform * rig.get_bone_global_pose(arm.hand)
	var wrist_goal := goal - wrist * (hand_world.basis.orthonormalized().inverse() * (_pad()-hand_world.origin))
	_fit_reach(wrist_goal, crouch)
	for i in legs.size(): _plant(legs[i], feet_before[i], crouch)
	var start_rotations := [rig.get_bone_pose_rotation(arm.upper), rig.get_bone_pose_rotation(arm.lower), rig.get_bone_pose_rotation(arm.hand)]
	var solved := IK.solve(rig, arm, wrist_goal, right, wrist, right*.71 + Vector3.DOWN*.68 - front*.10, 1.)
	if solved.is_finite() and hand < 1.:
		var joints := [arm.upper, arm.lower, arm.hand]
		for i in joints.size():
			var original: Quaternion = start_rotations[i]
			rig.set_bone_pose_rotation(joints[i], original.slerp(rig.get_bone_pose_rotation(joints[i]), hand))
	finger = _pad()
	touched = solved.is_finite() and t >= .45 and t <= .80 and finger.distance_to(touch.global_position.lerp(stroke.global_position, rub)) < .010*size_ratio
	if touched and accepted_at < 0.: accepted_at = t

func _crouch(amount: float) -> void:
	var hip_before := IK.world(rig, hip)
	var seat := grounded - front*(.091*size_ratio) - right*(.022*size_ratio)
	seat.y += .365*size_ratio
	_move_hip(hip_before.lerp(seat, amount))
	var angles := [32., 47., 57., 60.]
	for i in angles.size():
		var start := IK.world(rig, spine[i]).direction_to(IK.world(rig, spine[i+1]))
		if start.is_zero_approx(): continue
		var angle := deg_to_rad(float(angles[i]))
		var desired := (Vector3.UP*cos(angle) + front*sin(angle)).normalized()
		var turn := Basis(Quaternion.IDENTITY.slerp(Quaternion(start, desired), amount))
		var parent := rig.get_bone_parent(spine[i])
		var frame := rig.global_basis
		if parent >= 0: frame *= rig.get_bone_global_pose(parent).basis
		frame = frame.orthonormalized()
		var local := (frame.inverse()*turn*frame).get_rotation_quaternion()
		rig.set_bone_pose_rotation(spine[i], local*rig.get_bone_pose_rotation(spine[i]))

func _move_hip(position: Vector3) -> void:
	var parent := rig.get_bone_parent(hip)
	var frame := rig.global_transform
	if parent >= 0: frame *= rig.get_bone_global_pose(parent)
	rig.set_bone_pose_position(hip, frame.affine_inverse() * position)

func _fit_reach(goal: Vector3, amount: float) -> void:
	var shoulder := IK.world(rig, arm.upper)
	var flat := (shoulder-goal).slide(Vector3.UP).length_squared()
	var radius := reach - .016*size_ratio
	var vertical := sqrt(maxf(0., radius*radius-flat))
	var extra := clampf(shoulder.y-goal.y-vertical, 0., .103*size_ratio)
	_move_hip(IK.world(rig, hip) - Vector3.UP*extra*amount)

func _plant(leg: Dictionary, before: Transform3D, amount: float) -> void:
	var ankle := before.origin.lerp(leg.ankle, amount)
	var start := IK.world(rig, leg.upper)
	var knee := IK.world(rig, leg.lower)
	var axis := start.direction_to(ankle)
	var initial := (knee-start).slide(axis).normalized()
	var pole := initial.lerp((front*.75+right*float(leg.side)*.71).normalized(), amount)
	var basis := before.basis.orthonormalized().slerp(leg.basis, amount)
	IK.solve(rig, leg, ankle, right, basis, pole, 1.)

func _pad() -> Vector3:
	var point := Vector3.ZERO
	for i in pad_bones.size():
		point += (rig.get_bone_global_pose(pad_bones[i])*pad_points[i]) * float(PAD_WEIGHTS[i])
	return rig.to_global(point)

func contact_point() -> Vector3:
	return Vector3.INF if ended else finger

func crust_basis() -> Basis:
	# The crust lies across his real fingers even as he lifts his hand
	# from hip height. The grip solver's hand frame has +Z out of his palm.
	var wrist := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).orthonormalized()
	var hand_frame := wrist*Basis(arm.frame)
	var toward_kael := -hand_frame.y.normalized()
	var up := hand_frame.z.slide(toward_kael).normalized()
	return Basis(up.cross(toward_kael),up,toward_kael)

func at_contact() -> bool:
	return not ended and touched

func _context_changed(_context: String) -> void:
	if not actor.input_source.is_gameplay_context(): retire()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_inside_tree(): retire()

func retire() -> void:
	if ended: return
	ended = true
	touched = false
	active = false
	queue_free()
