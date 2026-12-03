extends SkeletonModifier3D

## A short post-evacuation pose on the original visible C05 or C04. Nothing
## here translates a resident's root or replaces their normal animation.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Contact = preload("res://scripts/views/novel/elna_rests_her_hands_contacts.gd")

var actor: Node3D
var driver: Node
var rig: Skeleton3D
var other: Node3D
var model: MeshInstance3D
var feet := Vector3.ZERO
var widow := true
var held := false
var t := 0.
var laugh_at := 4.4
var joints := {}
var limbs: Array[Dictionary] = []
var landmarks := {}
var owner_id := 0


static func take(person: Node3D, is_widow: bool, reduced: bool):
	if not is_instance_valid(person) or person.is_queued_for_deletion() or not person.is_visible_in_tree() or Presence.has_protected_owner(person) or person.has_meta("cast_social_owner"): return null
	var visible_model := person.find_child("C05_MotionFittedAssembly" if is_widow else "C04_MotionFittedAssembly",true,false) as MeshInstance3D
	if visible_model == null or visible_model.skin == null or visible_model.mesh == null or visible_model.layers == 0 or not visible_model.is_visible_in_tree(): return null
	var bones := visible_model.get_node_or_null(visible_model.skeleton) as Skeleton3D
	var motion := person.find_child("CharacterAnimationDriver",true,false)
	if bones == null or not bones.can_process() or motion == null or not motion.is_valid() or motion.get_skeleton() != bones: return null
	if motion.dead or motion.story_dialogue_active or motion.distance_suspended or motion.has_active_action(): return null
	var routine := str(motion.presentation_state)
	if routine.begins_with("life:") and routine not in ["life:idle","life:stand","life:wait","life:watch"]: return null
	var lease := new()
	lease.name = "ElnaRecoversHerBreath" if is_widow else "TorAnswersHerLaugh"
	lease.actor = person
	lease.model = visible_model
	lease.driver = motion
	lease.rig = bones
	lease.widow = is_widow
	lease.held = reduced
	lease.feet = person.global_position
	if not lease._bind() or not Presence.claim(person,"work",lease.get_instance_id()):
		lease.free()
		return null
	lease.owner_id = lease.get_instance_id()
	person.set_meta("cast_work_cancel",lease.retire)
	bones.add_child(lease)
	return lease


func _bind() -> bool:
	for part: String in ["pelvis","spine_01","spine_02","spine_03","neck_01","Head","Face_Jaw","Face_Mouth_L","Face_Mouth_R","Face_Brow_L","Face_Brow_R"]:
		var index := rig.find_bone(part)
		if index < 0: return false
		joints[part] = index
	if not widow: return true
	for suffix: String in ["l","r"]:
		var side := -1. if suffix=="l" else 1.
		var arm := IK.bind_gripping_hand(rig,suffix,side)
		if arm.is_empty(): return false
		var leg := {"upper":rig.find_bone("thigh_"+suffix),"lower":rig.find_bone("calf_"+suffix),"hand":rig.find_bone("foot_"+suffix),"side":side}
		if mini(int(leg.upper),mini(int(leg.lower),int(leg.hand)))<0: return false
		limbs.append({"arm":arm,"leg":leg,"suffix":suffix,"side":side})
	var skin := model.skin
	for site: String in Contact.SITES:
		var sample := []
		for tie: Array in Contact.SITES[site]:
			var bone := rig.find_bone(tie[0])
			if bone<0: return false
			var found := false
			for slot in skin.get_bind_count():
				if skin.get_bind_name(slot) != tie[0] and (not skin.get_bind_name(slot).is_empty() or skin.get_bind_bone(slot) != bone): continue
				sample.append([bone,tie[1],skin.get_bind_pose(slot)*(tie[2] as Vector3)])
				found = true
				break
			if not found: return false
		landmarks[site] = sample
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name not in [&"hand_l",&"hand_r"]: continue
		for item: Node in socket.find_children("*","GeometryInstance3D",true,false):
			if item.is_visible_in_tree() and item.layers != 0: return false
	return true


func owns_body() -> bool:
	return active and owner_id != 0 and is_instance_valid(actor) and is_instance_valid(driver) and is_instance_valid(model) and is_instance_valid(rig) and not actor.is_queued_for_deletion() and actor.is_visible_in_tree() and model.is_visible_in_tree() and model.layers != 0 and actor.get_meta("cast_work_owner",0) == owner_id and not actor.get_meta("cast_dialogue_owner",0) and not driver.dead and not driver.story_dialogue_active and not driver.distance_suspended and not driver.has_active_action() and actor.global_position.distance_squared_to(feet)<.026


func _sample(site: String) -> Vector3:
	var p := Vector3.ZERO
	for tie: Array in landmarks[site]:
		p += (rig.get_bone_global_pose(tie[0])*(tie[2] as Vector3))*float(tie[1])
	return rig.to_global(p)


func _rotate(j: int, world_axis: Vector3, radians: float) -> void:
	if absf(radians)<.00001: return
	var parent := rig.get_bone_parent(j)
	var basis := rig.global_basis
	if parent>=0: basis *= rig.get_bone_global_pose(parent).basis
	var axis := (basis.orthonormalized().inverse()*world_axis).normalized()
	rig.set_bone_pose_rotation(j,Quaternion(axis,radians)*rig.get_bone_pose_rotation(j))


