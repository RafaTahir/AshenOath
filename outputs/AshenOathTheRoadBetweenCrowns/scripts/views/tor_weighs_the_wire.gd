extends SkeletonModifier3D

## Tor holds the first winding of the recovered wire while his listener feels
## the second bite. The dialogue owns its timing, closed hand and handback.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const ART := "res://assets/characters/tor_binding_wire.res"
const NAME := &"TorWeighsTheWire"
var actor: Node3D
var talk: Node
var driver: Node
var listener: Node3D
var body: MeshInstance3D
var rig: Skeleton3D
var wire: MeshInstance3D
var art: ArrayMesh
var arm: Dictionary
var side := ""
var right_shoulder := -1
var left_shoulder := -1
var span := 0.0
var fingers: Array[Dictionary] = []
var pads: Array[Dictionary] = []
var pinch_local := Vector3.ZERO
var pinch_axis_local := Vector3.UP
var pull := 0.0
var released := false
var held_marks := {}

static func begin(person: Node3D, _settings: Node) -> Node:
	if not is_instance_valid(person) or person.get("interaction_id") != "blacksmith_tor" or not person.is_visible_in_tree(): return null
	var performance := person.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or person.get_meta("cast_dialogue_owner",0) != performance.get_instance_id(): return null
	var animation: Node = performance.driver
	if not is_instance_valid(animation) or not animation.is_valid(): return null
	var skeleton := animation.get_skeleton() as Skeleton3D
	var original := person.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	if original == null or original.skin == null or not original.is_visible_in_tree() or original.layers == 0: return null
	if skeleton == null or not skeleton.can_process() or original.get_node_or_null(original.skeleton) != skeleton: return null
	var previous = skeleton.get_node_or_null(NodePath(NAME))
	if previous != null:
		if previous.talk == performance and previous._available(): return previous
		previous.release()
	if not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var metal := load(ART) as ArrayMesh
	if metal == null or not metal.has_meta("tor_pads") or metal.get_blend_shape_count() != 1: return null
	var lease := new()
	lease.actor = person
	lease.talk = performance
	lease.listener = performance.listener
	lease.driver = animation
	lease.body = original
	lease.rig = skeleton
	lease.art = metal
	lease.name = NAME
	lease.process_mode = Node.PROCESS_MODE_ALWAYS
	if not lease._fit() or not lease._available():
		lease.free()
		return null
	skeleton.add_child(lease)
	lease._show_wire()
	person.tree_exiting.connect(lease.release, CONNECT_ONE_SHOT)
	return lease

func _fit() -> bool:
	right_shoulder = rig.find_bone("upperarm_r")
	left_shoulder = rig.find_bone("upperarm_l")
	if mini(right_shoulder,left_shoulder) < 0: return false
	for suffix: String in ["l","r"]:
		if suffix=="l" and _injured_left(): continue
		var chain := IK.bind_gripping_hand(rig,suffix,-1.0 if suffix=="l" else 1.0)
		if chain.is_empty() or _occupied(int(chain.hand)): continue
		arm = chain
		side = suffix
		break
	if side.is_empty(): return false
	var hand_bind := _slot("hand_"+side)
	if hand_bind < 0: return false
	var native: Dictionary = art.get_meta("tor_pads")
	var pair: Dictionary = native[side]
	var thumb_fit := _vector(pair.thumb.fit)
	var index_fit := _vector(pair.index.fit)
	var inverse_bind := body.skin.get_bind_pose(hand_bind)
	pinch_local = inverse_bind * thumb_fit.lerp(index_fit,.5)
	pinch_axis_local = (inverse_bind.basis * (index_fit-thumb_fit)).normalized()
	if pinch_axis_local.is_zero_approx(): return false
	for digit: String in ["thumb","index"]:
		var record: Dictionary = pair[digit]
		var contact := {"bones":PackedInt32Array(),"points":PackedVector3Array(),"weights":PackedFloat32Array()}
		for influence: Array in record.binds:
			var name_on_rig := StringName(influence[0])
			var bone := rig.find_bone(name_on_rig)
			var bind_index := _slot(name_on_rig)
			if mini(bone,bind_index)<0: return false
			contact.bones.append(bone)
			contact.points.append(body.skin.get_bind_pose(bind_index)*_vector(record.point))
			contact.weights.append(float(influence[1]))
		if contact.bones.is_empty(): return false
		pads.append(contact)
		for rotation: Array in record.turn:
			var bone := rig.find_bone(StringName(rotation[0]))
			if bone<0: return false
			var r := Vector3(rotation[1],rotation[2],rotation[3])
			var turn := Quaternion(r.normalized(),r.length()) if not r.is_zero_approx() else Quaternion.IDENTITY
			fingers.append({"bone":bone,"rotation":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()*turn})
	# The remaining fingers are relaxed beneath the pinch. They never clamp
	# the far turn, which has to slip against the one under Tor's thumb.
	var wrist_rest := rig.get_bone_global_rest(int(arm.hand)).basis
	var frame: Basis = arm.frame
	for digit: String in ["middle","ring","pinky"]:
		for j in range(1,4):
			var joint := rig.find_bone("%s_0%d_%s"%[digit,j,side])
			if joint<0: continue
			var axis := (rig.get_bone_global_rest(joint).basis.inverse()*wrist_rest*frame.y.cross(frame.z*float(arm.side))).normalized()
			var curl := float({"middle":.52,"ring":.66,"pinky":.78}[digit])*(.56 if j==3 else 1.)
			fingers.append({"bone":joint,"rotation":rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion()*Quaternion(axis,curl)})
	var elbow := IK.world(rig,int(arm.lower))
	span = elbow.distance_to(IK.world(rig,int(arm.upper)))+elbow.distance_to(IK.world(rig,int(arm.hand)))
	return span>.25 and span<1.0

