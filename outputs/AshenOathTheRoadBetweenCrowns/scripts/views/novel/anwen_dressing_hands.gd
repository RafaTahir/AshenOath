extends "res://scripts/views/novel/field_body_pose.gd"

## Temporary native performance on Greyfen's registered keeper. The caller
## owns the child, the presentation clock, its camera and the conversation.
const Presence = preload("res://scripts/character_presence.gd")
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const KNEEL := .47
const LEAN := 14.
const CONTACTS := ["WrappedWrist","LinenKnot","ReceivingPalm","Apple","AppleContact","Face","Ground","ContactAtPalm"]

var game: Node
var actor: Node3D
var girl: Node3D
var rig: Skeleton3D
var target: Dictionary
var right_hand: Dictionary
var left_hand: Dictionary
var across:=Vector3.RIGHT
var front:=Vector3.FORWARD
var staff: Node3D
var staff_socket: Node3D
var staff_local:=Transform3D.IDENTITY
var parked:=Transform3D.IDENTITY
var staff_was_top:=false
var initial_gesture: Dictionary
var progress:=0.
var performed:=false
var settled:=false
var ended:=false
var reduced:=false
var offered:=Vector3.ZERO
var girl_exit: Callable
var actor_exit: Callable
var initial_feet:=Vector3.ZERO

static func begin(host: Node, keeper: Node3D, child: Node3D):
	if not is_instance_valid(host) or host.current_zone_id!="greyfen" or not is_instance_valid(host.zone_root): return null
	if not is_instance_valid(keeper) or keeper!=Cast.resident(host.zone_root,"sister_anwen") or not keeper.is_visible_in_tree(): return null
	if not is_instance_valid(child) or not child.is_visible_in_tree() or not host.zone_root.is_ancestor_of(child): return null
	if not child.has_method("set_gesture") or not child.has_method("set_apple_offset"): return null
	if host.zone_transition_pending or host._journey_load_pending() or host._story_has_active_combat() or host.get_tree().paused: return null
	if not is_instance_valid(host.player) or host.player.health_component.dead or Presence.has_protected_owner(keeper): return null
	var model:=keeper.find_child("C01_MotionFittedAssembly",true,false) as MeshInstance3D
	if model==null or model.mesh==null or model.skin==null or not model.is_visible_in_tree() or model.layers==0: return null
	var bones:=model.get_node_or_null(model.skeleton) as Skeleton3D
	var animation:=keeper.find_child("CharacterAnimationDriver",true,false) as AnimationDriver
	if animation==null or not animation.is_valid() or animation.dead or animation.story_dialogue_active or animation.distance_suspended or animation.has_active_action(): return null
	if bones==null or animation.get_skeleton()!=bones or not bones.can_process(): return null
	var occupation:=str(animation.presentation_state)
	if occupation.begins_with("life:") and occupation not in ["life:idle","life:stand","life:watch","life:wait"]: return null
	var lease:=new()
	lease.name="AnwenTendsTheDressing"
	lease.game=host
	lease.actor=keeper
	lease.girl=child
	lease.rig=bones
	lease.driver=animation
	if not lease._fit() or not Presence.claim(keeper,"work",lease.get_instance_id()):
		lease.free()
		return null
	keeper.set_meta("cast_work_cancel",lease.release)
	lease._mount()
	return lease

func _fit() -> bool:
	for part: String in CONTACTS:
		var joint:=girl.find_child(part,true,false) as Node3D
		if joint==null: return false
		target[part]=joint
	right_hand=ArmIK.bind_gripping_hand(rig,"r",1.)
	left_hand=ArmIK.bind_gripping_hand(rig,"l",-1.)
	if right_hand.is_empty() or left_hand.is_empty(): return false
	for suffix: String in ["r","l"]:
		for joint: String in ["thigh_","calf_","foot_","thumb_03_","index_03_","index_02_"]:
			if rig.find_bone(joint+suffix)<0: return false
	pelvis=rig.find_bone("pelvis")
	if pelvis<0: return false
	across=(ArmIK.world(rig,right_hand.upper)-ArmIK.world(rig,left_hand.upper)).slide(Vector3.UP).normalized()
	front=driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	var to_child: Vector3=target.Ground.global_position-actor.global_position
	var gap:=to_child.slide(Vector3.UP)
	if gap.length()<.33 or gap.length()>.70 or absf(to_child.y)>.12 or front.dot(gap.normalized())<.72: return false
	initial_feet=Vector3(actor.global_position.x,target.Ground.global_position.y,actor.global_position.z)
	var hip:=ArmIK.world(rig,pelvis)
	var tilt:=Basis(across,-deg_to_rad(LEAN))
	for arm: Dictionary in [left_hand,right_hand]:
		var shoulder:=ArmIK.world(rig,arm.upper)
		var elbow:=ArmIK.world(rig,arm.lower)
		var reach:=shoulder.distance_to(elbow)+elbow.distance_to(ArmIK.world(rig,arm.hand))
		var lowered:=initial_feet+Vector3.UP*KNEEL+tilt*(shoulder-hip)
		var destinations: Array[Vector3]=[target.WrappedWrist.global_position] if arm.side<0. else [target.LinenKnot.global_position,target.ContactAtPalm.global_position]
		for destination: Vector3 in destinations:
			# The distal finger pad extends beyond the wrist. Allow a little
			# elbow bend throughout the pinch instead of stretching the arm.
			if lowered.distance_to(destination)>reach+.050: return false
		var hand_rest:=rig.get_bone_global_rest(int(arm.hand)).affine_inverse()
		var index_tip:=rig.find_bone("index_03_"+str(arm.suffix))
		var index_mid:=rig.find_bone("index_02_"+str(arm.suffix))
		var thumb_tip:=rig.find_bone("thumb_03_"+str(arm.suffix))
		arm.tip=index_tip
		arm.pre_tip=index_mid
		arm.thumb=thumb_tip
		arm.pinch=hand_rest*rig.get_bone_global_rest(index_tip).origin.lerp(rig.get_bone_global_rest(thumb_tip).origin,.46)
	# A visible tool in either hand belongs to somebody else's work. Only
	# the keeper's own ash staff can be rested for this care scene.
	for item: Node in rig.get_children():
		var socket:=item as BoneAttachment3D
		if socket==null or socket.bone_name not in [&"hand_l",&"hand_r"] or socket.name==&"AnwenStaffSocket": continue
		for raw: Node in socket.find_children("*","GeometryInstance3D",true,false):
			if raw.is_visible_in_tree() and raw.layers!=0: return false
	if girl.has_method("gesture_state"): initial_gesture=girl.gesture_state().duplicate()
	return true