func _face(control: String, dx: float, dy: float) -> void:
	var j := int(joints[control])
	var offset := rig.get_bone_rest(j).basis*Vector3(dx,dy,0.)
	rig.set_bone_pose_position(j,rig.get_bone_pose_position(j)+offset)


func _process_modification() -> void:
	if not owns_body(): return
	var front := (driver.get_visible_forward() as Vector3).slide(Vector3.UP).normalized()
	if front.is_zero_approx(): return
	var pitch := Vector3.UP.cross(front).normalized()
	var fade := 1. if held else (1.-smoothstep(laugh_at+1.55,laugh_at+2.48,t))
	if not widow:
		var towards := actor.global_position.direction_to(other.global_position).slide(Vector3.UP).normalized() if is_instance_valid(other) else front
		var glance := .34 if held else smoothstep(.08,.52,t)*fade
		_rotate(joints.Head,Vector3.UP,clampf(front.signed_angle_to(towards,Vector3.UP),-.52,.52)*glance)
		var snort := .46 if held and t>=laugh_at else _pulse(laugh_at+.26,.16,.52)
		_rotate(joints.spine_03,pitch,.075*snort)
		_rotate(joints.Head,pitch,-.10*snort)
		_face("Face_Brow_R",0.,.004*snort)
		_face("Face_Mouth_R",-.001*snort,.0035*snort)
		return
	var coat := 1. if held else smoothstep(0.,1.02,t)*fade
	if coat<=0.:return
	influence = coat
	var across := (IK.world(rig,limbs[1].arm.upper)-IK.world(rig,limbs[0].arm.upper)).slide(Vector3.UP).normalized()
	var ankles: Array[Transform3D] = []
	for pair in limbs: ankles.append(rig.global_transform*rig.get_bone_global_pose(pair.leg.hand))
	var breath := .42 if held else _pulse(.93,.41,.79)+.74*_pulse(2.42,.32,.82)
	var laugh := .62 if held and t>=laugh_at else _pulse(laugh_at,.15,.44)+.75*_pulse(laugh_at+.47,.17,.69)
	var ease := .10 if held else smoothstep(laugh_at+.32,laugh_at+1.79,t)
	var hip := int(joints.pelvis)
	var hips_parent := rig.global_transform
	var hip_parent := rig.get_bone_parent(hip)
	if hip_parent >= 0: hips_parent *= rig.get_bone_global_pose(hip_parent)
	rig.set_bone_pose_position(hip,rig.get_bone_pose_position(hip)+hips_parent.basis.inverse()*(Vector3.DOWN*.112-front*.065))
	_rotate(hip,pitch,.33)
	_rotate(joints.spine_01,pitch,.33-.07*ease)
	_rotate(joints.spine_02,pitch,.23+.047*breath-.045*laugh)
	_rotate(joints.spine_03,pitch,.14+.043*laugh-.13*ease)
	_rotate(joints.neck_01,pitch,-.30-.10*ease)
	_rotate(joints.Head,pitch,-.13-.068*laugh)
	for i in limbs.size():
		var pair: Dictionary=limbs[i]
		IK.solve(rig,pair.leg,ankles[i].origin,across,ankles[i].basis.orthonormalized(),front,1.)
	for pair: Dictionary in limbs:
		_brace(pair,across,front)
	# Mouth corners and the native jaw move independently of her eye aim.
	# Her laugh opens on one side first and relaxes into the second breath.
	var warmth := .63 if held and t>=laugh_at else smoothstep(laugh_at,laugh_at+.38,t)*fade
	_face("Face_Mouth_L",.0018*warmth,.0045*warmth)
	_face("Face_Mouth_R",-.0013*warmth,.0033*warmth)
	_face("Face_Brow_L",0.,.003*(1.-warmth))
	_rotate(joints.Face_Jaw,pitch,.115*laugh)


func _brace(pair: Dictionary, across: Vector3, front: Vector3) -> void:
	var arm: Dictionary = pair.arm
	var target := _sample("knee_"+str(pair.suffix))
	var fingers := (front*.56+Vector3.DOWN*.83).normalized()
	var normal := (-front*.8+Vector3.DOWN*.6).slide(fingers).normalized()*float(pair.side)
	var wrist := Basis(fingers.cross(normal),fingers,normal)*(arm.frame as Basis).inverse()
	var scale_at_wrist := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var goal := target-wrist*(scale_at_wrist*(arm.palm as Vector3))
	var pole := across*float(pair.side)*.77-front*.18+Vector3.UP*.10
	var solved := IK.solve(rig,arm,goal,across,wrist,pole,1.)
	if not solved.is_finite():return
	# Plant the real palmar sample on the cloth, accounting for the difference
	# between its surface and the centre of the original carpal bones.
	IK.solve(rig,arm,solved+(target-_sample("palm_"+str(pair.suffix))).limit_length(.049),across,wrist,pole,1.)


func _pulse(start: float, rise: float, fall: float) -> float:
	if held: return 0.
	return smoothstep(start,start+rise,t)*(1.-smoothstep(start+rise,start+rise+fall,t))


func retire() -> void:
	active = false
	if is_instance_valid(actor) and owner_id!=0: Presence.release(actor,"work",owner_id)
	owner_id=0
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(actor) and owner_id!=0: Presence.release(actor,"work",owner_id)
	owner_id=0
