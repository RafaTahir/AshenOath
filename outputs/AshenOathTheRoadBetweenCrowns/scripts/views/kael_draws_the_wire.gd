extends SkeletonModifier3D
## The ordinary P01 ranger's two exposed fingertips meet Tor's actual free end.
## The dialogue owns time, actors and the wire. This modifier only borrows Kael's right arm.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const LABEL := &"KaelAtTorsWire"

# Measured on Kael_MI_Regular_Male by art_source/kael_wire_grip/fit_pinch.py.
# Each exposed pad is weighted 1.0 to its native distal finger, outside the glove.
const INDEX_PAD := Vector3(-.88446975,1.43604803,-.03339660)
const THUMB_PAD := Vector3(-.78975594,1.36820495,.00043274)
const CENTER := Vector3(-.8088914,1.3828607,-.0360963)
const FACE_UP := Vector3(.9088476,-.0275382,.4162183)
const TOWARD_WRIST := Vector3(.3184130,.6903823,-.6496040)

var player: CharacterBody3D
var settings: Node
var talk: Node
var smith: Node3D
var end: Marker3D
var animation: Node
var body: MeshInstance3D
var rig: Skeleton3D
var arm: Dictionary
var collar := -1
var opposite := -1
var span := 0.
var wrist_frame := Basis.IDENTITY
var seat := Vector3.ZERO
var pads: Array[Dictionary] = []
var fingers: Array[Dictionary] = []
var motion_joints := PackedInt32Array()
var originals: Array[Quaternion] = []
var reached := 0.
var pull := 0.
var last_target := Transform3D.IDENTITY
var reach_margin := 1.0
var measured := Vector3.INF
var pinched := false
var retired := false


static func begin(kael: CharacterBody3D, preferences: Node, free_end: Marker3D) -> Node:
	if not is_instance_valid(kael) or not is_instance_valid(free_end): return null
	var performance := kael.get_node_or_null(^"StoryPerformance")
	if performance == null or not performance.active or not is_instance_valid(performance.listener): return null
	var partner := performance.listener as Node3D
	if partner == null or not partner.is_ancestor_of(free_end): return null
	var driver: Node = kael.animation_driver
	if not is_instance_valid(driver) or not is_instance_valid(driver.character_root): return null
	var native := driver.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var skeleton := driver.get_skeleton() as Skeleton3D
	if native == null or native.skin == null or skeleton == null or native.get_node_or_null(native.skeleton) != skeleton: return null
	if skeleton.has_node(NodePath(LABEL)): return null
	var hand := new()
	hand.player = kael
	hand.settings = preferences
	hand.talk = performance
	hand.smith = partner
	hand.end = free_end
	hand.animation = driver
	hand.body = native
	hand.rig = skeleton
	if not hand._available() or not hand._fit() or hand._occupied() or not hand._within_reach(hand._wrist_target()) or not hand._clear():
		hand.free()
		return null
	hand.last_target = hand._wrist_target()
	hand.name = LABEL
	hand.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(hand)
	free_end.tree_exiting.connect(hand.retire,CONNECT_ONE_SHOT)
	return hand


func _fit() -> bool:
	arm = IK.bind_gripping_hand(rig,"r",1.)
	collar = rig.find_bone("clavicle_r")
	opposite = rig.find_bone("upperarm_l")
	if arm.is_empty() or opposite < 0 or collar < 0: return false
	var elbow := IK.world(rig,arm.lower)
	span = elbow.distance_to(IK.world(rig,arm.upper)) + elbow.distance_to(IK.world(rig,arm.hand))
	if span < .25: return false
	var binds := {}
	for i in body.skin.get_bind_count():
		var key := body.skin.get_bind_name(i)
		if key == &"" and body.skin.get_bind_bone(i) >= 0:
			key = rig.get_bone_name(body.skin.get_bind_bone(i))
		binds[String(key)] = body.skin.get_bind_pose(i)
	if not binds.has("hand_r"): return false
	var inverse: Transform3D = binds["hand_r"]
	seat = inverse * CENTER
	wrist_frame = (inverse.basis * Basis(FACE_UP.cross(TOWARD_WRIST), FACE_UP, TOWARD_WRIST)).orthonormalized()
	motion_joints = PackedInt32Array([collar,arm.upper,arm.lower,arm.hand])
	for digit: String in ["index","thumb","middle","ring","pinky"]:
		for i in 3:
			var label := "%s_0%d_r" % [digit,i+1]
			var joint := rig.find_bone(label)
			if joint < 0 or not binds.has(label): return false
			var native_inverse: Transform3D = binds[label]
			var bind_axes := native_inverse.basis.orthonormalized()
			var rest := rig.get_bone_rest(joint).basis.orthonormalized()
			var change := _turn(digit,i)
			var grip := (rest*bind_axes*change*bind_axes.inverse()).orthonormalized().get_rotation_quaternion()
			var firm := grip
			if digit not in ["index","thumb"]:
				var settled := change * Basis(Vector3.BACK,.07 if i==1 else .035)
				firm = (rest*bind_axes*settled*bind_axes.inverse()).orthonormalized().get_rotation_quaternion()
			fingers.append({"bone":joint,"grip":grip,"firm":firm})
			motion_joints.append(joint)
			if i == 2 and digit in ["index","thumb"]:
				pads.append({"bone":joint,"point":native_inverse*(INDEX_PAD if digit=="index" else THUMB_PAD)})
	originals.resize(motion_joints.size())
	return true