func _mount() -> void:
	mark=ActorMark.new()
	mark.name="GroundAtAnwensKnee"
	mark.pose="kneel"
	mark.kneel_height=KNEEL
	mark.lean_degrees=LEAN
	actor.add_child(mark)
	mark.global_transform=Transform3D(Basis.looking_at(front,Vector3.UP),initial_feet)
	rig.add_child(self)
	bind(mark,driver)
	_park_staff()
	girl_exit=release
	actor_exit=release
	girl.tree_exiting.connect(girl_exit,CONNECT_ONE_SHOT)
	actor.tree_exiting.connect(actor_exit,CONNECT_ONE_SHOT)
	perform(0.,false)

func perform(amount: float, still: bool) -> void:
	if ended: return
	if not _owns_visit():
		release()
		return
	progress=clampf(amount,0.,1.)
	reduced=still
	performed=true
	settled=progress>=.999
	influence=1. if reduced else 1.-smoothstep(.87,1.,progress)
	var offended:=1. if reduced else smoothstep(.16,.36,progress)*(1.-.38*smoothstep(.71,.96,progress))
	var collect:=.15 if reduced else smoothstep(.67,.90,progress)
	var visible_fruit:=reduced or progress>=.48
	girl.set_gesture(offended,collect,visible_fruit)
	var palm: Vector3=target.ContactAtPalm.global_position
	var start:=palm-front*.195+across*.105+Vector3.DOWN*.075
	var lift:=1. if reduced else smoothstep(.48,.675,progress)
	offered=start.lerp(palm,lift)+Vector3.UP*(.042*sin(lift*PI))
	# This is one rigid portion in the girl's native mesh. It starts behind
	# Anwen's fingers. The hand lets go only at its unoffset palm contact.
	var local_offset:=girl.global_basis.inverse()*(offered-palm) if visible_fruit else Vector3.ZERO
	girl.set_apple_offset(local_offset)

func _owns_visit() -> bool:
	return is_instance_valid(game) and is_instance_valid(game.zone_root) and is_instance_valid(actor) and is_instance_valid(girl) and is_instance_valid(rig) \
		and game.current_zone_id=="greyfen" and game.zone_root.is_ancestor_of(actor) and game.zone_root.is_ancestor_of(girl) \
		and actor.is_visible_in_tree() and girl.is_visible_in_tree() and not actor.is_queued_for_deletion() \
		and actor.get_meta("cast_work_owner",0)==get_instance_id() and not game.zone_transition_pending \
		and not game._story_has_active_combat() and not driver.dead and not driver.story_dialogue_active \
		and actor.global_position.slide(Vector3.UP).distance_squared_to(initial_feet.slide(Vector3.UP))<.0225

