extends SkeletonModifier3D
## Nessa's ordinary C11 hands and Bera's one parcel share the same physical roll.
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const SECONDS := 3.25
const OFFER := Vector3(.105,.098,-.072)

var cast: Cast
var stand: ActorMark
var rig: Skeleton3D
var packet: Node3D
var roll: MeshInstance3D
var roll_center: Vector3
var resting: Transform3D
var grip_frame: Transform3D
var size: Vector3
var right: Dictionary
var left: Dictionary
var neck := -1
var turns: Array[Dictionary] = []
var life: SkeletonModifier3D
var work_tool: Node3D
var life_was_active := false
var director: Node
var drawing := false
var reduced := false
var finished := false

static func borrow(game: Node, booth: Node3D):
	var parcel := booth.get_node_or_null("BreadForTheHouse") as Node3D
	var loaf := booth.get_node_or_null("BreadForTheHouse/NessasLittleRoll") as MeshInstance3D
	if parcel == null or loaf == null or loaf.mesh == null or not loaf.has_meta("nessas_roll_grip"): return null
	var resident := Cast.resident(game.zone_root,"saga_nessa")
	if not is_instance_valid(resident) or not resident.is_visible_in_tree() or resident.global_position.distance_squared_to(booth.global_position)>64.: return null
	var position_mark := ActorMark.new()
	position_mark.name = "NessaBesideTheBreadboard"
	position_mark.pose = ""
	booth.add_child(position_mark)
	var feet := parcel.to_global(Vector3(.345,0,.132))
	feet.y = booth.global_position.y
	position_mark.global_position = feet
	var toward := parcel.to_global(Vector3(-.11,0,-.055))
	toward.y = feet.y
	position_mark.look_at(toward,Vector3.UP)
	var keeper := Cast.new()
	if not keeper.take(game,booth,position_mark,"saga_nessa","saga_nessa"):
		position_mark.queue_free()
		return null
	var body := keeper.actor.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	var pose = new()
	pose.stand = position_mark
	pose.cast = keeper
	pose.packet = parcel
	pose.roll = loaf
	pose.resting = loaf.transform
	pose.roll_center = loaf.mesh.get_meta("center")
	if not pose._fit(body,loaf.get_meta("nessas_roll_grip")):
		keeper.release()
		position_mark.queue_free()
		pose.free()
		return null
	pose.name = "NessaSlipsAnExtraRoll"
	pose.rig.add_child(pose)
	pose.life = keeper.driver.life_modifier as SkeletonModifier3D
	if is_instance_valid(pose.life):
		pose.life_was_active = pose.life.active
		pose.life.active = false
		var tool: Node3D = keeper.driver.life_modifier.tool
		if is_instance_valid(tool) and tool.visible:
			pose.work_tool = tool
			tool.hide()
	pose._move_roll(0.)
	# The body and the board may retire in either order on a region transition.
	booth.tree_exiting.connect(pose.retire,CONNECT_ONE_SHOT)
	return pose

func _fit(body: MeshInstance3D, art: Resource) -> bool:
	if body == null or body.skin == null or not body.is_visible_in_tree() or body.layers == 0 or art == null: return false
	rig = body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig != cast.driver.skeleton: return false
	right = IK.bind_gripping_hand(rig,"r",1.)
	left = IK.bind_gripping_hand(rig,"l",-1.)
	neck = rig.find_bone("neck_01")
	if right.is_empty() or left.is_empty(): return false
	var binds := {}
	var skin := body.skin
	for i in skin.get_bind_count():
		var key := skin.get_bind_name(i)
		if key == &"" and skin.get_bind_bone(i)>=0: key = rig.get_bone_name(skin.get_bind_bone(i))
		binds[String(key)] = i
	if not binds.has("hand_r"): return false
	grip_frame = skin.get_bind_pose(binds.hand_r) * Transform3D(Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN),art.get_meta("bind_center"))
	var grip: Dictionary = art.get_meta("grip")
	for row: Dictionary in grip.values():
		for i in row.joints.size():
			var key: String = row.joints[i]
			var index := rig.find_bone(key)
			if index < 0 or not binds.has(key): return false
			var inverse := skin.get_bind_pose(binds[key]).basis.orthonormalized()
			var relative := inverse * Basis(row.turn[i]) * inverse.inverse()
			var angle := (rig.get_bone_rest(index).basis.orthonormalized()*relative).orthonormalized().get_rotation_quaternion()
			turns.append({"bone":index,"angle":angle})
	size = (rig.global_transform*rig.get_bone_global_pose(right.hand)*grip_frame).basis.get_scale().abs()
	var shoulder := IK.world(rig,right.upper)
	var elbow := IK.world(rig,right.lower)
	var span := shoulder.distance_to(elbow)+elbow.distance_to(IK.world(rig,right.hand))
	# Place a shorter actor close enough to set the bread down without stretching
	# her elbow straight. Keep her on the same outer side of the board.
	var shift := Vector3.ZERO
	for progress: float in [0.,.5,1.]:
		var delta := _wrist(progress).origin-(shoulder+shift)
		var horizontal := delta.slide(Vector3.UP)
		var usable := span-.012
		if absf(delta.y)>=usable: return false
		var reach := sqrt(usable*usable-delta.y*delta.y)
		if horizontal.length()>reach:
			shift += horizontal.normalized()*(horizontal.length()-reach)
	if shift.length()>.127: return false
	for progress: float in [0.,.5,1.]:
		if (shoulder+shift).distance_to(_wrist(progress).origin)>span-.004: return false
	stand.global_position += shift
	return true

