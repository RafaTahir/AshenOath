extends RefCounted

## Contact corrections for the gaps between the work, seated and conversation
## clips. Position the hand from measured knuckles. Never shift a gameplay root.
const Reach = preload("res://scripts/views/character_arm_ik.gd")

static func waist_clearance(body: Node) -> float:
	var cloth := body.find_child("GroundedFit", true, false) as MeshInstance3D
	if cloth == null or not cloth.mesh: return .112
	var name := cloth.mesh.resource_path.get_file()
	match name:
		"c11_torso.res": return .191
		"c03_torso.res", "c05_torso.res": return .16
		"c04_torso.res": return .124
	return .094

static func acknowledge(life: Node, rig: Skeleton3D) -> void:
	var player: Node = life.driver
	if not life.humanoid or player.life_seated_base or player.story_dialogue_active:
		return
	var authored := str(player.active_action_clip).to_lower()
	var wounded := str(player.novel_injury)
	# Keep an authored wave. The keeper's right hand, however, is on her
	# staff. Her left hand must deliver the gesture instead.
	if authored.contains("wave") and not life.anwen_staff_pose: return
	if not wounded.is_empty() and wounded not in ["novel_rook_healed"]: return
	var arm: Dictionary = life.carry_arms.get("l", {})
	if arm.is_empty() or life.spine < 0: return
	var t := float(player.get_action_progress())
	var weight := smoothstep(.03,.38,t) * (1. - smoothstep(.58,.98,t))
	if weight < .005: return
	var ahead: Vector3 = player.get_visible_forward()
	if ahead.length_squared() < .98: return
	var right := ahead.cross(Vector3.UP)
	var shoulder := Reach.world(rig, int(arm.upper))
	var scale := rig.global_basis.y.length()
	var lift := smoothstep(.12,.48,t)
	var tip := sin(PI*clampf((t-.22)*1.62,0.,1.))
	var palm := shoulder + (ahead*(.30+.06*tip) - right*(.08+.053*tip) + Vector3.UP*(.16*lift-.11))*scale
	_place(rig, arm, palm, right, ahead, (ahead+right*.38).normalized(), Vector3.UP-right*(tip*.24), weight)

static func _place(rig: Skeleton3D, arm: Dictionary, centre: Vector3, across: Vector3,
		ahead: Vector3, pad: Vector3, axis: Vector3, weight: float) -> void:
	var side := float(arm.side)
	var z := pad.normalized()*side
	var fingers := axis.slide(z).normalized()
	if fingers.length_squared() < .9: return
	var wrist := (Basis(fingers.cross(z),fingers,z) * (arm.frame as Basis).inverse()).orthonormalized()
	var size := (rig.global_basis * rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var goal := centre - wrist * (size * Vector3(arm.palm))
	var source := Reach.world(rig, int(arm.hand))
	var pole := across * side * .42 - Vector3.UP * .84 - ahead*.18
	Reach.solve(rig, arm, source.lerp(goal, weight), across, wrist, pole, weight)

## A normal sit has no support marker. Named rests keep their authored
## marker, while the older board performances already have a sitting clip.
static func sit(life: Node, rig: Skeleton3D, weight: float, sleeping: bool, dining: bool, anchored: bool) -> void:
	if life.pelvis < 0 or life.driver.life_seated_base: return
	var actor: Node3D = life.actor
	var forward: Vector3 = life.driver.get_visible_forward()
	if forward.length_squared() < .98: return
	var right := forward.cross(Vector3.UP)
	var stand := actor.global_position
	var size := rig.global_basis.y.length()
	var seat := stand + Vector3.UP*(.44*size) - forward*.16
	var binding: Dictionary = life.rest_anchor
	if anchored:
		if binding.is_empty(): return
		if not sleeping:
			var reference: WeakRef = binding.get("node")
			var marker := reference.get_ref() as Marker3D if reference != null else null
			if not is_instance_valid(marker) or marker.is_queued_for_deletion() or not marker.is_visible_in_tree():
				return
		seat = binding.get("seat", Vector3.INF)
		stand = binding.get("stand", Vector3.INF)
		if not seat.is_finite() or not stand.is_finite() or actor.global_position.distance_squared_to(stand) > .16:
			return
	var pelvis := int(life.pelvis)
	var spine := int(life.spine)
	var parent := rig.get_bone_parent(pelvis)
	var frame := rig.global_basis * (rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY)
	var offset := seat + Vector3.UP * (.12 * size) - Reach.world(rig, pelvis)
	if offset.length() > 1.0: return
	weight = smoothstep(0.,1.,weight)
	var rising := sin(weight*PI)
	var translate := offset*weight + forward*(rising*.085*size)
	life.seat_shift=translate
	rig.set_bone_pose_position(pelvis, rig.get_bone_pose_position(pelvis) + frame.inverse()*translate)
	if spine >= 0:
		var lean := (-.17 if sleeping else -.055)*weight - .16*rising
		rig.set_bone_pose_rotation(spine,rig.get_bone_pose_rotation(spine)*Quaternion(Vector3.RIGHT,lean))
	for leg: Dictionary in life.seated_legs:
		if int(leg.foot) < 0: continue
		var side := float(leg.side)
		var foot_goal := seat + (forward * (.406 + side*.041) + right * side * .14) * size
		foot_goal.y = stand.y + .095*size
		var chain := {"upper":leg.thigh, "lower":leg.calf, "hand":leg.foot, "side":side}
		var sole := (rig.global_basis * rig.get_bone_global_pose(int(leg.foot)).basis).orthonormalized()
		var starting := Reach.world(rig, int(leg.foot)) - translate
		Reach.solve(rig, chain, starting.lerp(foot_goal, weight), right, sole, forward+right*(side*.11),weight)
		if dining or (life.anwen_staff_pose and side>0.): continue
		var arm: Dictionary = life.carry_arms.get("l" if side<0. else "r",{})
		if arm.is_empty(): continue
		var thigh := Reach.world(rig, int(leg.thigh))
		var knee := Reach.world(rig, int(leg.calf))
		var point := thigh.lerp(knee, .77+side*.05) + Vector3.UP*(float(life.lap_height)*size) + right*(side*.025)
		_place(rig, arm, point, right, forward, Vector3.DOWN, forward - right*(side*.30), weight)
