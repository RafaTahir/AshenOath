extends RefCounted

## Finish the actual C10 belt iron. All seven native metal islands use the same
## pelvis bind. The retained ring, three keys, buckle and tally stay with him.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const ART := "res://assets/characters/merrows_worn_key.res"
const FIT := &"MerrowsOriginalStoreIron"
const TOUCH := &"MerrowFeelsTheKeyEdge"

class Iron extends BoneAttachment3D:
	var body: MeshInstance3D
	var rig: Skeleton3D
	var coat_to_bone := Transform3D.IDENTITY
	var metal: MeshInstance3D
	var keeper := -1

	func visible_iron() -> bool:
		return is_instance_valid(body) and body.is_inside_tree() and body.is_visible_in_tree() and body.layers != 0 \
				and is_instance_valid(metal) and is_visible_in_tree() and not is_queued_for_deletion()

	func match_body() -> void:
		if not is_instance_valid(body) or not is_instance_valid(metal): return
		visible = body.visible
		metal.layers = body.layers

	func key_transform() -> Transform3D:
		return rig.global_transform * rig.get_bone_global_pose(keeper) * coat_to_bone


	static func bind_slot(rig: Skeleton3D, body: MeshInstance3D, key: StringName) -> int:
		var joint := rig.find_bone(key)
		if joint < 0: return -1
		for i in body.skin.get_bind_count():
			var label := body.skin.get_bind_name(i)
			if label == key or (label == &"" and body.skin.get_bind_bone(i) == joint): return i
		return -1

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C10_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.mesh == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig.get_node_or_null(NodePath(FIT)) != null: return
	var bind_slot := Iron.bind_slot(rig,body,&"pelvis")
	if bind_slot < 0 or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var cut := load(ART) as ArrayMesh
	if cut == null or not cut.has_meta("edge") or not cut.has_meta("hand"): return
	var mount := Iron.new()
	mount.name = FIT
	mount.body = body
	mount.rig = rig
	mount.keeper = rig.find_bone(&"pelvis")
	mount.bone_name = &"pelvis"
	mount.coat_to_bone = body.skin.get_bind_pose(bind_slot)
	rig.add_child(mount)
	mount.transform = rig.get_bone_global_pose(mount.keeper)
	var iron := MeshInstance3D.new()
	iron.name = &"ThumbWornStoreIron"
	iron.mesh = cut
	iron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	iron.lod_bias = body.lod_bias
	iron.visibility_range_end = body.visibility_range_end
	iron.transform = mount.coat_to_bone
	mount.add_child(iron)
	mount.metal = iron
	for key: StringName in [&"KeyEdge",&"Ring"]:
		var pin := Marker3D.new()
		pin.name = key
		var normal := (cut.get_meta("normal") as Vector3).normalized() if key==&"KeyEdge" else Vector3.BACK
		var up := Vector3.UP.slide(normal).normalized()
		var point: Vector3 = cut.get_meta("edge" if key==&"KeyEdge" else "ring")
		pin.transform = Transform3D(Basis(up.cross(normal),up,normal),point)
		iron.add_child(pin)
	body.visibility_changed.connect(mount.match_body)
	mount.match_body()


static func _find(owner: Node3D) -> Iron:
	if not is_instance_valid(owner): return null
	return owner.find_child(str(FIT), true, false) as Iron


static func marker(owner: Node3D, which: StringName = &"KeyEdge") -> Marker3D:
	if which not in [&"KeyEdge",&"Ring"]: return null
	var fit := _find(owner)
	if fit == null or not fit.visible_iron(): return null
	fit.match_body()
	return fit.metal.get_node_or_null(NodePath(which)) as Marker3D