func _offset(landed: float) -> Vector3:
	return (1.-landed)*OFFER+Vector3.UP*sin(landed*PI)*.024

func _wrist(landed: float) -> Transform3D:
	var center := packet.to_global(resting*roll_center+_offset(landed))
	var aligned := packet.global_basis.orthonormalized()*resting.basis.orthonormalized()
	return Transform3D(aligned.scaled_local(size),center)*grip_frame.affine_inverse()

func _move_roll(landed: float) -> void:
	roll.transform = Transform3D(resting.basis,resting.origin+_offset(landed))

func shot() -> Dictionary:
	return {"subject":"node:NessasExtraRoll","framing":"insert","include_player":false,
		"axis":packet.global_basis*Vector3(.13,0,.99),"distance":.81,"target_height":0.,
		"elevation_degrees":24.,"seconds":SECONDS,
		"caption":"Nessa searches for string with one hand. With the other, she slips an extra roll into Bera’s bundle."}

func follow(stage: Node3D) -> void:
	director = stage.get_parent()
	if not director.tree_exiting.is_connected(retire): director.tree_exiting.connect(retire,CONNECT_ONE_SHOT)
	stage.tree_exiting.connect(_end_shot,CONNECT_ONE_SHOT)

func _end_shot() -> void:
	if drawing or (is_instance_valid(director) and director._closed): retire()

func dress(stage: Node3D) -> void:
	if finished: return
	drawing = true
	follow(stage)
	var aim := Marker3D.new()
	aim.name = "NessasExtraRoll"
	stage.add_child(aim)
	aim.global_position = packet.to_global(resting*roll_center+Vector3(-.015,.043,-.024))

func hold_at_the_parcel(stage: Node3D, heel: Vector3) -> void:
	reduced = true
	drawing = true
	follow(stage)
	_move_roll(1.)
	var aim := Marker3D.new()
	aim.name = "RollAndLooseHeel"
	stage.add_child(aim)
	aim.global_position = heel.lerp(roll.to_global(roll_center),.57)

func _process_modification() -> void:
	if finished: return
	if cast.interrupted or not is_instance_valid(roll) or not is_instance_valid(cast.driver) or cast.driver.dead:
		retire.call_deferred()
		return
	var t := 0.
	if reduced: t = .62
	elif drawing and is_instance_valid(director): t = clampf(float(director.elapsed)/SECONDS,0.,1.)
	var down := smoothstep(.14,.60,t)
	var released := smoothstep(.64,.91,t)
	_move_roll(down)
	var side := (IK.world(rig,right.upper)-IK.world(rig,left.upper)).slide(Vector3.UP).normalized()
	var search := packet.to_global(Vector3(.06+.046*sin(t*TAU),.029,-.133))
	if neck >= 0:
		var pivot := IK.world(rig,neck)
		var forward: Vector3 = cast.driver.get_visible_forward().slide(Vector3.UP).normalized()
		var rotation_to_board := Quaternion(forward,pivot.direction_to(search))
		var parent := rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(neck)).basis
		var drag := Basis(Quaternion.IDENTITY.slerp(rotation_to_board,.42))
		var local := (parent.orthonormalized().inverse()*drag*parent.orthonormalized()).get_rotation_quaternion()
		rig.set_bone_pose_rotation(neck,local*rig.get_bone_pose_rotation(neck))
	var wrist := _wrist(down)
	wrist.origin += packet.global_basis*Vector3(.105,.089,-.036)*released
	IK.solve(rig,right,wrist.origin,side,wrist.basis.orthonormalized(),Vector3.DOWN*.76+side*.54,1.)
	for joint: Dictionary in turns:
		var ordinary := rig.get_bone_pose_rotation(joint.bone)
		rig.set_bone_pose_rotation(joint.bone,(joint.angle as Quaternion).slerp(ordinary,released*.85))
	# The fingers of her other hand skim over the exposed back of the board.
	var fingers := (packet.global_basis*Vector3(-.86,0,-.34)).slide(Vector3.UP).normalized()
	var palm_down := Basis(fingers.cross(Vector3.UP),fingers,Vector3.UP)*Basis(left.frame).inverse()
	var left_size := (rig.global_basis*rig.get_bone_global_pose(left.hand).basis).get_scale().abs()
	var knuckles := search-palm_down*(left_size*Vector3(left.palm))
	IK.solve(rig,left,knuckles,side,palm_down,Vector3.DOWN-side*.44,1.)

func retire() -> void:
	if finished: return
	finished = true
	active = false
	if is_instance_valid(roll): roll.transform = resting
	if is_instance_valid(life): life.active = life_was_active
	if is_instance_valid(work_tool): work_tool.show()
	if cast != null: cast.release()
	if is_instance_valid(stand): stand.queue_free()
	queue_free()

func _exit_tree() -> void:
	if not finished: retire()
