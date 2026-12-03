extends RefCounted
## Chapter 26. Vale's actual right hand holds her working reed. The flat
## stone supports only the paper; the nib stops above it before any choice.
const FieldCast = preload("res://scripts/views/novel/field_cast.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const ART := "res://assets/characters/vale_waits_to_write.res"

var cast: FieldCast
var grip: WritingHand

static func seat(layer: Node, place: Node3D, paper: Node3D):
	if not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var art := load(ART) as ArrayMesh
	if art == null: return null
	var mark := ActorMark.new()
	mark.name = "ValeBesideTheWritingBoard"
	mark.identity = "vargan_record_keeper"
	mark.role = "vargan_record_keeper"
	mark.pose = "kneel"
	mark.kneel_height = .32
	mark.lean_degrees = 40.
	place.add_child(mark)
	# Kael and Nera keep the stools and Nera's open side faces the road.
	mark.position = Vector3(.038,0,-.65)
	mark.rotation.y = PI
	var visit := new()
	visit.cast = FieldCast.new()
	if not visit.cast.take(layer.game,place,mark,mark.identity,mark.role,{},true):
		return null
	var native := visit.cast.actor.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	var rig := visit.cast.driver.get_skeleton() as Skeleton3D
	if native == null or native.skin == null or rig == null or native.get_node_or_null(native.skeleton) != rig:
		visit.release()
		return null
	var hand := WritingHand.new()
	if not hand.fit(visit.cast,native,rig,art,paper):
		hand.free()
		visit.release()
		return null
	visit.grip = hand
	hand.name = "ValeWaitsToWrite"
	rig.add_child(hand)
	hand.install_pen(native)
	# A conversation or other protected action can take the resident from us
	# without waiting for this film to end. Her pen goes with this lease.
	visit.cast.pose.tree_exiting.connect(hand.retire,CONNECT_ONE_SHOT)
	return visit

func present(amount: float) -> void:
	if is_instance_valid(grip): grip.progress = amount

func release() -> void:
	if is_instance_valid(grip): grip.retire()
	grip = null
	if cast != null: cast.release()
	cast = null

class WritingHand extends SkeletonModifier3D:
	var progress := 0.
	var actor: Node3D
	var body: MeshInstance3D
	var rig: Skeleton3D
	var cast_id := 0
	var page: Node3D
	var art: ArrayMesh
	var pen: MeshInstance3D
	var arm := {}
	var bones := PackedInt32Array()
	var turns: Array[Quaternion] = []
	var native_to_hand := Transform3D.IDENTITY
	var nib := Vector3.ZERO
	var retired := false

	func fit(lease: FieldCast,native: MeshInstance3D,skeleton_node: Skeleton3D,reed: ArrayMesh,paper: Node3D) -> bool:
		actor = lease.actor
		cast_id = lease.get_instance_id()
		body = native
		rig = skeleton_node
		page = paper
		art = reed
		arm = IK.bind_gripping_hand(rig,"r",1.)
		if arm.is_empty() or _hand_busy() or not art.has_meta(&"turns"): return false
		var slot := -1
		for i in body.skin.get_bind_count():
			var id := body.skin.get_bind_name(i)
			if id == &"hand_r" or (id == &"" and body.skin.get_bind_bone(i) == int(arm.hand)):
				slot = i
				break
		if slot < 0: return false
		native_to_hand = body.skin.get_bind_pose(slot)
		nib = art.get_meta(&"nib")
		var fitted: Dictionary = art.get_meta(&"turns")
		for label: String in fitted:
			var bone := rig.find_bone(label)
			if bone < 0: return false
			var xyz: Array = fitted[label]
			var rv := Vector3(xyz[0],xyz[1],xyz[2])
			var turn := Quaternion(rv.normalized(),rv.length()) if rv.length_squared() > 1.e-10 else Quaternion.IDENTITY
			bones.append(bone)
			turns.append(rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()*turn)
		# The last two fingers turn under loosely, clear of the sheet.
		for digit: String in ["ring","pinky"]:
			for j in range(1,4):
				var bone := rig.find_bone("%s_0%d_r"%[digit,j])
				if bone < 0: return false
				var axis := (rig.get_bone_global_rest(bone).basis.inverse()*rig.get_bone_global_rest(int(arm.hand)).basis*Vector3(arm.frame.y).cross(Vector3(arm.frame.z))).normalized()
				var angle: float = [.38,.73,.37][j-1]
				bones.append(bone)
				turns.append(rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()*Quaternion(axis,angle))
		return true

	func _hand_busy() -> bool:
		for item in rig.get_children():
			var socket := item as BoneAttachment3D
			if socket == null or not socket.is_visible_in_tree(): continue
			if socket.bone_name != &"hand_r" and socket.bone_idx != int(arm.hand): continue
			for piece in socket.find_children("*","GeometryInstance3D",true,false):
				if piece.is_visible_in_tree() and piece.layers != 0: return true
		return false

	func install_pen(original: MeshInstance3D) -> void:
		pen = MeshInstance3D.new()
		pen.name = "TheWorkingReed"
		pen.mesh = art
		pen.layers = original.layers
		pen.hide()
		add_child(pen)
		pen.top_level = true

	func _process_modification() -> void:
		if retired or not is_instance_valid(pen): return
		if not is_instance_valid(page) or not is_instance_valid(actor) or not actor.is_visible_in_tree() or not body.is_visible_in_tree() or actor.get_meta(&"cast_work_owner",0) != cast_id:
			pen.hide()
			return
		var lift := smoothstep(.12,.64,progress)
		var target := page.to_global(Vector3(.026,.017+.024*lift,.020-.008*lift))
		var frame := rig.global_transform * rig.get_bone_global_pose(int(arm.hand)) * native_to_hand
		var scale_here := frame.basis.get_scale().abs()
		var axis := page.global_basis.orthonormalized()*Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
		axis = Basis(page.global_basis.z.normalized(),deg_to_rad(7.*lift))*axis
		var wanted := axis.scaled_local(scale_here)
		var bind_wrist := native_to_hand.affine_inverse()
		var wrist := target+wanted*(bind_wrist.origin-nib)
		IK.solve(rig,arm,wrist,page.global_basis.x,axis*bind_wrist.basis.orthonormalized(),
			page.global_basis*Vector3(-.65,-.36,-.30),1.)
		for i in bones.size(): rig.set_bone_pose_rotation(bones[i],turns[i])
		frame = rig.global_transform*rig.get_bone_global_pose(int(arm.hand))*native_to_hand
		pen.global_transform = frame
		var actual := page.to_local(frame*nib)
		# Where the rig cannot reach, show the undisturbed blank board.
		pen.visible = actual.y >= .006 and (frame*nib).distance_squared_to(target) < .0016

	func retire() -> void:
		if retired: return
		retired = true
		active = false
		if is_instance_valid(pen): pen.hide()
		queue_free()