func _process_modification() -> void:
	if ended or not performed or not is_instance_valid(mark) or not is_instance_valid(girl): return
	# FieldBodyPose projects the actual C01 hips, one knee and both feet
	# against this ground point. The registered Area and rig root stay put.
	_support(rig,across,front)
	var wrist: Vector3=target.WrappedWrist.global_position
	var knot: Vector3=target.LinenKnot.global_position
	var contact: Vector3=target.AppleContact.global_position
	var lap:=initial_feet+Vector3.UP*.65+front*.21
	var tuck:=1. if reduced else smoothstep(.06,.32,progress)
	var eased:=1. if reduced else smoothstep(.33,.47,progress)
	var reach:=1. if reduced else smoothstep(.43,.50,progress)
	var give:=0. if reduced else smoothstep(.68,.88,progress)
	var right:=knot+(across*.021+Vector3.UP*.014)*(1.-tuck)
	right+=front*.006*sin(tuck*PI)
	if eased>0.: right=right.lerp(lap+across*.13,eased)
	if reach>0.:
		var on_apple: Vector3=contact if progress>=.48 or reduced else target.ContactAtPalm.global_position-front*.195+across*.105+Vector3.DOWN*.075
		right=right.lerp(on_apple,reach)
	right=right.lerp(lap+across*.13,give)
	var support:=wrist-across*.008+Vector3.DOWN*.014
	if not reduced:
		support=support.lerp(lap-across*.10,smoothstep(.53,.84,progress))
	_pinch(left_hand,support,.36,Vector3.UP*.42+front*.48)
	_pinch(right_hand,right,lerpf(.50,.19,give),front*.80+Vector3.DOWN*.18)

func _pinch(arm: Dictionary, at: Vector3, closure: float, direction: Vector3) -> void:
	var fingers:=direction.normalized()
	var palm_side:=(Vector3.DOWN*.8-across*float(arm.side)*.5).slide(fingers).normalized()
	var normal:=palm_side*float(arm.side)
	var wrist_basis:=Basis(fingers.cross(normal),fingers,normal)*(arm.frame as Basis).inverse()
	var wrist_scale:=(rig.global_basis*rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var goal:=at-wrist_basis*(wrist_scale*(arm.pinch as Vector3))
	var pole:=Vector3.DOWN+across*float(arm.side)*.61
	var solved:=ArmIK.solve(rig,arm,goal,across,wrist_basis,pole,1.)
	if not solved.is_finite(): return
	ArmIK.close_gripping_fingers(rig,arm,at,closure)
	var index:=ArmIK.world(rig,int(arm.tip))
	var joint:=ArmIK.world(rig,int(arm.pre_tip))
	var thumb:=ArmIK.world(rig,int(arm.thumb))
	var finger_pad:=index+(index-joint).normalized()*.007
	var actual:=finger_pad.lerp(thumb,.40)
	# Translate the wrist by the last few millimetres introduced by closing
	# the thumb and forefinger; the two pads meet the real moving knot/apple.
	ArmIK.solve(rig,arm,solved+(at-actual).limit_length(.055),across,wrist_basis,pole,1.)

func _park_staff() -> void:
	staff=actor.find_child("AnwenStaffModeled",true,false) as Node3D
	if staff==null or not staff.is_visible_in_tree(): return
	staff_socket=staff.get_parent() as Node3D
	staff_local=staff.transform
	staff_was_top=staff.top_level
	var native_scale:=staff.global_basis.get_scale().abs()
	var long_axis:=-front
	var x:=across.slide(long_axis).normalized()
	var basis:=Basis(x*native_scale.x,long_axis*native_scale.y,x.cross(long_axis)*native_scale.z)
	var physical:=AABB()
	var found:=false
	var meshes:=staff.find_children("*","MeshInstance3D",true,false)
	if staff is MeshInstance3D: meshes.append(staff)
	for raw: Node in meshes:
		var mesh:=raw as MeshInstance3D
		if mesh==null or mesh.mesh==null or not mesh.is_visible_in_tree(): continue
		var local:=staff.global_transform.affine_inverse()*mesh.global_transform
		var part:=Transform3D(basis,Vector3.ZERO)*local*mesh.get_aabb()
		physical=physical.merge(part) if found else part
		found=true
	if not found:
		staff=null
		return
	var base:=initial_feet+across*.38-front*.15
	base-=physical.get_center().slide(Vector3.UP)
	base.y-=physical.position.y
	parked=Transform3D(basis,base)
	staff.top_level=true
	staff.global_transform=parked

func release() -> void:
	if ended: return
	ended=true
	active=false
	if is_instance_valid(actor):
		if actor.tree_exiting.is_connected(actor_exit): actor.tree_exiting.disconnect(actor_exit)
		Presence.release(actor,"work",get_instance_id())
	if is_instance_valid(girl):
		if girl.tree_exiting.is_connected(girl_exit): girl.tree_exiting.disconnect(girl_exit)
		if girl.is_inside_tree():
			girl.set_apple_offset(Vector3.ZERO)
			if settled: girl.set_gesture(.62,1.,true)
			elif not initial_gesture.is_empty():
				girl.set_gesture(initial_gesture.get("offended",0.),initial_gesture.get("collect",0.),initial_gesture.get("fruit_visible",false))
				girl.set_apple_offset(initial_gesture.get("apple_offset",Vector3.ZERO))
			else: girl.set_gesture(0.,0.,false)
	if is_instance_valid(staff) and is_instance_valid(staff_socket) and staff.get_parent()==staff_socket and staff.global_transform.is_equal_approx(parked):
		staff.top_level=staff_was_top
		staff.transform=staff_local
	if is_instance_valid(mark): mark.queue_free()
	if not is_queued_for_deletion(): queue_free()

func _exit_tree() -> void:
	if not ended: release()
