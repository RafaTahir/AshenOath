extends SkeletonModifier3D
## Keep the closed sleeve in a real pinch. All dimensions in PACKET_CONTACT
## refer to the existing top flap and rear face in nera_account_shot.gd.
const Fit = preload("res://scripts/views/novel/neras_closed_sleeve_fit.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const PACKET_CONTACT := Vector3(.069,.084,.002)

var person: Node3D
var driver: Node
var body: MeshInstance3D
var rig: Skeleton3D
var holder := 0
var arm: Dictionary
var other := -1
var span := 0.
var local_center := Vector3.ZERO
var local_frame := Basis.IDENTITY
var bends := PackedInt32Array()
var rotations: Array[Quaternion] = []
var pad_joints := PackedInt32Array()
var pads := PackedVector3Array()
var packet: Node3D
var settled := 0.
var retired := false

static func fit(person_in_world: Node3D, animation: Node, ownership: int):
	var real_body := person_in_world.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if real_body == null or real_body.skin == null or real_body.layers == 0 or not real_body.is_visible_in_tree(): return null
	var skeleton := real_body.get_node_or_null(real_body.skeleton) as Skeleton3D
	if skeleton == null or animation.get_skeleton() != skeleton or skeleton.has_node(^"NerasClosedSleeveGrip"): return null
	var pose = new()
	pose.name = "NerasClosedSleeveGrip"
	pose.person = person_in_world
	pose.holder = ownership
	pose.driver = animation
	pose.body = real_body
	pose.rig = skeleton
	if not pose._prepare() or not pose._free_hand() or pose._aim().is_empty():
		pose.free()
		return null
	return pose

func _prepare() -> bool:
	arm = IK.bind_gripping_hand(rig,"r",1.)
	other = rig.find_bone(&"upperarm_l")
	if arm.is_empty() or other < 0: return false
	var hand_slot := _slot(arm.hand)
	if hand_slot < 0: return false
	var native := body.skin.get_bind_pose(hand_slot)
	local_center = native*Fit.CENTRE
	var x := Fit.UP.cross(Fit.OUT).normalized()
	local_frame = native.basis.orthonormalized()*Basis(x,Fit.OUT.cross(x),Fit.OUT)
	for name_id: StringName in Fit.TURNS:
		var bone := rig.find_bone(name_id)
		if bone < 0: return false
		var turn: Vector3 = Fit.TURNS[name_id]
		_add(bone, Quaternion(turn.normalized(), turn.length()) if not turn.is_zero_approx() else Quaternion.IDENTITY)
	var wrist_rest := rig.get_bone_global_rest(arm.hand).basis
	var natural := wrist_rest*(arm.frame as Basis).y.cross((arm.frame as Basis).z)
	for digit: String in ["middle","ring","pinky"]:
		for k in range(1,4):
			var bone := rig.find_bone("%s_0%d_r"%[digit,k])
			if bone < 0: continue
			var axis := (rig.get_bone_global_rest(bone).basis.inverse()*natural).normalized()
			var curl := .19 if digit == "middle" else (.32 if digit == "ring" else .41)
			_add(bone,Quaternion(axis,curl*(.57 if k == 3 else 1.)))
	for name_id: StringName in [&"thumb_03_r",&"index_03_r"]:
		var bone := rig.find_bone(name_id)
		var slot := _slot(bone) if bone >= 0 else -1
		if slot < 0: return false
		pad_joints.append(bone)
		pads.append(body.skin.get_bind_pose(slot)*(Fit.PADS[name_id] as Vector3))
	var elbow := IK.world(rig,arm.lower)
	span = elbow.distance_to(IK.world(rig,arm.upper)) + elbow.distance_to(IK.world(rig,arm.hand))
	return span > .25 and span < 1.15

func _slot(bone: int) -> int:
	for i in body.skin.get_bind_count():
		var label := body.skin.get_bind_name(i)
		if label == rig.get_bone_name(bone) or label == &"" and body.skin.get_bind_bone(i) == bone: return i
	return -1

func _add(bone: int,bend: Quaternion) -> void:
	bends.append(bone)
	rotations.append((rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()*bend).normalized())

func _free_hand() -> bool:
	for node in rig.get_children():
		var socket := node as BoneAttachment3D
		if socket == null or not socket.is_visible_in_tree(): continue
		if socket.bone_name != &"hand_r" and socket.bone_idx != int(arm.hand): continue
		for item: Node in socket.find_children("*","GeometryInstance3D",true,false):
			var art := item as GeometryInstance3D
			if art.layers != 0 and art.is_visible_in_tree(): return false
	return true

func _owned() -> bool:
	return not retired and is_instance_valid(person) and person.is_visible_in_tree() and is_instance_valid(body) \
		and body.is_visible_in_tree() and body.layers != 0 and is_instance_valid(rig) and rig.is_visible_in_tree() \
		and person.get_meta("cast_work_owner",0) == holder and not person.has_meta("cast_dialogue_owner") \
		and is_instance_valid(driver) and not driver.dead and not driver.story_dialogue_active and not driver.distance_suspended \
		and not driver.has_active_action() and _free_hand()

func _aim() -> Dictionary:
	var right_shoulder := IK.world(rig,arm.upper)
	var right := (right_shoulder-IK.world(rig,other)).slide(Vector3.UP).normalized()
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var out := (front*.80+right*.60+Vector3.UP*(.10+settled*.07)).normalized()
	if right.is_zero_approx() or front.is_zero_approx() or out.is_zero_approx(): return {}
	var x := Vector3.UP.cross(out).normalized()
	var paper := Basis(x,out.cross(x),out).rotated(out,lerpf(-.12,-.047,settled))
	var wrist := rig.global_transform*rig.get_bone_global_pose(int(arm.hand))
	var scale_at_hand := wrist.basis.get_scale().abs()
	if scale_at_hand[scale_at_hand.max_axis_index()]-scale_at_hand[scale_at_hand.min_axis_index()]>.05: return {}
	var scale_factor := (scale_at_hand.x+scale_at_hand.y+scale_at_hand.z)/3.
	var centre := right_shoulder + (front*.47+right*.13-Vector3.UP*.45)*span + Vector3.UP*(settled*.021)
	var wrist_pose := paper*local_frame.transposed()
	var to := centre-wrist_pose*(local_center*scale_at_hand)
	if right_shoulder.distance_to(to)>span-.006: return {}
	return {"point":centre,"paper":paper,"to":to,"wrist":wrist_pose,"right":right,"scale":scale_factor}

func lens_axis() -> Vector3:
	var goal := _aim()
	if goal.is_empty(): return Vector3.ZERO
	var paper: Basis = goal.paper
	return (paper.z+paper.x*.24).normalized()

func show_packet(stage: Node3D,article: Node3D,still: bool) -> void:
	packet = article
	settled = 1. if still else 0.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rig.add_child(self)
	var goal := _aim()
	if goal.is_empty():
		packet.hide()
		return
	_mount(goal.paper,goal.point,goal.scale)
	if not still:
		var motion := stage.create_tween()
		motion.tween_interval(.28)
		motion.tween_property(self,"settled",1.,1.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _mount(facing: Basis,midpoint: Vector3,ratio: float) -> void:
	var scaled := facing.scaled_local(Vector3.ONE*ratio)
	packet.global_transform = Transform3D(scaled,midpoint-scaled*PACKET_CONTACT)

func _process_modification() -> void:
	if not is_instance_valid(packet): return
	if not _owned():
		packet.hide()
		retire()
		return
	var goal := _aim()
	if goal.is_empty():
		packet.hide()
		return
	var right: Vector3 = goal.right
	if not IK.solve(rig,arm,goal.to,right,goal.wrist,right*.78-Vector3.UP*.65,1.).is_finite():
		packet.hide()
		return
	for i in bends.size(): rig.set_bone_pose_rotation(bends[i],rotations[i])
	var thumb := rig.to_global(rig.get_bone_global_pose(pad_joints[0])*pads[0])
	var index := rig.to_global(rig.get_bone_global_pose(pad_joints[1])*pads[1])
	var outward := index.direction_to(thumb)
	var direction: Basis = goal.paper
	var across := direction.x.slide(outward).normalized()
	if across.is_zero_approx() or outward.is_zero_approx(): return
	# The midpoint comes from both drawn pads after this animation frame.
	# The actual folded edge lies on the thumb side of this same transform.
	_mount(Basis(across,outward.cross(across),outward),(thumb+index)*.5,goal.scale)
	packet.show()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if is_inside_tree(): queue_free()
	else: free()