static func begin(person: Node3D, settings: Node) -> Node:
	if not is_instance_valid(person) or str(person.get("interaction_id")) not in ["vargan_steward","steward_merrow","merrow"]: return null
	var fit := _find(person)
	if fit == null or not fit.visible_iron(): return null
	var talk := person.get_node_or_null(^"StoryPerformance")
	if talk == null or not talk.active or talk.actor != person or talk.driver == null or not talk.driver.is_valid(): return null
	if talk.driver.get_skeleton() != fit.rig or not fit.rig.can_process(): return null
	var previous := fit.rig.get_node_or_null(NodePath(TOUCH)) as Touch
	if previous != null:
		if previous.person == person and previous.available(): return previous
		previous.retire()
	var lease := Touch.new()
	lease.name = TOUCH
	lease.fit = fit
	lease.person = person
	lease.talk = talk
	lease.settings = settings
	lease.rig = fit.rig
	lease.started = float(talk.elapsed)
	if not lease.prepare() or not lease.available():
		lease.free()
		return null
	lease.process_mode = Node.PROCESS_MODE_ALWAYS
	fit.rig.add_child(lease)
	person.tree_exiting.connect(lease.retire,CONNECT_ONE_SHOT)
	return lease


static func rest(owner: Node3D) -> void:
	var fit := _find(owner)
	if fit != null:
		var gesture := fit.rig.get_node_or_null(NodePath(TOUCH)) as Touch
		if gesture != null: gesture.retire()