func _slot(id: StringName) -> int:
	var joint := rig.find_bone(id)
	if joint<0: return -1
	for i in body.skin.get_bind_count():
		var bound := body.skin.get_bind_name(i)
		if bound == id or bound == &"" and body.skin.get_bind_bone(i)==joint: return i
	return -1

static func _vector(value: Array) -> Vector3:
	return Vector3(value[0],value[1],value[2])

func _injured_left() -> bool:
	return driver.novel_injury in [&"novel_tor_braced",&"novel_tor_stiff_wrist"]

func _occupied(joint: int) -> bool:
	for raw: Node in rig.get_children():
		var socket := raw as BoneAttachment3D
		if socket == null or socket.name == &"CartWitnessKeepsake" or not socket.is_visible_in_tree(): continue
		if socket.bone_idx!=joint and socket.bone_name!=rig.get_bone_name(joint): continue
		for geometry: Node in socket.find_children("*","GeometryInstance3D",true,false):
			if geometry.layers!=0 and geometry.is_visible_in_tree(): return true
	return false

func _available() -> bool:
	if released or not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.is_queued_for_deletion(): return false
	if not is_instance_valid(talk) or not talk.active or talk.actor!=actor or talk.driver!=driver or talk.listener!=listener: return false
	if not is_instance_valid(listener) or actor.get_meta("cast_dialogue_owner",0)!=talk.get_instance_id(): return false
	if actor.has_meta("cast_work_owner") or actor.has_meta("cast_social_owner") or actor.has_meta("cast_cinematic_owner"): return false
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or not driver.story_dialogue_active: return false
	if side=="l" and _injured_left(): return false
	return is_instance_valid(body) and body.layers!=0 and body.is_visible_in_tree() and not _occupied(int(arm.hand))

func _show_wire() -> void:
	wire=MeshInstance3D.new()
	wire.name=&"BindingWire"
	wire.mesh=art
	wire.layers=body.layers
	wire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wire)
	wire.top_level=true
	for id: StringName in [&"FirstTurn",&"SecondTurn",&"FreeEnd"]:
		var pin:=Marker3D.new()
		pin.name=id
		wire.add_child(pin)
		held_marks[id]=pin
	set_pull(0.)
	# A film can request its sightline in the same callback as the mount.
	# Use the authored settled finger contact for that first frame.
	_place(false)

func set_pull(amount: float) -> void:
	if released or not is_instance_valid(wire): return
	pull=clampf(amount,0.,1.) if is_finite(amount) else 0.
	wire.set_blend_shape_value(0,pull)
	(held_marks[&"SecondTurn"] as Marker3D).position=(art.get_meta("second_turn") as Vector3)+(art.get_meta("second_motion") as Vector3)*pull
	(held_marks[&"FreeEnd"] as Marker3D).transform=_end_local(pull)