func _turn(digit: String, i: int) -> Basis:
	if digit == "thumb":
		var y := [-.1599599,.0806363,.4259661]
		var z := [-.5289159,-.0503881,-.3621879]
		return Basis(Vector3.UP,y[i])*Basis(Vector3.RIGHT,1.12 if i==0 else 0.)*Basis(Vector3.BACK,z[i])
	if digit == "index":
		var bend := [.5053195,.9822541,.4921055]
		return Basis(Vector3.UP,-.2496780 if i==0 else 0.)*Basis(Vector3.BACK,bend[i])
	# His other fingers fold toward the palm, below the wire, without a fist.
	var curl := [.56,.74,.34]
	return Basis(Vector3.BACK, float(curl[i])*float({"middle":.82,"ring":1.0,"pinky":1.13}[digit]))


func _available() -> bool:
	if retired or not is_instance_valid(player) or not player.is_inside_tree() or player.is_queued_for_deletion(): return false
	if not is_instance_valid(talk) or not talk.active or talk.listener != smith or player.get_meta("cast_dialogue_owner",0)!=talk.get_instance_id(): return false
	if not is_instance_valid(smith) or not smith.is_visible_in_tree() or smith.is_queued_for_deletion(): return false
	if not is_instance_valid(end) or not end.is_visible_in_tree() or end.is_queued_for_deletion(): return false
	if not is_instance_valid(body) or body.layers==0 or not body.is_visible_in_tree() or body.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return false
	if not is_instance_valid(animation) or not animation.story_dialogue_active or animation.distance_suspended or animation.dead or is_instance_valid(animation.story_prop): return false
	if player.transition_locked or player.has_meta("cast_work_owner") or player.has_meta("cast_cinematic_owner"): return false
	if player.equipment_loadout.is_drawn() or player.equipment_loadout.is_transitioning() or player.field_tool_aiming or player.bow_drawing or player.beam_cast_state!="": return false
	return player.attack_anim_time<=0. and player.dodge_time<=0. and player.hurt_react_time<=0. and player.companion_gesture_time<=0.


func _occupied() -> bool:
	if player.has_node(^"OpeningWaterCup") or player.has_node(^"NovelBurden") or player.has_node(^"StoryWorkBundle"): return true
	for child in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or (socket.bone_idx != int(arm.hand) and socket.bone_name != &"hand_r"): continue
		for item in socket.find_children("*","GeometryInstance3D",true,false):
			if item.is_visible_in_tree() and item.layers!=0: return true
	return false