class Touch extends SkeletonModifier3D:
	var fit: Iron
	var person: Node3D
	var talk: Node
	var settings: Node
	var rig: Skeleton3D
	var arm: Dictionary
	var fingers: Array[Dictionary] = []
	var pads: Dictionary = {}
	var rest_frame := Basis.IDENTITY
	var palm_point := Vector3.ZERO
	var edge := Vector3.ZERO
	var end := Vector3.ZERO
	var support := Vector3.ZERO
	var normal := Vector3.ZERO
	var other := -1
	var extent := 0.0
	var started := 0.0
	var contact := false
	var done := false

	func _v(a: Array) -> Vector3:
		return Vector3(a[0],a[1],a[2])

	func _turn(v: Array) -> Quaternion:
		var axis := _v(v)
		return Quaternion(axis.normalized(),axis.length()) if not axis.is_zero_approx() else Quaternion.IDENTITY

	func prepare() -> bool:
		arm = IK.bind_gripping_hand(rig,"l",-1.)
		other = rig.find_bone(&"upperarm_r")
		if arm.is_empty() or other < 0: return false
		var wrist_slot := Iron.bind_slot(rig,fit.body,&"hand_l")
		if wrist_slot < 0: return false
		var art := fit.metal.mesh
		var hand: Dictionary = art.get_meta("hand")
		edge = art.get_meta("edge")
		end = art.get_meta("edge_end")
		support = art.get_meta("support")
		normal = (art.get_meta("normal") as Vector3).normalized()
		var up := Vector3.UP.slide(normal).normalized()
		var key_axes := Basis(up.cross(normal),up,normal)
		var in_front := _v(hand.front)
		var along := _v(hand.up)
		var from := Basis(along.cross(in_front),along,in_front)
		var inverse_bind := fit.body.skin.get_bind_pose(wrist_slot)
		palm_point = inverse_bind * _v(hand.center)
		rest_frame = key_axes * from.transposed() * inverse_bind.basis.inverse().orthonormalized()
		for digit: String in ["thumb","index"]:
			var raw: Dictionary = hand[digit]
			var sample := {"joints":PackedInt32Array(),"points":PackedVector3Array(),"weights":PackedFloat32Array()}
			for binding: Array in raw.binds:
				var bone := rig.find_bone(StringName(binding[0]))
				var slot := Iron.bind_slot(rig,fit.body,StringName(binding[0]))
				if mini(slot,bone) < 0: return false
				sample.joints.append(bone)
				sample.points.append(fit.body.skin.get_bind_pose(slot)*_v(raw.point))
				sample.weights.append(float(binding[1]))
			pads[digit]=sample
			for i in raw.joints.size():
				var bone := rig.find_bone(StringName(raw.joints[i]))
				if bone < 0: return false
				var rest_q := rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()
				fingers.append({"bone":bone,"start":rest_q*_turn(raw.rotations[0][i]),"end":rest_q*_turn(raw.rotations[-1][i])})
		var native_wrist := rig.get_bone_global_rest(int(arm.hand)).basis
		var axes: Basis = arm.frame
		var curl_axis := native_wrist * axes.y.cross(-axes.z)
		for digit: String in ["middle","ring","pinky"]:
			for i in range(1,4):
				var joint := rig.find_bone("%s_0%d_l"%[digit,i])
				if joint < 0: return false
				var radial := (rig.get_bone_global_rest(joint).basis.inverse()*curl_axis).normalized()
				var bend := (0.47 if digit=="middle" else 0.62) * (0.62 if i==3 else 1.)
				var bent := rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()*Quaternion(radial,bend)
				fingers.append({"bone":joint,"start":bent,"end":bent})
		var elbow := IK.world(rig,int(arm.lower))
		extent = elbow.distance_to(IK.world(rig,int(arm.upper)))+elbow.distance_to(IK.world(rig,int(arm.hand)))
		return extent>0.25 and extent<1.05

	func _occupied() -> bool:
		for child: Node in rig.get_children():
			var socket := child as BoneAttachment3D
			if socket == null or not socket.is_visible_in_tree() or (socket.bone_name!=&"hand_l" and socket.bone_idx!=int(arm.hand)): continue
			for raw: Node in socket.find_children("*","GeometryInstance3D",true,false):
				var held := raw as GeometryInstance3D
				if held.layers!=0 and held.is_visible_in_tree(): return true
		return false

	func available() -> bool:
		return not done and is_instance_valid(fit) and fit.visible_iron() and is_instance_valid(person) and person.is_visible_in_tree() \
				and is_instance_valid(talk) and talk.active and talk.actor==person and float(talk.elapsed)>=started \
				and person.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() and not person.has_meta("cast_work_owner") \
				and not person.has_meta("cast_social_owner") and not person.has_meta("cast_cinematic_owner") \
				and is_instance_valid(talk.driver) and not talk.driver.dead and not talk.driver.distance_suspended and talk.driver.story_dialogue_active \
				and not talk.driver.has_active_action() and not _occupied()

	func _surface(digit: String) -> Vector3:
		var data: Dictionary=pads[digit]
		var p:=Vector3.ZERO
		for i in data.joints.size():
			p+=(rig.get_bone_global_pose(int(data.joints[i]))*(data.points[i] as Vector3))*float(data.weights[i])
		return rig.to_global(p)

	func _process_modification_with_delta(_delta: float) -> void:
		contact=false
		if not available():
			retire()
			return
		var time:=maxf(0.,float(talk.elapsed)-started)
		var still:=is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
		var reach:=1. if still else smoothstep(.03,.83,time)*(1.-smoothstep(1.7,2.5,time))
		if reach<.001:
			if time>=2.5: active=false
			return
		var stroke:=.52 if still else smoothstep(.91,1.61,time)
		var metal:=fit.key_transform()
		var shoulder:=IK.world(rig,int(arm.upper))
		var across:=shoulder.direction_to(IK.world(rig,other)).slide(Vector3.UP).normalized()
		var front:=(talk.driver.get_visible_forward() as Vector3).slide(Vector3.UP).slide(across).normalized()
		var animated:=rig.global_transform*rig.get_bone_global_pose(int(arm.hand))
		var wanted:=metal.basis.orthonormalized()*rest_frame
		var seat:=metal*edge-wanted*(animated.basis.get_scale().abs()*palm_point)
		if front.is_zero_approx() or across.is_zero_approx() or shoulder.distance_to(seat)>extent-.004: return
		var arc:=(front*.058-across*.036)*(4.*reach*(1.-reach))
		var aim:=animated.origin.lerp(seat,reach)+arc
		var pole:=shoulder.direction_to(IK.world(rig,int(arm.lower))).lerp((-across*.71-Vector3.UP*.67+front*.19).normalized(),reach)
		var solved:=IK.solve(rig,arm,aim,across,animated.basis.orthonormalized().slerp(wanted,reach),pole,1.)
		if not solved.is_finite(): return
		for digit: Dictionary in fingers:
			var at:=int(digit.bone)
			var posed: Quaternion=(digit.start as Quaternion).slerp(digit.end as Quaternion,stroke)
			rig.set_bone_pose_rotation(at,rig.get_bone_pose_rotation(at).slerp(posed,reach))
		if reach>.995:
			contact = _surface("thumb").distance_squared_to(metal*edge.lerp(end,stroke))<.0028*.0028 \
					and _surface("index").distance_squared_to(metal*support)<.0028*.0028

	func at_contact() -> bool:
		return not done and contact

	func retire() -> void:
		if done: return
		done=true
		contact=false
		active=false
		if get_parent()!=null: name=&"RetiringMerrowKeyTouch"
		queue_free()
