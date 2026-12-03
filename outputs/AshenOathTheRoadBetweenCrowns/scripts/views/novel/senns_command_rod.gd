extends SkeletonModifier3D

## The captain can show the actual two surviving rings during his dialogue.
## The shaft follows his native hand. Speaking, his eyes and the guarded
## shoulder remain with their normal animation. No world object is taken.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const SCENE := "res://assets/narrative_props/bandit_road/senn_command_rod.tscn"
const LABEL := &"SennHoldingTheCommandRod"

var captain: Node3D
var talk: Node
var rig: Skeleton3D
var body: MeshInstance3D
var hand: Dictionary
var socket: BoneAttachment3D
var rod: Node3D
var thumb_contact:=Vector3.ZERO
var finished:=false

static func hold(actor: Node3D) -> Node:
	if not is_instance_valid(actor) or not actor.is_inside_tree() or not actor.is_visible_in_tree() or actor.is_queued_for_deletion(): return null
	if actor.get("interaction_id")!="captain_senn" or not actor.is_interaction_enabled(): return null
	var conversation:=actor.get_node_or_null(^"StoryPerformance")
	if conversation==null or not conversation.active or conversation.actor!=actor or actor.get_meta("cast_dialogue_owner",0)!=conversation.get_instance_id(): return null
	var animation:Node=conversation.driver
	if not is_instance_valid(animation) or not animation.is_valid() or animation.dead or animation.has_active_action() or not animation.story_dialogue_active: return null
	var native:=actor.find_child("C07_MotionFittedAssembly",true,false) as MeshInstance3D
	var skeleton:=animation.get_skeleton() as Skeleton3D
	if native==null or native.skin==null or skeleton==null or native.get_node_or_null(native.skeleton)!=skeleton or not native.is_visible_in_tree() or native.layers==0: return null
	var existing:=skeleton.get_node_or_null(NodePath(str(LABEL)))
	if existing!=null and not existing.is_queued_for_deletion():
		if is_instance_valid(existing.marker("HandGrip")): return existing
		existing.retire()
	if not ResourceLoader.exists(SCENE,"PackedScene"): return null
	var packed:=load(SCENE) as PackedScene
	if packed==null: return null
	var view:=new()
	view.captain=actor
	view.talk=conversation
	view.rig=skeleton
	view.body=native
	for suffix:String in ["r","l"]:
		var bind:=IK.bind_gripping_hand(skeleton,suffix,1. if suffix=="r" else -1.)
		if not bind.is_empty() and not view._hand_busy(bind):
			view.hand=bind
			break
	if view.hand.is_empty():
		view.free()
		return null
	view.rod=packed.instantiate() as Node3D
	if view.rod==null:
		view.free()
		return null
	view.name=LABEL
	view.active=false
	view.process_mode=Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(view)
	# Senn's particular crooked little finger is a later additive bend.
	# Keep it on top of the temporary grip if the right hand is in use.
	var old_break:=skeleton.get_node_or_null(^"SennHealedLittleFinger")
	if old_break!=null: skeleton.move_child(view,old_break.get_index())
	view._seat()
	view.active=true
	actor.visibility_changed.connect(view._visibility)
	native.visibility_changed.connect(view._visibility)
	actor.tree_exiting.connect(view.retire,CONNECT_ONE_SHOT)
	return view

func _hand_busy(which:Dictionary) -> bool:
	for child in rig.get_children():
		var attachment:=child as BoneAttachment3D
		if attachment==null or attachment==socket: continue
		if attachment.bone_idx!=int(which.hand) and attachment.bone_name!=rig.get_bone_name(int(which.hand)): continue
		for visual in attachment.find_children("*","GeometryInstance3D",true,false):
			if visual.is_visible_in_tree() and visual.layers!=0: return true
	return false

func _seat() -> void:
	socket=BoneAttachment3D.new()
	socket.name="SennCommandRodSocket"
	socket.bone_name=rig.get_bone_name(int(hand.hand))
	rig.add_child(socket)
	socket.transform=rig.get_bone_global_pose(int(hand.hand))
	socket.add_child(rod)
	var wrist:=rig.global_transform*rig.get_bone_global_pose(int(hand.hand))
	var hand_frame:Basis=hand.frame
	var wrist_basis:=wrist.basis.orthonormalized()
	var palm_out:Vector3=(wrist_basis*hand_frame.z*float(hand.side)).normalized()
	var shaft:Vector3=(wrist_basis*(hand_frame.x+hand_frame.y*.080)).normalized()
	var towards:Vector3=talk.driver.get_visible_forward()
	var shoulder:=IK.world(rig,int(hand.upper))
	var side:Vector3=(wrist.origin-shoulder).slide(Vector3.UP).normalized()
	if shaft.dot(towards*.65+Vector3.UP*.55+side*.20)<0.: shaft=-shaft
	var front:Vector3=(towards + side*.13).slide(shaft).normalized()
	if front.is_zero_approx(): front=palm_out.slide(shaft).normalized()
	var axes:=Basis(shaft.cross(front).normalized(),shaft,front)
	var center:Vector3=wrist*Vector3(hand.palm)+palm_out*.012
	var fit:=Transform3D(axes,center)
	rod.transform=wrist.affine_inverse()*fit
	thumb_contact=wrist.affine_inverse()*(center+shaft*.018-palm_out*.007-(wrist_basis*hand_frame.y)*.010)
	var mesh:=rod.get_node("TimberAndIron") as MeshInstance3D
	mesh.layers=body.layers
	mesh.cast_shadow=body.cast_shadow

func marker(which: String) -> Marker3D:
	if which not in ["HandGrip","FirstRing","SecondRing","FailedWire"] or not _owns_hand() or _hand_busy(hand): return null
	return rod.get_node_or_null(NodePath(which)) as Marker3D

func _owns_hand() -> bool:
	return not finished and is_instance_valid(captain) and captain.is_visible_in_tree() and is_instance_valid(body) and body.layers!=0 and body.is_visible_in_tree() \
			and is_instance_valid(talk) and talk.active and captain.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() \
			and is_instance_valid(talk.driver) and not talk.driver.dead and talk.driver.story_dialogue_active and not talk.driver.has_active_action() \
			and is_instance_valid(rig) and is_instance_valid(rod) and is_instance_valid(socket)

func _process_modification_with_delta(_delta:float) -> void:
	if not _owns_hand() or _hand_busy(hand):
		retire()
		return
	var wrist:=rig.global_transform*rig.get_bone_global_pose(int(hand.hand))
	IK.close_gripping_fingers(rig,hand,wrist*thumb_contact,.88)

func _visibility() -> void:
	if not _owns_hand(): retire()

func _exit_tree() -> void:
	_release()

func _release() -> void:
	if finished: return
	finished=true
	active=false
	if is_instance_valid(rod): rod.hide()
	if is_instance_valid(socket): socket.queue_free()
	if is_instance_valid(captain) and captain.visibility_changed.is_connected(_visibility): captain.visibility_changed.disconnect(_visibility)
	if is_instance_valid(body) and body.visibility_changed.is_connected(_visibility): body.visibility_changed.disconnect(_visibility)

func retire() -> void:
	if finished: return
	_release()
	name="RetiringCommandRodGrip"
	queue_free()