func _end_local(amount: float) -> Transform3D:
	var base: Vector3=art.get_meta("free_start")
	var snug: Vector3=art.get_meta("free_taut")
	var start_tip: Vector3=art.get_meta("tip_start")
	var end_tip: Vector3=art.get_meta("tip_taut")
	var pin:=base.lerp(snug,amount)
	var toward:=pin.direction_to(start_tip.lerp(end_tip,amount))
	var up:=Vector3.UP.slide(toward).normalized()
	return Transform3D(Basis(up.cross(toward),up,toward),pin)

func marker(key: StringName) -> Marker3D:
	if released or not is_instance_valid(wire) or not wire.is_visible_in_tree(): return null
	return held_marks.get(key) as Marker3D

func predicted_end(amount: float) -> Transform3D:
	if released or not is_instance_valid(wire): return Transform3D(Basis.IDENTITY,Vector3.INF)
	return wire.global_transform*_end_local(clampf(amount,0.,1.))

func _pad(sample: Dictionary) -> Vector3:
	var p:=Vector3.ZERO
	for i in sample.bones.size():
		p+=(rig.get_bone_global_pose(int(sample.bones[i]))*(sample.points[i] as Vector3))*float(sample.weights[i])
	return rig.to_global(p)

func _place(move_hand: bool) -> void:
	var across:=(IK.world(rig,right_shoulder)-IK.world(rig,left_shoulder)).slide(Vector3.UP).normalized()
	var front:=(driver.get_visible_forward() as Vector3).slide(Vector3.UP).slide(across).normalized()
	if front.is_zero_approx() or across.is_zero_approx(): return
	var toward:=(listener.global_position-actor.global_position).slide(Vector3.UP).normalized()
	if toward.is_zero_approx() or toward.dot(front)<.5: toward=front
	var pointing:=(toward+.12*Vector3.UP-across*float(arm.side)*.19).normalized()
	var dorsal:=(Vector3.UP*.78-across*float(arm.side)*.54).slide(pointing).normalized()*float(arm.side)
	var wrist_basis:=Basis(pointing.cross(dorsal),pointing,dorsal)*(arm.frame as Basis).inverse()
	var wrist:=rig.global_transform*rig.get_bone_global_pose(int(arm.hand))
	var local_scale:=wrist.basis.get_scale().abs()
	var shoulder:=IK.world(rig,int(arm.upper))
	var center:=shoulder+toward*(span*.80+.048)-Vector3.UP*(.11+span*.07)-across*float(arm.side)*.075
	var goal:=center-wrist_basis*(pinch_local*local_scale)
	var vec:=goal-shoulder
	var reach_limit:=span-.012
	if vec.length()>reach_limit:
		goal=shoulder+vec.normalized()*reach_limit
		center=goal+wrist_basis*(pinch_local*local_scale)
	var axis:=(wrist_basis*(pinch_axis_local*local_scale)).normalized()
	if move_hand:
		for digit: Dictionary in fingers:
			rig.set_bone_pose_rotation(int(digit.bone),digit.rotation)
		var solve:=IK.solve(rig,arm,goal,across,wrist_basis,across*float(arm.side)*.80+Vector3.DOWN*.85,1.)
		if not solve.is_finite(): return
		var lower:=_pad(pads[0])
		var upper:=_pad(pads[1])
		center=lower.lerp(upper,.5)
		# A separation of under one millimetre is intentional. Use the
		# anatomical bind direction to keep the tiny pin from rolling with noise.
	var z:=toward.slide(axis).normalized()
	if z.is_zero_approx(): z=front.slide(axis).normalized()
	if z.is_zero_approx(): return
	wire.global_transform=Transform3D(Basis(axis.cross(z),axis,z),center)

func _process_modification() -> void:
	if not _available():
		release()
		return
	_place(true)

func release() -> void:
	if released: return
	released=true
	active=false
	if is_instance_valid(wire): wire.hide()
	if get_parent()!=null: name=&"RetiringTorWire"
	queue_free()