func _clear() -> bool:
	var world := player.get_world_3d()
	if world == null: return false
	var skip: Array[RID] = [player.get_rid()]
	if smith is CollisionObject3D: skip.append((smith as CollisionObject3D).get_rid())
	for child in smith.find_children("*","PhysicsBody3D",true,false):
		skip.append((child as PhysicsBody3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(IK.world(rig,arm.upper),end.global_position,1,skip)
	return world.direct_space_state.intersect_ray(query).is_empty()


func _wrist_target() -> Transform3D:
	var orientation := end.global_basis.orthonormalized()*wrist_frame.inverse()
	var wrist := rig.global_transform*rig.get_bone_global_pose(arm.hand)
	return Transform3D(orientation,end.global_position-orientation*(wrist.basis.get_scale().abs()*seat))


func _collar_turn(goal: Vector3) -> Quaternion:
	var pivot := IK.world(rig,collar)
	var shoulder := IK.world(rig,arm.upper)
	var toward := shoulder.direction_to(goal)
	var across := pivot.direction_to(shoulder)
	if across.is_zero_approx() or toward.is_zero_approx(): return Quaternion.IDENTITY
	# Up to eleven degrees of native right-clavicle protraction covers a
	# broader stance without moving Kael's pelvis, feet or character body.
	var swing := Quaternion(across,toward)
	if swing.get_angle()<.0001: return Quaternion.IDENTITY
	var amount := smoothstep(span*.78,span*.99,shoulder.distance_to(goal))
	return Quaternion.IDENTITY.slerp(swing,minf(1.,.19/swing.get_angle())*amount)


func _within_reach(target: Transform3D) -> bool:
	var pivot := IK.world(rig,collar)
	var shoulder := IK.world(rig,arm.upper)
	var offered := pivot + _collar_turn(target.origin)*(shoulder-pivot)
	var forward: Vector3 = animation.get_visible_forward().slide(Vector3.UP).normalized()
	if forward.is_zero_approx() or (target.origin-player.global_position).dot(forward)<-.06: return false
	var distance := offered.distance_to(target.origin)
	return distance < span-.005 and distance > span*.15


func _process_modification_with_delta(delta: float) -> void:
	if not _available():
		retire()
		return
	pinched = false
	measured = Vector3.INF
	if reached <= .0001: return
	var target := _wrist_target()
	var reachable := _within_reach(target)
	if reachable: last_target = target
	else: target = last_target
	var margin_goal := 1. if reachable else 0.
	reach_margin = margin_goal if _still() else move_toward(reach_margin,margin_goal,minf(delta,.1)*5.)
	var blend := reached*reach_margin
	if blend <= .0001: return
	for i in motion_joints.size(): originals[i] = rig.get_bone_pose_rotation(motion_joints[i])
	var shoulder_frame := (rig.global_basis * rig.get_bone_global_pose(rig.get_bone_parent(collar)).basis).orthonormalized()
	var roll := (shoulder_frame.inverse()*Basis(_collar_turn(target.origin))*shoulder_frame).get_rotation_quaternion()
	rig.set_bone_pose_rotation(collar,roll*originals[0])
	var right := (IK.world(rig,arm.upper)-IK.world(rig,opposite)).slide(Vector3.UP).normalized()
	var pole := (right*.70+Vector3.DOWN*.80).normalized()
	var solved := IK.solve(rig,arm,target.origin,right,target.basis,pole,1.)
	if not solved.is_finite():
		for i in motion_joints.size(): rig.set_bone_pose_rotation(motion_joints[i],originals[i])
		return
	for joint in fingers:
		var relaxed: Quaternion = joint.grip
		rig.set_bone_pose_rotation(joint.bone,relaxed.slerp(joint.firm,pull))
	if blend < 1.:
		for i in motion_joints.size():
			var bone := motion_joints[i]
			rig.set_bone_pose_rotation(bone,originals[i].slerp(rig.get_bone_pose_rotation(bone),blend))
	var index := _point(pads[0])
	var thumb := _point(pads[1])
	measured = index.lerp(thumb,.5)
	pinched = reachable and blend >= .985 and index.distance_squared_to(thumb) < .000004 and measured.distance_squared_to(end.global_position)<.000009


func _point(pad: Dictionary) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(pad.bone)*Vector3(pad.point))


func set_reach(amount: float) -> void:
	var value := clampf(amount,0.,1.) if is_finite(amount) else 0.
	# The dialogue presenter already sets a single chosen still in Reduced Motion.
	reached = (1. if value>=.5 else 0.) if _still() else value


func set_pull(amount: float) -> void:
	pull = clampf(amount,0.,1.) if is_finite(amount) else 0.


func _still() -> bool:
	return is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))


func contact_point() -> Vector3:
	return measured if at_contact() else Vector3.INF


func at_contact() -> bool:
	return pinched and _available() and measured.distance_squared_to(end.global_position)<.000012


func retire() -> void:
	if retired: return
	retired = true
	active = false
	pinched = false
	if is_inside_tree(): name = "RetiringKaelsWireHand"
	queue_free()
